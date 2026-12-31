/// Value types for the Craft 2.0 workbench state: the offline voice catalog,
/// the Mini-Echo assessment result, and the controller state object.
library;

import 'package:azure_speech/azure_speech.dart';
import 'package:enjoy_player/core/cache/lru_store.dart';
import 'package:enjoy_player/features/craft/domain/craft_draft.dart';
import 'package:enjoy_player/features/craft/domain/craft_entry.dart';
import 'package:enjoy_player/features/craft/domain/craft_failure.dart';
import 'package:enjoy_player/features/craft/domain/craft_voice.dart';
import 'package:enjoy_player/features/shadow_reading/application/recording_assessment_json.dart';
import 'package:flutter/foundation.dart';

const List<CraftVoiceSpec> kFallbackCraftVoices = [
  CraftVoiceSpec(
    id: 'en-US-AvaMultilingualNeural',
    label: 'Ava (US · Natural)',
    locale: 'en-US',
    provider: 'azure',
    tier: 'default',
    gender: 'female',
    proRequired: false,
  ),
  CraftVoiceSpec(
    id: 'en-US-AndrewMultilingualNeural',
    label: 'Andrew (US · Warm)',
    locale: 'en-US',
    provider: 'azure',
    tier: 'default',
    gender: 'male',
    proRequired: false,
  ),
  CraftVoiceSpec(
    id: 'en-GB-SoniaNeural',
    label: 'Sonia (UK · Crisp)',
    locale: 'en-GB',
    provider: 'azure',
    tier: 'default',
    gender: 'female',
    proRequired: false,
  ),
];

@immutable
final class CraftMiniEchoFeedback {
  const CraftMiniEchoFeedback({
    required this.entryId,
    required this.score,
    required this.wordScores,
    required this.variant,
    this.detail,
    this.takePath,
    this.referenceText,
  });

  final String entryId;
  final double score;
  final Map<String, ({double accuracy, String errorType})> wordScores;
  final CraftVariant variant;
  final AzurePronunciationAssessmentResult? detail;
  final String? takePath;
  final String? referenceText;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CraftMiniEchoFeedback &&
          other.entryId == entryId &&
          other.score == score &&
          mapEquals(other.wordScores, wordScores) &&
          other.variant == variant &&
          other.detail == detail &&
          other.takePath == takePath &&
          other.referenceText == referenceText;

  @override
  int get hashCode => Object.hash(
    entryId,
    score,
    Object.hashAllUnordered(
      wordScores.entries.map((e) => Object.hash(e.key, e.value)),
    ),
    variant,
    detail,
    takePath,
    referenceText,
  );
}

CraftMiniEchoFeedback craftMiniEchoFeedbackFromDetail({
  required String entryId,
  required CraftVariant variant,
  required AzurePronunciationAssessmentResult detail,
  String? takePath,
  String? referenceText,
}) {
  final nb = detail.primaryNBest;
  final score = (nb?.pronunciationAssessment.pronScore ?? 0);
  final map = <String, ({double accuracy, String errorType})>{};
  for (final w in nb?.words ?? const <AzureWordAssessment>[]) {
    map[w.word.toLowerCase()] = (
      accuracy: w.pronunciationAssessment.accuracyScore,
      errorType: w.pronunciationAssessment.errorType,
    );
  }
  return CraftMiniEchoFeedback(
    entryId: entryId,
    score: score,
    wordScores: map,
    variant: variant,
    detail: detail,
    takePath: takePath,
    referenceText: referenceText,
  );
}

typedef _StoredFeedbackKey = ({
  String entryId,
  CraftVariant? variant,
  int rawLength,
  int rawHash,
  String? takePath,
  String referenceText,
});

final _storedFeedbackMemo =
    L1Store<_StoredFeedbackKey, ({String raw, CraftMiniEchoFeedback feedback})>(
      capacity: 128,
    );

