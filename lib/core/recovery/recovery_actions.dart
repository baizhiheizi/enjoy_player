/// Recovery actions for the corrupt / unopenable local database path.
/// Used by [RecoverySurface] in `app.dart` when
/// `appPreferencesCtrlProvider` fails to resolve.
library;

import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/core/logging/log_file_sink.dart';
import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

final _log = logNamed('RecoveryActions');

/// Runs [body] inside a `try`/`catch`. On any thrown error, logs
/// `_log.warning('$name failed', e, st)` and returns [defaultValue] — which
/// lets each caller keep its existing failure marker (`false` for bool
/// "did it succeed" APIs, `null` for `Future<String?>` paths, …).
Future<T> _guarded<T>(
  String name,
  T defaultValue,
  Future<T> Function() body,
) async {
  try {
    return await body();
  } catch (e, st) {
    _log.warning('$name failed', e, st);
    return defaultValue;
  }
}

/// Like [_guarded] but rethrows the error after logging. Used by callers
/// whose own caller logs the failure again with extra context (e.g.
/// [wipeLocalDatabaseFiles] is rethrown into [_resetLocalLibrary]'s
/// outer catch, which logs a different message).
Future<T> _guardedRethrow<T>(String name, Future<T> Function() body) async {
  try {
    return await body();
  } catch (e, st) {
    _log.warning('$name failed', e, st);
    rethrow;
  }
}

/// Best-effort copy of [error] to the system clipboard.
Future<bool> copyErrorToClipboard(Object error, StackTrace? stack) =>
    _guarded('copyErrorToClipboard', false, () async {
      final buf = StringBuffer()
        ..writeln('Enjoy Player — local data recovery')
        ..writeln('Captured: ${DateTime.now().toUtc().toIso8601String()}')
        ..writeln()
        ..writeln('Error:')
        ..writeln(error)
        ..writeln();
      if (stack != null) {
        buf
          ..writeln('Stack trace:')
          ..writeln(stack);
      }
      await Clipboard.setData(ClipboardData(text: buf.toString()));
      return true;
    });

/// Shared clipboard-copy success / failure notice used by both
/// [WidgetErrorSurface] and [RecoverySurface].
Future<void> copyErrorShowNotice(BuildContext context, bool ok) async {
  final l10n = Localizations.of<AppLocalizations>(context, AppLocalizations);
  if (ok) {
    AppNotice.success(
      context,
      l10n?.recoveryCopiedToClipboard ?? 'Error details copied to clipboard.',
    );
  } else {
    AppNotice.error(
      context,
      l10n?.recoveryCopyErrorFailed ??
          'Could not copy error details to clipboard.',
    );
  }
}

/// Opens the rotating log directory in the platform file explorer.
///
/// Returns `true` if the OS reported a successful launch. The caller
/// should show a user-visible failure notice when this returns `false`.
/// Mobile platforms (Android, iOS) have no generic file-explorer API
/// and always return `false`; the recovery surface still offers
/// "Copy error" as the mobile fallback.
Future<bool> openLogsFolder() => _guarded('openLogsFolder', false, () async {
  final dir = LogFileSink.instance?.directory;
  if (dir == null || !await dir.exists()) {
    return _openSupportDirFallback();
  }
  return _revealInFileManager(dir.path);
});

Future<bool> _openSupportDirFallback() =>
    _guarded('openLogsFolder fallback', false, () async {
      final support = await getApplicationSupportDirectory();
      final dir = Directory(p.join(support.path, 'logs'));
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      return _revealInFileManager(dir.path);
    });

Future<bool> _revealInFileManager(String path) async {
  if (Platform.isWindows) {
    return _runAndCheck('explorer', <String>[path]);
  }
  if (Platform.isMacOS) {
    return _runAndCheck('open', <String>[path]);
  }
  if (Platform.isLinux) {
    return _runAndCheck('xdg-open', <String>[path]);
  }
  return false;
}

Future<bool> _runAndCheck(String exe, List<String> args) async {
  try {
    final r = await Process.run(exe, args);
    return r.exitCode == 0;
  } catch (e, st) {
    _log.fine('reveal $exe failed', e, st);
    return false;
  }
}

/// Directory where `drift_flutter`'s `driftDatabase()` places local SQLite
/// files by default. [AppDatabase] never passes `native:` overrides, so
/// every `.sqlite` file (device-global + per-user) lives directly here — *not*
/// under `getApplicationSupportDirectory()/databases/`, which is a
/// different directory that nothing in this app actually writes SQLite
/// files into.
Future<Directory> _localDatabaseDirectory() =>
    getApplicationDocumentsDirectory();

final RegExp _ownedLocalDatabaseFilePattern = RegExp(
  '^${RegExp.escape(AppDatabase.deviceGlobalDatabaseName)}'
  r'(?:_[a-zA-Z0-9_-]+)?\.sqlite(?:-(?:wal|shm))?$',
);

bool _isLocalDatabaseFileName(String name) =>
    _ownedLocalDatabaseFilePattern.hasMatch(name);

