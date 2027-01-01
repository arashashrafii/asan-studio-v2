import 'dart:async';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

import 'large_string_storage.dart';

LargeStringBackend createLargeStringBackend() => IndexedDbLargeStringBackend();

/// One object store and bounded chunks. All affected keys and their manifests
/// are replaced in a single transaction; success is only transaction commit.
class IndexedDbLargeStringBackend implements LargeStringBackend {
  static const databaseName = 'asan-studio-offline-data-v1';
  static const storeName = 'strings';
  static const chunkSize = 1024 * 1024;
  static const maxChunks = 512;
  final int maximumChunks;
  IndexedDbLargeStringBackend({this.maximumChunks = maxChunks}) {
    if (maximumChunks < 1 || maximumChunks > maxChunks)
      throw ArgumentError.value(maximumChunks);
  }
  static String _prefix(String key) => '${Uri.encodeComponent(key)}/';

  Future<web.IDBDatabase> _open() {
    final result = Completer<web.IDBDatabase>();
    final request = web.window.indexedDB.open(databaseName, 1);
    request.onupgradeneeded = (web.Event _) {
      (request.result as web.IDBDatabase).createObjectStore(storeName);
    }.toJS;
    request.onsuccess = (web.Event _) {
      final db = request.result as web.IDBDatabase;
      if (result.isCompleted) {
        db.close();
        return;
      }
      result.complete(db);
    }.toJS;
    request.onerror = (web.Event _) {
      if (!result.isCompleted)
        result.completeError(
          StateError('Offline database open failed: ${request.error?.name}'),
        );
    }.toJS;
    request.onblocked = (web.Event _) {
      if (!result.isCompleted)
        result.completeError(
          StateError('Offline database blocked by another tab.'),
        );
    }.toJS;
    return result.future;
  }

  void _put(web.IDBObjectStore store, String key, String? value) {
    final prefix = _prefix(key);
    store.delete(web.IDBKeyRange.bound(prefix.toJS, '$prefix\uffff'.toJS));
    final revision = web.window.crypto.randomUUID();
    if (value == null) {
      // Keep a small tombstone rather than exposing a stale legacy value.
      store.put('$revision|deleted'.toJS, '${prefix}manifest'.toJS);
      return;
    }
    final count = (value.length + chunkSize - 1) ~/ chunkSize;
    if (count > maximumChunks)
      throw StateError('Offline value exceeds the supported size.');
    store.put(
      '$revision|$count:${value.length}'.toJS,
      '${prefix}manifest'.toJS,
    );
    for (var index = 0; index < count; index++) {
      final start = index * chunkSize;
      final end = (start + chunkSize).clamp(start, value.length);
      store.put(value.substring(start, end).toJS, '$prefix$index'.toJS);
    }
  }

  Future<bool> _change(
    Map<String, String?> values, {
    Map<String, String?> expected = const {},
  }) async {
    if (values.isEmpty) return true;
    final db = await _open();
    try {
      final tx = db.transaction(storeName.toJS, 'readwrite');
      final done = Completer<bool>();
      var applied = false;
      Object? failure;
      tx.oncomplete = (web.Event _) {
        if (done.isCompleted) return;
        if (failure != null) {
          done.completeError(failure!);
        } else {
          done.complete(applied);
        }
      }.toJS;
      tx.onabort = (web.Event _) {
        if (!done.isCompleted)
          done.completeError(
            failure ??
                StateError(
                  'Offline database transaction aborted: ${tx.error?.name}',
                ),
          );
      }.toJS;
      final store = tx.objectStore(storeName);
      void putAll() {
        try {
          values.forEach((key, value) => _put(store, key, value));
          applied = true;
        } catch (error) {
          failure = error;
          tx.abort();
        }
      }

      if (expected.isEmpty) {
        putAll();
      } else {
        var matched = true;
        var remaining = expected.length;
        for (final entry in expected.entries) {
          final request = store.get('${_prefix(entry.key)}manifest'.toJS);
          request.onsuccess = (web.Event _) {
            try {
              final actual = request.result == null
                  ? null
                  : (request.result as JSString).toDart;
              if (actual != entry.value) matched = false;
              remaining--;
              if (remaining == 0 && matched) putAll();
            } catch (error) {
              failure = error;
              tx.abort();
            }
          }.toJS;
        }
      }
      // IndexedDB request errors abort by default. Do not consume the event or
      // report success until the transaction completes.
      return await done.future;
    } finally {
      db.close();
    }
  }

  @override
  Future<void> writeAll(Map<String, String?> values) async {
    await _change(values);
  }

  @override
  Future<void> migrateIfAbsent(String key, String value) async {
    await _change({key: value}, expected: {key: null});
  }

  @override
  Future<bool> compareAndWriteAll(
    Map<String, String?> expectedRevisions,
    Map<String, String?> values,
  ) => _change(values, expected: expectedRevisions);

  @override
  Future<StoredString> read(String key) async {
    final db = await _open();
    try {
      final prefix = _prefix(key);
      final tx = db.transaction(storeName.toJS);
      final store = tx.objectStore(storeName);
      final done = Completer<StoredString>();
      var result = const StoredString.absent();
      Object? malformed;
      tx.oncomplete = (web.Event _) {
        if (done.isCompleted) return;
        if (malformed != null) {
          done.completeError(malformed!);
        } else {
          done.complete(result);
        }
      }.toJS;
      tx.onabort = (web.Event _) {
        if (!done.isCompleted)
          done.completeError(
            StateError('Offline database read aborted: ${tx.error?.name}'),
          );
      }.toJS;
      final manifest = store.get('${prefix}manifest'.toJS);
      manifest.onsuccess = (web.Event _) {
        if (manifest.result == null) return;
        try {
          final raw = (manifest.result as JSString).toDart;
          final payload = raw.split('|').last;
          if (payload == 'deleted') {
            result = StoredString.present(null, revision: raw);
            return;
          }
          final metadata = payload.split(':');
          if (metadata.length != 2)
            throw const FormatException('Invalid offline data manifest');
          final count = int.parse(metadata[0]);
          final length = int.parse(metadata[1]);
          if (count < 0 ||
              count > maximumChunks ||
              length < 0 ||
              count != (length + chunkSize - 1) ~/ chunkSize) {
            throw const FormatException('Invalid offline data manifest');
          }
          if (count == 0) {
            result = StoredString.present('', revision: raw);
            return;
          }
          final parts = List<String?>.filled(count, null);
          var remaining = count;
          for (var i = 0; i < count; i++) {
            final index = i;
            final req = store.get('$prefix$index'.toJS);
            req.onsuccess = (web.Event _) {
              try {
                final part = (req.result as JSString).toDart;
                final expected = index == count - 1
                    ? length - index * chunkSize
                    : chunkSize;
                if (part.length != expected)
                  throw const FormatException(
                    'Invalid offline data chunk length',
                  );
                parts[index] = part;
                remaining--;
                if (remaining == 0)
                  result = StoredString.present(parts.join(), revision: raw);
              } catch (error) {
                malformed = error;
              }
            }.toJS;
          }
        } catch (error) {
          malformed = error;
        }
      }.toJS;
      return await done.future;
    } finally {
      db.close();
    }
  }
}
