import 'dart:async';

import 'package:drift/native.dart';
import 'package:enjoy_player/data/api/api_client.dart';
import 'package:enjoy_player/data/api/services/audio_api.dart';
import 'package:enjoy_player/data/api/services/recording_api.dart';
import 'package:enjoy_player/data/api/services/video_api.dart';
import 'package:enjoy_player/data/api/services/vocabulary_api.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/settings_keys.dart';
import 'package:enjoy_player/features/sync/data/sync_download_service.dart';
import 'package:enjoy_player/features/sync/data/sync_page_upsert.dart';
import 'package:enjoy_player/features/sync/domain/sync_types.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:logging/logging.dart';

final _dummyClient = ApiClient(
  httpClient: http.Client(),
  getBaseUrl: () async => 'http://localhost',
  getAccessToken: () async => null,
);

class _FakeAudioApi extends AudioApi {
  _FakeAudioApi(this._pages) : super(_dummyClient);

  final List<List<Map<String, dynamic>>> _pages;
  int _callCount = 0;

  @override
  Future<List<Map<String, dynamic>>> audios({
    String? provider,
    int? limit,
    String? updatedAfter,
  }) async {
    if (_callCount >= _pages.length) return [];
    return _pages[_callCount++];
  }
}

class _FakeVideoApi extends VideoApi {
  _FakeVideoApi(this._pages) : super(_dummyClient);

  final List<List<Map<String, dynamic>>> _pages;
  int _callCount = 0;

  @override
  Future<List<Map<String, dynamic>>> videos({
    String? provider,
    int? limit,
    String? updatedAfter,
  }) async {
    if (_callCount >= _pages.length) return [];
    return _pages[_callCount++];
  }
}

class _FakeRecordingApi extends RecordingApi {
  _FakeRecordingApi(this._pages) : super(_dummyClient, clientPlatform: 'test');

  final List<List<Map<String, dynamic>>> _pages;
  int _callCount = 0;

  @override
  Future<List<Map<String, dynamic>>> recordings({
    String? targetId,
    String? targetType,
    String? language,
    int? limit,
    String? updatedAfter,
  }) async {
    if (_callCount >= _pages.length) return [];
    return _pages[_callCount++];
  }
}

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

class _ThrowingAudioApi extends AudioApi {
  _ThrowingAudioApi() : super(_dummyClient);

  @override
  Future<List<Map<String, dynamic>>> audios({
    String? provider,
    int? limit,
    String? updatedAfter,
  }) async {
    throw Exception('network error');
  }
}

Map<String, dynamic> _audioJson(String id, {String? updatedAt}) => {
  'id': id,
  'aid': 'aid_$id',
  'provider': 'local',
  'title': 'Audio $id',
  'duration': 120,
  'updatedAt': updatedAt ?? '2026-01-01T00:00:00.000Z',
  'createdAt': '2026-01-01T00:00:00.000Z',
};

Map<String, dynamic> _videoJson(
  String id, {
  String? updatedAt,
  String? deletedAt,
}) => {
  'id': id,
  'vid': 'vid_$id',
  'provider': 'youtube',
  'title': 'Video $id',
  'duration': 300,
  'language': 'en',
  'updatedAt': updatedAt ?? '2026-01-01T00:00:00.000Z',
  'createdAt': '2026-01-01T00:00:00.000Z',
  if (deletedAt != null) 'deletedAt': deletedAt,
};

