/// Platform storage boundary for large, origin-local values.
/// A present null is a deletion marker; an absent record may be legacy data.
class StoredString {
  final bool exists;
  final String? value;
  const StoredString.absent() : exists = false, value = null;
  const StoredString.present(this.value) : exists = true;
}

abstract interface class LargeStringBackend {
  Future<StoredString> read(String key);
  Future<void> writeAll(Map<String, String?> values);
  Future<void> migrateIfAbsent(String key, String value);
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

  Future<String?> read(String key) async {
    var record = await backend.read(key);
    if (record.exists) return record.value;
    final legacy = await readLegacy(key);
    if (legacy == null) {
      // A concurrent writer may have completed while we checked legacy.
      record = await backend.read(key);
      return record.value;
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
    return record.value;
  }

  Future<void> writeAll(Map<String, String?> values) async {
    if (values.isEmpty) return;
    await backend.writeAll(values);
    // The transaction has committed; any interrupted/failed cleanup cannot
    // revive obsolete legacy data, even for deletions.
    for (final key in values.keys) {
      try {
        await removeLegacy(key);
      } catch (_) {}
    }
  }
}
