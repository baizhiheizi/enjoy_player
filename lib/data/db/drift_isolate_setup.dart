/// Plugin-channel bootstrap for the Drift background isolate.
///
/// `driftDatabase()` opens SQLite through `NativeDatabase.createBackgroundConnection`
/// with `isolateSetup: null`, so the isolate that runs `onUpgrade` has no
/// `BinaryMessenger`. Platform-channel calls made there do not merely return a
/// default — they throw, and [AppDatabase]'s migration code swallows the
/// failure. `migration_backup.dart` resolving `getApplicationSupportDirectory()`
/// on that isolate therefore failed silently, skipping the pre-v6 JSON backup
/// immediately before `_dropLegacyTables` destroyed the legacy schema.
///
/// Passing [driftNativeOptions] installs a [BackgroundIsolateBinaryMessenger]
/// before the database opens, so migrations can reach `path_provider` and the
/// backup lands.
library;

import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/common.dart';
import 'package:sqlite3/sqlite3.dart';

const int defaultDriftReadPoolSize = 2;

bool _hasConfiguredSqliteTempDirectory = false;

/// Installs a background-isolate binary messenger bound to [rootToken].
///
/// Idempotent: `ensureInitialized` is a no-op once a messenger is installed, so
/// drift calling this on both the worker and read-pool isolates is safe.
void initializeDriftBackgroundIsolate(RootIsolateToken rootToken) {
  BackgroundIsolateBinaryMessenger.ensureInitialized(rootToken);
}

/// Applies SQLite connection pragmas (busy timeout, foreign keys, WAL, NORMAL sync, memory temp).
void configureSqlitePragmas(CommonDatabase db) {
  db
    ..execute('PRAGMA busy_timeout = 5000;')
    ..execute('PRAGMA foreign_keys = ON;')
    ..execute('PRAGMA journal_mode = WAL;')
    ..execute('PRAGMA synchronous = NORMAL;')
    ..execute('PRAGMA temp_store = MEMORY;')
    ..execute('PRAGMA cache_size = -16000;');
}

/// Opens a background Drift SQLite connection with a read pool of [readPool]
/// reader isolates alongside the writer isolate.
QueryExecutor openDriftBackgroundDatabase({
  required String name,
  required DriftNativeOptions options,
  int readPool = defaultDriftReadPoolSize,
}) {
  return DatabaseConnection.delayed(
    Future(() async {
      if (!_hasConfiguredSqliteTempDirectory) {
        final cacheBase =
            await (options.tempDirectoryPath?.call() ??
                getTemporaryDirectory().then((d) => d.path));
        if (cacheBase != null) {
          sqlite3.tempDirectory = cacheBase;
        }
        _hasConfiguredSqliteTempDirectory = true;
      }

      final File file;
      if (options.databasePath case final lookupPath?) {
        file = File(await lookupPath());
      } else {
        final resolvedDirectory =
            await (options.databaseDirectory ??
                getApplicationDocumentsDirectory)();
        file = File(
          p.join(switch (resolvedDirectory) {
            Directory(:final path) => path,
            final String path => path,
            final other => throw ArgumentError.value(
              other,
              'other',
              'databaseDirectory on DriftNativeOptions must resolve to a '
                  'directory or a path as string.',
            ),
          }, '$name.sqlite'),
        );
      }

      return NativeDatabase.createBackgroundConnection(
        file,
        setup: options.setup,
        isolateDebugLog: options.isolateDebugLog,
        isolateSetup: options.isolateSetup,
        readPool: readPool,
      );
    }),
  );
}

/// Native executor options that give the Drift background isolate its
/// plugin-channel messenger and configure SQLite connection pragmas.
///
/// [rootToken] is captured by the sent closure, so it must be read on the main
/// isolate — the spawned isolate cannot obtain one for itself.
DriftNativeOptions driftNativeOptions(RootIsolateToken rootToken) {
  return DriftNativeOptions(
    isolateSetup: () => initializeDriftBackgroundIsolate(rootToken),
    setup: configureSqlitePragmas,
  );
}

/// [driftNativeOptions] for the current binding.
///
/// Throws when no root token exists. Returning `null` here would hand drift
/// back its channel-less default and silently re-enable the bug this module
/// exists to fix, so a pre-binding construction must fail loudly — the database
/// path is unusable without a binding anyway, since `driftDatabase()` resolves
/// its directory through `path_provider`.
DriftNativeOptions defaultDriftNativeOptions() {
  final rootToken = ServicesBinding.rootIsolateToken;
  if (rootToken == null) {
    throw StateError(
      'AppDatabase requires an initialized binding: ServicesBinding'
      '.rootIsolateToken is null, so the Drift background isolate cannot get '
      'a BinaryMessenger. Call WidgetsFlutterBinding.ensureInitialized() '
      'before opening the database.',
    );
  }
  return driftNativeOptions(rootToken);
}
