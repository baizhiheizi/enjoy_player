/// Pure domain models and helpers for Craft draft review and long passages.
library;

import 'package:enjoy_player/core/json/json_cast.dart';
import 'package:enjoy_player/features/craft/domain/craft_entry.dart';
import 'package:enjoy_player/features/craft/domain/craft_request.dart';

enum CraftSuggestedRoute { card, longLibrary }

enum CraftLongPassageAction { card, libraryScript, extractCards }

enum CraftLongAudioPhase { uploading, transcribing }

enum CraftLongTextPhase { translating, synthesizing }

final class CraftEstimatedCredits {
  const CraftEstimatedCredits({
    this.card,
    required this.libraryAudio,
    required this.extractCards,
  });

  factory CraftEstimatedCredits.fromWireJson(Map<String, dynamic>? json) {
    if (json == null) {
      return const CraftEstimatedCredits(libraryAudio: 0, extractCards: 0);
    }
    return CraftEstimatedCredits(
      card: _intOrNull(json['card']),
      libraryAudio: _intOrZero(json['libraryAudio'] ?? json['library_audio']),
      extractCards: _intOrZero(json['extractCards'] ?? json['extract_cards']),
    );
  }

  final int? card;
  final int libraryAudio;
  final int extractCards;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CraftEstimatedCredits &&
          other.card == card &&
          other.libraryAudio == libraryAudio &&
          other.extractCards == extractCards;

  @override
  int get hashCode => Object.hash(card, libraryAudio, extractCards);
}

final class CraftPreparedDraft {
  const CraftPreparedDraft({
    required this.rawText,
    required this.cleanedText,
    this.detectedLanguage,
    required this.inputMode,
    this.durationMs,
    this.ambiguityHint,
    required this.suggestedRoute,
    required this.estimatedCredits,
    this.creditsCharged,
    this.remainingToday,
  });

  factory CraftPreparedDraft.fromWireJson(Map<String, dynamic> json) {
    final rawText = (json['rawText'] ?? json['raw_text'] ?? '').toString();
    final cleanedRaw = (json['cleanedText'] ?? json['cleaned_text'])
        ?.toString();
    final cleanedText = (cleanedRaw != null && cleanedRaw.isNotEmpty)
        ? cleanedRaw
        : rawText;
    final modeRaw = (json['inputMode'] ?? json['input_mode'])?.toString();
    final routeRaw = (json['suggestedRoute'] ?? json['suggested_route'])
        ?.toString();
    final ambiguityRaw = (json['ambiguityHint'] ?? json['ambiguity_hint'])
        ?.toString();
    final ambiguityHint = ambiguityRaw != null && ambiguityRaw.trim().isNotEmpty
        ? ambiguityRaw.trim()
        : null;
    final estMap = castJsonObjectOrNull(
      json['estimatedCredits'] ?? json['estimated_credits'],
    );
    return CraftPreparedDraft(
      rawText: rawText,
      cleanedText: cleanedText,
      detectedLanguage: (json['detectedLanguage'] ?? json['detected_language'])
          ?.toString(),
      inputMode: modeRaw == 'l2_polish'
          ? CraftInputMode.l2Polish
          : CraftInputMode.nativeOrMixed,
      durationMs: _intOrNull(json['durationMs'] ?? json['duration_ms']),
      ambiguityHint: ambiguityHint,
      suggestedRoute: routeRaw == 'long_library'
          ? CraftSuggestedRoute.longLibrary
          : CraftSuggestedRoute.card,
      estimatedCredits: CraftEstimatedCredits.fromWireJson(estMap),
      creditsCharged: _intOrNull(
        json['creditsCharged'] ?? json['credits_charged'],
      ),
      remainingToday: _intOrNull(
        json['remainingToday'] ?? json['remaining_today'],
      ),
    );
  }

  final String rawText;
  final String cleanedText;
  final String? detectedLanguage;
  final CraftInputMode inputMode;
  final int? durationMs;
  final String? ambiguityHint;
  final CraftSuggestedRoute suggestedRoute;
  final CraftEstimatedCredits estimatedCredits;
  final int? creditsCharged;
  final int? remainingToday;
}

