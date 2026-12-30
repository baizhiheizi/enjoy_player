// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'dictation_dao.dart';

// ignore_for_file: type=lint
mixin _$DictationDaoMixin on DatabaseAccessor<AppDatabase> {
  $DictationsTable get dictations => attachedDatabase.dictations;
  DictationDaoManager get managers => DictationDaoManager(this);
}

class DictationDaoManager {
  final _$DictationDaoMixin _db;
  DictationDaoManager(this._db);
  $$DictationsTableTableManager get dictations =>
      $$DictationsTableTableManager(_db.attachedDatabase, _db.dictations);
}
