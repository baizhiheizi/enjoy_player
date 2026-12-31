/// Echo loop lens: the loop block grows in place inside `you` corner
/// brackets, the live recording readout, and the “+ line” row below the loop
/// (the row above is the list's own slot for that line).
library;

import 'dart:async';

import 'package:enjoy_player/core/echo/echo_region_key.dart';
import 'package:enjoy_player/core/echo/echo_state.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/transcript/transcript_density.dart';
import 'package:enjoy_player/core/transcript/transcript_lens_metrics.dart';
import 'package:enjoy_player/domain/transcript_line.dart';
import 'package:enjoy_player/features/dictation/application/dictation_providers.dart';
import 'package:enjoy_player/features/dictation/domain/dictation_models.dart';
import 'package:enjoy_player/features/player/application/player_controller.dart';
import 'package:enjoy_player/features/player/application/player_interactions.dart';
import 'package:enjoy_player/features/player/domain/playback_session.dart';
import 'package:enjoy_player/features/shadow_reading/application/echo_practice_session.dart';
import 'package:enjoy_player/features/shadow_reading/presentation/shadow_reading_panel.dart';
import 'package:enjoy_player/features/transcript/application/auto_translate_display_providers.dart';
import 'package:enjoy_player/features/transcript/application/media_highlights_controller.dart';
import 'package:enjoy_player/features/transcript/application/take_assessment_notes_provider.dart';
import 'package:enjoy_player/features/transcript/application/transcript_blur_mode_provider.dart';
import 'package:enjoy_player/features/transcript/application/transcript_line_alignment.dart';
import 'package:enjoy_player/features/transcript/application/transcript_line_recording_counts_provider.dart';
import 'package:enjoy_player/features/transcript/presentation/echo_loop_brackets.dart';
import 'package:enjoy_player/features/transcript/presentation/echo_loop_recording_progress.dart';
import 'package:enjoy_player/features/transcript/presentation/transcript_echo_loop_edge_row.dart';
import 'package:enjoy_player/features/transcript/presentation/transcript_echo_region_dictation.dart';
import 'package:enjoy_player/features/transcript/presentation/transcript_echo_region_tile_builder.dart';
import 'package:enjoy_player/features/transcript/presentation/transcript_highlight_group_card.dart';
import 'package:enjoy_player/features/transcript/presentation/transcript_markup.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class EchoRegionMergedCard extends ConsumerStatefulWidget {
  const EchoRegionMergedCard({
    required this.mediaId,
    required this.lines,
    required this.echo,
    required this.activeCueIndex,
    required this.secondaryLines,
    this.secondaryMatcher,
    @visibleForTesting this.reuseUnchangedTiles = true,
    super.key,
  });

  final String mediaId;
  final List<TranscriptLine> lines;
  final EchoState echo;
  final int activeCueIndex;
  final List<TranscriptLine> secondaryLines;

  /// When null, a matcher is built from [secondaryLines].
  final TranscriptSecondaryMatcher? secondaryMatcher;

  /// Whether a rebuild may reuse a tile whose inputs are unchanged.
  @visibleForTesting
  final bool reuseUnchangedTiles;

  @override
  ConsumerState<EchoRegionMergedCard> createState() =>
      _EchoRegionMergedCardState();
}

class _EchoRegionMergedCardState extends ConsumerState<EchoRegionMergedCard> {
  final EchoRegionTileCache _tiles = EchoRegionTileCache();

