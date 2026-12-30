import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:enjoy_player/core/application/app_preferences_provider.dart';
import 'package:enjoy_player/data/api/services/ai/ai_api_providers.dart';
import 'package:enjoy_player/data/api/services/ai/craft_ai_api.dart';
import 'package:enjoy_player/data/api/services/api_providers.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/app_database_provider.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/craft/application/craft_audio_arbiter.dart';
import 'package:enjoy_player/features/craft/application/craft_audio_cache.dart';
import 'package:enjoy_player/features/craft/application/craft_entries_controller.dart';
import 'package:enjoy_player/features/craft/application/craft_entries_state.dart';
import 'package:enjoy_player/features/craft/application/craft_entry_alignment.dart';
import 'package:enjoy_player/features/craft/application/craft_preferences_provider.dart';
import 'package:enjoy_player/features/craft/application/craft_preview_controller.dart';
import 'package:enjoy_player/features/craft/domain/craft_draft.dart';
import 'package:enjoy_player/features/craft/domain/craft_entry.dart';
import 'package:enjoy_player/features/craft/domain/craft_failure.dart';
import 'package:enjoy_player/features/craft/domain/craft_synthesizer.dart';
import 'package:enjoy_player/features/sync/application/sync_providers.dart';
import 'package:enjoy_player/features/sync/domain/sync_types.dart';
import 'package:enjoy_player/features/vocabulary/application/vocabulary_providers.dart';
import 'package:enjoy_player/features/vocabulary/data/vocabulary_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../../../fakes/fake_craft_apis.dart';
import '../../../helpers/temp_dir_cleanup.dart';
import '../helpers/fake_craft_card_audio_engine.dart';
import '_craft_entries_test_harness.dart';

