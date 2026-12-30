// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'echo_session_dao.dart';

// ignore_for_file: type=lint
mixin _$EchoSessionDaoMixin on DatabaseAccessor<AppDatabase> {
  $EchoSessionsTable get echoSessions => attachedDatabase.echoSessions;
  EchoSessionDaoManager get managers => EchoSessionDaoManager(this);
}

class EchoSessionDaoManager {
  final _$EchoSessionDaoMixin _db;
  EchoSessionDaoManager(this._db);
  $$EchoSessionsTableTableManager get echoSessions =>
      $$EchoSessionsTableTableManager(_db.attachedDatabase, _db.echoSessions);
}