  @override
  void didUpdateWidget(EchoRegionMergedCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.lines, widget.lines) ||
        oldWidget.mediaId != widget.mediaId ||
        oldWidget.reuseUnchangedTiles != widget.reuseUnchangedTiles ||
        oldWidget.echo.startLineIndex != widget.echo.startLineIndex ||
        oldWidget.echo.endLineIndex != widget.echo.endLineIndex) {
      _tiles.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    final mediaId = widget.mediaId;
    final lines = widget.lines;
    final echo = widget.echo;
    final activeCueIndex = widget.activeCueIndex;
    final secondaryLines = widget.secondaryLines;
    final tok = EnjoyThemeTokens.of(context);
    final density = transcriptDensityOf(context);
    final chrome = ref.watch(playerControllerProvider.select(playbackChromeOf));
    final recording = ref.watch(
      echoPracticeSessionProvider.select((s) => s.isRecordingActive),
    );
    final lineRecordingCounts = ref.watch(
      transcriptLineRecordingCountsProvider(mediaId),
    );

    final showShadow = echo.startTimeSeconds >= 0 && echo.endTimeSeconds >= 0;
    final blurMode = ref.watch(transcriptBlurModeProvider);
    final highlightState = ref.watch(
      mediaHighlightsCtrlProvider(mediaId).select(
        (s) => s.isFilterActive
            ? (
                segment: s.activeSegment,
                groupIndex: s.activeGroupIndex,
                groupCount: s.segments.length,
                noteExpanded: s.noteExpanded,
              )
            : null,
      ),
    );
    final highlightFilterActive = highlightState?.segment != null;
    final loopLines = echo.endLineIndex - echo.startLineIndex + 1;
    final metrics = TranscriptLensMetrics.of(context);
    final loopFontSize = metrics.loopFontSize(
      loopLines,
      mediaWidth: MediaQuery.sizeOf(context).width,
    );

    final plainText = echoReferencePlainText(lines, echo);
    final region = chrome == null || chrome.mediaId != mediaId
        ? null
        : EchoRegionKey.fromSeconds(
            targetType: chrome.dexieTargetType,
            targetId: mediaId,
            startSec: echo.startTimeSeconds,
            endSec: echo.endTimeSeconds,
            referenceText: plainText,
            language: chrome.language,
          );
    final inDictationMode = blurMode && region != null;

    var maxTakeNumber = 0;
    if (lineRecordingCounts != null) {
      for (var i = echo.startLineIndex; i <= echo.endLineIndex; i++) {
        final n = lineRecordingCounts[i];
        if (n != null && n > maxTakeNumber) maxTakeNumber = n;
      }
    }

    final List<Widget> lineWidgets;
    if (inDictationMode) {
      lineWidgets = const <Widget>[];
    } else {
      final scoredTake = region == null
          ? null
          : ref.watch(scoredRegionTakeProvider(region));
      final wavyByLine = scoredTake == null
          ? null
          : ref
                .watch(
                  takeAssessmentNotesProvider((
                    mediaId: mediaId,
                    recordingId: scoredTake.id,
                    assessmentJson: scoredTake.assessmentJson,
                  )),
                )
                ?.byLine;
      final matcher =
          widget.secondaryMatcher ??
          TranscriptSecondaryMatcher.from(secondaryLines);
      final autoTranslate = ref.watch(
        autoTranslateDisplayStateProvider(mediaId),
      );
      lineWidgets = buildEchoRegionTiles(
        ref: ref,
        context: context,
        mediaId: mediaId,
        lines: lines,
        secondaryLines: secondaryLines,
        matcher: matcher,
        echo: echo,
        activeCueIndex: activeCueIndex,
        autoTranslateActive: autoTranslate.active,
        autoTranslateSourceLanguage: autoTranslate.sourceLanguage,
        autoTranslateTargetLanguage: autoTranslate.targetLanguage,
        wavyByLine: wavyByLine,
        lineRecordingCounts: lineRecordingCounts,
        loopFontSize: loopFontSize,
        loopLineGap: metrics.loopLineGap,
        reuseUnchangedTiles: widget.reuseUnchangedTiles,
        cache: _tiles,
      );
    }

    final loopSeconds = (echo.endTimeSeconds - echo.startTimeSeconds).clamp(
      0.0,
      3600.0,
    );
    final secondsLabel = loopSeconds.toStringAsFixed(1);
    final l10n = AppLocalizations.of(context)!;
    final dictationChecked =
        blurMode &&
        region != null &&
        ref.watch(
          dictationSessionCtrlProvider(region)
              .select((s) => s.status == DictationAttemptStatus.checked),
        );

    final loopLabel = blurMode
        ? (dictationChecked
              ? l10n.playerDictationHeaderChecked
              : l10n.playerDictationHeaderListen)
        : recording
        ? l10n.echoLoopCaptionRecording(maxTakeNumber + 1)
        : loopLines > 1
        ? l10n.echoLoopCaptionLines(
            '${echo.startLineIndex + 1}–${echo.endLineIndex + 1}',
            secondsLabel,
          )
        : l10n.echoLoopCaptionLine('${echo.startLineIndex + 1}', secondsLabel);

    final section = Padding(
      padding: metrics.loopPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          _EchoLoopHeader(
            metrics: metrics,
            startMs: lines[echo.startLineIndex].startMs,
            recording: recording,
            loopLabel: loopLabel,
            highlightSegment: highlightState?.segment,
            highlightGroupIndex: highlightState?.groupIndex ?? 0,
            highlightGroupCount: highlightState?.groupCount ?? 0,
            noteExpanded: highlightState?.noteExpanded ?? false,
            onToggleNote: () => ref
                .read(mediaHighlightsCtrlProvider(mediaId).notifier)
                .toggleNoteExpanded(),
          ),
          SizedBox(height: metrics.loopLabelBottomGap),
          _EchoLoopBody(
            metrics: metrics,
            inDictationMode: inDictationMode,
            region: region,
            lines: lines,
            echo: echo,
            loopFontSize: loopFontSize,
            lineWidgets: lineWidgets,
            recording: recording,
            loopSeconds: loopSeconds,
            highlightInfoSegment:
                highlightFilterActive && (highlightState?.noteExpanded ?? false)
                ? highlightState!.segment
                : null,
          ),
        ],
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: EdgeInsetsDirectional.only(
            top: metrics.loopTopRowGap,
            bottom: 4,
            start: metrics.loopSideMargin,
            end: metrics.loopSideMargin,
          ),
          child: Stack(
            children: [
              Positioned.fill(
                child: IgnorePointer(
                  child: RepaintBoundary(
                    child: CustomPaint(
                      painter: EchoLoopBrackets(
                        color: tok.you,
                        arm: metrics.bracketArm,
                        radius: metrics.bracketRadius,
                      ),
                    ),
                  ),
                ),
              ),
              section,
            ],
          ),
        ),
        if (!recording &&
            !highlightFilterActive &&
            echo.endLineIndex + 1 < lines.length)
          EchoLoopEdgeRow(
            line: lines[echo.endLineIndex + 1],
            edge: EchoLoopEdge.below,
            canDrop: echo.endLineIndex > echo.startLineIndex,
          ),
        if (showShadow && region != null) ...[
          SizedBox(height: density.echoBottomPanelGap),
          if (blurMode)
            EchoRegionDictationAttempts(
              region: region,
              onNextLine: () => ref.read(playerInteractionsProvider).nextLine(),
              onRecordToggle: () => unawaited(
                ref
                    .read(echoPracticeSessionProvider.notifier)
                    .toggleRecording(),
              ),
            ),
          ShadowReadingPanel(
            region: region,
            echoActive: echo.active,
            showLiveProgress: true,
            takesRowInLoop: true,
            dictate: blurMode,
          ),
        ],
      ],
    );
  }
}

