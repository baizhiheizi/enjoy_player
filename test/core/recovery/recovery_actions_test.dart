import 'dart:io';

import 'package:enjoy_player/core/recovery/recovery_actions.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:enjoy_player/l10n/l10n_delegates.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import '../../helpers/temp_dir_cleanup.dart';

class _MockPathProvider extends PathProviderPlatform {
  _MockPathProvider({required this.supportRoot, required this.docsRoot});
  final Directory supportRoot;
  final Directory docsRoot;

  @override
  Future<String?> getApplicationSupportPath() async => supportRoot.path;

  @override
  Future<String?> getApplicationDocumentsPath() async => docsRoot.path;

  @override
  Future<String?> getTemporaryPath() async => supportRoot.path;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('recovery_actions', () {
    late Directory tmpRoot;
    late Directory dbDir;
    late Directory logsDir;
    late List<MethodCall> clipboardCalls;

    setUp(() async {
      tmpRoot = await Directory.systemTemp.createTemp('recovery_actions_');
      dbDir = Directory(p.join(tmpRoot.path, 'documents'));
      logsDir = Directory(p.join(tmpRoot.path, 'support', 'logs'));
      await dbDir.create(recursive: true);
      await logsDir.create(recursive: true);
      PathProviderPlatform.instance = _MockPathProvider(
        supportRoot: Directory(p.join(tmpRoot.path, 'support')),
        docsRoot: dbDir,
      );
      clipboardCalls = <MethodCall>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
            clipboardCalls.add(call);
            if (call.method == 'Clipboard.setData') {
              return null;
            }
            if (call.method == 'Clipboard.getData') {
              return const <String, dynamic>{'text': ''};
            }
            return null;
          });
    });

    tearDown(() async {
      deleteTempDir(tmpRoot);
    });

    test('copyErrorToClipboard writes the error to the clipboard', () async {
      final ok = await copyErrorToClipboard(
        Exception('boom'),
        StackTrace.fromString('#0 main'),
      );
      expect(ok, isTrue);
      final setCalls = clipboardCalls.where(
        (c) => c.method == 'Clipboard.setData',
      );
      expect(setCalls, hasLength(1));
      final args = (setCalls.single.arguments as Map)['text'] as String;
      expect(args, contains('boom'));
      expect(args, contains('Stack trace'));
    });