CraftMiniEchoFeedback? craftStoredMiniEchoFeedback(CraftEntryModel entry) {
  final raw = entry.lastAssessmentJson;
  if (raw == null || raw.trim().isEmpty) return null;
  final variant = entry.lastAssessmentVariant ?? entry.activeVariant;
  final referenceText = entry.textForVariant(variant);
  final key = (
    entryId: entry.id,
    variant: entry.lastAssessmentVariant,
    rawLength: raw.length,
    rawHash: raw.hashCode,
    takePath: entry.lastTakePath,
    referenceText: referenceText,
  );
  final cached = _storedFeedbackMemo.peek(key);
  if (cached != null && cached.raw == raw) return cached.feedback;
  final detail = tryParseStoredAssessment(raw);
  if (detail == null) return null;
  final feedback = craftMiniEchoFeedbackFromDetail(
    entryId: entry.id,
    variant: variant,
    detail: detail,
    takePath: entry.lastTakePath,
    referenceText: referenceText,
  );
  _storedFeedbackMemo.put(key, (raw: raw, feedback: feedback));
  return feedback;
}

CraftMiniEchoFeedback? miniEchoFeedbackFor(
  CraftEntriesState state,
  CraftEntryModel entry,
) {
  final live = state.echoFeedbackByEntry[entry.id];
  if (live != null) {
    if (live.variant != entry.activeVariant) return null;
    final reference = live.referenceText;
    if (reference != null && reference != entry.textForVariant(live.variant)) {
      return null;
    }
    return live;
  }
  final stored = craftStoredMiniEchoFeedback(entry);
  if (stored == null) return null;
  return stored.variant == entry.activeVariant ? stored : null;
}

@immutable
final class CraftEntriesState {
  const CraftEntriesState({
    this.targetLanguage = 'en-US',
    this.selectedVoiceId,
    this.voices = kFallbackCraftVoices,
    this.isLoadingVoices = false,
    this.proUnlocked = false,
    this.capabilities = CraftVoicesCapabilities.defaults,
    this.streamingEntry,
    this.streamingStatus,
    this.isCapturing = false,
    this.isStartingCapture = false,
    this.isVoicePaused = false,
    this.isVoiceLimitReached = false,
    this.playingEntryId,
    this.playingSpeed = 1.0,
    this.loadingAudioEntryId,
    this.recordingEchoEntryId,
    this.startingEchoEntryId,
    this.assessingEchoEntryId,
    this.playingTakeEntryId,
    this.focusedEntryId,
    this.echoFeedbackByEntry = const {},
    this.dailyEchoIds = const [],
    this.dailyEchoIndex = 0,
    this.longTextPhase,
    this.isPreparingDraft = false,
    this.longAudioPhase,
    this.hasPendingLongAudio = false,
    this.draftReview,
    this.longPassageAction,
    this.showIpa = true,
    this.reviewBeforeCraft = false,
    this.failure,
    this.assessmentRequestTick = 0,
  });

  final String targetLanguage;
  final String? selectedVoiceId;
  final List<CraftVoiceSpec> voices;
  final bool isLoadingVoices;
  final bool proUnlocked;
  final CraftVoicesCapabilities capabilities;
  final CraftEntryModel? streamingEntry;
  final String? streamingStatus;
  final bool isCapturing;
  final bool isStartingCapture;
  final bool isVoicePaused;
  final bool isVoiceLimitReached;
  final String? playingEntryId;
  final double playingSpeed;
  final String? loadingAudioEntryId;
  final String? recordingEchoEntryId;
  final String? startingEchoEntryId;
  final String? assessingEchoEntryId;
  final String? playingTakeEntryId;
  final String? focusedEntryId;
  final Map<String, CraftMiniEchoFeedback> echoFeedbackByEntry;
  final List<String> dailyEchoIds;
  final int dailyEchoIndex;
  final CraftLongTextPhase? longTextPhase;
  final bool isPreparingDraft;
  final CraftLongAudioPhase? longAudioPhase;
  final bool hasPendingLongAudio;
  final CraftDraftReviewState? draftReview;
  final CraftLongPassageAction? longPassageAction;
  final bool showIpa;
  final bool reviewBeforeCraft;
  final CraftFailure? failure;
  final int assessmentRequestTick;

  bool get isRoutingLongText => longTextPhase != null;
  bool get isDailyEchoActive => dailyEchoIds.isNotEmpty;
  String? get currentDailyEchoId =>
      isDailyEchoActive && dailyEchoIndex < dailyEchoIds.length
      ? dailyEchoIds[dailyEchoIndex]
      : null;