class _EchoLoopHeader extends StatelessWidget {
  const _EchoLoopHeader({
    required this.metrics,
    required this.startMs,
    required this.recording,
    required this.loopLabel,
    this.highlightSegment,
    this.highlightGroupIndex = 0,
    this.highlightGroupCount = 0,
    this.noteExpanded = false,
    this.onToggleNote,
  });

  final TranscriptLensMetrics metrics;
  final int startMs;
  final bool recording;
  final String loopLabel;
  final MediaHighlightSegment? highlightSegment;
  final int highlightGroupIndex;
  final int highlightGroupCount;
  final bool noteExpanded;
  final VoidCallback? onToggleNote;

  @override
  Widget build(BuildContext context) {
    final tok = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final typography = TranscriptTypographyTokens.of(context);
    final gutterStyle = typography.timestampStyle.copyWith(
      fontSize: metrics.timeFontSize,
      color: tok.youInk,
    );
    final labelStyle = tt.labelSmall?.copyWith(
      fontSize: 11,
      fontWeight: FontWeight.w600,
      letterSpacing: 11 * 0.09,
      color: tok.youInk,
    );
    final seg = highlightSegment;

    return Row(
      children: [
        if (metrics.showLoopGutter) ...[
          SizedBox(
            width: metrics.gutterWidth,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerEnd,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (seg != null) ...[
                    HighlightStarBadge(color: tok.youInk, size: 9),
                    const SizedBox(width: 2),
                  ],
                  Text(
                    formatTranscriptTimestampMs(startMs),
                    style: gutterStyle,
                    maxLines: 1,
                  ),
                ],
              ),
            ),
          ),
          SizedBox(width: metrics.gutterGap),
        ],
        Expanded(
          child: Row(
            children: [
              if (!metrics.showLoopGutter && seg != null) ...[
                HighlightStarBadge(color: tok.youInk),
                const SizedBox(width: 4),
              ],
              if (recording) ...[
                RepaintBoundary(child: EchoRecordingPulseDot(color: tok.you)),
                SizedBox(width: metrics.loopLabelGap),
              ],
              Flexible(
                child: Text(
                  loopLabel,
                  style: labelStyle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
        if (seg != null && highlightGroupCount > 0) ...[
          const SizedBox(width: 6),
          Text(
            '${highlightGroupIndex + 1} / $highlightGroupCount',
            style: enjoyMonoStyle(
              context,
              size: 11,
              color: tok.ink3,
              height: 1,
            ),
          ),
          if (seg.hasInfo && onToggleNote != null) ...[
            const SizedBox(width: 2),
            HighlightInfoIconButton(
              expanded: noteExpanded,
              onTap: onToggleNote!,
            ),
          ],
        ],
      ],
    );
  }
}

class _EchoLoopBody extends StatelessWidget {
  const _EchoLoopBody({
    required this.metrics,
    required this.inDictationMode,
    required this.region,
    required this.lines,
    required this.echo,
    required this.loopFontSize,
    required this.lineWidgets,
    required this.recording,
    required this.loopSeconds,
    this.highlightInfoSegment,
  });

  final TranscriptLensMetrics metrics;
  final bool inDictationMode;
  final EchoRegionKey? region;
  final List<TranscriptLine> lines;
  final EchoState echo;
  final double loopFontSize;
  final List<Widget> lineWidgets;
  final bool recording;
  final double loopSeconds;
  final MediaHighlightSegment? highlightInfoSegment;

  @override
  Widget build(BuildContext context) {
    final textIndent = metrics.showLoopGutter
        ? metrics.gutterWidth + metrics.gutterGap
        : 0.0;
    final activeRegion = region;
    final infoSegment = highlightInfoSegment;

    return Padding(
      padding: EdgeInsetsDirectional.only(start: textIndent),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (inDictationMode && activeRegion != null)
            EchoRegionDictationBand(
              region: activeRegion,
              lines: lines,
              echoStartLineIndex: echo.startLineIndex,
              echoEndLineIndex: echo.endLineIndex,
              loopFontSize: loopFontSize,
            )
          else
            ...lineWidgets,
          if (infoSegment != null && infoSegment.hasInfo)
            HighlightInfoStrip(segment: infoSegment),
          if (recording && loopSeconds > 0) ...[
            SizedBox(height: metrics.loopRecordingTopGap),
            RepaintBoundary(
              child: EchoLoopRecordingProgress(targetSec: loopSeconds),
            ),
          ],
        ],
      ),
    );
  }
}
