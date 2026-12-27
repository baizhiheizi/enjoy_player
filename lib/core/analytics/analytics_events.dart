/// Event catalog constants for product analytics (ADR-0086).
///
/// 1:1 with docs/features/analytics.md § Event catalog
/// — a unit test asserts the pairing. Event names follow the vendor
/// recommendation (`object_verb`, snake_case); property keys and values are a
/// closed vocabulary so payloads are structurally incapable of carrying
/// user-generated content (spec FR-004).
library;

import 'dart:math';

/// The only sanctioned failure vocabulary for journey failure events.
/// Never server payloads or message text — `AppFailure` variants map here
/// via [analyticsFailureReasonFromAppFailure]; `cancelled` is used
/// explicitly at call sites where the user (or a superseding pass) aborts.
enum AnalyticsFailureReason {
  network,
  credits,
  auth,
  server,
  local,
  cancelled,
  timeout,
  unknown,
}

/// Event names, property keys, and per-event property builders.
abstract final class AnalyticsEvents {
  static const String practiceSessionStarted = 'practice_session_started';
  static const String practiceSessionCompleted = 'practice_session_completed';
  static const String transcriptGenerationRequested =
      'transcript_generation_requested';
  static const String transcriptGenerationCompleted =
      'transcript_generation_completed';
  static const String transcriptGenerationFailed =
      'transcript_generation_failed';
  static const String dictionaryLookupPerformed = 'dictionary_lookup_performed';
  static const String translationRequested = 'translation_requested';
  static const String craftProjectCreated = 'craft_project_created';
  static const String craftPracticeCompleted = 'craft_practice_completed';
  static const String vocabularyReviewCompleted = 'vocabulary_review_completed';
  static const String subscriptionPurchaseStarted =
      'subscription_purchase_started';
  static const String subscriptionPurchaseCompleted =
      'subscription_purchase_completed';
  static const String creditsPackagePurchased = 'credits_package_purchased';
  static const String onboardingEntrySelected = 'onboarding_entry_selected';
  static const String todayFiveMinExposed = 'today_five_min_exposed';
  static const String todayFiveMinStarted = 'today_five_min_started';
  static const String todayFiveMinCompleted = 'today_five_min_completed';
  static const String todayFiveMinBlindRecallHintUsed =
      'today_five_min_blind_recall_hint_used';
  static const String todayFiveMinBlindRecallRevealed =
      'today_five_min_blind_recall_revealed';
  static const String todayFiveMinBlindRecallCompleted =
      'today_five_min_blind_recall_completed';

  /// All journey event names (the catalog — used by the sync test).
  static const List<String> all = [
    practiceSessionStarted,
    practiceSessionCompleted,
    transcriptGenerationRequested,
    transcriptGenerationCompleted,
    transcriptGenerationFailed,
    dictionaryLookupPerformed,
    translationRequested,
    craftProjectCreated,
    craftPracticeCompleted,
    vocabularyReviewCompleted,
    subscriptionPurchaseStarted,
    subscriptionPurchaseCompleted,
    creditsPackagePurchased,
    onboardingEntrySelected,
    todayFiveMinExposed,
    todayFiveMinStarted,
    todayFiveMinCompleted,
    todayFiveMinBlindRecallHintUsed,
    todayFiveMinBlindRecallRevealed,
    todayFiveMinBlindRecallCompleted,
  ];

  static const String propSurface = 'surface';
  static const String propItemCount = 'item_count';
  static const String propDurationSeconds = 'duration_seconds';
  static const String propDurationMs = 'duration_ms';
  static const String propFirstCueReadyMs = 'first_cue_ready_ms';
  static const String propTaskId = 'task_id';
  static const String propItemsCompleted = 'items_completed';
  static const String propSource = 'source';
  static const String propMediaKind = 'media_kind';
  static const String propReason = 'reason';
  static const String propCacheHit = 'cache_hit';
  static const String propKind = 'kind';
  static const String propMode = 'mode';
  static const String propEntryPath = 'entry_path';
  static const String propReviewedCount = 'reviewed_count';
  static const String propCorrectCount = 'correct_count';
  static const String propTier = 'tier';
  static const String propPackageId = 'package_id';
  static const String propSourceKind = 'source_kind';
  static const String propMethod = 'method';
  static const String propOutcome = 'outcome';
  static const String propUsedHint = 'used_hint';
  static const String propRecorded = 'recorded';

  static const String surfaceShadowReading = 'shadow_reading';
  static const String surfaceWordPractice = 'word_practice';
  static const String surfaceFlashcard = 'flashcard';

  static const String sourceAsr = 'asr';
  static const String sourceYoutube = 'youtube';
  static const String sourceLocalFile = 'local_file';
  static const String sourceSubtitleImport = 'subtitle_import';
  static const String sourceCloudFetch = 'cloud_fetch';
  static const String sourceSelection = 'selection';
  static const String sourceManual = 'manual';

  static const String sourceKindCraftEntry = 'craft_entry';
  static const String sourceKindVocabularyContext = 'vocabulary_context';

  static const String revealMethodRecord = 'record';
  static const String revealMethodPeek = 'peek';

  static const String blindRecallOutcomeRemembered = 'remembered';
  static const String blindRecallOutcomeRetry = 'retry';

  static const String entryPathSample = 'sample';
  static const String entryPathCraft = 'craft';
  static const String entryPathOwnMedia = 'own_media';

  static const String kindStandard = 'standard';
  static const String kindContextual = 'contextual';

  static const String modeFromText = 'from_text';
  static const String modeCapture = 'capture';
  static const String modeImport = 'import';
  static const String modeSpeaking = 'speaking';
  static const String modeListenOnly = 'listen_only';

