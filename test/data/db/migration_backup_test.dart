import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/migration_backup.dart';
import 'package:enjoy_player/data/db/settings_keys.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

import '../../support/test_path_provider.dart';
import '../../helpers/temp_dir_cleanup.dart';

void main() {
  late Directory tempRoot;
  late Directory supportDir;
  late AppDatabase db;

  setUp(() {
    tempRoot = Directory.systemTemp.createTempSync('migration_backup_test_');
    supportDir = Directory(p.join(tempRoot.path, 'support'));
    supportDir.createSync(recursive: true);
    PathProviderPlatform.instance = TestPathProvider(supportDir.path);
    db = AppDatabase(executor: NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
    deleteTempDir(tempRoot);
  });

  group('migrationBackupTableNames', () {
    test(
      'includes every legacy + new table the destructive migration cares about',
      () {
        expect(
          migrationBackupTableNames,
          containsAll(<String>[
            'videos',
            'audios',
            'transcripts',
            'echo_sessions',
            'recordings',
            'dictations',
            'sync_queue',
            'settings',
            'media',
          ]),
        );
        expect(
          migrationBackupTableNames.length,
          migrationBackupTableNames.toSet().length,
          reason: 'no duplicates',
        );
      },
    );
  });

  group('backupToJson', () {
    test(
      'writes the backup file under migrations/ and parses as JSON',
      () async {
        final path = await backupToJson(db, from: 8, to: 10);
        expect(path, isNotNull);
        final file = File(path!);
        expect(file.existsSync(), isTrue);
        final content = await file.readAsString();
        final json = jsonDecode(content) as Map<String, dynamic>;
        expect(json['schemaFrom'], 8);
        expect(json['schemaTo'], 10);
        expect(json['exportedAt'], isA<String>());
        expect(json['tables'], isA<Map<String, dynamic>>());
      },
    );

    test('populates per-table row arrays (empty for new tables)', () async {
      final path = await backupToJson(db, from: 8, to: 10);
      final json =
          jsonDecode(await File(path!).readAsString()) as Map<String, dynamic>;
      final tables = json['tables'] as Map<String, dynamic>;
      for (final name in migrationBackupTableNames) {
        expect(
          tables[name],
          isA<Map<String, dynamic>>(),
          reason: 'table $name missing',
        );
        final t = tables[name] as Map<String, dynamic>;
        if (t['missing'] == null) {
          expect(t['rowCount'], isA<int>());
          expect(t['rows'], isA<List<dynamic>>());
        }
      }
    });

    test(
      'serializes a real Settings row through the date-time jsonify',
      () async {
        await db.settingsDao.setValue(SettingsKeys.prefsLocale.name, 'en-US');
        final path = await backupToJson(db, from: 8, to: 10);
        final json =
            jsonDecode(await File(path!).readAsString())
                as Map<String, dynamic>;
        final settings =
            (json['tables'] as Map<String, dynamic>)['settings']
                as Map<String, dynamic>;
        expect(settings['rowCount'], greaterThan(0));
        final rows = settings['rows'] as List;
        expect(rows, hasLength(1));
        final entry = (rows.single as Map<String, dynamic>)['value'];
        expect(entry, 'en-US');
      },
    );

    test('returns null and does not crash when path_provider throws', () async {
      PathProviderPlatform.instance = _BrokenPathProvider();
      final result = await backupToJson(db, from: 8, to: 10);
      expect(result, isNull);
    });

    test('file name embeds the from/to versions + a UTC stamp', () async {
      final path = await backupToJson(db, from: 8, to: 10);
      final name = p.basename(path!);
      expect(name, startsWith('8_to_10_'));
      expect(name, endsWith('.json'));
    });

    test(
      'rotates migration backups keeping only the latest 2 JSON files',
      () async {
        final migrationsDir = Directory(p.join(supportDir.path, 'migrations'))
          ..createSync(recursive: true);
        final oldest = File(p.join(migrationsDir.path, '1_to_2_old.json'))
          ..writeAsStringSync('{}');
        oldest.setLastModifiedSync(DateTime.utc(2026, 1, 1));
        final middle = File(p.join(migrationsDir.path, '2_to_3_mid.json'))
          ..writeAsStringSync('{}');
        middle.setLastModifiedSync(DateTime.utc(2026, 1, 2));
        final ignored = File(p.join(migrationsDir.path, 'keep.txt'))
          ..writeAsStringSync('note');

        final newestPath = await backupToJson(db, from: 3, to: 4);
        expect(newestPath, isNotNull);

        final remainingJson = migrationsDir
            .listSync()
            .whereType<File>()
            .where((f) => f.path.endsWith('.json'))
            .map((f) => p.basename(f.path))
            .toList();
        expect(remainingJson, hasLength(2));
        expect(remainingJson, contains(p.basename(newestPath!)));
        expect(remainingJson, contains('2_to_3_mid.json'));
        expect(remainingJson, isNot(contains('1_to_2_old.json')));
        expect(ignored.existsSync(), isTrue);
      },
    );
  });
}

class _BrokenPathProvider extends TestPathProvider {
  _BrokenPathProvider() : super('/this/does/not/matter');
  @override
  Future<String?> getApplicationSupportPath() async {
    throw const FileSystemException('synthetic failure for test');
  }
}
