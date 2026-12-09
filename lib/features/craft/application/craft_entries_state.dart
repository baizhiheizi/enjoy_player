/// Value types for the Craft 2.0 workbench state: the offline voice catalog,
/// the Mini-Echo assessment result, and the controller state object.
library;

import 'package:flutter/foundation.dart';

import 'package:enjoy_player/features/craft/domain/craft_entry.dart';
import 'package:enjoy_player/features/craft/domain/craft_failure.dart';
import 'package:enjoy_player/features/craft/domain/craft_voice.dart';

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
  });

  final String entryId;
  final double score;
  final Map<String, ({double accuracy, String errorType})> wordScores;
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
    this.captureAmplitudeDb = -60,
    this.playingEntryId,
    this.playingSpeed = 1.0,
    this.loadingAudioEntryId,
    this.recordingEchoEntryId,
    this.assessingEchoEntryId,
    this.echoFeedbackByEntry = const {},
    this.dailyEchoIds = const [],
    this.dailyEchoIndex = 0,
    this.isRoutingLongText = false,
    this.failure,
  });

  final String targetLanguage;
  final String? selectedVoiceId;
  final List<CraftVoiceSpec> voices;
  final bool proUnlocked;
  final CraftEntryModel? streamingEntry;
  final String? streamingStatus;
  final bool isCapturing;
  final double captureAmplitudeDb;
  final String? playingEntryId;
  final double playingSpeed;
  final String? loadingAudioEntryId;
  final String? recordingEchoEntryId;
  final String? assessingEchoEntryId;
  final Map<String, CraftMiniEchoFeedback> echoFeedbackByEntry;
  final List<String> dailyEchoIds;
  final int dailyEchoIndex;
  final bool isRoutingLongText;
  final CraftFailure? failure;

  bool get isDailyEchoActive => dailyEchoIds.isNotEmpty;
  String? get currentDailyEchoId =>
      isDailyEchoActive && dailyEchoIndex < dailyEchoIds.length
      ? dailyEchoIds[dailyEchoIndex]
      : null;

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
    double? captureAmplitudeDb,
    String? playingEntryId,
    bool clearPlayingEntryId = false,
    double? playingSpeed,
    String? loadingAudioEntryId,
    bool clearLoadingAudioEntryId = false,
    String? recordingEchoEntryId,
    bool clearRecordingEchoEntryId = false,
    String? assessingEchoEntryId,
    bool clearAssessingEchoEntryId = false,
    Map<String, CraftMiniEchoFeedback>? echoFeedbackByEntry,
    List<String>? dailyEchoIds,
    int? dailyEchoIndex,
    bool? isRoutingLongText,
    CraftFailure? failure,
    bool clearFailure = false,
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
    captureAmplitudeDb: captureAmplitudeDb ?? this.captureAmplitudeDb,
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
    assessingEchoEntryId: clearAssessingEchoEntryId
        ? null
        : (assessingEchoEntryId ?? this.assessingEchoEntryId),
    echoFeedbackByEntry: echoFeedbackByEntry ?? this.echoFeedbackByEntry,
    dailyEchoIds: dailyEchoIds ?? this.dailyEchoIds,
    dailyEchoIndex: dailyEchoIndex ?? this.dailyEchoIndex,
    isRoutingLongText: isRoutingLongText ?? this.isRoutingLongText,
    failure: clearFailure ? null : (failure ?? this.failure),
  );
}