Future<List<File>> _listLocalDatabaseFiles() async {
  final dbDir = await _localDatabaseDirectory();
  if (!await dbDir.exists()) {
    return const <File>[];
  }
  final byName = <String, File>{};
  for (final name in <String>[
    '${AppDatabase.deviceGlobalDatabaseName}.sqlite',
    '${AppDatabase.deviceGlobalDatabaseName}.sqlite-wal',
    '${AppDatabase.deviceGlobalDatabaseName}.sqlite-shm',
  ]) {
    final file = File(p.join(dbDir.path, name));
    if (await file.exists()) {
      byName[name] = file;
    }
  }
  for (final entity in await dbDir.list(followLinks: false).toList()) {
    if (entity is! File) continue;
    final base = p.basename(entity.path);
    if (_isLocalDatabaseFileName(base)) {
      byName[base] = entity;
    }
  }
  final names = byName.keys.toList()..sort();
  return <File>[for (final name in names) byName[name]!];
}

String _backupFileName(String sourceName, String stamp) {
  for (final ext in const <String>['.sqlite-wal', '.sqlite-shm', '.sqlite']) {
    if (sourceName.endsWith(ext)) {
      final stem = sourceName.substring(0, sourceName.length - ext.length);
      return '${stem}_$stamp$ext';
    }
  }
  return '${sourceName}_$stamp';
}

Future<Map<String, String>?> _backupLocalDatabaseFiles(List<File> files) =>
    _guarded('backupLocalDatabaseFiles', null, () async {
      final stamp = DateTime.now()
          .toUtc()
          .toIso8601String()
          .replaceAll(':', '-')
          .replaceAll('.', '-');
      final support = await getApplicationSupportDirectory();
      final backupDir = Directory(p.join(support.path, 'migrations'));
      if (!await backupDir.exists()) {
        await backupDir.create(recursive: true);
      }
      final written = <String, String>{};
      for (final source in files) {
        final name = p.basename(source.path);
        final dest = File(p.join(backupDir.path, _backupFileName(name, stamp)));
        await source.copy(dest.path);
        written[name] = dest.path;
        _log.info('backupLocalDatabaseFile: wrote ${dest.path}');
      }
      return written;
    });

Future<void> _deleteLocalDatabaseFiles(List<File> files) async {
  for (final file in files) {
    if (await file.exists()) {
      await file.delete();
      _log.info('wipeLocalDatabaseFiles: deleted ${p.basename(file.path)}');
    }
  }
}

/// Backs up every on-disk Drift database file (including WAL/SHM and per-user
/// databases) before a destructive wipe. Returns the primary backup path (or
/// the first backed-up file when the device-global DB is absent), or `null`
/// when no database files exist or backup failed.
Future<String?> backupLocalDatabaseFile() =>
    _guarded('backupLocalDatabaseFile', null, () async {
      final files = await _listLocalDatabaseFiles();
      if (files.isEmpty) {
        return null;
      }
      final written = await _backupLocalDatabaseFiles(files);
      if (written == null || written.isEmpty) {
        return null;
      }
      const primaryName = '${AppDatabase.deviceGlobalDatabaseName}.sqlite';
      return written[primaryName] ?? written.values.first;
    });

/// Deletes every on-disk Drift SQLite file (including WAL/SHM and per-user
/// databases). After this, the next read of any `appDatabaseProvider*` will
/// recreate the schema from scratch.
///
/// The auth controller is not reset; signed-in users keep their session
/// in secure storage and will rebuild their per-user database on the
/// next read.
Future<void> wipeLocalDatabaseFiles() =>
    _guardedRethrow('wipeLocalDatabaseFiles', () async {
      final files = await _listLocalDatabaseFiles();
      await _deleteLocalDatabaseFiles(files);
    });

/// Resets the local library: enumerates all local SQLite files, backs up that
/// exact set, and wipes them only if every backup succeeds. Succeeds cleanly
/// when zero database files exist.
Future<RecoveryResetOutcome> resetLocalLibraryWithBackup() async {
  final List<File> files;
  try {
    files = await _listLocalDatabaseFiles();
  } catch (e, st) {
    _log.warning('enumerating local database files failed', e, st);
    return RecoveryResetOutcome.backupFailed;
  }
  if (files.isEmpty) {
    return RecoveryResetOutcome.success;
  }
  final backups = await _backupLocalDatabaseFiles(files);
  if (backups == null) {
    return RecoveryResetOutcome.backupFailed;
  }
  try {
    await _deleteLocalDatabaseFiles(files);
    return RecoveryResetOutcome.success;
  } catch (e, st) {
    _log.warning('wipe failed after backup', e, st);
    return RecoveryResetOutcome.wipeFailed;
  }
}

enum RecoveryResetOutcome { success, backupFailed, wipeFailed }

/// Tells the caller whether [error] looks like an "unopenable / stale
/// local database" failure (corrupt file, schema-version gap, a migration
/// step that no longer matches the on-disk schema, …) so the caller can
/// route the user to the recovery surface.
bool isUnrecoverableDatabaseError(Object error) {
  final msg = error.toString().toLowerCase();
  return msg.contains('sqliteexception') ||
      msg.contains('database is corrupt') ||
      msg.contains('database disk image is malformed') ||
      msg.contains('file is not a database') ||
      msg.contains('unable to open') ||
      msg.contains('no such table') ||
      msg.contains('no such column') ||
      msg.contains('duplicate column name') ||
      msg.contains('unsupported schema');
}
