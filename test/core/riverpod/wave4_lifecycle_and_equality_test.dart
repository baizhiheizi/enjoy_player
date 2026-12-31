import 'dart:async';

import 'package:enjoy_player/core/ids/enjoy_ids.dart';
import 'package:enjoy_player/core/riverpod/app_retry_policy.dart';
import 'package:enjoy_player/features/asr/application/asr_generation_controller.dart';
import 'package:enjoy_player/features/asr/application/asr_generation_job.dart';
import 'package:enjoy_player/features/craft/application/craft_entries_state.dart';
import 'package:enjoy_player/features/craft/domain/craft_voice.dart';
import 'package:enjoy_player/features/credits/application/credits_usage_provider.dart';
import 'package:enjoy_player/features/dictation/domain/dictation_models.dart';
import 'package:enjoy_player/features/discover/application/discover_providers.dart';
import 'package:enjoy_player/features/library/domain/media.dart';
import 'package:enjoy_player/features/library/domain/practice_resume.dart';
import 'package:enjoy_player/features/onboarding/domain/tip_progress.dart';
import 'package:enjoy_player/features/player/application/word_practice_session.dart';
import 'package:enjoy_player/features/player/domain/player_settings.dart';
import 'package:enjoy_player/features/settings/application/settings_search_query_provider.dart';
import 'package:enjoy_player/features/shadow_reading/application/shadow_take_providers.dart';
import 'package:enjoy_player/features/speech_dna/application/speech_dna_providers.dart';
import 'package:enjoy_player/features/subscription/application/store_iap_controller.dart';
import 'package:enjoy_player/features/subscription/data/store_iap_client.dart';
import 'package:enjoy_player/features/transcript/application/media_highlights_controller.dart';
import 'package:enjoy_player/features/transcript/application/transcript_fetch_controller.dart';
import 'package:enjoy_player/features/transcript/domain/transcript_fetch_status.dart';
import 'package:enjoy_player/features/vocabulary/application/vocabulary_list_controller.dart';
import 'package:enjoy_player/features/vocabulary/application/vocabulary_review_session_state.dart';
import 'package:enjoy_player/features/vocabulary/domain/vocabulary_models.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';

class _GatedStoreIapClient implements StoreIapClient {
  final StreamController<List<PurchaseDetails>> _stream =
      StreamController<List<PurchaseDetails>>.broadcast();
  final Completer<bool> isAvailableGate = Completer<bool>();
  int isAvailableCalls = 0;
  IAPError? queryError;

  @override
  Stream<List<PurchaseDetails>> get purchaseStream => _stream.stream;

  @override
  Future<bool> isAvailable() {
    isAvailableCalls++;
    return isAvailableGate.future;
  }

  @override
  Future<ProductDetailsResponse> queryProductDetails(
    Set<String> identifiers,
  ) async => ProductDetailsResponse(
    productDetails: const [],
    notFoundIDs: identifiers.toList(),
    error: queryError,
  );

  @override
  Future<bool> buySubscription({
    required ProductDetails productDetails,
    required String applicationUserName,
    GooglePlayPurchaseDetails? oldSubscription,
    ReplacementMode? replacementMode,
  }) async => true;

  @override
  Future<bool> buyConsumable({
    required ProductDetails productDetails,
    required String applicationUserName,
  }) async => true;

  @override
  Future<void> completePurchase(PurchaseDetails purchase) async {}

  @override
  Future<void> restorePurchases({String? applicationUserName}) async {}

  @override
  Future<GooglePlayPurchaseDetails?> findActiveGooglePlaySubscription({
    String? applicationUserName,
  }) async => null;

  void dispose() {
    unawaited(_stream.close());
  }
}