Map<String, dynamic> _recordingJson(String id) => {
  'id': id,
  'targetId': 'a1',
  'targetType': 'audio',
  'language': 'en',
  'duration': 5000,
  'referenceStart': 0,
  'referenceDuration': 5000,
  'updatedAt': '2026-01-01T00:00:00.000Z',
  'createdAt': '2026-01-01T00:00:00.000Z',
};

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

  SyncDownloadService buildService({
    AudioApi? audioApi,
    VideoApi? videoApi,
    RecordingApi? recordingApi,
    VocabularyApi? vocabularyApi,
  }) {
    return SyncDownloadService(
      db: db,
      audioApi: audioApi ?? _FakeAudioApi([]),
      videoApi: videoApi ?? _FakeVideoApi([]),
      recordingApi: recordingApi ?? _FakeRecordingApi([]),
      vocabularyApi: vocabularyApi ?? _FakeVocabularyApi(),
    );
  }

  group('SyncDownloadService.downloadAudios', () {
    test('inserts new audio rows from server', () async {
      final service = buildService(
        audioApi: _FakeAudioApi([
          [
            _audioJson('a1', updatedAt: '2026-01-01T00:00:00.000Z'),
            _audioJson('a2', updatedAt: '2026-01-02T00:00:00.000Z'),
          ],
        ]),
      );

      final result = await service.downloadAudios();

      expect(result.success, isTrue);
      expect(result.synced, 2);
      expect(result.failed, 0);

      final row = await db.audioDao.getById('a1');
      expect(row, isNotNull);
      expect(row!.title, 'Audio a1');
    });

    test('persists cursor after download', () async {
      final service = buildService(
        audioApi: _FakeAudioApi([
          [_audioJson('a1', updatedAt: '2026-03-15T10:00:00.000Z')],
        ]),
      );

      await service.downloadAudios();

      final cursor = await db.settingsDao.getValue(
        SettingsKeys.syncCursorAudio.name,
      );
      expect(cursor, '2026-03-15T10:00:00.000Z');
    });

    test('paginates when batch is full (200 items)', () async {
      final page1 = List.generate(200, (i) {
        final minute = (i ~/ 60).toString().padLeft(2, '0');
        final second = (i % 60).toString().padLeft(2, '0');
        return _audioJson(
          'a$i',
          updatedAt: '2026-01-01T00:$minute:$second.000Z',
        );
      });
      final page2 = [_audioJson('a200', updatedAt: '2026-01-02T00:00:00.000Z')];

      final service = buildService(audioApi: _FakeAudioApi([page1, page2]));

      final result = await service.downloadAudios();

      expect(result.success, isTrue);
      expect(result.synced, 201);
    });

    test('returns failure on network error', () async {
      final service = buildService(audioApi: _ThrowingAudioApi());

      final result = await service.downloadAudios();

      expect(result.success, isFalse);
      expect(result.failed, 1);
      expect(result.errors, isNotNull);
      expect(result.errors!.first, contains('network error'));
    });

    test('skips rows with null or empty id', () async {
      final service = buildService(
        audioApi: _FakeAudioApi([
          [
            {
              'id': null,
              'title': 'no id',
              'updatedAt': '2026-01-01T00:00:00.000Z',
              'createdAt': '2026-01-01T00:00:00.000Z',
              'provider': 'local',
              'duration': 0,
              'aid': '',
            },
            {
              'id': '',
              'title': 'empty id',
              'updatedAt': '2026-01-01T00:00:00.000Z',
              'createdAt': '2026-01-01T00:00:00.000Z',
              'provider': 'local',
              'duration': 0,
              'aid': '',
            },
            _audioJson('valid'),
          ],
        ]),
      );

      final result = await service.downloadAudios();

      expect(result.synced, 1);
      final row = await db.audioDao.getById('valid');
      expect(row, isNotNull);
    });

    test(
      'duplicate id in one page keeps the last server payload and warns',
      () async {
        final records = <LogRecord>[];
        final sub = Logger('sync.download').onRecord.listen(records.add);
        addTearDown(sub.cancel);

        final first = {
          ..._audioJson('dup', updatedAt: '2026-01-01T00:00:00.000Z'),
          'title': 'Audio dup first',
        };
        final second = {
          ..._audioJson('dup', updatedAt: '2026-01-02T00:00:00.000Z'),
          'title': 'Audio dup second',
        };
        final service = buildService(
          audioApi: _FakeAudioApi([
            [first, second],
          ]),
        );

        final result = await service.downloadAudios();

        expect(result.success, isTrue);
        expect(result.synced, 1);
        final row = await db.audioDao.getById('dup');
        expect(row!.title, 'Audio dup second');
        expect(row.updatedAt.toUtc(), DateTime.utc(2026, 1, 2));
        expect(
          records.where((r) => r.level == Level.WARNING).map((r) => r.message),
          anyElement(contains('duplicate id "dup"')),
        );
      },
    );

    test('returns empty success when no data', () async {
      final service = buildService(audioApi: _FakeAudioApi([]));

      final result = await service.downloadAudios();

      expect(result.success, isTrue);
      expect(result.synced, 0);
    });

    test(
      'page upsert keeps a newer local row untouched (last-write-wins)',
      () async {
        await db.audioDao.insertRow(
          AudioRow(
            id: 'a1',
            aid: 'aid_a1',
            provider: 'local',
            title: 'Local edit',
            durationSeconds: 120,
            language: 'en',
            localUri: 'file:///local/a1.wav',
            createdAt: DateTime.utc(2026, 1, 1),
            updatedAt: DateTime.utc(2026, 6, 1),
          ),
        );

        final service = buildService(
          audioApi: _FakeAudioApi([
            [_audioJson('a1', updatedAt: '2026-01-01T00:00:00.000Z')],
          ]),
        );

        final result = await service.downloadAudios();

        expect(result.success, isTrue);
        final row = await db.audioDao.getById('a1');
        expect(row!.title, 'Local edit');
        expect(row.localUri, 'file:///local/a1.wav');
      },
    );

    test(
      'page upsert takes the newer server row but preserves local-only fields',
      () async {
        await db.audioDao.insertRow(
          AudioRow(
            id: 'a1',
            aid: 'aid_a1',
            provider: 'local',
            title: 'Stale local',
            durationSeconds: 60,
            language: 'en',
            localUri: 'file:///local/a1.wav',
            createdAt: DateTime.utc(2025, 12, 1),
            updatedAt: DateTime.utc(2025, 12, 1),
          ),
        );

        final service = buildService(
          audioApi: _FakeAudioApi([
            [_audioJson('a1', updatedAt: '2026-01-01T00:00:00.000Z')],
          ]),
        );

        final result = await service.downloadAudios();

        expect(result.success, isTrue);
        final row = await db.audioDao.getById('a1');
        expect(row!.title, 'Audio a1');
        expect(row.localUri, 'file:///local/a1.wav');
      },
    );

    test('mixed page processes tombstones and upserts together', () async {
      await db.videoDao.insertRow(
        VideoRow(
          id: 'v-dead',
          vid: 'vid_v-dead',
          provider: 'youtube',
          title: 'Doomed',
          durationSeconds: 100,
          language: 'en',
          createdAt: DateTime(2026, 1, 1),
          updatedAt: DateTime(2026, 1, 1),
        ),
      );

      final service = buildService(
        videoApi: _FakeVideoApi([
          [
            _videoJson('v-dead', deletedAt: '2026-02-01T00:00:00.000Z'),
            _videoJson('v-alive'),
          ],
        ]),
      );

      final result = await service.downloadVideos();

      expect(result.success, isTrue);
      expect(result.synced, 2);
      expect(await db.videoDao.getById('v-dead'), isNull);
      expect(await db.videoDao.getById('v-alive'), isNotNull);
    });
  });

  group('SyncDownloadService.downloadVideos', () {
    test('handles tombstone (deletedAt) by deleting local row', () async {
      await db.videoDao.insertRow(
        VideoRow(
          id: 'v1',
          vid: 'vid_v1',
          provider: 'youtube',
          title: 'Existing',
          durationSeconds: 100,
          language: 'en',
          createdAt: DateTime(2026, 1, 1),
          updatedAt: DateTime(2026, 1, 1),
        ),
      );

      final service = buildService(
        videoApi: _FakeVideoApi([
          [_videoJson('v1', deletedAt: '2026-02-01T00:00:00.000Z')],
        ]),
      );

      final result = await service.downloadVideos();

      expect(result.success, isTrue);
      expect(result.synced, 1);
      final row = await db.videoDao.getById('v1');
      expect(row, isNull);
    });

    test('inserts new video rows', () async {
      final service = buildService(
        videoApi: _FakeVideoApi([
          [_videoJson('v1'), _videoJson('v2')],
        ]),
      );

      final result = await service.downloadVideos();

      expect(result.success, isTrue);
      expect(result.synced, 2);
      expect(await db.videoDao.getById('v1'), isNotNull);
      expect(await db.videoDao.getById('v2'), isNotNull);
    });
  });

  group('SyncDownloadService.downloadRecordings', () {
    test('inserts recording rows', () async {
      final service = buildService(
        recordingApi: _FakeRecordingApi([
          [_recordingJson('r1')],
        ]),
      );

      final result = await service.downloadRecordings();

      expect(result.success, isTrue);
      expect(result.synced, 1);
      expect(await db.recordingDao.getById('r1'), isNotNull);
    });
  });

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
  });

  group('SyncDownloadService.downloadAllEntitiesFresh', () {
    test('resets cursors and downloads all entity types', () async {
      await db.settingsDao.setValue(SettingsKeys.syncCursorAudio.name, 'old');

      final service = buildService(
        audioApi: _FakeAudioApi([
          [_audioJson('a1')],
        ]),
        videoApi: _FakeVideoApi([
          [_videoJson('v1')],
        ]),
        recordingApi: _FakeRecordingApi([
          [_recordingJson('r1')],
        ]),
        vocabularyApi: _FakeVocabularyApi(
          itemPages: [
            [_vocabItemJson('vi1')],
          ],
          contextPages: [
            [_vocabContextJson('vc1')],
          ],
        ),
      );

      final result = await service.downloadAllEntitiesFresh();

      expect(result.success, isTrue);
      expect(result.synced, 5);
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
      final fresh = service.downloadAllEntitiesFresh();
      respond.complete();

      expect((await incremental).synced, 1);
      expect((await fresh).synced, 1);
      expect(api.itemUpdatedAfterCalls, [initialCursor, null]);
      expect(
        await db.settingsDao.readSetting(SettingsKeys.syncCursorVocabularyItem),
        newestCursor,
      );
    });

    test('batches tombstones for deleted videos via deleteManyByIds', () async {
      await buildService(
        videoApi: _FakeVideoApi([
          [_videoJson('v1'), _videoJson('v2'), _videoJson('v3')],
        ]),
      ).downloadAllEntitiesFresh();

      final result = await buildService(
        videoApi: _FakeVideoApi([
          [
            _videoJson('v1', deletedAt: '2026-01-02T00:00:00.000Z'),
            _videoJson('v3', deletedAt: '2026-01-02T00:00:00.000Z'),
          ],
        ]),
      ).downloadAllEntitiesFresh();

      expect(result.success, isTrue);
      expect(await db.videoDao.getById('v1'), isNull);
      expect(await db.videoDao.getById('v2'), isNotNull);
      expect(await db.videoDao.getById('v3'), isNull);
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
