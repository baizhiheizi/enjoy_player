import 'dart:async';

import 'package:drift/native.dart';
import 'package:enjoy_player/data/api/api_client.dart';
import 'package:enjoy_player/data/api/services/vocabulary_api.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/settings_keys.dart';
import 'package:enjoy_player/features/sync/data/sync_download_service.dart';
import 'package:enjoy_player/features/sync/data/sync_page_upsert.dart';
import 'package:enjoy_player/features/sync/domain/sync_types.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

final _dummyClient = ApiClient(
  httpClient: http.Client(),
  getBaseUrl: () async => 'http://localhost',
  getAccessToken: () async => null,
);

class _FakeVocabularyApi extends VocabularyApi {
  _FakeVocabularyApi({
    List<List<Map<String, dynamic>>>? itemPages,
    List<List<Map<String, dynamic>>>? contextPages,
    this.beforeItems,
  }) : _itemPages = itemPages ?? [],
       _contextPages = contextPages ?? [],
       super(_dummyClient);

  final List<List<Map<String, dynamic>>> _itemPages;
  final List<List<Map<String, dynamic>>> _contextPages;
  final Future<void> Function(String?)? beforeItems;
  final List<String?> itemUpdatedAfterCalls = [];
  final List<String?> contextUpdatedAfterCalls = [];
  int _itemCallCount = 0;
  int _contextCallCount = 0;

  @override
  Future<List<Map<String, dynamic>>> vocabularyItems({
    int? limit,
    String? updatedAfter,
  }) async {
    itemUpdatedAfterCalls.add(updatedAfter);
    if (beforeItems case final before?) await before(updatedAfter);
    if (_itemCallCount >= _itemPages.length) return [];
    return _itemPages[_itemCallCount++];
  }

  @override
  Future<List<Map<String, dynamic>>> vocabularyContexts({
    String? vocabularyItemId,
    int? limit,
    String? updatedAfter,
  }) async {
    contextUpdatedAfterCalls.add(updatedAfter);
    if (_contextCallCount >= _contextPages.length) return [];
    return _contextPages[_contextCallCount++];
  }
}

Map<String, dynamic> _vocabItemJson(String id, {dynamic explanation}) => {
  'id': id,
  'word': 'hello',
  'language': 'en',
  'targetLanguage': 'zh',
  'status': 'learning',
  'easeFactor': 2.5,
  'interval': 0,
  'nextReviewAt': '2026-01-02T00:00:00.000Z',
  'reviewsCount': 0,
  'contextsCount': 0,
  if (explanation != null) 'explanation': explanation,
  'updatedAt': '2026-01-01T00:00:00.000Z',
  'createdAt': '2026-01-01T00:00:00.000Z',
};

