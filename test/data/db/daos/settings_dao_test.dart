import 'package:drift/drift.dart' as drift;
import 'package:drift/native.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/settings_keys.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase(executor: NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  group('SettingsDao', () {
    test('getValue returns null when no row exists', () async {
      expect(
        await db.settingsDao.getValue(SettingsKeys.apiBaseUrl.name),
        isNull,
      );
    });

    test('setValue + getValue round-trip', () async {
      await db.settingsDao.setValue(
        SettingsKeys.apiBaseUrl.name,
        'https://example.test/v1',
      );
      expect(
        await db.settingsDao.getValue(SettingsKeys.apiBaseUrl.name),
        'https://example.test/v1',
      );
    });

    test('setValue with insertOrReplace overwrites existing', () async {
      await db.settingsDao.setValue(
        SettingsKeys.apiBaseUrl.name,
        'https://first.test',
      );
      await db.settingsDao.setValue(
        SettingsKeys.apiBaseUrl.name,
        'https://second.test',
      );
      expect(
        await db.settingsDao.getValue(SettingsKeys.apiBaseUrl.name),
        'https://second.test',
      );
    });

    test('setValue persists across distinct keys', () async {
      await db.settingsDao.setValue(SettingsKeys.apiBaseUrl.name, 'A');
      await db.settingsDao.setValue(SettingsKeys.apiAiBaseUrl.name, 'B');
      expect(await db.settingsDao.getValue(SettingsKeys.apiBaseUrl.name), 'A');
      expect(
        await db.settingsDao.getValue(SettingsKeys.apiAiBaseUrl.name),
        'B',
      );
    });

    test('deleteValue removes the row', () async {
      await db.settingsDao.setValue(
        SettingsKeys.apiBaseUrl.name,
        'https://example.test',
      );
      await db.settingsDao.deleteValue(SettingsKeys.apiBaseUrl.name);
      expect(
        await db.settingsDao.getValue(SettingsKeys.apiBaseUrl.name),
        isNull,
      );
    });

    test('deleteValue on missing key is a no-op', () async {
      await db.settingsDao.deleteValue(SettingsKeys.apiBaseUrl.name);
      expect(
        await db.settingsDao.getValue(SettingsKeys.apiBaseUrl.name),
        isNull,
      );
    });

    test('dynamic keys (sync.cursor.recording.*) are accepted', () async {
      const k = 'sync.cursor.recording.Video.media-1';
      await db.settingsDao.setValue(k, '2026-01-01T00:00:00Z');
      expect(await db.settingsDao.getValue(k), '2026-01-01T00:00:00Z');
      await db.settingsDao.deleteValue(k);
      expect(await db.settingsDao.getValue(k), isNull);
    });

    test('dynamic keys (sync.last_pull_at.recording.*) are accepted', () async {
      const k = 'sync.last_pull_at.recording.Video.media-1';
      await db.settingsDao.setValue(k, '2026-01-01T00:00:00Z');
      expect(await db.settingsDao.getValue(k), '2026-01-01T00:00:00Z');
    });

    test('dynamic keys (asr.long_form.attempt.*) are accepted', () async {
      const k = 'asr.long_form.attempt.media-1';
      await db.settingsDao.setValue(k, '2026-01-01T00:00:00Z');
      expect(await db.settingsDao.getValue(k), '2026-01-01T00:00:00Z');
    });

    test('all four SettingsKeys constants are recognised as known', () {
      expect(SettingsKeys.isKnown(SettingsKeys.apiBaseUrl.name), isTrue);
      expect(SettingsKeys.isKnown(SettingsKeys.apiAiBaseUrl.name), isTrue);
      expect(SettingsKeys.isKnown(SettingsKeys.prefsLocale.name), isTrue);
      expect(
        SettingsKeys.isKnown(
          SettingsKeys.syncCursorRecordingTarget('Video', 'm1'),
        ),
        isTrue,
      );
    });

    test('unrecognised key returns false from isKnown', () {
      expect(SettingsKeys.isKnown('not.a.real.key'), isFalse);
    });

    test(
      'kDefaultApiBaseUrl and kDefaultAiApiBaseUrl are non-empty https URLs',
      () {
        expect(kDefaultApiBaseUrl, startsWith('https://'));
        expect(kDefaultAiApiBaseUrl, startsWith('https://'));
      },
    );

    group('readSettings', () {
      test('returns stored values for present keys', () async {
        await db.settingsDao.setValue(
          SettingsKeys.apiBaseUrl.name,
          'https://one.test',
        );
        await db.settingsDao.setValue(
          SettingsKeys.apiAiBaseUrl.name,
          'https://two.test',
        );

        final values = await db.settingsDao.readSettings([
          SettingsKeys.apiBaseUrl,
          SettingsKeys.apiAiBaseUrl,
        ]);

        expect(values[SettingsKeys.apiBaseUrl.name], 'https://one.test');
        expect(values[SettingsKeys.apiAiBaseUrl.name], 'https://two.test');
      });

      test('falls back to the declared default for a missing key', () async {
        final values = await db.settingsDao.readSettings([
          SettingsKeys.apiBaseUrl,
          SettingsKeys.apiAiBaseUrl,
        ]);

        expect(values[SettingsKeys.apiBaseUrl.name], kDefaultApiBaseUrl);
        expect(values[SettingsKeys.apiAiBaseUrl.name], kDefaultAiApiBaseUrl);
      });

      test('decodes each key with its own codec', () async {
        await db.settingsDao.setValue(
          SettingsKeys.diagnosticsVerboseEnabled.name,
          'true',
        );

        final values = await db.settingsDao.readSettings([
          SettingsKeys.diagnosticsVerboseEnabled,
          SettingsKeys.transcriptKaraokeHighlight,
        ]);

        expect(values[SettingsKeys.diagnosticsVerboseEnabled.name], isTrue);
        expect(values[SettingsKeys.transcriptKaraokeHighlight.name], isFalse);
      });

      test('an empty key list yields an empty map', () async {
        expect(await db.settingsDao.readSettings<String>([]), isEmpty);
      });

      test('reads every requested key exactly once', () async {
        await db.settingsDao.setValue(
          SettingsKeys.apiBaseUrl.name,
          'https://one.test',
        );

        final values = await db.settingsDao.readSettings([
          SettingsKeys.apiBaseUrl,
          SettingsKeys.apiAiBaseUrl,
        ]);

        expect(values.keys, hasLength(2));
        expect(values[SettingsKeys.apiBaseUrl.name], 'https://one.test');
        expect(values[SettingsKeys.apiAiBaseUrl.name], kDefaultAiApiBaseUrl);
      });
    });

    group('writeSettings', () {
      test('persists every entry without per-key inserts', () async {
        final counter = _WriteCounter();
        final countingDb = AppDatabase(
          executor: NativeDatabase.memory().interceptWith(counter),
        );
        addTearDown(countingDb.close);

        await countingDb.settingsDao.writeSettings({
          SettingsKeys.apiBaseUrl: 'https://a.test',
          SettingsKeys.apiAiBaseUrl: 'https://b.test',
        });

        expect(counter.insertCount, 0);
        expect(
          await countingDb.settingsDao.getValue(SettingsKeys.apiBaseUrl.name),
          'https://a.test',
        );
        expect(
          await countingDb.settingsDao.getValue(SettingsKeys.apiAiBaseUrl.name),
          'https://b.test',
        );
      });

      test('overwrites existing rows', () async {
        await db.settingsDao.setValue(
          SettingsKeys.apiBaseUrl.name,
          'https://old.test',
        );

        await db.settingsDao.writeSettings({
          SettingsKeys.apiBaseUrl: 'https://new.test',
        });

        expect(
          await db.settingsDao.getValue(SettingsKeys.apiBaseUrl.name),
          'https://new.test',
        );
      });

      test('an empty map writes nothing', () async {
        final counter = _WriteCounter();
        final countingDb = AppDatabase(
          executor: NativeDatabase.memory().interceptWith(counter),
        );
        addTearDown(countingDb.close);

        await countingDb.settingsDao.writeSettings(const {});

        expect(counter.insertCount, 0);
        expect(
          await countingDb.settingsDao.getValue(SettingsKeys.apiBaseUrl.name),
          isNull,
        );
      });
    });
  });
}

class _WriteCounter extends drift.QueryInterceptor {
  int insertCount = 0;

  @override
  Future<int> runInsert(
    drift.QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) {
    insertCount++;
    return executor.runInsert(statement, args);
  }
}
