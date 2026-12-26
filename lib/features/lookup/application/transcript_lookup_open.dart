/// Builds [LookupRequest] payloads for transcript selection lookup.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart'
    show AsyncData, ProviderListenable;

import 'package:enjoy_player/core/application/app_language_catalog.dart';
import 'package:enjoy_player/core/application/app_preferences_provider.dart';
import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/core/riverpod/async_value_x.dart';
import 'package:enjoy_player/data/subtitle/transcript_line.dart';
import 'package:enjoy_player/features/lookup/application/lookup_target_languages.dart';
import 'package:enjoy_player/features/lookup/application/vocabulary_context_builder.dart';
import 'package:enjoy_player/features/lookup/domain/lookup_request.dart';
import 'package:enjoy_player/features/player/application/display_position_provider.dart';
import 'package:enjoy_player/features/player/application/echo_mode_provider.dart';
import 'package:enjoy_player/features/player/application/player_controller.dart';
import 'package:enjoy_player/features/player/domain/playback_session.dart';
import 'package:enjoy_player/features/transcript/application/active_transcript_provider.dart';
import 'package:enjoy_player/features/transcript/application/all_transcripts_provider.dart';
import 'package:enjoy_player/features/transcript/domain/transcript_track.dart';
import 'package:enjoy_player/features/vocabulary/application/media_vocabulary_context_builder.dart';
import 'package:enjoy_player/features/vocabulary/domain/media_vocabulary_context.dart';
import 'package:enjoy_player/features/vocabulary/domain/vocabulary_models.dart';

typedef TranscriptLookupRead = T Function<T>(ProviderListenable<T> provider);

final _log = logNamed('Lookup');

LookupRequest buildTranscriptLookupRequest({
  required TranscriptLookupRead read,
  required String selectedText,
  required List<TranscriptLine> lines,
  required int lineIndex,
}) {
  final chrome = read(playerControllerProvider.select(playbackChromeOf));
  final prefs = read(appPreferencesCtrlProvider).valueOrNull;
  final learnTag =
      prefs?.effectiveLearningLanguage ?? kDefaultLearningLanguageTag;
  final nativeTag = prefs?.effectiveNativeLanguage;
  final echo = read(echoModeProvider);
  final posAsync = read(displayPositionProvider);
  final tSec = switch (posAsync) {
    AsyncData(:final value) => value.inMilliseconds / 1000.0,
    _ => 0.0,
  };

  final activeTrackLanguage = _resolveActiveTrackLanguage(
    read,
    chrome?.mediaId,
  );

  final sourceLang = resolveLookupSourceLanguage(
    chromeLanguage: chrome?.language,
    activeTrackLanguage: activeTrackLanguage,
  );

  final src = resolveLookupSource(sourceLang, learningTag: learnTag);
  final span = resolveVocabularyContextSpan(
    lines: lines,
    echo: echo,
    currentTimeSeconds: tSec,
    primaryLanguage: src,
    seedLineIndex: lineIndex,
  );
  MediaVocabularyContext? mediaCtx;
  final mediaId = chrome?.mediaId;
  final dexieType = chrome?.dexieTargetType;
  if (mediaId != null && dexieType != null) {
    final sourceType = switch (dexieType) {
      'Audio' => VocabularySourceType.audio,
      'Video' => VocabularySourceType.video,
      _ => null,
    };
    if (sourceType != null) {
      mediaCtx = mediaVocabularyContextFromSpan(
        span: span,
        lines: lines,
        sourceType: sourceType,
        sourceId: mediaId,
      );
    }
  }
  final request = LookupRequest(
    selectedText: selectedText,
    sourceLanguage: src,
    targetLanguage: resolveLookupTarget(
      nativeTag,
      learningTag: learnTag,
      sourceLanguage: src,
    ),
    contextualContext: span?.text,
    mediaVocabularyContext: mediaCtx,
    sourceContext: chrome == null
        ? null
        : LookupSourceContext(
            isVideo: chrome.mediaType == 'video',
            startMs: lines[lineIndex].startMs,
            lineText: plainCueText(lines[lineIndex].text),
          ),
  );
  _log.fine(
    'lookup sheet: text="$selectedText" line=$lineIndex source=$src target=${request.targetLanguage} '
    '(chrome=${chrome?.language ?? "?"} activeTrack=${activeTrackLanguage ?? "?"} '
    'learn=$learnTag native=$nativeTag)',
  );
  return request;
}

String? _resolveActiveTrackLanguage(
  TranscriptLookupRead read,
  String? mediaId,
) {
  if (mediaId == null) return null;
  final activeId = read(activeTranscriptIdProvider(mediaId)).valueOrNull;
  if (activeId == null) return null;
  final tracks =
      read(allTranscriptsForMediaProvider(mediaId)).valueOrNull ??
      const <TranscriptTrack>[];
  for (final t in tracks) {
    if (t.id == activeId) return t.language;
  }
  return null;
}

/// Returns the language string to use as the lookup sheet's source.
///
/// Precedence:
/// 1. [chromeLanguage] — the video's stored language (set by the user at
///    import time and propagated to `PlaybackChrome.language`). This is the
///    authoritative source per the lookup spec.
/// 2. [activeTrackLanguage] — the active transcript track's language, used
///    when the video's language is `und` / null / empty (common when the user
///    imported a video without picking a content language but did add a
///    transcript for it).
/// 3. `null` — caller falls back to the learning language via
///    [resolveLookupSource].
///
/// Returns the raw BCP-47 string so the caller can pass it through
/// [resolveLookupSource] with the user's [learningTag].
String? resolveLookupSourceLanguage({
  required String? chromeLanguage,
  required String? activeTrackLanguage,
}) {
  final video = chromeLanguage?.trim() ?? '';
  if (video.isNotEmpty && video != 'und') return video;
  final track = activeTrackLanguage?.trim() ?? '';
  if (track.isNotEmpty && track != 'und') return track;
  return null;
}
