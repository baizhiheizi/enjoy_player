// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'vocabulary_context_dao.dart';

// ignore_for_file: type=lint
mixin _$VocabularyContextDaoMixin on DatabaseAccessor<AppDatabase> {
  $VocabularyContextsTable get vocabularyContexts =>
      attachedDatabase.vocabularyContexts;
  VocabularyContextDaoManager get managers => VocabularyContextDaoManager(this);
}

class VocabularyContextDaoManager {
  final _$VocabularyContextDaoMixin _db;
  VocabularyContextDaoManager(this._db);
  $$VocabularyContextsTableTableManager get vocabularyContexts =>
      $$VocabularyContextsTableTableManager(
        _db.attachedDatabase,
        _db.vocabularyContexts,
      );
}