final class CraftDraftReviewState {
  const CraftDraftReviewState({
    required this.draft,
    required this.inputKind,
    this.voiceDurationMs,
    this.limitReached = false,
  });

  final CraftPreparedDraft draft;
  final CraftInputKind inputKind;
  final int? voiceDurationMs;
  final bool limitReached;
}

final class CraftDraftReviewSubmitPayload {
  const CraftDraftReviewSubmitPayload({
    required this.editedText,
    required this.rawText,
    required this.contextNote,
  });

  final String editedText;
  final String rawText;
  final String contextNote;
}

sealed class CraftLongPassageResult {
  const CraftLongPassageResult({this.creditsCharged, this.remainingToday});

  factory CraftLongPassageResult.fromWireJson(
    Map<String, dynamic> json, {
    required String fallbackMode,
    required String fallbackSourceText,
    required String fallbackTargetLanguage,
  }) {
    final mode = (json['mode'] ?? fallbackMode).toString();
    final creditsCharged = _intOrNull(
      json['creditsCharged'] ?? json['credits_charged'],
    );
    final remainingToday = _intOrNull(
      json['remainingToday'] ?? json['remaining_today'],
    );
    if (mode == 'extract_cards') {
      final rawEntries = json['entries'];
      final entries = <CraftEntryModel>[];
      if (rawEntries is List) {
        for (final item in rawEntries) {
          final map = castJsonObjectOrNull(item);
          if (map != null) entries.add(CraftEntryModel.fromWireJson(map));
        }
      }
      return CraftLongExtractCardsResult(
        entries: entries,
        creditsCharged: creditsCharged,
        remainingToday: remainingToday,
      );
    }
    return CraftLongLibraryScriptResult(
      title: (json['title'] ?? '').toString(),
      sourceText:
          (json['sourceText'] ?? json['source_text'] ?? fallbackSourceText)
              .toString(),
      translatedText: (json['translatedText'] ?? json['translated_text'] ?? '')
          .toString(),
      targetLanguage:
          (json['targetLanguage'] ??
                  json['target_language'] ??
                  fallbackTargetLanguage)
              .toString(),
      sentenceCount: _intOrZero(
        json['sentenceCount'] ?? json['sentence_count'],
      ),
      estimatedTtsCredits: _intOrZero(
        json['estimatedTtsCredits'] ?? json['estimated_tts_credits'],
      ),
      creditsCharged: creditsCharged,
      remainingToday: remainingToday,
    );
  }

  final int? creditsCharged;
  final int? remainingToday;
}

final class CraftLongLibraryScriptResult extends CraftLongPassageResult {
  const CraftLongLibraryScriptResult({
    required this.title,
    required this.sourceText,
    required this.translatedText,
    required this.targetLanguage,
    required this.sentenceCount,
    required this.estimatedTtsCredits,
    super.creditsCharged,
    super.remainingToday,
  });

  final String title;
  final String sourceText;
  final String translatedText;
  final String targetLanguage;
  final int sentenceCount;
  final int estimatedTtsCredits;
}

final class CraftLongExtractCardsResult extends CraftLongPassageResult {
  const CraftLongExtractCardsResult({
    required this.entries,
    super.creditsCharged,
    super.remainingToday,
  });

  final List<CraftEntryModel> entries;
}

final RegExp _contextChipSeparator = RegExp(r'[,，]');

/// Toggles [chip] in a comma-separated context note without exceeding [maxChars].
String toggleCraftContextChip(
  String current,
  String chip, {
  int maxChars = craftMaxContextNoteChars,
}) {
  final parts = [
    for (final part in current.split(_contextChipSeparator))
      if (part.trim().isNotEmpty) part.trim(),
  ];
  final target = chip.trim().toLowerCase();
  final existingIdx = parts.indexWhere((part) => part.toLowerCase() == target);
  if (existingIdx >= 0) {
    parts.removeAt(existingIdx);
    return parts.join(', ');
  }
  final next = [...parts, chip.trim()].join(', ');
  return next.length <= maxChars ? next : current;
}

int? _intOrNull(Object? raw) {
  if (raw is num && raw.isFinite) return raw.toInt();
  return null;
}

int _intOrZero(Object? raw) => _intOrNull(raw) ?? 0;
