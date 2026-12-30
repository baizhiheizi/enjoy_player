// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'transcript_fetch_state_dao.dart';

// ignore_for_file: type=lint
mixin _$TranscriptFetchStateDaoMixin on DatabaseAccessor<AppDatabase> {
  $TranscriptFetchStatesTable get transcriptFetchStates =>
      attachedDatabase.transcriptFetchStates;
  TranscriptFetchStateDaoManager get managers =>
      TranscriptFetchStateDaoManager(this);
}

class TranscriptFetchStateDaoManager {
  final _$TranscriptFetchStateDaoMixin _db;
  TranscriptFetchStateDaoManager(this._db);
  $$TranscriptFetchStatesTableTableManager get transcriptFetchStates =>
      $$TranscriptFetchStatesTableTableManager(
        _db.attachedDatabase,
        _db.transcriptFetchStates,
      );
}
