/// Unified 44px Listen-mode header bar and bottom fade scrim for
/// [TranscriptPanel].
library;

import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_segmented_control.dart';
import 'package:enjoy_player/features/transcript/application/media_highlights_controller.dart';
import 'package:enjoy_player/features/transcript/application/transcript_playback_highlight_provider.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class TranscriptListenHeaderBar extends StatelessWidget {
  const TranscriptListenHeaderBar({
    required this.mediaId,
    required this.totalLines,
    required this.highlightsOpen,
    required this.canSaveClip,
    required this.clipSelectMode,
    required this.onHighlightsOpenChanged,
    required this.onToggleClipSelectMode,
    super.key,
  });

  final String mediaId;
  final int totalLines;
  final bool highlightsOpen;
  final bool canSaveClip;
  final bool clipSelectMode;
  final ValueChanged<bool> onHighlightsOpenChanged;
  final VoidCallback onToggleClipSelectMode;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final l10n = AppLocalizations.of(context)!;
    return SizedBox(
      height: 44,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: t.space16),
        child: Row(
          children: [
            EnjoySegmentedControl<bool>(
              key: const ValueKey('transcript-highlights-segmented'),
              compact: true,
              value: highlightsOpen,
              segments: [
                EnjoySegment<bool>(
                  value: false,
                  label: l10n.highlightsBackToTranscript,
                ),
                EnjoySegment<bool>(
                  value: true,
                  label: l10n.highlightsToggleLabel,
                ),
              ],
              onChanged: onHighlightsOpenChanged,
            ),
            SizedBox(width: t.space8),
            Expanded(
              child: Align(
                alignment: AlignmentDirectional.centerEnd,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerEnd,
                  child: !highlightsOpen
                      ? _TranscriptCueCounter(
                          mediaId: mediaId,
                          totalLines: totalLines,
                        )
                      : _HighlightsBarActions(
                          mediaId: mediaId,
                          canSaveClip: canSaveClip,
                          clipSelectMode: clipSelectMode,
                          onToggleClipSelectMode: onToggleClipSelectMode,
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class TranscriptBottomFadeScrimHost extends StatelessWidget {
  const TranscriptBottomFadeScrimHost({
    required this.child,
    this.showScrim = true,
    super.key,
  });

  final Widget child;
  final bool showScrim;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final dockInset = MediaQuery.paddingOf(context).bottom;
    return Stack(
      fit: StackFit.expand,
      children: [
        child,
        if (showScrim)
          Positioned(
            left: 0,
            right: 0,
            bottom: dockInset,
            height: 20,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [t.ground.withValues(alpha: 0), t.ground],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _TranscriptCueCounter extends ConsumerWidget {
  const _TranscriptCueCounter({
    required this.mediaId,
    required this.totalLines,
  });

  final String mediaId;
  final int totalLines;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = EnjoyThemeTokens.of(context);
    final cueIndex = ref.watch(
      transcriptPlaybackHighlightProvider(mediaId).select((h) => h.cueIndex),
    );
    final current = cueIndex < 0 ? 1 : (cueIndex + 1).clamp(1, totalLines);
    return Text(
      '$current / $totalLines',
      style: enjoyMonoStyle(context, size: 12, color: t.ink3),
    );
  }
}

class _HighlightsBarActions extends ConsumerWidget {
  const _HighlightsBarActions({
    required this.mediaId,
    required this.canSaveClip,
    required this.clipSelectMode,
    required this.onToggleClipSelectMode,
  });

  final String mediaId;
  final bool canSaveClip;
  final bool clipSelectMode;
  final VoidCallback onToggleClipSelectMode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context)!;
    final state = ref.watch(mediaHighlightsCtrlProvider(mediaId));
    final ctrl = ref.read(mediaHighlightsCtrlProvider(mediaId).notifier);

    Widget chip({
      required String label,
      required VoidCallback onTap,
      bool active = false,
    }) {
      return EnjoyPressable(
        onTap: onTap,
        borderRadius: BorderRadius.circular(t.radiusSm),
        pressedScale: 0.96,
        child: Container(
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          alignment: Alignment.center,
          decoration: ShapeDecoration(
            color: active ? t.originalSoft : Colors.transparent,
            shape: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(t.radiusSm),
              side: BorderSide(
                color: active ? t.originalLine : Colors.transparent,
              ),
            ),
          ),
          child: Text(
            label,
            style: tt.labelMedium?.copyWith(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: active ? t.originalInk : t.ink2,
            ),
          ),
        ),
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (state.batchCount > 0)
          Text(
            l10n.highlightsBatchCounter(
              state.displayBatchNumber,
              state.batchCount,
            ),
            style: enjoyMonoStyle(context, size: 12, color: t.ink3),
          ),
        if (state.batchCount > 1) ...[
          SizedBox(width: t.space4),
          chip(label: l10n.highlightsNextBatch, onTap: ctrl.nextBatch),
        ],
        if (canSaveClip && state.currentBatch.isNotEmpty) ...[
          SizedBox(width: t.space4),
          chip(
            label: l10n.highlightsClipModeAction,
            active: clipSelectMode,
            onTap: onToggleClipSelectMode,
          ),
        ],
      ],
    );
  }
}