  static const String propDisplayLocale = 'display_locale';
  static const String propLearningLanguage = 'learning_language';
  static const String propDistributionChannel = 'distribution_channel';

  /// Every allowlisted property key — the full closed vocabulary. The
  /// vendor-side beforeSend guard drops events carrying anything else
  /// (structural FR-004 enforcement), and the catalog sync test asserts
  /// every builder stays inside this set.
  static const List<String> propertyKeys = [
    propSurface,
    propItemCount,
    propDurationSeconds,
    propDurationMs,
    propFirstCueReadyMs,
    propTaskId,
    propItemsCompleted,
    propSource,
    propMediaKind,
    propReason,
    propCacheHit,
    propKind,
    propMode,
    propEntryPath,
    propReviewedCount,
    propCorrectCount,
    propTier,
    propPackageId,
    propSourceKind,
    propMethod,
    propOutcome,
    propUsedHint,
    propRecorded,
    propDisplayLocale,
    propLearningLanguage,
    propDistributionChannel,
  ];

  static final Random _random = Random.secure();

  /// Generates an opaque UUID v4 correlation identifier for task lifecycles.
  static String newTaskId() {
    final bytes = List<int>.generate(16, (_) => _random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    String hex(int value) => value.toRadixString(16).padLeft(2, '0');
    final buffer = StringBuffer();
    for (var i = 0; i < bytes.length; i++) {
      if (i == 4 || i == 6 || i == 8 || i == 10) buffer.write('-');
      buffer.write(hex(bytes[i]));
    }
    return buffer.toString();
  }

  static Map<String, Object> practiceStarted({
    required String surface,
    required int itemCount,
  }) => {propSurface: surface, propItemCount: itemCount};

  static Map<String, Object> practiceCompleted({
    required String surface,
    required int durationSeconds,
    required int itemsCompleted,
  }) => {
    propSurface: surface,
    propDurationSeconds: durationSeconds,
    propItemsCompleted: itemsCompleted,
  };

  static Map<String, Object> transcriptRequested({
    required String source,
    String? mediaKind,
    String? taskId,
  }) => {
    propSource: source,
    if (mediaKind != null) propMediaKind: mediaKind,
    if (taskId != null) propTaskId: taskId,
  };

  static Map<String, Object> transcriptCompleted({
    required String source,
    required int durationSeconds,
    String? taskId,
    int? durationMs,
    int? firstCueReadyMs,
  }) => {
    propSource: source,
    propDurationSeconds: durationSeconds,
    if (taskId != null) propTaskId: taskId,
    if (durationMs != null) propDurationMs: durationMs,
    if (firstCueReadyMs != null) propFirstCueReadyMs: firstCueReadyMs,
  };

  static Map<String, Object> transcriptFailed({
    required String source,
    required AnalyticsFailureReason reason,
    String? taskId,
    int? durationMs,
  }) => {
    propSource: source,
    propReason: reason.name,
    if (taskId != null) propTaskId: taskId,
    if (durationMs != null) propDurationMs: durationMs,
  };

  static Map<String, Object> lookupPerformed({
    required String source,
    required bool cacheHit,
  }) => {propSource: source, propCacheHit: cacheHit};

  static Map<String, Object> translationRequestedProps({
    required String kind,
    required bool cacheHit,
  }) => {propKind: kind, propCacheHit: cacheHit};

  static Map<String, Object> craftCreated({required String mode}) => {
    propMode: mode,
  };

  static Map<String, Object> craftCompleted({required int durationSeconds}) => {
    propDurationSeconds: durationSeconds,
  };

  static Map<String, Object> vocabularyReview({
    required int reviewedCount,
    required int correctCount,
  }) => {propReviewedCount: reviewedCount, propCorrectCount: correctCount};

  static Map<String, Object> purchaseStarted({required String tier}) => {
    propTier: tier,
  };

  static Map<String, Object> purchaseCompleted({required String tier}) => {
    propTier: tier,
  };

  static Map<String, Object> creditsPurchased({required String packageId}) => {
    propPackageId: packageId,
  };

  static Map<String, Object> onboardingEntry({required String entryPath}) => {
    propEntryPath: entryPath,
  };

  static Map<String, Object> todayFiveMinExposedProps({int? itemCount}) => {
    if (itemCount != null) propItemCount: itemCount,
  };

  static Map<String, Object> todayFiveMinStartedProps({
    required int itemCount,
    required String mode,
  }) => {propItemCount: itemCount, propMode: mode};

  static Map<String, Object> todayFiveMinCompletedProps({
    required int durationSeconds,
    required int itemsCompleted,
    required String mode,
  }) => {
    propDurationSeconds: durationSeconds,
    propItemsCompleted: itemsCompleted,
    propMode: mode,
  };

  static Map<String, Object> todayFiveMinBlindRecallHintUsedProps({
    required String sourceKind,
  }) => {propSourceKind: sourceKind};

  static Map<String, Object> todayFiveMinBlindRecallRevealedProps({
    required String sourceKind,
    required String method,
    required bool usedHint,
  }) => {
    propSourceKind: sourceKind,
    propMethod: method,
    propUsedHint: usedHint,
  };

  static Map<String, Object> todayFiveMinBlindRecallCompletedProps({
    required String sourceKind,
    required String outcome,
    required bool usedHint,
    required bool recorded,
  }) => {
    propSourceKind: sourceKind,
    propOutcome: outcome,
    propUsedHint: usedHint,
    propRecorded: recorded,
  };
}
