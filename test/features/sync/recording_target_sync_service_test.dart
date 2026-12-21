import 'package:drift/drift.dart' show QueryExecutor;
import 'package:drift/native.dart';
import 'package:enjoy_player/data/api/api_client.dart';
import 'package:enjoy_player/data/api/services/recording_api.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/settings_keys.dart';
import 'package:enjoy_player/features/sync/data/recording_target_sync_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:logging/logging.dart';

class _FakeRecordingApi extends RecordingApi {
  _FakeRecordingApi(this.responses, super._);

  final List<List<Map<String, dynamic>>> responses;
  int callCount = 0;
  String? lastUpdatedAfter;

  @override
  Future<List<Map<String, dynamic>>> recordings({
    String? targetId,
    String? targetType,
    String? language,
    int? limit,
    String? updatedAfter,
  }) async {
    callCount += 1;
    lastUpdatedAfter = updatedAfter;
    if (responses.isEmpty) return const <Map<String, dynamic>>[];
    return responses.removeAt(0);
  }
}

/// Pass-through ApiClient that the [RecordingApi] super-constructor
/// will accept; the fake subclass overrides every method that the
/// service under test actually calls.
class _NullApiClient extends ApiClient {
  _NullApiClient()
    : super(
        httpClient: _NullHttpClient(),
        getBaseUrl: () async => 'https://test.invalid',
        getAccessToken: () async => null,
      );
}

