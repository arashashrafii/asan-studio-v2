/// Platform storage boundary for large, origin-local values.
/// A present null is a deletion marker; an absent record may be legacy data.
class StoredString {
  final bool exists;
  final String? value;
  final String? revision;
  const StoredString.absent() : exists = false, value = null, revision = null;
  const StoredString.present(this.value, {required this.revision})
    : exists = true;
}

abstract interface class LargeStringBackend {
  Future<StoredString> read(String key);
  Future<void> writeAll(Map<String, String?> values);
  Future<void> migrateIfAbsent(String key, String value);
  Future<bool> compareAndWriteAll(
    Map<String, String?> expectedRevisions,
    Map<String, String?> values,
  );
}

typedef LegacyStringRead = Future<String?> Function(String key);
typedef LegacyStringRemove = Future<void> Function(String key);

/// Lazy migration is conditional within the backend transaction. Never fall
/// back after an IndexedDB error: this would resurrect old deleted content.
class MigratingLargeStringStore {
  final LargeStringBackend backend;
  final LegacyStringRead readLegacy;
  final LegacyStringRemove removeLegacy;
  const MigratingLargeStringStore(
    this.backend,
    this.readLegacy,
    this.removeLegacy,
  );

  Future<String?> read(String key) async => (await _readRecord(key)).value;

  Future<StoredString> _readRecord(String key) async {
    var record = await backend.read(key);
    if (record.exists) return record;
    final legacy = await readLegacy(key);
    if (legacy == null) {
      // A concurrent writer may have completed while we checked legacy.
      record = await backend.read(key);
      return record;
    }
    await backend.migrateIfAbsent(key, legacy);
    record = await backend.read(key);
    if (!record.exists)
      throw StateError('Offline migration was not committed.');
    // Only remove legacy after successful durable readback. Cleanup failure is
    // harmless because the new record (including a tombstone) is authoritative.
    try {
      await removeLegacy(key);
    } catch (_) {}
    return record;
  }

  /// Compare all dependent snapshots inside the same backend transaction.
  /// On contention, reread and derive fresh values; never overwrite a newer
  /// theme list/media map based on the previous tab's stale snapshot.
  Future<void> updateAll(
    Set<String> dependentKeys,
    Map<String, String?> Function(Map<String, String?>) transform,
  ) async {
    for (var attempt = 0; attempt < 12; attempt++) {
      final records = <String, StoredString>{};
      for (final key in dependentKeys) {
        records[key] = await _readRecord(key);
      }
      final values = transform({
        for (final entry in records.entries) entry.key: entry.value.value,
      });
      final expected = {
        for (final entry in records.entries) entry.key: entry.value.revision,
      };
      if (await backend.compareAndWriteAll(expected, values)) {
        await _cleanupLegacy(values.keys);
        return;
      }
      await Future<void>.delayed(Duration(milliseconds: 5 * (attempt + 1)));
    }
    throw StateError(
      'Offline data changed repeatedly in another tab; retry the operation.',
    );
  }

  Future<void> writeAll(Map<String, String?> values) async {
    if (values.isEmpty) return;
    await backend.writeAll(values);
    await _cleanupLegacy(values.keys);
  }

  Future<void> _cleanupLegacy(Iterable<String> keys) async {
    // The transaction has committed; any interrupted/failed cleanup cannot
    // revive obsolete legacy data, even for deletions.
    for (final key in keys) {
      try {
        await removeLegacy(key);
      } catch (_) {}
    }
  }
}
