/// Highlighted transcript cue and karaoke word index for playback position.
library;

import 'package:enjoy_player/domain/subtitle/current_transcript_word.dart';
import 'package:enjoy_player/domain/subtitle/transcript_cue_lookup.dart';
import 'package:enjoy_player/domain/transcript_line.dart';
import 'package:enjoy_player/features/player/application/display_position_provider.dart';
import 'package:enjoy_player/features/player/application/echo_mode_provider.dart';
import 'package:enjoy_player/features/player/application/karaoke_position_provider.dart';
import 'package:enjoy_player/features/transcript/application/karaoke_highlight_settings.dart';
import 'package:enjoy_player/features/transcript/application/transcript_cue_selection.dart';
import 'package:enjoy_player/features/transcript/application/transcript_display_readiness_provider.dart';
import 'package:enjoy_player/features/transcript/application/transcript_lines_provider.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'transcript_playback_highlight_provider.g.dart';

/// Echo-aware active cue index plus the karaoke word index on that cue.
typedef TranscriptPlaybackHighlight = ({int cueIndex, int? wordIndex});

/// Echo-aware active cue index driven strictly by the 400 ms display bucket.
///
/// Returns `-1` when there are no lines. Never subscribes to the 50 ms karaoke
/// position stream so non-active transcript rows stay idle on word ticks.
@riverpod
int activeCueIndex(Ref ref, String mediaId) {
  final lines =
      ref.watch(transcriptLinesForMediaProvider(mediaId)).value ??
      const <TranscriptLine>[];
  final echo = ref.watch(echoModeProvider);
  final posAsync = ref.watch(displayPositionProvider);
  final timeSec = switch (posAsync) {
    AsyncData(:final value) => value.inMilliseconds / 1000.0,
    _ => 0.0,
  };
  return lines.isEmpty
      ? -1
      : transcriptActiveIndexForEchoUi(
          echo,
          transcriptActiveIndex(lines, timeSec),
        );
}

/// Karaoke current-word index for the active cue on [mediaId].
///
/// Watches the 50 ms karaoke stream only after the karaoke setting and
/// display readiness gates pass and a valid active cue exists.
@riverpod
int? activeKaraokeWord(Ref ref, String mediaId) {
  final cueIndex = ref.watch(activeCueIndexProvider(mediaId));
  if (cueIndex < 0) return null;

  final enabled = ref.watch(karaokeHighlightSettingsProvider).value;
  if (enabled != true) return null;

  final readiness = ref.watch(
    transcriptDisplayReadinessForMediaProvider(mediaId),
  );
  if (!readiness.karaokeSwitchEnabled) return null;

  final lines =
      ref.watch(transcriptLinesForMediaProvider(mediaId)).value ??
      const <TranscriptLine>[];
  if (cueIndex >= lines.length) return null;

  final karaokePos = ref.watch(karaokePositionProvider);
  final positionMs = switch (karaokePos) {
    AsyncData(:final value) => value.inMilliseconds,
    _ => null,
  };
  if (positionMs == null) return null;
  return currentWordIndex(lines[cueIndex], positionMs);
}

/// Backwards-compatible facade combining [activeCueIndexProvider] and
/// [activeKaraokeWordProvider].
@riverpod
TranscriptPlaybackHighlight transcriptPlaybackHighlight(
  Ref ref,
  String mediaId,
) {
  final cueIndex = ref.watch(activeCueIndexProvider(mediaId));
  if (cueIndex < 0) {
    return (cueIndex: cueIndex, wordIndex: null);
  }
  final wordIndex = ref.watch(activeKaraokeWordProvider(mediaId));
  return (cueIndex: cueIndex, wordIndex: wordIndex);
}
