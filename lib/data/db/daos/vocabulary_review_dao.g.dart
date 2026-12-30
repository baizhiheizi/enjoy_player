// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'vocabulary_review_dao.dart';

// ignore_for_file: type=lint
mixin _$VocabularyReviewDaoMixin on DatabaseAccessor<AppDatabase> {
  $VocabularyReviewsTable get vocabularyReviews =>
      attachedDatabase.vocabularyReviews;
  VocabularyReviewDaoManager get managers => VocabularyReviewDaoManager(this);
}

class VocabularyReviewDaoManager {
  final _$VocabularyReviewDaoMixin _db;
  VocabularyReviewDaoManager(this._db);
  $$VocabularyReviewsTableTableManager get vocabularyReviews =>
      $$VocabularyReviewsTableTableManager(
        _db.attachedDatabase,
        _db.vocabularyReviews,
      );
}
