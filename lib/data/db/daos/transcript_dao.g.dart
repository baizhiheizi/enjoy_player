// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'transcript_dao.dart';

// ignore_for_file: type=lint
mixin _$TranscriptDaoMixin on DatabaseAccessor<AppDatabase> {
  $TranscriptsTable get transcripts => attachedDatabase.transcripts;
  TranscriptDaoManager get managers => TranscriptDaoManager(this);
}

class TranscriptDaoManager {
  final _$TranscriptDaoMixin _db;
  TranscriptDaoManager(this._db);
  $$TranscriptsTableTableManager get transcripts =>
      $$TranscriptsTableTableManager(_db.attachedDatabase, _db.transcripts);
}