void main() {
  test('Mini-Echo blocks the voice prompt and preserves text input', () {
    const state = CraftEntriesState(recordingEchoEntryId: 'take');
    expect(state.voiceBlocked, isTrue);
    expect(state.textBlocked, isFalse);
  });

  test(
    'submitText streams, persists to Drift, auto-plays, switches variant, saves chunk, and supports undo delete',
    () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final tempDir = await Directory.systemTemp.createTemp(
        'craft_cache_test_',
      );
      addTearDown(() => deleteTempDir(tempDir));

      final engine = FakeCraftCardAudioEngine();
      final syncCalls = <(SyncEntityType, String, SyncAction)>[];
      final cache = CraftAudioCache(
        httpClient: MockClient(
          (_) async => http.Response.bytes([73, 68, 51, 1, 2], 200),
        ),
        resolveCacheDir: () async => tempDir,
      );

      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          authCtrlProvider.overrideWith(newSignedInCraftAuth),
          appPreferencesCtrlProvider.overrideWith(newCraftAppPrefs),
          craftPreferencesCtrlProvider.overrideWith(StubCraftPrefs.new),
          craftAiApiProvider.overrideWithValue(FakeCraftAiApi()),
          craftEntriesApiProvider.overrideWithValue(FakeCraftEntriesApi()),
          craftAudioCacheProvider.overrideWithValue(cache),
          craftEntryAlignmentRunnerProvider.overrideWithValue(
            ({required audioFile, required text, required language}) async =>
                null,
          ),
          craftCardAudioEngineFactoryProvider.overrideWithValue(() => engine),
          syncEnqueueProvider.overrideWithValue((type, id, action) async {
            syncCalls.add((type, id, action));
          }),
          vocabularyRepositoryProvider.overrideWithValue(
            VocabularyRepository(db),
          ),
        ],
      );
      addTearDown(container.dispose);

      await container.read(authCtrlProvider.future);
      await container.read(appPreferencesCtrlProvider.future);
      final ctrl = container.read(craftEntriesControllerProvider.notifier);

      final autoPlay = engine.played.first;
      await ctrl.submitText('排期太紧');
      await awaitCraftPlay(autoPlay);

      final saved = await db.craftEntryDao.getById('entry-1');
      expect(saved, isNotNull);
      expect(saved!.naturalText, 'The timeline is too tight.');
      expect(engine.playedPaths.length, 1);

      final model = CraftEntryModel.fromRow(saved);
      final variantPlay = engine.played.first;
      await ctrl.switchVariant(model, CraftVariant.concise);
      await awaitCraftPlay(variantPlay);
      final switched = await db.craftEntryDao.getById('entry-1');
      expect(switched!.activeVariant, 'concise');
      expect(engine.playedPaths.length, 2);

      final ok = await ctrl.saveHighlightChunk(
        model,
        const CraftHighlight(phrase: 'too tight', note: '时间太紧'),
      );
      expect(ok, isTrue);
      final vocab = await db.vocabularyItemDao.listAll();
      expect(vocab.any((v) => v.word == 'too tight'), isTrue);

      await ctrl.softDeleteEntry(CraftEntryModel.fromRow(switched));
      expect((await db.craftEntryDao.listActiveEntries()), isEmpty);
      await ctrl.undoDelete('entry-1');
      expect((await db.craftEntryDao.listActiveEntries()).length, 1);
    },
  );

  test(
    'disposing the controller clears the capture flag without throwing',
    () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final tempDir = await Directory.systemTemp.createTemp(
        'craft_dispose_test_',
      );
      addTearDown(() => deleteTempDir(tempDir));

      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          authCtrlProvider.overrideWith(newSignedInCraftAuth),
          appPreferencesCtrlProvider.overrideWith(newCraftAppPrefs),
          craftPreferencesCtrlProvider.overrideWith(StubCraftPrefs.new),
          craftAiApiProvider.overrideWithValue(FakeCraftAiApi()),
          craftEntriesApiProvider.overrideWithValue(FakeCraftEntriesApi()),
          craftAudioCacheProvider.overrideWithValue(
            CraftAudioCache(
              httpClient: MockClient(
                (_) async => http.Response.bytes([73, 68, 51], 200),
              ),
              resolveCacheDir: () async => tempDir,
            ),
          ),
          craftCardAudioEngineFactoryProvider.overrideWithValue(
            FakeCraftCardAudioEngine.new,
          ),
          syncEnqueueProvider.overrideWithValue((type, id, action) async {}),
        ],
      );

      container.read(craftEntriesControllerProvider.notifier);
      craftCaptureActive.value = true;
      addTearDown(() => craftCaptureActive.value = false);

      container.dispose();

      expect(craftCaptureActive.value, isFalse);
    },
  );

  test(
    'a CraftErrorEvent maps 402 to the credits failure and clears the streaming card',
    () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final tempDir = await Directory.systemTemp.createTemp(
        'craft_sse_error_test_',
      );
      addTearDown(() => deleteTempDir(tempDir));

      final container = craftTestContainer(
        db,
        cacheDir: tempDir,
        craftAiApi: ScriptedCraftAiApi(
          events: [
            CraftEntryCreatedEvent(
              id: 'entry-err',
              createdAt: DateTime.utc(2026, 12, 7, 10),
            ),
            const CraftErrorEvent(
              error: 'insufficient_credits',
              message: 'not enough credits',
              statusCode: 402,
            ),
          ],
        ),
      );
      addTearDown(container.dispose);

      await container.read(authCtrlProvider.future);
      final ctrl = container.read(craftEntriesControllerProvider.notifier);
      await ctrl.submitText('排期太紧');

      final state = container.read(craftEntriesControllerProvider);
      expect(state.failure, isA<CraftCreditsFailure>());
      expect(state.streamingEntry, isNull);
      expect(state.streamingStatus, isNull);
      expect(await db.craftEntryDao.getById('entry-err'), isNull);
    },
  );

  test(
    'a transport failure mid-stream maps SocketException to the offline failure',
    () async {
      final db = AppDatabase(executor: NativeDatabase.memory());
      addTearDown(db.close);
      final tempDir = await Directory.systemTemp.createTemp(
        'craft_sse_offline_test_',
      );
      addTearDown(() => deleteTempDir(tempDir));

      final container = craftTestContainer(
        db,
        cacheDir: tempDir,
        craftAiApi: ScriptedCraftAiApi(
          events: [
            CraftEntryCreatedEvent(
              id: 'entry-net',
              createdAt: DateTime.utc(2026, 12, 7, 10),
            ),
          ],
          throwAfterEvents: true,
        ),
      );
      addTearDown(container.dispose);

      await container.read(authCtrlProvider.future);
      final ctrl = container.read(craftEntriesControllerProvider.notifier);
      await ctrl.submitText('排期太紧');

      final state = container.read(craftEntriesControllerProvider);
      expect(state.failure, isA<CraftOfflineFailure>());
      expect(state.streamingEntry, isNull);
      expect(state.streamingStatus, isNull);
      expect(await db.craftEntryDao.getById('entry-net'), isNull);
    },
  );

  group('Craft streaming, routing, and draft review', () {
    test(
      'account switch cancels active Craft SSE stream and skips persistence',
      () async {
        final db = AppDatabase(executor: NativeDatabase.memory());
        addTearDown(db.close);
        final root = await Directory.systemTemp.createTemp(
          'craft_sse_account_switch_',
        );
        addTearDown(() => deleteTempDir(root));

        final streamController = StreamController<CraftStreamEvent>();
        addTearDown(streamController.close);
        final auth = newMutableCraftAuth();

        final container = craftTestContainer(
          db,
          cacheDir: root,
          auth: auth,
          craftAiApi: ControlledStreamCraftAiApi(streamController.stream),
        );
        addTearDown(container.dispose);

        await container.read(authCtrlProvider.future);
        final ctrl = container.read(craftEntriesControllerProvider.notifier);

        final submitFuture = ctrl.submitText('hello world');
        await pumpEventQueue();
        streamController.add(
          CraftEntryCreatedEvent(
            id: 'entry-u1',
            createdAt: DateTime.utc(2026, 12, 7, 9),
          ),
        );
        await pumpEventQueue();
        expect(
          container.read(craftEntriesControllerProvider).streamingEntry?.id,
          'entry-u1',
        );

        auth.switchTo('u2');
        await pumpEventQueue();
        await submitFuture;

        expect(
          container.read(craftEntriesControllerProvider).streamingEntry,
          isNull,
        );
        expect(await db.craftEntryDao.getById('entry-u1'), isNull);
      },
    );

    test(
      'account switch during updateSourceAndReRewrite discards response without writing to DB or mutating state',
      () async {
        final db = AppDatabase(executor: NativeDatabase.memory());
        addTearDown(db.close);
        final root = await Directory.systemTemp.createTemp(
          'craft_rewrite_switch_',
        );
        addTearDown(() => deleteTempDir(root));

        final updateCompleter = Completer<Map<String, dynamic>>();
        final auth = newMutableCraftAuth();
        final container = craftTestContainer(
          db,
          cacheDir: root,
          auth: auth,
          craftEntriesApi: CompleterCraftEntriesApi(updateCompleter),
        );
        addTearDown(container.dispose);

        await container.read(authCtrlProvider.future);
        final ctrl = container.read(craftEntriesControllerProvider.notifier);
        final entry = craftEchoEntry('entry-u1');

        final future = ctrl.updateSourceAndReRewrite(entry, 'updated text');
        await pumpEventQueue();

        auth.switchTo('u2');
        await pumpEventQueue();

        updateCompleter.complete(<String, dynamic>{
          'id': 'entry-u1',
          'inputKind': 'text',
          'inputMode': 'native_or_mixed',
          'sourceText': 'updated text',
          'targetLanguage': 'en-US',
          'naturalText': 'Updated natural text.',
          'conciseText': 'Updated concise.',
          'formalText': 'Updated formal.',
          'createdAt': '2026-12-07T09:00:00.000000Z',
          'updatedAt': '2026-12-07T09:05:00.000000Z',
        });

        final ok = await future;
        expect(ok, isFalse);
        expect(await db.craftEntryDao.getById('entry-u1'), isNull);
        final state = container.read(craftEntriesControllerProvider);
        expect(state.focusedEntryId, isNull);
        expect(state.failure, isNull);
      },
    );

    test(
      'account switch during long-text library routing aborts before importCraftedFromText',
      () async {
        final db = AppDatabase(executor: NativeDatabase.memory());
        addTearDown(db.close);
        final root = await Directory.systemTemp.createTemp(
          'craft_long_text_switch_',
        );
        addTearDown(() => deleteTempDir(root));

        final synthCompleter = Completer<CraftSynthesisResult>();
        final libraryRepo = TrackingCraftLibraryRepository(db);
        final auth = newMutableCraftAuth();
        final draftApi = DraftCapableCraftAiApi();
        final container = craftTestContainer(
          db,
          cacheDir: root,
          auth: auth,
          craftAiApi: draftApi,
          synthesizer: CompleterCraftSynthesizer(synthCompleter),
          libraryRepository: libraryRepo,
        );
        addTearDown(container.dispose);

        await container.read(authCtrlProvider.future);
        final ctrl = container.read(craftEntriesControllerProvider.notifier);
        final longText = List.filled(60, 'sentence').join(' ');

        await ctrl.submitText(longText);
        expect(
          container.read(craftEntriesControllerProvider).draftReview,
          isNotNull,
        );

        final future = ctrl.confirmDraftToLibrary(
          CraftDraftReviewSubmitPayload(
            editedText: longText,
            rawText: longText,
            contextNote: 'Presentation',
          ),
        );
        await pumpEventQueue();
        expect(
          container.read(craftEntriesControllerProvider).isRoutingLongText,
          isTrue,
        );

        auth.switchTo('u2');
        await pumpEventQueue();
        expect(
          container.read(craftEntriesControllerProvider).isRoutingLongText,
          isFalse,
        );

        synthCompleter.complete(
          CraftSynthesisResult(
            audioBytes: Uint8List.fromList(<int>[1, 2, 3]),
            format: 'mp3',
          ),
        );

        final mediaId = await future;
        expect(mediaId, isNull);
        expect(libraryRepo.importCalls, 0);
        expect(
          container.read(craftEntriesControllerProvider).isRoutingLongText,
          isFalse,
        );
        expect(container.read(craftEntriesControllerProvider).failure, isNull);
      },
    );

    test(
      'reviewBeforeCraft, handoff, extractCards, and contextNote re-rewrite wire through',
      () async {
        final db = AppDatabase(executor: NativeDatabase.memory());
        addTearDown(db.close);
        final root = await Directory.systemTemp.createTemp('craft_draft_ctrl_');
        addTearDown(() => deleteTempDir(root));
        final draftApi = DraftCapableCraftAiApi();
        final libraryRepo = TrackingCraftLibraryRepository(db);
        final entriesApi = RecordingUpdateCraftEntriesApi();
        final container = craftTestContainer(
          db,
          cacheDir: root,
          craftAiApi: draftApi,
          craftEntriesApi: entriesApi,
          libraryRepository: libraryRepo,
        );
        addTearDown(container.dispose);

        await container.read(authCtrlProvider.future);
        final ctrl = container.read(craftEntriesControllerProvider.notifier);

        await ctrl.toggleReviewBeforeCraft();
        expect(
          container.read(craftEntriesControllerProvider).reviewBeforeCraft,
          isTrue,
        );
        await ctrl.submitText('我想改天再聊');
        expect(draftApi.prepareCalls, 1);
        final review = container
            .read(craftEntriesControllerProvider)
            .draftReview;
        expect(review, isNotNull);

        await ctrl.confirmDraftAsCard(
          const CraftDraftReviewSubmitPayload(
            editedText: '改天再聊',
            rawText: '呃，我想改天再聊',
            contextNote: 'Casual',
          ),
        );
        expect(draftApi.lastRawSourceText, '呃，我想改天再聊');
        expect(draftApi.lastContextNote, 'Casual');
        expect(
          container.read(craftEntriesControllerProvider).draftReview,
          isNull,
        );

        await ctrl.submitText('One. Two. Three. Four.');
        final count = await ctrl.confirmDraftExtractCards(
          const CraftDraftReviewSubmitPayload(
            editedText: 'One. Two. Three. Four.',
            rawText: 'One. Two. Three. Four.',
            contextNote: 'Workplace',
          ),
        );
        expect(count, 1);
        expect(await db.craftEntryDao.getById('extracted-1'), isNotNull);

        final saved = CraftEntryModel.fromRow(
          (await db.craftEntryDao.getById('extracted-1'))!,
        );
        await ctrl.updateSourceAndReRewrite(
          saved,
          'Updated source line',
          contextNote: 'More polite',
          includeContextNote: true,
        );
        expect(entriesApi.lastBody?['contextNote'], 'More polite');
        expect(entriesApi.lastBody?['reRewrite'], isTrue);
      },
    );
  });
}
