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
    if (value == null) {
      // Keep a small tombstone rather than exposing a stale legacy value.
      store.put('deleted'.toJS, '${prefix}manifest'.toJS);
      return;
    }
    final count = (value.length + chunkSize - 1) ~/ chunkSize;
    if (count > maximumChunks)
      throw StateError('Offline value exceeds the supported size.');
    store.put('$count:${value.length}'.toJS, '${prefix}manifest'.toJS);
    for (var index = 0; index < count; index++) {
      final start = index * chunkSize;
      final end = (start + chunkSize).clamp(start, value.length);
      store.put(value.substring(start, end).toJS, '$prefix$index'.toJS);
    }
  }

  Future<void> _change(
    Map<String, String?> values, {
    String? ifAbsentKey,
  }) async {
    if (values.isEmpty) return;
    final db = await _open();
    try {
      final tx = db.transaction(storeName.toJS, 'readwrite');
      final done = Completer<void>();
      Object? failure;
      tx.oncomplete = (web.Event _) {
        if (done.isCompleted) return;
        if (failure != null) {
          done.completeError(failure!);
        } else {
          done.complete();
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
        } catch (error) {
          failure = error;
          tx.abort();
        }
      }

      if (ifAbsentKey == null) {
        putAll();
      } else {
        final existing = store.get('${_prefix(ifAbsentKey)}manifest'.toJS);
        existing.onsuccess = (web.Event _) {
          if (existing.result == null) putAll();
        }.toJS;
      }
      // IndexedDB request errors abort by default. Do not consume the event or
      // report success until the transaction completes.
      await done.future;
    } finally {
      db.close();
    }
  }

  @override
  Future<void> writeAll(Map<String, String?> values) => _change(values);
  @override
  Future<void> migrateIfAbsent(String key, String value) =>
      _change({key: value}, ifAbsentKey: key);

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
          if (raw == 'deleted') {
            result = const StoredString.present(null);
            return;
          }
          final metadata = raw.split(':');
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
            result = const StoredString.present('');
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
                if (remaining == 0) result = StoredString.present(parts.join());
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