  String? get effectiveFocusedEntryId =>
      recordingEchoEntryId ??
      startingEchoEntryId ??
      playingEntryId ??
      focusedEntryId;

  CraftVoiceSpec? get activeVoice {
    if (voices.isEmpty) return null;
    if (selectedVoiceId != null) {
      for (final v in voices) {
        if (v.id == selectedVoiceId) return v;
      }
    }
    return voices.first;
  }

  CraftEntriesState copyWith({
    String? targetLanguage,
    String? selectedVoiceId,
    bool clearSelectedVoice = false,
    List<CraftVoiceSpec>? voices,
    bool? isLoadingVoices,
    bool? proUnlocked,
    CraftVoicesCapabilities? capabilities,
    CraftEntryModel? streamingEntry,
    bool clearStreamingEntry = false,
    String? streamingStatus,
    bool clearStreamingStatus = false,
    bool? isCapturing,
    bool? isStartingCapture,
    bool? isVoicePaused,
    bool? isVoiceLimitReached,
    String? playingEntryId,
    bool clearPlayingEntryId = false,
    double? playingSpeed,
    String? loadingAudioEntryId,
    bool clearLoadingAudioEntryId = false,
    String? recordingEchoEntryId,
    bool clearRecordingEchoEntryId = false,
    String? startingEchoEntryId,
    bool clearStartingEchoEntryId = false,
    String? assessingEchoEntryId,
    bool clearAssessingEchoEntryId = false,
    String? playingTakeEntryId,
    bool clearPlayingTakeEntryId = false,
    String? focusedEntryId,
    bool clearFocusedEntryId = false,
    Map<String, CraftMiniEchoFeedback>? echoFeedbackByEntry,
    List<String>? dailyEchoIds,
    int? dailyEchoIndex,
    CraftLongTextPhase? longTextPhase,
    bool clearLongTextPhase = false,
    bool? isPreparingDraft,
    CraftLongAudioPhase? longAudioPhase,
    bool clearLongAudioPhase = false,
    bool? hasPendingLongAudio,
    CraftDraftReviewState? draftReview,
    bool clearDraftReview = false,
    CraftLongPassageAction? longPassageAction,
    bool clearLongPassageAction = false,
    bool? showIpa,
    bool? reviewBeforeCraft,
    CraftFailure? failure,
    bool clearFailure = false,
    int? assessmentRequestTick,
  }) => CraftEntriesState(
    targetLanguage: targetLanguage ?? this.targetLanguage,
    selectedVoiceId: clearSelectedVoice
        ? null
        : (selectedVoiceId ?? this.selectedVoiceId),
    voices: voices ?? this.voices,
    isLoadingVoices: isLoadingVoices ?? this.isLoadingVoices,
    proUnlocked: proUnlocked ?? this.proUnlocked,
    capabilities: capabilities ?? this.capabilities,
    streamingEntry: clearStreamingEntry
        ? null
        : (streamingEntry ?? this.streamingEntry),
    streamingStatus: clearStreamingStatus
        ? null
        : (streamingStatus ?? this.streamingStatus),
    isCapturing: isCapturing ?? this.isCapturing,
    isStartingCapture: isStartingCapture ?? this.isStartingCapture,
    isVoicePaused: isVoicePaused ?? this.isVoicePaused,
    isVoiceLimitReached: isVoiceLimitReached ?? this.isVoiceLimitReached,
    playingEntryId: clearPlayingEntryId
        ? null
        : (playingEntryId ?? this.playingEntryId),
    playingSpeed: playingSpeed ?? this.playingSpeed,
    loadingAudioEntryId: clearLoadingAudioEntryId
        ? null
        : (loadingAudioEntryId ?? this.loadingAudioEntryId),
    recordingEchoEntryId: clearRecordingEchoEntryId
        ? null
        : (recordingEchoEntryId ?? this.recordingEchoEntryId),
    startingEchoEntryId: clearStartingEchoEntryId
        ? null
        : (startingEchoEntryId ?? this.startingEchoEntryId),
    assessingEchoEntryId: clearAssessingEchoEntryId
        ? null
        : (assessingEchoEntryId ?? this.assessingEchoEntryId),
    playingTakeEntryId: clearPlayingTakeEntryId
        ? null
        : (playingTakeEntryId ?? this.playingTakeEntryId),
    focusedEntryId: clearFocusedEntryId
        ? null
        : (focusedEntryId ?? this.focusedEntryId),
    echoFeedbackByEntry: echoFeedbackByEntry ?? this.echoFeedbackByEntry,
    dailyEchoIds: dailyEchoIds ?? this.dailyEchoIds,
    dailyEchoIndex: dailyEchoIndex ?? this.dailyEchoIndex,
    longTextPhase: clearLongTextPhase
        ? null
        : (longTextPhase ?? this.longTextPhase),
    isPreparingDraft: isPreparingDraft ?? this.isPreparingDraft,
    longAudioPhase: clearLongAudioPhase
        ? null
        : (longAudioPhase ?? this.longAudioPhase),
    hasPendingLongAudio: hasPendingLongAudio ?? this.hasPendingLongAudio,
    draftReview: clearDraftReview ? null : (draftReview ?? this.draftReview),
    longPassageAction: clearLongPassageAction
        ? null
        : (longPassageAction ?? this.longPassageAction),
    showIpa: showIpa ?? this.showIpa,
    reviewBeforeCraft: reviewBeforeCraft ?? this.reviewBeforeCraft,
    failure: clearFailure ? null : (failure ?? this.failure),
    assessmentRequestTick: assessmentRequestTick ?? this.assessmentRequestTick,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CraftEntriesState &&
          other.targetLanguage == targetLanguage &&
          other.selectedVoiceId == selectedVoiceId &&
          listEquals(other.voices, voices) &&
          other.isLoadingVoices == isLoadingVoices &&
          other.proUnlocked == proUnlocked &&
          other.capabilities == capabilities &&
          other.streamingEntry == streamingEntry &&
          other.streamingStatus == streamingStatus &&
          other.isCapturing == isCapturing &&
          other.isStartingCapture == isStartingCapture &&
          other.isVoicePaused == isVoicePaused &&
          other.isVoiceLimitReached == isVoiceLimitReached &&
          other.playingEntryId == playingEntryId &&
          other.playingSpeed == playingSpeed &&
          other.loadingAudioEntryId == loadingAudioEntryId &&
          other.recordingEchoEntryId == recordingEchoEntryId &&
          other.startingEchoEntryId == startingEchoEntryId &&
          other.assessingEchoEntryId == assessingEchoEntryId &&
          other.playingTakeEntryId == playingTakeEntryId &&
          other.focusedEntryId == focusedEntryId &&
          mapEquals(other.echoFeedbackByEntry, echoFeedbackByEntry) &&
          listEquals(other.dailyEchoIds, dailyEchoIds) &&
          other.dailyEchoIndex == dailyEchoIndex &&
          other.longTextPhase == longTextPhase &&
          other.isPreparingDraft == isPreparingDraft &&
          other.longAudioPhase == longAudioPhase &&
          other.hasPendingLongAudio == hasPendingLongAudio &&
          other.draftReview == draftReview &&
          other.longPassageAction == longPassageAction &&
          other.showIpa == showIpa &&
          other.reviewBeforeCraft == reviewBeforeCraft &&
          other.failure == failure &&
          other.assessmentRequestTick == assessmentRequestTick;

  @override
  int get hashCode => Object.hashAll([
    targetLanguage,
    selectedVoiceId,
    Object.hashAll(voices),
    isLoadingVoices,
    proUnlocked,
    capabilities,
    streamingEntry,
    streamingStatus,
    isCapturing,
    isStartingCapture,
    isVoicePaused,
    isVoiceLimitReached,
    playingEntryId,
    playingSpeed,
    loadingAudioEntryId,
    recordingEchoEntryId,
    startingEchoEntryId,
    assessingEchoEntryId,
    playingTakeEntryId,
    focusedEntryId,
    Object.hashAllUnordered(
      echoFeedbackByEntry.entries.map((e) => Object.hash(e.key, e.value)),
    ),
    Object.hashAll(dailyEchoIds),
    dailyEchoIndex,
    longTextPhase,
    isPreparingDraft,
    longAudioPhase,
    hasPendingLongAudio,
    draftReview,
    longPassageAction,
    showIpa,
    reviewBeforeCraft,
    failure,
    assessmentRequestTick,
  ]);
}
