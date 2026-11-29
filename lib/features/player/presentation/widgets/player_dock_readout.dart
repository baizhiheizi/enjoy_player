/// Dock readout primitives for the Duet player dock (ADR-0093).
library;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/window/desktop_window.dart';
import 'package:enjoy_player/features/player/application/echo_mode_provider.dart';
import 'package:enjoy_player/features/player/application/player_lens_provider.dart';
import 'package:enjoy_player/features/player/domain/player_lens.dart';
import 'package:enjoy_player/features/shadow_reading/presentation/widgets/recording_elapsed_ticker.dart';
import 'package:enjoy_player/features/transcript/application/transcript_line_recording_counts_provider.dart';
import 'package:enjoy_player/features/transcript/application/transcript_lines_provider.dart';
import 'package:enjoy_player/features/transcript/application/transcript_playback_highlight_provider.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

/// The dock's left readout: where you are (line, loop, dictation) over a
/// one-line hint (practised lines, loop length, recording progress, peek).
class DockReadout extends ConsumerWidget {
  const DockReadout({
    required this.mediaId,
    required this.recording,
    this.showHint = true,
    super.key,
  });

  final String mediaId;

  /// Watched once by the dock and passed down, so the controls row and this
  /// readout can never disagree about whether a take is being recorded.
  final bool recording;
  final bool showHint;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = EnjoyThemeTokens.of(context);
    final l10n = AppLocalizations.of(context)!;
    final tt = Theme.of(context).textTheme;
    final total = ref.watch(
      transcriptLinesForMediaProvider(mediaId).select((a) => a.value?.length),
    );
    final lens = ref.watch(playerLensProvider);
    final hasLines = total != null && total > 0;
    if (!hasLines) return const SizedBox.shrink();
    final cue = ref.watch(
      transcriptPlaybackHighlightProvider(mediaId).select((h) => h.cueIndex),
    );
    final line = cue >= 0 ? cue + 1 : 1;

    final String meta;
    Widget? hint;
    switch (lens) {
      case PlayerLens.echo:
        final echo = ref.watch(echoModeProvider);
        final loopSeconds = (echo.endTimeSeconds - echo.startTimeSeconds).clamp(
          0.0,
          double.infinity,
        );
        meta = echo.endLineIndex > echo.startLineIndex
            ? l10n.playerDockLoopingLines(
                echo.startLineIndex + 1,
                echo.endLineIndex + 1,
              )
            : l10n.playerDockLoopingLine(echo.startLineIndex + 1);
        hint = recording
            ? const DockRecordingProgress()
            : Text(l10n.playerDockLoopHint(loopSeconds.toStringAsFixed(1)));
      case PlayerLens.dictate:
        meta = l10n.playerDockDictatingLine(line);
        hint = Text(
          isDesktop ? l10n.playerDockDictateHover : l10n.playerDockDictateHold,
        );
      case PlayerLens.listen:
        meta = l10n.playerDockLinePosition(line, total);
        final practised =
            (ref.watch(transcriptLineRecordingCountsProvider(mediaId)) ??
                    const <int, int>{})
                .values
                .where((count) => count > 0)
                .length;
        hint = Text(l10n.playerDockPractisedLines(practised));
    }

    return Column(
      key: const ValueKey('dock-readout'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          meta,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: tt.labelLarge?.copyWith(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
            color: t.ink,
          ),
        ),
        if (showHint) ...[
          const SizedBox(height: 4),
          DefaultTextStyle.merge(
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: tt.bodySmall?.copyWith(fontSize: 12.5, color: t.ink3),
            child: hint,
          ),
        ],
      ],
    );
  }
}

/// `Recording · 2.4s of 4.2s`, counted from when the take started.
class DockRecordingProgress extends ConsumerStatefulWidget {
  const DockRecordingProgress({super.key});

  @override
  ConsumerState<DockRecordingProgress> createState() =>
      _DockRecordingProgressState();
}

class _DockRecordingProgressState extends ConsumerState<DockRecordingProgress>
    with
        TickerProviderStateMixin,
        RecordingElapsedTicker<DockRecordingProgress> {
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final echo = ref.watch(echoModeProvider);
    final target = (echo.endTimeSeconds - echo.startTimeSeconds).clamp(
      0.0,
      double.infinity,
    );
    return ValueListenableBuilder<int>(
      valueListenable: elapsedTenths,
      builder: (context, tenths, _) {
        if (target <= 0) {
          return Text((tenths / 10).toStringAsFixed(1));
        }
        final elapsed = (tenths / 10).clamp(0.0, target);
        return Text(
          l10n.playerDockRecordingProgress(
            elapsed.toStringAsFixed(1),
            target.toStringAsFixed(1),
          ),
        );
      },
    );
  }
}
