import 'dart:async';
import 'dart:io';
import 'package:enjoy_player/data/db/settings_keys.dart';

import 'package:drift/native.dart';
import 'package:enjoy_player/data/api/api_client.dart';
import 'package:enjoy_player/data/api/services/audio_api.dart';
import 'package:enjoy_player/data/api/services/craft_entries_api.dart';
import 'package:enjoy_player/data/api/services/recording_api.dart';
import 'package:enjoy_player/data/api/services/video_api.dart';
import 'package:enjoy_player/data/api/services/vocabulary_api.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/features/sync/data/sync_download_service.dart';
import 'package:enjoy_player/features/sync/data/sync_serializers.dart';
import 'package:enjoy_player/features/sync/data/sync_upload_service.dart';
import 'package:flutter_test/flutter_test.dart';
import '../../helpers/temp_dir_cleanup.dart';
import 'package:http/http.dart' as http;

class _FakeCraftEntriesApi extends CraftEntriesApi {
  _FakeCraftEntriesApi() : super(_dummyClient);

  static final ApiClient _dummyClient = ApiClient(
    httpClient: http.Client(),
    getBaseUrl: () async => 'https://enjoy.test',
    getAccessToken: () async => 'tok',
  );

  List<Map<String, dynamic>> serverList = [];
  final started = Completer<void>();
  Completer<void>? pause;
  int calls = 0;
  String? lastUpdatedAfter;
  bool? lastIncludeDeleted;
  String? patchedId;
  Map<String, dynamic>? patchedBody;
  String? deletedId;

  @override
  Future<List<Map<String, dynamic>>> list({
    int? limit,
    String? updatedAfter,
    bool includeDeleted = true,
  }) async {
    if (++calls == 1) started.complete();
    await pause?.future;
    lastUpdatedAfter = updatedAfter;
    lastIncludeDeleted = includeDeleted;
    return serverList;
  }

  @override
  Future<Map<String, dynamic>> update(
    String id,
    Map<String, dynamic> craftEntry,
  ) async {
    patchedId = id;
    patchedBody = craftEntry;
    return {'id': id, 'updatedAt': '2026-12-07T10:00:00.000000Z'};
  }

  @override
  Future<Map<String, dynamic>> delete(String id) async {
    deletedId = id;
    return {'id': id};
  }
}