Media _media({String? mediaUrl}) {
  final ts = DateTime.utc(2026);
  return Media(
    id: 'm1',
    kind: MediaKind.video,
    title: 'Sample',
    sourceUri: 'file:///tmp/sample.mp4',
    durationMs: 10000,
    language: 'en',
    contentHash: 'hash',
    fileSize: 100,
    mediaUrl: mediaUrl,
    createdAt: ts,
    updatedAt: ts,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
  });

  group('extension type IDs', () {
    test('zero-cost extension types remain String-compatible', () {
      const mediaId = MediaId('m-1');
      const transcriptId = TranscriptId('t-1');
      const recordingId = RecordingId('r-1');
      const userId = UserId('u-1');
      const vocabId = VocabItemId('v-1');

      expect(mediaId, equals('m-1'));
      expect(transcriptId, equals('t-1'));
      expect(recordingId, equals('r-1'));
      expect(userId, equals('u-1'));
      expect(vocabId, equals('v-1'));
      expect(mediaId.length, 3);
    });
  });

  group('state value equality and hashCode', () {
    test('CraftEntriesState and CraftVoiceSpec compare by value', () {
      const v1 = CraftVoiceSpec(
        id: 'v1',
        label: 'Voice',
        locale: 'en-US',
        provider: 'azure',
        tier: 'default',
        gender: 'female',
        proRequired: false,
      );
      const v2 = CraftVoiceSpec(
        id: 'v1',
        label: 'Voice',
        locale: 'en-US',
        provider: 'azure',
        tier: 'default',
        gender: 'female',
        proRequired: false,
      );
      expect(v1, v2);
      expect(v1.hashCode, v2.hashCode);

      const a = CraftEntriesState(
        voices: [v1],
        dailyEchoIds: ['e1', 'e2'],
        showIpa: false,
      );
      const b = CraftEntriesState(
        voices: [v2],
        dailyEchoIds: ['e1', 'e2'],
        showIpa: false,
      );
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a, isNot(b.copyWith(showIpa: true)));
    });

    test('ReviewSessionState compares collections and history by value', () {
      final now = DateTime.utc(2026);
      final item = VocabularyItem(
        id: 'v1',
        word: 'hello',
        language: 'en',
        targetLanguage: 'zh',
        status: VocabularyStatus.learning,
        easeFactor: 2.5,
        interval: 1,
        nextReviewAt: now,
        reviewsCount: 1,
        contextsCount: 0,
        createdAt: now,
        updatedAt: now,
      );
      final a = ReviewSessionState(
        queue: [item],
        ratedStack: const ['v1'],
        history: const [ReviewHistoryEntry(itemId: 'v1', wasRated: true)],
        lookupRequests: const {(dictionary: true, id: 'v1'): null},
      );
      final b = ReviewSessionState(
        queue: [item],
        ratedStack: const ['v1'],
        history: const [ReviewHistoryEntry(itemId: 'v1', wasRated: true)],
        lookupRequests: const {(dictionary: true, id: 'v1'): null},
      );
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a, isNot(b.copyWith(flipped: true)));
    });

    test('remaining Notifier state classes compare by value', () {
      const asrA = AsrGenerationJob(
        mediaId: 'm1',
        language: 'en',
        phase: AsrGenerationPhase.recognizing,
        progress: 0.5,
      );
      const asrB = AsrGenerationJob(
        mediaId: 'm1',
        language: 'en',
        phase: AsrGenerationPhase.recognizing,
        progress: 0.5,
      );
      expect(asrA, asrB);
      expect(asrA.hashCode, asrB.hashCode);
      expect(asrA, isNot(asrB.copyWith(progress: 0.75)));

      const dictA = DictationSessionState(textDraft: 'hi');
      const dictB = DictationSessionState(textDraft: 'hi');
      expect(dictA, dictB);
      expect(dictA.hashCode, dictB.hashCode);
      expect(dictA, isNot(dictB.copyWith(textDraft: 'bye')));

      const hlA = MediaHighlightsState(
        filterEnabled: true,
        activeGroupIndex: 1,
        noteExpanded: true,
      );
      const hlB = MediaHighlightsState(
        filterEnabled: true,
        activeGroupIndex: 1,
        noteExpanded: true,
      );
      expect(hlA, hlB);
      expect(hlA.hashCode, hlB.hashCode);
      expect(hlA, isNot(hlB.copyWith(filterEnabled: false)));

      const dnaA = SpeechDnaActionState(savedCraftSentences: {'x', 'y'});
      const dnaB = SpeechDnaActionState(savedCraftSentences: {'y', 'x'});
      expect(dnaA, dnaB);
      expect(dnaA.hashCode, dnaB.hashCode);
      expect(dnaA, isNot(dnaB.copyWith(startingRound: true)));

      const wpA = WordPracticeState(chosenLineIndex: 1, chosenWordIndex: 2);
      const wpB = WordPracticeState(chosenLineIndex: 1, chosenWordIndex: 2);
      expect(wpA, wpB);
      expect(wpA.hashCode, wpB.hashCode);
      expect(wpA, isNot(wpB.copyWith(chosenWordIndex: 3)));

      const ppA = PlayerPreferences(
        volume: 0.8,
        playbackRate: 1.25,
        repeatMode: RepeatMode.segment,
        videoTranscriptSplitWidthPx: 420,
      );
      const ppB = PlayerPreferences(
        volume: 0.8,
        playbackRate: 1.25,
        repeatMode: RepeatMode.segment,
        videoTranscriptSplitWidthPx: 420,
      );
      expect(ppA, ppB);
      expect(ppA.hashCode, ppB.hashCode);
      expect(ppA, isNot(ppB.copyWith(volume: 0.9)));

      const iapA = StoreIapState(
        started: true,
        available: true,
        notice: StoreIapNotice(
          id: 1,
          kind: StoreIapNoticeKind.creditsGranted,
          creditsGranted: 500,
        ),
      );
      const iapB = StoreIapState(
        started: true,
        available: true,
        notice: StoreIapNotice(
          id: 1,
          kind: StoreIapNoticeKind.creditsGranted,
          creditsGranted: 500,
        ),
      );
      expect(iapA, iapB);
      expect(iapA.hashCode, iapB.hashCode);
      expect(iapA, isNot(iapB.copyWith(busy: true)));

      const tfA = TranscriptFetchUiState(
        status: TranscriptFetchStatus.success,
        detectedLanguage: 'en',
      );
      const tfB = TranscriptFetchUiState(
        status: TranscriptFetchStatus.success,
        detectedLanguage: 'en',
      );
      expect(tfA, tfB);
      expect(tfA.hashCode, tfB.hashCode);
      expect(tfA, isNot(tfB.copyWith(status: TranscriptFetchStatus.empty)));

      const tipA = TipProgressSnapshot(
        global: {'a': TipStatus.completed},
        emptyTranscriptByMediaId: {'m1': TipStatus.skipped},
      );
      const tipB = TipProgressSnapshot(
        global: {'a': TipStatus.completed},
        emptyTranscriptByMediaId: {'m1': TipStatus.skipped},
      );
      expect(tipA, tipB);
      expect(tipA.hashCode, tipB.hashCode);
      expect(tipA, isNot(tipB.copyWith(global: {'a': TipStatus.skipped})));
    });

    test('PracticeResume equality and hashCode include media.mediaUrl', () {
      final ts = DateTime.utc(2026);
      final a = PracticeResume(
        media: _media(mediaUrl: 'https://cdn.example/a.mp4'),
        positionMs: 1000,
        echoActive: false,
        lastActiveAt: ts,
        sessionId: 's1',
      );
      final b = PracticeResume(
        media: _media(mediaUrl: 'https://cdn.example/b.mp4'),
        positionMs: 1000,
        echoActive: false,
        lastActiveAt: ts,
        sessionId: 's1',
      );
      final c = PracticeResume(
        media: _media(mediaUrl: 'https://cdn.example/a.mp4'),
        positionMs: 1000,
        echoActive: false,
        lastActiveAt: ts,
        sessionId: 's1',
      );
      expect(a, c);
      expect(a.hashCode, c.hashCode);
      expect(a, isNot(b));
      expect(a.hashCode, isNot(b.hashCode));
    });
  });

  group('autoDispose providers', () {
    test('target family and screen-scoped providers declare autoDispose', () {
      expect(discoverChannelFeedItemsProvider('c1').isAutoDispose, isTrue);
      expect(recommendedChannelAvatarProvider('c1').isAutoDispose, isTrue);
      expect(discoverRecommendedShowAllLanguagesProvider.isAutoDispose, isTrue);
      expect(filteredRecommendedChannelsProvider.isAutoDispose, isTrue);
      expect(asrGenerationControllerProvider('m1').isAutoDispose, isTrue);
      expect(transcriptFetchCtrlProvider('m1').isAutoDispose, isTrue);
      expect(wordPracticeSessionProvider('m1').isAutoDispose, isTrue);
      expect(
        echoRegionRecordingsProvider(
          const EchoRegionRecordingsQuery(
            targetType: 'Video',
            targetId: 'm1',
            language: 'en',
            echoStartMs: 0,
            echoEndMs: 1000,
          ),
        ).isAutoDispose,
        isTrue,
      );
      expect(settingsSearchQueryProvider.isAutoDispose, isTrue);
      expect(creditsUsagePageProvider.isAutoDispose, isTrue);
      expect(vocabularyListFiltersProvider.isAutoDispose, isTrue);
    });
  });

  group('StoreIapCtrl hardening', () {
    test(
      'ensureStarted shares a single in-flight availability check',
      () async {
        debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
        final client = _GatedStoreIapClient();
        addTearDown(client.dispose);
        final container = ProviderContainer(
          retry: appProviderRetryPolicy,
          overrides: [storeIapClientProvider.overrideWithValue(client)],
        );
        addTearDown(container.dispose);

        final ctrl = container.read(storeIapCtrlProvider.notifier);
        final first = ctrl.ensureStarted();
        final second = ctrl.ensureStarted();
        await Future<void>.delayed(Duration.zero);
        expect(client.isAvailableCalls, 1);

        client.isAvailableGate.complete(true);
        await Future.wait([first, second]);
        expect(container.read(storeIapCtrlProvider).started, isTrue);
        expect(container.read(storeIapCtrlProvider).available, isTrue);
      },
    );

    test(
      'storeProducts throws StoreProductQueryException on store error',
      () async {
        debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
        final client = _GatedStoreIapClient()
          ..isAvailableGate.complete(true)
          ..queryError = IAPError(
            source: 'app_store',
            code: 'store_error',
            message: 'Store unavailable',
          );
        addTearDown(client.dispose);
        final container = ProviderContainer(
          retry: appProviderRetryPolicy,
          overrides: [storeIapClientProvider.overrideWithValue(client)],
        );
        addTearDown(container.dispose);
        final sub = container.listen(storeProductsProvider, (_, _) {});
        addTearDown(sub.close);

        await expectLater(
          container.read(storeProductsProvider.future),
          throwsA(
            isA<StoreProductQueryException>()
                .having((e) => e.code, 'code', 'store_error')
                .having((e) => e.message, 'message', 'Store unavailable'),
          ),
        );
      },
    );
  });
}
