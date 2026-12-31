/// In-place contiguous highlight group cards and shared note strip widgets.
library;

import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/transcript/transcript_lens_metrics.dart';
import 'package:enjoy_player/features/transcript/application/media_highlights_controller.dart';
import 'package:enjoy_player/features/transcript/presentation/transcript_line_pipeline.dart';
import 'package:enjoy_player/features/transcript/presentation/transcript_markup.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

const double _kGroupAccentWidth = 2.5;
const double _kGroupAccentInset = 10;

class HighlightStarBadge extends StatelessWidget {
  const HighlightStarBadge({this.color, this.size = 10.5, super.key});

  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final tok = EnjoyThemeTokens.of(context);
    return Icon(
      EnjoyIcons.starFill,
      size: size,
      color: color ?? tok.originalInk.withValues(alpha: 0.78),
    );
  }
}

class HighlightInfoIconButton extends StatelessWidget {
  const HighlightInfoIconButton({
    required this.expanded,
    required this.onTap,
    super.key,
  });

  final bool expanded;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tok = EnjoyThemeTokens.of(context);
    final label =
        AppLocalizations.of(context)?.highlightsNoteToggleTooltip ??
        'Expression note';
    return Tooltip(
      message: label,
      child: EnjoyPressable(
        key: const ValueKey('highlight-info-toggle'),
        onTap: onTap,
        shape: const CircleBorder(),
        pressedScale: 0.92,
        washColor: tok.originalSoft,
        selected: expanded,
        semanticsLabel: label,
        child: SizedBox(
          width: 28,
          height: 28,
          child: Center(
            child: Icon(
              expanded ? EnjoyIcons.infoFill : EnjoyIcons.info,
              size: 16,
              color: expanded ? tok.originalInk : tok.ink3,
            ),
          ),
        ),
      ),
    );
  }
}

class HighlightInfoStrip extends StatelessWidget {
  const HighlightInfoStrip({required this.segment, super.key});

  final MediaHighlightSegment segment;

  @override
  Widget build(BuildContext context) {
    final tok = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final chunk = segment.reusableChunk;
    final note = segment.note;
    if ((chunk == null || chunk.isEmpty) && (note == null || note.isEmpty)) {
      return const SizedBox.shrink();
    }
    return Container(
      key: const ValueKey('highlight-info-strip'),
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: ShapeDecoration(
        color: tok.sunk.withValues(alpha: 0.65),
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(10),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (chunk != null && chunk.isNotEmpty)
            Text(
              chunk,
              style: tt.labelMedium?.copyWith(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: tok.originalInk,
                height: 1.35,
              ),
            ),
          if (chunk != null &&
              chunk.isNotEmpty &&
              note != null &&
              note.isNotEmpty)
            const SizedBox(height: 3),
          if (note != null && note.isNotEmpty)
            Text(
              note,
              style: tt.bodySmall?.copyWith(
                fontSize: 12.5,
                color: tok.ink2,
                height: 1.4,
              ),
            ),
        ],
      ),
    );
  }
}

class TranscriptHighlightGroupCard extends StatelessWidget {
  const TranscriptHighlightGroupCard({
    required this.tiles,
    required this.segment,
    required this.groupIndex,
    required this.groupCount,
    required this.isActiveGroup,
    required this.activeCueIndex,
    required this.noteExpanded,
    required this.dimWhenInactive,
    required this.lineRecordingCounts,
    required this.onSelectGroup,
    required this.onToggleNote,
    this.useYouAccent = false,
    super.key,
  });

  final TranscriptLineTileScope tiles;
  final MediaHighlightSegment segment;
  final int groupIndex;
  final int groupCount;
  final bool isActiveGroup;
  final int activeCueIndex;
  final bool noteExpanded;
  final bool dimWhenInactive;
  final Map<int, int>? lineRecordingCounts;
  final VoidCallback onSelectGroup;
  final VoidCallback onToggleNote;
  final bool useYouAccent;