Map<String, dynamic> _vocabContextJson(String id, {dynamic explanation}) => {
  'id': id,
  'vocabularyItemId': 'vi1',
  'text': 'a greeting',
  'sourceType': 'transcript',
  'sourceId': 'src1',
  'locator': {'start': 0, 'duration': 1000},
  if (explanation != null) 'explanation': explanation,
  'updatedAt': '2026-01-01T00:00:00.000Z',
  'createdAt': '2026-01-01T00:00:00.000Z',
};

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase(executor: NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  SyncDownloadService buildService({VocabularyApi? vocabularyApi}) {
    return SyncDownloadService(
      db: db,
      vocabularyApi: vocabularyApi ?? _FakeVocabularyApi(),
    );
  }

  group('SyncDownloadService vocabulary item download', () {
    test('upserts vocabulary items', () async {
      final service = buildService(
        vocabularyApi: _FakeVocabularyApi(
          itemPages: [
            [_vocabItemJson('vi1')],
          ],
        ),
      );

      final result = await service.downloadVocabulary();

      expect(result.success, isTrue);
      expect(result.synced, 1);
      expect(await db.vocabularyItemDao.getById('vi1'), isNotNull);
    });

    test('a pull after completion fetches from the advanced cursor', () async {
      const cursor = '2026-01-01T00:00:00.000Z';
      final api = _FakeVocabularyApi(
        itemPages: [
          [_vocabItemJson('vi1')..['updatedAt'] = cursor],
          [
            _vocabItemJson('vi2')..['updatedAt'] = '2026-01-02T00:00:00.000Z',
            _vocabItemJson('vi3')..['updatedAt'] = '2026-01-03T00:00:00.000Z',
          ],
        ],
      );
      final service = buildService(vocabularyApi: api);

      expect((await service.downloadVocabulary()).synced, 1);
      final next = await service.downloadVocabulary();

      expect(next.success, isTrue);
      expect(next.synced, 2);
      expect(api.itemUpdatedAfterCalls, [null, cursor]);
      expect(await db.vocabularyItemDao.getById('vi3'), isNotNull);
    });
  });

  group('SyncDownloadService vocabulary item wire shape', () {
    test('persists rows whose explanation is a server jsonb object', () async {
      final service = buildService(
        vocabularyApi: _FakeVocabularyApi(
          itemPages: [
            [
              _vocabItemJson('vi-empty', explanation: {}),
              _vocabItemJson(
                'vi-full',
                explanation: {
                  'entries': [
                    {'term': 'hello', 'partOfSpeech': 'interjection'},
                  ],
                },
              ),
            ],
          ],
        ),
      );

      final result = await service.downloadVocabulary();

      expect(result.success, isTrue);
      expect(result.failed, 0);
      expect(result.synced, 2);
      final empty = await db.vocabularyItemDao.getById('vi-empty');
      expect(empty, isNotNull);
      expect(empty!.explanation, '{}');
      final full = await db.vocabularyItemDao.getById('vi-full');
      expect(full!.explanation, contains('interjection'));
    });
  });

  group('SyncDownloadService vocabulary item cursor invariant', () {
    test(
      'does not advance the cursor when a page row fails to merge',
      () async {
        final badRow = _vocabItemJson('vi-bad');
        badRow['interval'] = 'soon';
        final api = _FakeVocabularyApi(
          itemPages: [
            [badRow, _vocabItemJson('vi-good')],
          ],
        );
        final service = buildService(vocabularyApi: api);

        final result = await service.downloadVocabulary();

        expect(result.success, isFalse);
        expect(result.failed, 1);
        expect(await db.vocabularyItemDao.getById('vi-good'), isNotNull);
        expect(
          await db.settingsDao.readSetting(
            SettingsKeys.syncCursorVocabularyItem,
          ),
          isNull,
        );
      },
    );

    test('stops paging when a full page had failures', () async {
      final api = _FakeVocabularyApi(
        itemPages: [
          List.generate(200, (i) {
            final row = _vocabItemJson('vi-bad-$i');
            row['interval'] = 'soon';
            return row;
          }),
          [_vocabItemJson('vi-next')],
        ],
      );
      final service = buildService(vocabularyApi: api);

      await service.downloadVocabulary();

      expect(api.itemUpdatedAfterCalls.length, 1);
      expect(api.itemUpdatedAfterCalls.single, isNull);
      expect(await db.vocabularyItemDao.getById('vi-next'), isNull);
    });
  });

  group('SyncDownloadService vocabulary cursor repair', () {
    test('clears poisoned cursors once, then leaves them alone', () async {
      await db.settingsDao.writeSetting(
        SettingsKeys.syncVocabularyCursorRepairV1,
        '1',
      );
      await db.settingsDao.writeSetting(
        SettingsKeys.syncCursorVocabularyItem,
        '2026-10-12T06:15:25.871Z',
      );
      await db.settingsDao.writeSetting(
        SettingsKeys.syncCursorVocabularyContext,
        '2026-10-12T06:13:17.747Z',
      );
      final api = _FakeVocabularyApi(
        itemPages: [
          [_vocabItemJson('vi1')],
        ],
      );
      final service = buildService(vocabularyApi: api);

      await service.downloadVocabulary();

      expect(api.itemUpdatedAfterCalls.single, isNull);
      expect(
        await db.settingsDao.readSetting(SettingsKeys.syncCursorVocabularyItem),
        '2026-01-01T00:00:00.000Z',
      );
      expect(
        await db.settingsDao.readSetting(
          SettingsKeys.syncCursorVocabularyContext,
        ),
        isNull,
      );
      expect(
        await db.settingsDao.readSetting(
          SettingsKeys.syncVocabularyCursorRepairV2,
        ),
        '1',
      );

      await db.settingsDao.writeSetting(
        SettingsKeys.syncCursorVocabularyItem,
        '2026-02-02T00:00:00.000Z',
      );
      final second = _FakeVocabularyApi(
        itemPages: [
          [_vocabItemJson('vi2')],
        ],
      );
      await buildService(vocabularyApi: second).downloadVocabulary();

      expect(second.itemUpdatedAfterCalls.single, '2026-02-02T00:00:00.000Z');
    });

    test('runs once for both feeds across repeated vocabulary pulls', () async {
      final api = _FakeVocabularyApi(
        itemPages: [
          [_vocabItemJson('vi1')],
        ],
        contextPages: [
          [_vocabContextJson('vc1')],
        ],
      );
      final service = buildService(vocabularyApi: api);
      await service.downloadVocabulary();

      await db.settingsDao.writeSetting(
        SettingsKeys.syncCursorVocabularyItem,
        '2026-03-03T00:00:00.000Z',
      );
      await service.downloadVocabulary();

      expect(
        await db.settingsDao.readSetting(SettingsKeys.syncCursorVocabularyItem),
        '2026-03-03T00:00:00.000Z',
      );
      expect(api.contextUpdatedAfterCalls, [null, '2026-01-01T00:00:00.000Z']);
    });
  });

  group('SyncDownloadService vocabulary context wire shape', () {
    test('persists rows whose explanation is a server jsonb object', () async {
      final service = buildService(
        vocabularyApi: _FakeVocabularyApi(
          contextPages: [
            [
              _vocabContextJson('vc1', explanation: {'translation': '你好'}),
            ],
          ],
        ),
      );

      final result = await service.downloadVocabulary();

      expect(result.success, isTrue);
      expect(result.failed, 0);
      expect(result.synced, 1);
      final row = await db.vocabularyContextDao.getById('vc1');
      expect(row, isNotNull);
      expect(row!.contextText, 'a greeting');
      expect(row.explanation, contains('你好'));
    });
  });

  group('SyncDownloadService vocabulary context download', () {
    test('upserts vocabulary contexts', () async {
      await db.vocabularyItemDao.updateRow(
        VocabularyItemRow(
          id: 'vi1',
          word: 'hello',
          language: 'en',
          targetLanguage: 'zh',
          status: 'learning',
          easeFactor: 2.5,
          interval: 0,
          nextReviewAt: DateTime(2026, 1, 2),
          reviewsCount: 0,
          contextsCount: 0,
          createdAt: DateTime(2026, 1, 1),
          updatedAt: DateTime(2026, 1, 1),
        ),
      );

      final service = buildService(
        vocabularyApi: _FakeVocabularyApi(
          contextPages: [
            [_vocabContextJson('vc1')],
          ],
        ),
      );

      final result = await service.downloadVocabulary();

      expect(result.success, isTrue);
      expect(result.synced, 1);
      expect(await db.vocabularyContextDao.getById('vc1'), isNotNull);
    });
  });

  group('SyncDownloadService.downloadVocabularyFresh', () {
    test('resets vocabulary cursors and pulls items + contexts', () async {
      await db.settingsDao.writeSetting(
        SettingsKeys.syncVocabularyCursorRepairV2,
        '1',
      );
      await db.settingsDao.writeSetting(
        SettingsKeys.syncCursorVocabularyItem,
        '2026-10-12T06:15:25.871Z',
      );
      await db.settingsDao.writeSetting(
        SettingsKeys.syncCursorVocabularyContext,
        '2026-10-12T06:13:17.747Z',
      );
      final api = _FakeVocabularyApi(
        itemPages: [
          [_vocabItemJson('vi1')],
        ],
        contextPages: [
          [_vocabContextJson('vc1')],
        ],
      );

      final result = await buildService(
        vocabularyApi: api,
      ).downloadVocabularyFresh();

      expect(result.success, isTrue);
      expect(result.synced, 2);
      expect(api.itemUpdatedAfterCalls.single, isNull);
      expect(api.contextUpdatedAfterCalls.single, isNull);
      expect(await db.vocabularyItemDao.getById('vi1'), isNotNull);
      expect(await db.vocabularyContextDao.getById('vc1'), isNotNull);
    });

    test('waits for an incremental pull before resetting vocabulary', () async {
      const initialCursor = '2026-01-01T00:00:00.000Z';
      const newestCursor = '2026-01-02T00:00:00.000Z';
      await db.settingsDao.writeSetting(
        SettingsKeys.syncVocabularyCursorRepairV2,
        '1',
      );
      await db.settingsDao.writeSetting(
        SettingsKeys.syncCursorVocabularyItem,
        initialCursor,
      );
      final requested = Completer<void>();
      final respond = Completer<void>();
      final api = _FakeVocabularyApi(
        beforeItems: (cursor) async {
          if (cursor == initialCursor) {
            requested.complete();
            await respond.future;
          } else {
            expect(await db.vocabularyItemDao.getById('vi-old'), isNotNull);
          }
        },
        itemPages: [
          [_vocabItemJson('vi-old')],
          [_vocabItemJson('vi-new')..['updatedAt'] = newestCursor],
        ],
      );
      final service = buildService(vocabularyApi: api);

      final incremental = service.downloadVocabulary();
      await requested.future;
      final fresh = service.downloadVocabularyFresh();
      respond.complete();

      expect((await incremental).synced, 1);
      expect((await fresh).synced, 1);
      expect(api.itemUpdatedAfterCalls, [initialCursor, null]);
      expect(
        await db.settingsDao.readSetting(SettingsKeys.syncCursorVocabularyItem),
        newestCursor,
      );
    });
  });

  group('SyncResult.merge', () {
    test('combines counts and errors', () {
      const a = SyncResult(success: true, synced: 3, failed: 0);
      const b = SyncResult(
        success: false,
        synced: 1,
        failed: 2,
        errors: ['err1'],
      );

      final merged = a.merge(b);

      expect(merged.success, isFalse);
      expect(merged.synced, 4);
      expect(merged.failed, 2);
      expect(merged.errors, ['err1']);
    });

    test('both successful stays successful', () {
      const a = SyncResult(success: true, synced: 1, failed: 0);
      const b = SyncResult(success: true, synced: 2, failed: 0);

      final merged = a.merge(b);

      expect(merged.success, isTrue);
      expect(merged.synced, 3);
    });
  });

  group('mergePageRows / persistMergedRows', () {
    test(
      'isolates a row whose merge throws and excludes it from the batch',
      () async {
        final outcome = await mergePageRows<String>(
          {
            'good': {'id': 'good'},
            'bad': {'id': 'bad'},
          },
          getManyByIds: (ids) async => {},
          getLocal: (_) async => null,
          merge: ({required local, required server}) =>
              server['id'] == 'bad' ? throw StateError('schema drift') : 'row',
        );

        expect(outcome.rows, ['row']);
        expect(outcome.failed, 1);
        expect(outcome.errors.single, contains('schema drift'));
      },
    );

    test(
      'falls back to per-row inserts when the batch upsert throws',
      () async {
        final counts = await persistMergedRows<String>(
          ['a', 'bad', 'c'],
          upsertRows: (_) async => throw StateError('batch constraint'),
          insertRow: (row) async {
            if (row == 'bad') throw StateError('row constraint');
          },
        );

        expect(counts.synced, 2);
        expect(counts.failed, 1);
        expect(counts.errors.single, contains('row constraint'));
      },
    );

    test('empty batch is a no-op', () async {
      final counts = await persistMergedRows<String>(
        [],
        upsertRows: (_) => throw StateError('must not be called'),
        insertRow: (_) => throw StateError('must not be called'),
      );

      expect(counts.synced, 0);
      expect(counts.failed, 0);
    });
  });
}
