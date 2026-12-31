import 'dart:js_interop';

import 'package:web/web.dart' as web;

import '../lib/services/large_string_storage.dart';
import '../lib/services/large_string_storage_web.dart';

void check(bool ok, String label) {
  if (!ok) throw StateError(label);
}

Future<String> archive() async =>
    (await (await web.window.fetch('/archive'.toJS).toDart).text().toDart)
        .toDart;
void main() async {
  final out = web.document.querySelector('#out')!;
  final db = IndexedDbLargeStringBackend();
  final prefs = web.window.localStorage;
  var failCleanup = false;
  final store = MigratingLargeStringStore(
    db,
    (key) async => prefs.getItem('legacy:$key'),
    (key) async {
      if (failCleanup) throw StateError('interrupt cleanup');
      prefs.removeItem('legacy:$key');
    },
  );
  try {
    final mode = Uri.base.queryParameters['mode'];
    if (mode == 'write') {
      final value = await archive();
      await store.writeAll({
        'theme-bundle-corporate': value,
        'media': 'media-new',
        'content': 'site-new',
        'draft': null,
      });
      out.textContent = 'WRITTEN ${value.length}';
    } else if (mode == 'read') {
      final expected = await archive();
      check(await store.read('theme-bundle-corporate') == expected, 'archive');
      check(await store.read('media') == 'media-new', 'media');
      check(await store.read('content') == 'site-new', 'content');
      check(await store.read('draft') == null, 'draft null');
      out.textContent = 'READ ${expected.length} EXACT true';
    } else if (mode == 'legacy') {
      prefs.setItem('legacy:legacy', 'old value');
      prefs.setItem('legacy:legacy-empty', '');
      check(await store.read('legacy') == 'old value', 'legacy read');
      check(prefs.getItem('legacy:legacy') == null, 'legacy cleanup');
      check(await store.read('legacy-empty') == '', 'empty legacy');
      await store.writeAll({'legacy': 'new value'});
      prefs.setItem('legacy:legacy', 'stale after overwrite');
      check(
        await store.read('legacy') == 'new value',
        'legacy cannot overwrite committed',
      );
      out.textContent = 'LEGACY PASS';
    } else if (mode == 'clear') {
      failCleanup = true;
      prefs.setItem('legacy:theme-bundle-corporate', 'stale archive');
      await store.writeAll({
        'theme-bundle-corporate': null,
        'content': null,
        'draft': null,
      });
      check(
        prefs.getItem('legacy:theme-bundle-corporate') == 'stale archive',
        'simulate stale legacy cleanup',
      );
      check(await store.read('theme-bundle-corporate') == null, 'tombstone');
      out.textContent = 'CLEAR PASS';
    } else if (mode == 'clear-read') {
      check(
        await store.read('theme-bundle-corporate') == null,
        'reload read tombstone',
      );
      check(await store.read('content') == null, 'reload content deleted');
      check(
        await store.read('media') == 'media-new',
        'unrelated key preserved',
      );
      out.textContent = 'CLEAR RELOAD PASS';
    } else if (mode == 'rollback') {
      await store.writeAll({'first': 'before', 'second': 'previous'});
      final limited = IndexedDbLargeStringBackend(maximumChunks: 2);
      var failed = false;
      try {
        await limited.writeAll({
          'first': 'after',
          'second': 'A' * (2 * IndexedDbLargeStringBackend.chunkSize + 1),
        });
      } catch (_) {
        failed = true;
      }
      check(failed, 'expected abort');
      check(
        await store.read('first') == 'before',
        'transaction first rollback',
      );
      check(
        await store.read('second') == 'previous',
        'transaction second rollback',
      );
      out.textContent = 'ROLLBACK PASS';
    } else if (mode == 'conditional') {
      await db.writeAll({'conditional': 'new'});
      await db.migrateIfAbsent('conditional', 'old');
      check(
        (await db.read('conditional')).value == 'new',
        'conditional migration cannot clobber',
      );
      await db.writeAll({'conditional': null});
      await db.migrateIfAbsent('conditional', 'old');
      final rec = await db.read('conditional');
      check(rec.exists && rec.value == null, 'conditional tombstone');
      out.textContent = 'CONDITIONAL PASS';
    } else if (mode == 'overwrite') {
      await store.writeAll({'theme-bundle-corporate': 'short overwrite'});
      check(
        await store.read('theme-bundle-corporate') == 'short overwrite',
        'overwrite',
      );
      out.textContent = 'OVERWRITE PASS';
    } else if (mode == 'overwrite-read') {
      check(
        await store.read('theme-bundle-corporate') == 'short overwrite',
        'overwrite reload',
      );
      out.textContent = 'OVERWRITE RELOAD PASS';
    }
  } catch (e) {
    out.textContent = 'ERROR $e';
  }
}