void main() {
  late AppDatabase db;
  late _FakeCraftEntriesApi api;
  late SyncDownloadService downloadService;
  late SyncUploadService uploadService;

  setUp(() {
    db = AppDatabase(executor: NativeDatabase.memory());
    api = _FakeCraftEntriesApi();
    final dummyClient = _FakeCraftEntriesApi._dummyClient;
    downloadService = SyncDownloadService(
      db: db,
      vocabularyApi: VocabularyApi(dummyClient),
      craftEntriesApi: api,
    );
    uploadService = SyncUploadService(
      db: db,
      audioApi: AudioApi(dummyClient),
      videoApi: VideoApi(dummyClient),
      recordingApi: RecordingApi(dummyClient),
      vocabularyApi: VocabularyApi(dummyClient),
      craftEntriesApi: api,
    );
  });

  tearDown(() => db.close());

  test(
    'overlapping Craft pulls share a request across service rebuilds and reject older cursors',
    () async {
      api.pause = Completer<void>();
      const stamp = '2026-12-07T10:00:00.000Z';
      api.serverList = [
        {'id': 'deleted', 'deletedAt': stamp, 'updatedAt': stamp},
      ];
      final first = downloadService.downloadCraftEntries();
      await api.started.future;
      final second = SyncDownloadService(
        db: db,
        vocabularyApi: VocabularyApi(_FakeCraftEntriesApi._dummyClient),
        craftEntriesApi: api,
      ).downloadCraftEntries();
      api.pause!.complete();
      expect(await first, same(await second));
      expect(api.calls, 1);
      api.serverList.single['updatedAt'] = '2020-01-01T00:00:00Z';
      await downloadService.downloadCraftEntries();
      expect(api.calls, 2);
      expect(
        await db.settingsDao.readSetting(SettingsKeys.syncCursorCraftEntry),
        stamp,
      );
    },
  );

  test('downloadCraftEntries applies upserts and removes tombstones', () async {
    final takeDir = await Directory.systemTemp.createTemp('craft_sync_take_');
    addTearDown(() => deleteTempDir(takeDir));
    final takeFile = File('${takeDir.path}/craft_echo_to-delete.wav');
    await takeFile.writeAsBytes(const [1, 2, 3]);

    await db.craftEntryDao.insertRow(
      CraftEntryRow(
        id: 'to-delete',
        inputKind: 'text',
        inputMode: 'native_or_mixed',
        sourceText: 'old',
        reRewriteWaiverAvailable: false,
        targetLanguage: 'en-US',
        naturalText: 'Old.',
        conciseText: '',
        formalText: '',
        activeVariant: 'natural',
        highlightsJson: '[]',
        audioVariantsJson: '{}',
        practiceCount: 0,
        lastTakePath: takeFile.path,
        contextRefJson: '{}',
        createdAt: DateTime.utc(2026, 12, 1),
        updatedAt: DateTime.utc(2026, 12, 1),
      ),
    );

    api.serverList = [
      {
        'id': 'c1',
        'inputKind': 'text',
        'inputMode': 'native_or_mixed',
        'sourceText': '你好',
        'rawSourceText': '呃，你好',
        'contextNote': 'Polite',
        'reRewriteWaiverAvailable': true,
        'targetLanguage': 'en-US',
        'naturalText': 'Hello.',
        'conciseText': 'Hi.',
        'formalText': 'Good day.',
        'activeVariant': 'natural',
        'highlights': const <Object?>[],
        'audioVariants': const <String, dynamic>{},
        'practiceCount': 2,
        'bestPronunciationScore': 91.5,
        'deletedAt': null,
        'createdAt': '2026-12-07T01:00:00.000000Z',
        'updatedAt': '2026-12-07T02:00:00.000000Z',
      },
      {
        'id': 'to-delete',
        'deletedAt': '2026-12-07T03:00:00.000000Z',
        'updatedAt': '2026-12-07T03:00:00.000000Z',
      },
    ];

    final res = await downloadService.downloadCraftEntries();
    expect(res.success, isTrue);
    expect(api.lastIncludeDeleted, isTrue);

    final kept = await db.craftEntryDao.getById('c1');
    expect(kept, isNotNull);
    expect(kept!.naturalText, 'Hello.');
    expect(kept.rawSourceText, '呃，你好');
    expect(kept.contextNote, 'Polite');
    expect(kept.reRewriteWaiverAvailable, isTrue);
    expect(kept.bestPronunciationScore, 91.5);
    expect(await db.craftEntryDao.getById('to-delete'), isNull);
    expect(await takeFile.exists(), isFalse);
  });

  test('mergeCraftEntryLastWriteWins clears Mini-Echo data when the '
      'scored text changed remotely', () {
    final local = CraftEntryRow(
      id: 'c1',
      inputKind: 'text',
      inputMode: 'native_or_mixed',
      sourceText: '你好',
      reRewriteWaiverAvailable: false,
      targetLanguage: 'en-US',
      naturalText: 'Hello.',
      conciseText: '',
      formalText: '',
      activeVariant: 'natural',
      highlightsJson: '[]',
      audioVariantsJson: '{}',
      alignmentJson: '[{"word":"Hello","startMs":0,"endMs":400}]',
      bestPronunciationScore: 95.0,
      practiceCount: 4,
      lastAssessmentJson: '{"NBest":[]}',
      lastAssessmentVariant: 'natural',
      lastTakePath: '/support/craft_takes/craft_echo_c1.wav',
      contextRefJson: '{}',
      createdAt: DateTime.utc(2026, 12, 1),
      updatedAt: DateTime.utc(2026, 12, 2),
    );

    final merged = mergeCraftEntryLastWriteWins(
      local: local,
      server: {
        'id': 'c1',
        'sourceText': '你好',
        'rawSourceText': '呃，你好',
        'contextNote': 'Polite',
        'reRewriteWaiverAvailable': true,
        'targetLanguage': 'en-US',
        'naturalText': 'Hello there.',
        'activeVariant': 'concise',
        'bestPronunciationScore': 80.0,
        'practiceCount': 2,
        'createdAt': '2026-12-01T00:00:00Z',
        'updatedAt': '2026-12-05T00:00:00Z',
      },
    );

    expect(merged.activeVariant, 'concise');
    expect(merged.bestPronunciationScore, 95.0);
    expect(merged.practiceCount, 4);
    expect(merged.alignmentJson, isNull);
    expect(merged.lastAssessmentJson, isNull);
    expect(merged.lastAssessmentVariant, isNull);
    expect(merged.lastTakePath, isNull);

    final payload = prepareForSyncCraftEntryMap(local);
    expect(payload.keys, contains('bestPronunciationScore'));
    expect(payload.keys, isNot(contains('lastAssessmentJson')));
    expect(payload.keys, isNot(contains('lastAssessmentVariant')));
    expect(payload.keys, isNot(contains('lastTakePath')));
  });

  test('mergeCraftEntryLastWriteWins keeps Mini-Echo data when only an '
      'unscored variant changed remotely', () {
    final local = CraftEntryRow(
      id: 'c1',
      inputKind: 'text',
      inputMode: 'native_or_mixed',
      sourceText: '你好',
      reRewriteWaiverAvailable: false,
      targetLanguage: 'en-US',
      naturalText: 'Hello.',
      conciseText: 'Hi.',
      formalText: 'Good day.',
      activeVariant: 'concise',
      highlightsJson: '[]',
      audioVariantsJson: '{}',
      alignmentJson: '[]',
      bestPronunciationScore: 95.0,
      practiceCount: 4,
      lastAssessmentJson: '{"NBest":[]}',
      lastAssessmentVariant: 'concise',
      lastTakePath: '/support/craft_takes/craft_echo_c1.wav',
      contextRefJson: '{}',
      createdAt: DateTime.utc(2026, 12, 1),
      updatedAt: DateTime.utc(2026, 12, 2),
    );

    final merged = mergeCraftEntryLastWriteWins(
      local: local,
      server: {
        'id': 'c1',
        'sourceText': '你好',
        'rawSourceText': '呃，你好',
        'contextNote': 'Polite',
        'reRewriteWaiverAvailable': true,
        'targetLanguage': 'en-US',
        'naturalText': 'Hello there.',
        'conciseText': 'Hi.',
        'activeVariant': 'concise',
        'bestPronunciationScore': 80.0,
        'practiceCount': 2,
        'createdAt': '2026-12-01T00:00:00Z',
        'updatedAt': '2026-12-05T00:00:00Z',
      },
    );

    expect(merged.alignmentJson, isNull);
    expect(merged.lastAssessmentJson, local.lastAssessmentJson);
    expect(merged.lastAssessmentVariant, 'concise');
    expect(merged.lastTakePath, local.lastTakePath);
  });

  test('mergeCraftEntryLastWriteWins preserves unscored retained take and '
      'alignmentJson when referenced texts match', () {
    final local = CraftEntryRow(
      id: 'c3',
      inputKind: 'text',
      inputMode: 'native_or_mixed',
      sourceText: '你好',
      reRewriteWaiverAvailable: false,
      targetLanguage: 'en-US',
      naturalText: 'Hello.',
      conciseText: 'Hi.',
      formalText: 'Good day.',
      activeVariant: 'natural',
      highlightsJson: '[]',
      audioVariantsJson: '{}',
      alignmentJson: '[{"word":"Hello","startMs":0,"endMs":400}]',
      bestPronunciationScore: null,
      practiceCount: 0,
      lastAssessmentJson: null,
      lastAssessmentVariant: 'natural',
      lastTakePath: '/support/craft_takes/u1/craft_echo_c3.wav',
      contextRefJson: '{}',
      createdAt: DateTime.utc(2026, 12, 1),
      updatedAt: DateTime.utc(2026, 12, 2),
    );

    final merged = mergeCraftEntryLastWriteWins(
      local: local,
      server: {
        'id': 'c3',
        'sourceText': '你好',
        'rawSourceText': '呃，你好',
        'contextNote': 'Polite',
        'reRewriteWaiverAvailable': true,
        'targetLanguage': 'en-US',
        'naturalText': 'Hello.',
        'conciseText': 'Hi.',
        'formalText': 'Good day.',
        'activeVariant': 'concise',
        'createdAt': '2026-12-01T00:00:00Z',
        'updatedAt': '2026-12-05T00:00:00Z',
      },
    );

    expect(merged.activeVariant, 'concise');
    expect(merged.alignmentJson, local.alignmentJson);
    expect(merged.lastAssessmentJson, isNull);
    expect(merged.lastAssessmentVariant, 'natural');
    expect(merged.lastTakePath, local.lastTakePath);
  });

  test('uploadCraftEntry and deleteCraftEntry call API', () async {
    final row = CraftEntryRow(
      id: 'c2',
      inputKind: 'text',
      inputMode: 'native_or_mixed',
      sourceText: '再见',
      rawSourceText: 'um bye',
      contextNote: 'Casual',
      reRewriteWaiverAvailable: true,
      targetLanguage: 'en-US',
      naturalText: 'See you.',
      conciseText: '',
      formalText: '',
      activeVariant: 'concise',
      highlightsJson: '[]',
      audioVariantsJson: '{}',
      bestPronunciationScore: 88.0,
      practiceCount: 1,
      lastAssessmentJson: '{"NBest":[]}',
      lastAssessmentVariant: 'concise',
      lastTakePath: '/support/craft_takes/craft_echo_c2.wav',
      contextRefJson: '{}',
      createdAt: DateTime.utc(2026, 12, 1),
      updatedAt: DateTime.utc(2026, 12, 1),
    );
    await db.craftEntryDao.insertRow(row);
    await uploadService.uploadCraftEntry(row);
    expect(api.patchedId, 'c2');
    expect(api.patchedBody?['activeVariant'], 'concise');
    expect(api.patchedBody?['contextNote'], 'Casual');
    expect(api.patchedBody, isNot(contains('rawSourceText')));
    expect(api.patchedBody, isNot(contains('reRewriteWaiverAvailable')));
    expect(api.patchedBody, isNot(contains('lastAssessmentJson')));
    expect(api.patchedBody, isNot(contains('lastAssessmentVariant')));
    expect(api.patchedBody, isNot(contains('lastTakePath')));

    await uploadService.deleteCraftEntry('c2');
    expect(api.deletedId, 'c2');
  });
}
