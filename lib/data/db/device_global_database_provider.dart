/// Device-global [AppDatabase] provider and per-user session DB lifecycle helpers.
library;

import 'dart:async';
import 'dart:io';

import 'package:enjoy_player/core/cache/lru_store.dart';
import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'device_global_database_provider.g.dart';

final _log = logNamed('db.device_global_database_provider');

/// Maximum number of per-user [AppDatabase] instances kept open simultaneously.
const int _kMaxUserSessionDatabases = 2;

AppDatabase? _deviceGlobalDatabaseInstance;
int _deviceGlobalDatabaseRefCount = 0;

/// Bounded open handles for per-user Drift databases (`enjoy_player_<userId>`).
final L1Store<String, AppDatabase> userSessionDatabases =
    L1Store<String, AppDatabase>(
      capacity: _kMaxUserSessionDatabases,
      onEvict: (String _, AppDatabase db) => unawaited(db.close()),
    );

AppDatabase _acquireDeviceGlobalDatabase() {
  _deviceGlobalDatabaseRefCount++;
  return _deviceGlobalDatabaseInstance ??= AppDatabase(
    name: AppDatabase.deviceGlobalDatabaseName,
  );
}

Future<void> _releaseDeviceGlobalDatabase() async {
  if (_deviceGlobalDatabaseRefCount <= 0) return;
  _deviceGlobalDatabaseRefCount--;
  if (_deviceGlobalDatabaseRefCount == 0) {
    final db = _deviceGlobalDatabaseInstance;
    _deviceGlobalDatabaseInstance = null;
    if (db != null) {
      try {
        await db.close();
      } on Object catch (e, st) {
        _log.fine('failed to close device-global DB on release', e, st);
      }
    }
  }
}

/// Closes every open device-global / per-user [AppDatabase] and clears caches.
Future<void> closeAndClearAllAppDatabases() async {
  debugOnShutdownDatabaseClose?.call();
  _deviceGlobalDatabaseRefCount = 0;
  final deviceGlobal = _deviceGlobalDatabaseInstance;
  _deviceGlobalDatabaseInstance = null;

  final userDbs = List<AppDatabase>.from(userSessionDatabases.values);
  userSessionDatabases.clear();

  final toClose = <AppDatabase>{};
  if (deviceGlobal != null) toClose.add(deviceGlobal);
  toClose.addAll(userDbs);

  for (final db in toClose) {
    try {
      await db.close();
    } on Object catch (e, st) {
      _log.fine('failed to close DB during shutdown', e, st);
    }
  }
}

/// Closes any open per-user [AppDatabase] for [userId] and best-effort
/// removes its SQLite files (`.sqlite`, `.sqlite-wal`, `.sqlite-shm`) from
/// the Drift database directory.
Future<void> deleteUserSessionDatabase(
  String userId, {
  @visibleForTesting Future<Directory> Function()? databaseDirectory,
}) async {
  if (userId.isEmpty) return;
  final sessionName =
      '${AppDatabase.deviceGlobalDatabaseName}_${sanitizeUserIdForDbName(userId)}';
  final openDb = userSessionDatabases.remove(sessionName);
  if (openDb != null) {
    try {
      await openDb.close();
    } on Object catch (e, st) {
      _log.warning('failed to close user DB $sessionName on delete', e, st);
    }
  }
  final Directory dir;
  try {
    dir = await (databaseDirectory ?? getApplicationDocumentsDirectory)();
  } on Object catch (e, st) {
    _log.warning('failed to resolve DB directory for $sessionName', e, st);
    return;
  }
  if (!await dir.exists()) return;
  for (final ext in const ['.sqlite', '.sqlite-wal', '.sqlite-shm']) {
    final file = File(p.join(dir.path, '$sessionName$ext'));
    try {
      if (await file.exists()) {
        await file.delete();
      }
    } on Object catch (e, st) {
      _log.warning('failed to delete DB file ${file.path}', e, st);
    }
  }
}

/// Test-only observer fired on every entry into [closeAndClearAllAppDatabases].
@visibleForTesting
void Function()? debugOnShutdownDatabaseClose;

/// Device-global Drift DB (`enjoy_player`) — API base URL, diagnostics, and
/// other settings that must be readable before sign-in (ADR-0012, ADR-0031).
@Riverpod(keepAlive: true)
AppDatabase deviceGlobalAppDatabase(Ref ref) {
  final db = _acquireDeviceGlobalDatabase();
  ref.onDispose(() {
    unawaited(_releaseDeviceGlobalDatabase());
  });
  return db;
}

/// Short-lived device-global DB access before [ProviderScope] exists (startup).
Future<T> withDeviceGlobalAppDatabaseForBootstrap<T>(
  Future<T> Function(AppDatabase db) run,
) async {
  final db = _acquireDeviceGlobalDatabase();
  try {
    return await run(db);
  } finally {
    await _releaseDeviceGlobalDatabase();
  }
}

final RegExp _invalidDbNameChars = RegExp(r'[^a-zA-Z0-9_-]');

String sanitizeUserIdForDbName(String id) =>
    id.replaceAll(_invalidDbNameChars, '_');
