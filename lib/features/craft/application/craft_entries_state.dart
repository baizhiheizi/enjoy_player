/// Value types for the Craft 2.0 workbench state: the offline voice catalog,
/// the Mini-Echo assessment result, and the controller state object.
library;

import 'package:azure_speech/azure_speech.dart';
import 'package:flutter/foundation.dart';

import 'package:enjoy_player/core/cache/lru_store.dart';
import 'package:enjoy_player/features/craft/domain/craft_entry.dart';
import 'package:enjoy_player/features/craft/domain/craft_failure.dart';
import 'package:enjoy_player/features/craft/domain/craft_voice.dart';
import 'package:enjoy_player/features/shadow_reading/application/recording_assessment_json.dart';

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
}

CraftMiniEchoFeedback craftMiniEchoFeedbackFromDetail({
  required String entryId,
  required CraftVariant variant,
  required AzurePronunciationAssessmentResult detail,
  String? takePath,
  String? referenceText,
}) {
  final nb = detail.primaryNBest;
  final score = (nb?.pronunciationAssessment.pronScore ?? 0).toDouble();
  final map = <String, ({double accuracy, String errorType})>{};
  for (final w in nb?.words ?? const []) {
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
    this.proUnlocked = false,
    this.streamingEntry,
    this.streamingStatus,
    this.isCapturing = false,
    this.isStartingCapture = false,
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
    this.isRoutingLongText = false,
    this.showIpa = true,
    this.failure,
    this.assessmentRequestTick = 0,
  });

  final String targetLanguage;
  final String? selectedVoiceId;
  final List<CraftVoiceSpec> voices;
  final bool proUnlocked;
  final CraftEntryModel? streamingEntry;
  final String? streamingStatus;
  final bool isCapturing;
  final bool isStartingCapture;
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
  final bool isRoutingLongText;
  final bool showIpa;
  final CraftFailure? failure;
  final int assessmentRequestTick;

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
    bool? proUnlocked,
    CraftEntryModel? streamingEntry,
    bool clearStreamingEntry = false,
    String? streamingStatus,
    bool clearStreamingStatus = false,
    bool? isCapturing,
    bool? isStartingCapture,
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
    bool? isRoutingLongText,
    bool? showIpa,
    CraftFailure? failure,
    bool clearFailure = false,
    int? assessmentRequestTick,
  }) => CraftEntriesState(
    targetLanguage: targetLanguage ?? this.targetLanguage,
    selectedVoiceId: clearSelectedVoice
        ? null
        : (selectedVoiceId ?? this.selectedVoiceId),
    voices: voices ?? this.voices,
    proUnlocked: proUnlocked ?? this.proUnlocked,
    streamingEntry: clearStreamingEntry
        ? null
        : (streamingEntry ?? this.streamingEntry),
    streamingStatus: clearStreamingStatus
        ? null
        : (streamingStatus ?? this.streamingStatus),
    isCapturing: isCapturing ?? this.isCapturing,
    isStartingCapture: isStartingCapture ?? this.isStartingCapture,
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
    isRoutingLongText: isRoutingLongText ?? this.isRoutingLongText,
    showIpa: showIpa ?? this.showIpa,
    failure: clearFailure ? null : (failure ?? this.failure),
    assessmentRequestTick: assessmentRequestTick ?? this.assessmentRequestTick,
  );
}
