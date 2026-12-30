// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'craft_entry_dao.dart';

// ignore_for_file: type=lint
mixin _$CraftEntryDaoMixin on DatabaseAccessor<AppDatabase> {
  $CraftEntriesTable get craftEntries => attachedDatabase.craftEntries;
  CraftEntryDaoManager get managers => CraftEntryDaoManager(this);
}

class CraftEntryDaoManager {
  final _$CraftEntryDaoMixin _db;
  CraftEntryDaoManager(this._db);
  $$CraftEntriesTableTableManager get craftEntries =>
      $$CraftEntriesTableTableManager(_db.attachedDatabase, _db.craftEntries);
}