class _NullHttpClient extends http.BaseClient {
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    throw UnsupportedError(
      'RecordingTargetSyncService tests must override '
      'every method they exercise; the base class should never be called.',
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('RecordingTargetSyncService.pullRecordingsForTarget', () {
    late AppDatabase db;
    late _FakeRecordingApi api;
    late RecordingTargetSyncService service;

    setUp(() {
      db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
    });

    Map<String, dynamic> recording(int i, {String? updatedAt}) => {
      'id': 'r$i',
      'targetId': 't1',
      'targetType': 'audio',
      'durationSeconds': i,
      'updatedAt':
          updatedAt ?? DateTime.utc(2024, 1, 1, 0, i).toIso8601String(),
    };

    test(
      'same target joins across service instances before cooldown is stored',
      () async {
        api = _FakeRecordingApi([
          [recording(1)],
        ], _NullApiClient());
        service = RecordingTargetSyncService(db: db, recordingApi: api);
        final rebuilt = RecordingTargetSyncService(db: db, recordingApi: api);
        final first = service.pullRecordingsForTarget(
          targetType: 'audio',
          targetId: 't1',
        );
        final other = rebuilt.pullRecordingsForTarget(
          targetType: 'audio',
          targetId: 't1',
        );
        expect(await first, same(await other));
        expect((await first).synced, 1);
        expect(api.callCount, 1);
        final next = await rebuilt.pullRecordingsForTarget(
          targetType: 'audio',
          targetId: 't1',
        );
        expect(next.synced, 0);
        expect(api.callCount, 1);
      },
    );

    test('respects the page cap and persists the cooldown timestamp', () async {
      api = _FakeRecordingApi(
        List.generate(
          6,
          (page) => List.generate(
            50,
            (i) => recording(
              page * 50 + i,
              updatedAt: DateTime.utc(
                2024,
                1,
                1,
                0,
                page * 50 + i,
              ).toIso8601String(),
            ),
          ),
        ),
        _NullApiClient(),
      );
      service = RecordingTargetSyncService(db: db, recordingApi: api);
      final t0 = DateTime.utc(2024, 6, 1, 12);

      final result = await service.pullRecordingsForTarget(
        targetType: 'audio',
        targetId: 't1',
        now: t0,
      );

      expect(result.success, isTrue);
      expect(result.synced, 250);
      expect(api.callCount, 5);

      final cooldown = await db.settingsDao.getValue(
        SettingsKeys.syncLastPullAtRecordingTarget('audio', 't1'),
      );
      expect(cooldown, t0.toUtc().toIso8601String());
    });

    test(
      'returns empty success when called inside the cooldown window',
      () async {
        api = _FakeRecordingApi([
          List.generate(10, (i) => recording(i)),
        ], _NullApiClient());
        service = RecordingTargetSyncService(db: db, recordingApi: api);
        final t0 = DateTime.utc(2024, 6, 1, 12);

        final r1 = await service.pullRecordingsForTarget(
          targetType: 'audio',
          targetId: 't1',
          now: t0,
        );
        expect(r1.synced, 10);
        expect(api.callCount, 1);

        final r2 = await service.pullRecordingsForTarget(
          targetType: 'audio',
          targetId: 't1',
          now: t0.add(const Duration(minutes: 1)),
        );
        expect(r2.synced, 0);
        expect(r2.failed, 0);
        expect(r2.success, isTrue);
        expect(
          api.callCount,
          1,
          reason: 'cooldown should prevent a second call',
        );
      },
    );

    test('hits the API again after the cooldown elapses', () async {
      api = _FakeRecordingApi([
        List.generate(10, (i) => recording(i)),
        List.generate(5, (i) => recording(100 + i)),
      ], _NullApiClient());
      service = RecordingTargetSyncService(db: db, recordingApi: api);
      final t0 = DateTime.utc(2024, 6, 1, 12);

      final r1 = await service.pullRecordingsForTarget(
        targetType: 'audio',
        targetId: 't1',
        now: t0,
      );
      expect(r1.synced, 10);

      final r2 = await service.pullRecordingsForTarget(
        targetType: 'audio',
        targetId: 't1',
        now: t0.add(const Duration(minutes: 6)),
      );
      expect(r2.synced, 5);
      expect(api.callCount, 2);
      expect(api.lastUpdatedAfter, isNotNull);
      expect(api.lastUpdatedAfter, isNot(isEmpty));
    });

    test('cooldowns are per-target and do not leak across pairs', () async {
      api = _FakeRecordingApi([
        List.generate(3, (i) => recording(i)),
        List.generate(2, (i) => recording(100 + i)),
      ], _NullApiClient());
      service = RecordingTargetSyncService(db: db, recordingApi: api);
      final t0 = DateTime.utc(2024, 6, 1, 12);

      final r1 = await service.pullRecordingsForTarget(
        targetType: 'audio',
        targetId: 't1',
        now: t0,
      );
      expect(r1.synced, 3);

      final r2 = await service.pullRecordingsForTarget(
        targetType: 'audio',
        targetId: 't2',
        now: t0.add(const Duration(seconds: 30)),
      );
      expect(r2.synced, 2);
      expect(api.callCount, 2);
    });

    test('one page costs one bulk read + one batch upsert, no per-row reads '
        '(issue #827 B3)', () async {
      final countingDb = _CountingRecordingDb(NativeDatabase.memory());
      addTearDown(countingDb.close);
      api = _FakeRecordingApi([
        List.generate(3, (i) => recording(i)),
      ], _NullApiClient());
      service = RecordingTargetSyncService(db: countingDb, recordingApi: api);

      final result = await service.pullRecordingsForTarget(
        targetType: 'audio',
        targetId: 't1',
        now: DateTime.utc(2024, 6, 1, 12),
      );

      expect(result.synced, 3);
      expect(result.failed, 0);
      expect(countingDb.recordingDaoOverride.getManyByIdsCalls, 1);
      expect(countingDb.recordingDaoOverride.upsertRowsCalls, 1);
      expect(countingDb.recordingDaoOverride.getByIdCalls, 0);
      expect(countingDb.recordingDaoOverride.insertRowCalls, 0);
    });

    test('batch failure falls back to per-row inserts without losing rows '
        '(issue #827 B3)', () async {
      final countingDb = _CountingRecordingDb(NativeDatabase.memory());
      addTearDown(countingDb.close);
      countingDb.recordingDaoOverride.failNextBatchUpsert();
      api = _FakeRecordingApi([
        List.generate(3, (i) => recording(i)),
      ], _NullApiClient());
      service = RecordingTargetSyncService(db: countingDb, recordingApi: api);

      final result = await service.pullRecordingsForTarget(
        targetType: 'audio',
        targetId: 't1',
        now: DateTime.utc(2024, 6, 1, 12),
      );

      expect(result.synced, 3);
      expect(result.failed, 0);
      expect(result.success, isTrue);
      expect(countingDb.recordingDaoOverride.insertRowCalls, 3);
      expect(await countingDb.recordingDaoOverride.getById('r2'), isNotNull);
    });

    test('a page whose merge reports a failure keeps the cursor and stops '
        'the pull (issue #1164)', () async {
      final poisonedPage = List.generate(
        50,
        (i) => i == 25
            ? {...recording(i), 'pronunciationScore': 'not-an-int'}
            : recording(i),
      );
      api = _FakeRecordingApi([
        poisonedPage,
        List.generate(3, (i) => recording(100 + i)),
      ], _NullApiClient());
      service = RecordingTargetSyncService(db: db, recordingApi: api);
      final t0 = DateTime.utc(2024, 6, 1, 12);

      final result = await service.pullRecordingsForTarget(
        targetType: 'audio',
        targetId: 't1',
        now: t0,
      );

      expect(result.synced, 49);
      expect(result.failed, 1);
      expect(result.success, isFalse);
      expect(api.callCount, 1, reason: 'a failed page must stop the pull');

      final cursor = await db.settingsDao.getValue(
        SettingsKeys.syncCursorRecordingTarget('audio', 't1'),
      );
      expect(
        cursor,
        isNull,
        reason: 'the cursor must not advance past rows that failed to merge',
      );
    });

    test('after a failed page the next pull re-fetches the same window '
        '(issue #1164)', () async {
      final poisonedPage = List.generate(
        50,
        (i) => i == 25
            ? {...recording(i), 'pronunciationScore': 'not-an-int'}
            : recording(i),
      );
      api = _FakeRecordingApi([
        poisonedPage,
        List.generate(3, (i) => recording(100 + i)),
      ], _NullApiClient());
      service = RecordingTargetSyncService(db: db, recordingApi: api);
      final t0 = DateTime.utc(2024, 6, 1, 12);

      final failed = await service.pullRecordingsForTarget(
        targetType: 'audio',
        targetId: 't1',
        now: t0,
      );
      expect(failed.success, isFalse);

      final resumed = await service.pullRecordingsForTarget(
        targetType: 'audio',
        targetId: 't1',
        now: t0.add(const Duration(minutes: 6)),
      );

      expect(resumed.success, isTrue);
      expect(resumed.synced, 3);
      expect(resumed.failed, 0);
      expect(
        api.lastUpdatedAfter,
        isNull,
        reason: 'the resume re-fetches from the un-advanced cursor',
      );
      final cursor = await db.settingsDao.getValue(
        SettingsKeys.syncCursorRecordingTarget('audio', 't1'),
      );
      expect(cursor, isNotNull);
    });

    test(
      'deduplicates duplicate ids in one page with last-write-wins and warns',
      () async {
        final records = <LogRecord>[];
        final sub = Logger('recordingTargetSync').onRecord.listen(records.add);
        addTearDown(sub.cancel);

        final first = {
          ...recording(1, updatedAt: '2024-01-01T00:01:00.000Z'),
          'durationSeconds': 10,
        };
        final second = {
          ...recording(1, updatedAt: '2024-01-01T00:02:00.000Z'),
          'durationSeconds': 20,
        };
        api = _FakeRecordingApi([
          [first, second],
        ], _NullApiClient());
        service = RecordingTargetSyncService(db: db, recordingApi: api);

        final result = await service.pullRecordingsForTarget(
          targetType: 'audio',
          targetId: 't1',
          now: DateTime.utc(2024, 6, 1, 12),
        );

        expect(result.success, isTrue);
        expect(result.synced, 1);
        final row = await db.recordingDao.getById('r1');
        expect(row, isNotNull);
        expect(row!.updatedAt.toUtc(), DateTime.utc(2024, 1, 1, 0, 2));
        expect(
          records.where((r) => r.level == Level.WARNING).map((r) => r.message),
          anyElement(contains('duplicate id "r1"')),
        );
      },
    );
  });
}

class _CountingRecordingDao extends RecordingDao {
  _CountingRecordingDao(super.db);

  int getByIdCalls = 0;
  int insertRowCalls = 0;
  int getManyByIdsCalls = 0;
  int upsertRowsCalls = 0;
  bool _failNextBatch = false;

  void failNextBatchUpsert() => _failNextBatch = true;

  @override
  Future<RecordingRow?> getById(String id) {
    getByIdCalls++;
    return super.getById(id);
  }

  @override
  Future<void> insertRow(RecordingRow row) {
    insertRowCalls++;
    return super.insertRow(row);
  }

  @override
  Future<Map<String, RecordingRow>> getManyByIds(Iterable<String> ids) {
    getManyByIdsCalls++;
    return super.getManyByIds(ids);
  }

  @override
  Future<void> upsertRows(List<RecordingRow> rows) {
    if (_failNextBatch) {
      _failNextBatch = false;
      throw StateError('simulated batch failure');
    }
    upsertRowsCalls++;
    return super.upsertRows(rows);
  }
}

class _CountingRecordingDb extends AppDatabase {
  _CountingRecordingDb(QueryExecutor executor) : super(executor: executor);

  late final _CountingRecordingDao recordingDaoOverride = _CountingRecordingDao(
    this,
  );

  @override
  RecordingDao get recordingDao => recordingDaoOverride;
}