    test('copyErrorToClipboard returns false on a platform failure', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
            throw PlatformException(code: 'fail');
          });
      final ok = await copyErrorToClipboard(Exception('boom'), null);
      expect(ok, isFalse);
    });

    test(
      'backupLocalDatabaseFile copies the device-global DB and returns its path',
      () async {
        final dbFile = File(
          p.join(dbDir.path, '${AppDatabase.deviceGlobalDatabaseName}.sqlite'),
        );
        await dbFile.writeAsString('sqlite-blob');
        final backup = await backupLocalDatabaseFile();
        expect(backup, isNotNull);
        expect(File(backup!).existsSync(), isTrue);
        expect(p.basename(backup), startsWith('enjoy_player_'));
        expect(p.basename(backup), endsWith('.sqlite'));
      },
    );

    test(
      'backupLocalDatabaseFile returns null when the DB is missing',
      () async {
        final backup = await backupLocalDatabaseFile();
        expect(backup, isNull);
      },
    );

    test(
      'wipeLocalDatabaseFiles removes the device-global + wal + shm files',
      () async {
        for (final ext in <String>['', '-wal', '-shm']) {
          await File(
            p.join(
              dbDir.path,
              '${AppDatabase.deviceGlobalDatabaseName}.sqlite$ext',
            ),
          ).writeAsString('x');
        }
        await File(p.join(dbDir.path, 'keepme.txt')).writeAsString('keep');

        await wipeLocalDatabaseFiles();

        for (final ext in <String>['', '-wal', '-shm']) {
          expect(
            File(
              p.join(
                dbDir.path,
                '${AppDatabase.deviceGlobalDatabaseName}.sqlite$ext',
              ),
            ).existsSync(),
            isFalse,
            reason: 'device-global DB $ext should be deleted',
          );
        }
        expect(
          File(p.join(dbDir.path, 'keepme.txt')).existsSync(),
          isTrue,
          reason: 'unrelated files must not be touched',
        );
      },
    );

    test(
      'wipeLocalDatabaseFiles also removes per-user session DB files',
      () async {
        final perUserFile = File(
          p.join(
            dbDir.path,
            '${AppDatabase.deviceGlobalDatabaseName}_abc123.sqlite',
          ),
        );
        await perUserFile.writeAsString('x');

        await wipeLocalDatabaseFiles();

        expect(perUserFile.existsSync(), isFalse);
      },
    );

    test(
      'resetLocalLibraryWithBackup returns success when no DB exists',
      () async {
        final outcome = await resetLocalLibraryWithBackup();
        expect(outcome, RecoveryResetOutcome.success);
      },
    );

    test(
      'resetLocalLibraryWithBackup backs up all sqlite, wal, shm, and per-user DBs before wiping',
      () async {
        final names = <String>[
          '${AppDatabase.deviceGlobalDatabaseName}.sqlite',
          '${AppDatabase.deviceGlobalDatabaseName}.sqlite-wal',
          '${AppDatabase.deviceGlobalDatabaseName}.sqlite-shm',
          '${AppDatabase.deviceGlobalDatabaseName}_user1.sqlite',
          '${AppDatabase.deviceGlobalDatabaseName}_user1.sqlite-wal',
        ];
        for (final name in names) {
          await File(p.join(dbDir.path, name)).writeAsString('content:$name');
        }

        final unrelatedDb = File(p.join(dbDir.path, 'other_app.sqlite'));
        final unrelatedWal = File(p.join(dbDir.path, 'other_app.sqlite-wal'));
        final unrelatedPrefix = File(
          p.join(dbDir.path, 'enjoy_player2.sqlite'),
        );
        await unrelatedDb.writeAsString('foreign-db');
        await unrelatedWal.writeAsString('foreign-wal');
        await unrelatedPrefix.writeAsString('foreign-prefix');

        final outcome = await resetLocalLibraryWithBackup();
        expect(outcome, RecoveryResetOutcome.success);

        for (final name in names) {
          expect(File(p.join(dbDir.path, name)).existsSync(), isFalse);
        }
        expect(unrelatedDb.existsSync(), isTrue);
        expect(unrelatedWal.existsSync(), isTrue);
        expect(unrelatedPrefix.existsSync(), isTrue);
        expect(unrelatedDb.readAsStringSync(), 'foreign-db');
        expect(unrelatedWal.readAsStringSync(), 'foreign-wal');

        final backupDir = Directory(
          p.join(tmpRoot.path, 'support', 'migrations'),
        );
        final backups = backupDir
            .listSync()
            .whereType<File>()
            .map((f) => f.readAsStringSync())
            .toSet();
        expect(backups, {for (final name in names) 'content:$name'});
      },
    );

    test(
      'resetLocalLibraryWithBackup backs up per-user DB when device-global DB is absent',
      () async {
        final perUser = File(
          p.join(
            dbDir.path,
            '${AppDatabase.deviceGlobalDatabaseName}_onlyuser.sqlite',
          ),
        );
        await perUser.writeAsString('per-user-data');

        final outcome = await resetLocalLibraryWithBackup();
        expect(outcome, RecoveryResetOutcome.success);
        expect(perUser.existsSync(), isFalse);

        final backupDir = Directory(
          p.join(tmpRoot.path, 'support', 'migrations'),
        );
        final backups = backupDir.listSync().whereType<File>().toList();
        expect(backups, hasLength(1));
        expect(backups.single.readAsStringSync(), 'per-user-data');
      },
    );

    test(
      'resetLocalLibraryWithBackup aborts without deleting when backup fails',
      () async {
        final dbFile = File(
          p.join(dbDir.path, '${AppDatabase.deviceGlobalDatabaseName}.sqlite'),
        );
        await dbFile.writeAsString('important-data');
        final blockingFile = File(
          p.join(tmpRoot.path, 'support', 'migrations'),
        );
        await blockingFile.writeAsString('not-a-directory');

        final outcome = await resetLocalLibraryWithBackup();
        expect(outcome, RecoveryResetOutcome.backupFailed);
        expect(dbFile.existsSync(), isTrue);
        expect(dbFile.readAsStringSync(), 'important-data');
      },
    );

    testWidgets(
      'copyErrorShowNotice shows failure message when clipboard copy fails',
      (tester) async {
        final messengerKey = GlobalKey<ScaffoldMessengerState>();
        await tester.pumpWidget(
          MaterialApp(
            scaffoldMessengerKey: messengerKey,
            locale: const Locale('en'),
            localizationsDelegates: appLocalizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const Scaffold(body: SizedBox.shrink()),
          ),
        );

        final ctx = tester.element(find.byType(Scaffold));
        final l10n = AppLocalizations.of(ctx)!;
        await copyErrorShowNotice(ctx, false);
        await tester.pump();
        await tester.pump();
        expect(find.byType(SnackBar), findsOneWidget);
        expect(find.text(l10n.recoveryCopyErrorFailed), findsOneWidget);
        expect(find.text(l10n.recoveryCopiedToClipboard), findsNothing);
      },
    );

    test(
      'resetLocalLibraryWithBackup returns success when the DB can be backed up',
      () async {
        await File(
          p.join(dbDir.path, '${AppDatabase.deviceGlobalDatabaseName}.sqlite'),
        ).writeAsString('sqlite-blob');
        final outcome = await resetLocalLibraryWithBackup();
        expect(outcome, RecoveryResetOutcome.success);
        expect(
          File(
            p.join(
              dbDir.path,
              '${AppDatabase.deviceGlobalDatabaseName}.sqlite',
            ),
          ).existsSync(),
          isFalse,
        );
      },
    );

    test('isUnrecoverableDatabaseError matches the documented patterns', () {
      expect(
        isUnrecoverableDatabaseError(
          const FormatException('SqliteException: file is not a database'),
        ),
        isTrue,
      );
      expect(
        isUnrecoverableDatabaseError(
          const FormatException('unsupported schema version 6'),
        ),
        isTrue,
      );
      expect(
        isUnrecoverableDatabaseError(Exception('NoSuchMethodError: bogus')),
        isFalse,
      );
    });

    test(
      'isUnrecoverableDatabaseError matches a real SqliteException.toString()',
      () {
        expect(
          isUnrecoverableDatabaseError(
            Exception(
              'SqliteException(1): while executing, duplicate column '
              'name: duration_seconds, SQL logic error (code 1)',
            ),
          ),
          isTrue,
        );
      },
    );

    test(
      'isUnrecoverableDatabaseError matches stale-schema and disk-corruption '
      'phrasings',
      () {
        expect(
          isUnrecoverableDatabaseError(Exception('no such column: foo')),
          isTrue,
        );
        expect(
          isUnrecoverableDatabaseError(
            Exception('database disk image is malformed'),
          ),
          isTrue,
        );
      },
    );
  });
}
