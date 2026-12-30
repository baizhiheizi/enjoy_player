// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'vocabulary_item_dao.dart';

// ignore_for_file: type=lint
mixin _$VocabularyItemDaoMixin on DatabaseAccessor<AppDatabase> {
  $VocabularyItemsTable get vocabularyItems => attachedDatabase.vocabularyItems;
  VocabularyItemDaoManager get managers => VocabularyItemDaoManager(this);
}

class VocabularyItemDaoManager {
  final _$VocabularyItemDaoMixin _db;
  VocabularyItemDaoManager(this._db);
  $$VocabularyItemsTableTableManager get vocabularyItems =>
      $$VocabularyItemsTableTableManager(
        _db.attachedDatabase,
        _db.vocabularyItems,
      );
}