  @override
  Widget build(BuildContext context) {
    if (!isActiveGroup && !segment.isMultiLine) {
      final lineIndex = segment.startCueIndex;
      return buildTranscriptLineTile(
        scope: tiles,
        context: context,
        lineIndex: lineIndex,
        isActive: false,
        inEcho: false,
        groupedInEcho: false,
        selectable: false,
        dimWhenInactive: dimWhenInactive,
        lookupEnabled: false,
        retranslateEnabled: false,
        lensDistance: 0,
        isHighlighted: true,
        recordingCount: lineRecordingCounts?[lineIndex],
        onTapOverride: onSelectGroup,
      ).tile;
    }

    final tok = EnjoyThemeTokens.of(context);
    final metrics = TranscriptLensMetrics.of(context);
    final typography = TranscriptTypographyTokens.of(context);
    final l10n = AppLocalizations.of(context);
    final lineRadius = BorderRadius.circular(metrics.lineRadius);
    final startMs = tiles.lines[segment.startCueIndex].startMs;
    final timestampText = formatTranscriptTimestampMs(startMs);
    final voiceBarColor = useYouAccent ? tok.you : tok.original;
    final voiceInkColor = useYouAccent ? tok.youInk : tok.originalInk;
    final lineCountText = segment.isMultiLine
        ? (l10n?.highlightsGroupLineCount(segment.lineCount) ??
              '${segment.lineCount} lines')
        : null;

    if (!isActiveGroup) {
      final padding = metrics.linePadding(active: false);
      final inactiveHeader = Row(
        children: [
          HighlightStarBadge(color: tok.ink3),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              timestampText,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: typography.timestampStyle.copyWith(
                fontSize: metrics.timeFontSize,
                height: 1,
                color: tok.ink3,
              ),
            ),
          ),
          if (lineCountText != null) ...[
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                lineCountText,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: typography.timestampStyle.copyWith(
                  fontSize: 10.5,
                  height: 1,
                  color: tok.ink3.withValues(alpha: 0.8),
                ),
              ),
            ),
          ],
        ],
      );

      final groupedLines = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (
            var i = segment.startCueIndex;
            i <= segment.endCueIndex;
            i++
          ) ...[
            if (i > segment.startCueIndex) const SizedBox(height: 4),
            buildTranscriptLineTile(
              scope: tiles,
              context: context,
              lineIndex: i,
              isActive: false,
              inEcho: false,
              groupedInEcho: true,
              selectable: false,
              dimWhenInactive: dimWhenInactive,
              lookupEnabled: false,
              retranslateEnabled: false,
              lensDistance: 0,
              recordingCount: lineRecordingCounts?[i],
              onTapOverride: onSelectGroup,
            ).tile,
          ],
        ],
      );

      return EnjoyPressable(
        key: ValueKey('highlight-group-card-$groupIndex'),
        onTap: onSelectGroup,
        shape: RoundedSuperellipseBorder(borderRadius: lineRadius),
        child: Padding(
          padding: padding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              inactiveHeader,
              const SizedBox(height: 6),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsetsDirectional.only(
                        start: 4,
                        end: 10,
                      ),
                      child: SizedBox(
                        width: 1.5,
                        child: DecoratedBox(
                          key: ValueKey(
                            'highlight-group-connector-$groupIndex',
                          ),
                          decoration: BoxDecoration(
                            color: tok.originalLine.withValues(alpha: 0.65),
                            borderRadius: BorderRadius.circular(1),
                          ),
                        ),
                      ),
                    ),
                    Expanded(child: groupedLines),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    final header = Row(
      children: [
        HighlightStarBadge(color: voiceInkColor),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            timestampText,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: typography.timestampStyle.copyWith(
              fontSize: metrics.timeFontSize,
              height: 1,
              color: voiceInkColor,
            ),
          ),
        ),
        if (lineCountText != null) ...[
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              lineCountText,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: typography.timestampStyle.copyWith(
                fontSize: 10.5,
                height: 1,
                color: tok.ink3,
              ),
            ),
          ),
        ],
        const Spacer(),
        Text(
          '${groupIndex + 1} / $groupCount',
          style: enjoyMonoStyle(context, size: 11, color: tok.ink3, height: 1),
        ),
        if (segment.hasInfo) ...[
          const SizedBox(width: 2),
          HighlightInfoIconButton(expanded: noteExpanded, onTap: onToggleNote),
        ],
      ],
    );

    final activeLines = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = segment.startCueIndex; i <= segment.endCueIndex; i++) ...[
          if (i > segment.startCueIndex) const SizedBox(height: 6),
          buildTranscriptLineTile(
            scope: tiles,
            context: context,
            lineIndex: i,
            isActive: i == activeCueIndex || !segment.isMultiLine,
            inEcho: false,
            groupedInEcho: true,
            selectable: true,
            dimWhenInactive: false,
            lookupEnabled: true,
            retranslateEnabled: true,
            lensDistance: 0,
            recordingCount: lineRecordingCounts?[i],
          ).tile,
        ],
      ],
    );

    return DecoratedBox(
      key: ValueKey('highlight-group-active-$groupIndex'),
      decoration: ShapeDecoration(
        color: tok.paper,
        shadows: tok.shadowLift,
        shape: RoundedSuperellipseBorder(borderRadius: lineRadius),
      ),
      child: Stack(
        children: [
          Padding(
            padding: metrics.linePadding(active: true),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                header,
                SizedBox(height: metrics.timeAboveLineGap),
                activeLines,
                if (noteExpanded && segment.hasInfo)
                  HighlightInfoStrip(segment: segment),
              ],
            ),
          ),
          PositionedDirectional(
            start: 0,
            top: _kGroupAccentInset,
            bottom: _kGroupAccentInset,
            width: _kGroupAccentWidth,
            child: DecoratedBox(
              key: const ValueKey('transcript-active-voice-bar'),
              decoration: ShapeDecoration(
                color: voiceBarColor,
                shape: const StadiumBorder(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
