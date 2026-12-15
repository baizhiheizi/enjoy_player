/// Echo loop lens: the loop block grows in place inside `you` corner
/// brackets, the live recording readout, and the “+ line” row below the loop
/// (the row above is the list's own slot for that line).
library;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:enjoy_player/features/transcript/presentation/transcript_echo_loop_edge_row.dart';

import 'package:enjoy_player/core/echo/echo_region_key.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/transcript/transcript_density.dart';
import 'package:enjoy_player/data/subtitle/transcript_line.dart';
import 'package:enjoy_player/features/player/application/echo_mode_provider.dart';
import 'package:enjoy_player/features/player/application/player_controller.dart';
import 'package:enjoy_player/features/player/application/player_interactions.dart';
import 'package:enjoy_player/features/player/domain/playback_session.dart';
import 'package:enjoy_player/features/shadow_reading/application/shadow_reading_hotkey_bus.dart';
import 'package:enjoy_player/features/shadow_reading/presentation/shadow_reading_panel.dart';
import 'package:enjoy_player/features/transcript/application/auto_translate_display_providers.dart';
import 'package:enjoy_player/features/transcript/application/transcript_line_recording_counts_provider.dart';
import 'package:enjoy_player/features/transcript/application/take_assessment_notes_provider.dart';
import 'package:enjoy_player/features/transcript/application/transcript_line_alignment.dart';
import 'package:enjoy_player/features/transcript/presentation/echo_loop_brackets.dart';
import 'package:enjoy_player/features/transcript/presentation/echo_loop_recording_progress.dart';
import 'package:enjoy_player/features/transcript/presentation/transcript_echo_region_dictation.dart';
import 'package:enjoy_player/features/transcript/presentation/transcript_echo_region_tile_builder.dart';
import 'package:enjoy_player/core/transcript/transcript_lens_metrics.dart';
import 'package:enjoy_player/features/shadow_reading/application/shadow_take_providers.dart';

import 'package:enjoy_player/features/transcript/presentation/transcript_markup.dart';
import 'package:enjoy_player/features/transcript/application/transcript_blur_mode_provider.dart';
import 'package:enjoy_player/features/dictation/application/dictation_providers.dart';
import 'package:enjoy_player/features/dictation/domain/dictation_models.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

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

  List<TranscriptLine>? _plainTextLinesRef;
  int _plainTextStart = -1;
  int _plainTextEnd = -1;
  String _cachedPlainText = '';

  EchoRegionKey? _cachedRegion;
  String? _regionTargetType;
  String? _regionMediaId;
  double _regionStartSec = -1;
  double _regionEndSec = -1;
  String? _regionLanguage;
  String? _regionPlainText;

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

  String _resolvePlainText(List<TranscriptLine> lines, EchoState echo) {
    if (!identical(_plainTextLinesRef, lines) ||
        _plainTextStart != echo.startLineIndex ||
        _plainTextEnd != echo.endLineIndex) {
      _plainTextLinesRef = lines;
      _plainTextStart = echo.startLineIndex;
      _plainTextEnd = echo.endLineIndex;
      _cachedPlainText = echoReferencePlainText(lines, echo);
    }
    return _cachedPlainText;
  }

  EchoRegionKey _resolveRegion({
    required String targetType,
    required String mediaId,
    required EchoState echo,
    required String plainText,
    required String language,
  }) {
    final existing = _cachedRegion;
    if (existing != null &&
        _regionTargetType == targetType &&
        _regionMediaId == mediaId &&
        _regionStartSec == echo.startTimeSeconds &&
        _regionEndSec == echo.endTimeSeconds &&
        _regionLanguage == language &&
        identical(_regionPlainText, plainText)) {
      return existing;
    }
    final next = EchoRegionKey.fromSeconds(
      targetType: targetType,
      targetId: mediaId,
      startSec: echo.startTimeSeconds,
      endSec: echo.endTimeSeconds,
      referenceText: plainText,
      language: language,
    );
    _cachedRegion = next;
    _regionTargetType = targetType;
    _regionMediaId = mediaId;
    _regionStartSec = echo.startTimeSeconds;
    _regionEndSec = echo.endTimeSeconds;
    _regionLanguage = language;
    _regionPlainText = plainText;
    return next;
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
      shadowReadingHotkeyBusProvider.select((s) => s.isRecordingActive),
    );
    final matcher =
        widget.secondaryMatcher ??
        TranscriptSecondaryMatcher.from(secondaryLines);
    final lineRecordingCounts = ref.watch(
      transcriptLineRecordingCountsProvider(mediaId),
    );
    final autoTranslate = ref.watch(autoTranslateDisplayStateProvider(mediaId));
    final autoTranslateActive = autoTranslate.active;

    final showShadow = echo.startTimeSeconds >= 0 && echo.endTimeSeconds >= 0;
    final blurMode = ref.watch(transcriptBlurModeProvider);
    final loopLines = echo.endLineIndex - echo.startLineIndex + 1;
    final metrics = TranscriptLensMetrics.of(context);
    final loopFontSize = metrics.loopFontSize(
      loopLines,
      mediaWidth: MediaQuery.sizeOf(context).width,
    );

    final plainText = _resolvePlainText(lines, echo);
    final region = _resolveRegion(
      targetType: chrome?.dexieTargetType ?? 'Audio',
      mediaId: mediaId,
      echo: echo,
      plainText: plainText,
      language: chrome?.language ?? 'en',
    );
    final scoredTake = ref
        .watch(
          echoRegionRecordingsOnceProvider(
            EchoRegionRecordingsQuery.of(region),
          ),
        )
        .value
        ?.where((r) => r.assessmentJson?.trim().isNotEmpty == true)
        .firstOrNull;
    final wavyByLine = scoredTake == null
        ? null
        : ref
              .watch(
                takeAssessmentNotesProvider((
                  mediaId: mediaId,
                  recordingId: scoredTake.id,
                  assessmentJson: scoredTake.assessmentJson!,
                )),
              )
              ?.byLine;

    var maxTakeNumber = 0;
    if (lineRecordingCounts != null) {
      for (var i = echo.startLineIndex; i <= echo.endLineIndex; i++) {
        final n = lineRecordingCounts[i];
        if (n != null && n > maxTakeNumber) maxTakeNumber = n;
      }
    }

    final lineWidgets = buildEchoRegionTiles(
      ref: ref,
      context: context,
      mediaId: mediaId,
      lines: lines,
      secondaryLines: secondaryLines,
      matcher: matcher,
      echo: echo,
      activeCueIndex: activeCueIndex,
      autoTranslateActive: autoTranslateActive,
      autoTranslateSourceLanguage: autoTranslate.sourceLanguage,
      autoTranslateTargetLanguage: autoTranslate.targetLanguage,
      wavyByLine: wavyByLine,
      lineRecordingCounts: lineRecordingCounts,
      loopFontSize: loopFontSize,
      loopLineGap: metrics.loopLineGap,
      reuseUnchangedTiles: widget.reuseUnchangedTiles,
      cache: _tiles,
    );

    final loopSeconds = (echo.endTimeSeconds - echo.startTimeSeconds).clamp(
      0.0,
      3600.0,
    );
    final secondsLabel = loopSeconds.toStringAsFixed(1);
    final l10n = AppLocalizations.of(context)!;
    final dictationChecked =
        blurMode &&
        ref.watch(
          echoRegionSessionCtrl(
            region,
          ).select((s) => s.status == DictationAttemptStatus.checked),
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
    final textIndent = metrics.showLoopGutter
        ? metrics.gutterWidth + metrics.gutterGap
        : 0.0;

    final section = Padding(
      padding: metrics.loopPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              if (metrics.showLoopGutter) ...[
                SizedBox(
                  width: metrics.gutterWidth,
                  child: Text(
                    formatTranscriptTimestampMs(
                      lines[echo.startLineIndex].startMs,
                    ),
                    style: gutterStyle,
                    textAlign: TextAlign.end,
                  ),
                ),
                SizedBox(width: metrics.gutterGap),
              ],
              Expanded(
                child: Row(
                  children: [
                    if (recording) ...[
                      RepaintBoundary(
                        child: EchoRecordingPulseDot(color: tok.you),
                      ),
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
            ],
          ),
          SizedBox(height: metrics.loopLabelBottomGap),
          Padding(
            padding: EdgeInsetsDirectional.only(start: textIndent),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (blurMode)
                  EchoRegionDictationBand(
                    region: region,
                    lines: lines,
                    echoStartLineIndex: echo.startLineIndex,
                    echoEndLineIndex: echo.endLineIndex,
                    loopFontSize: loopFontSize,
                  )
                else
                  ...lineWidgets,
                if (recording && loopSeconds > 0) ...[
                  SizedBox(height: metrics.loopRecordingTopGap),
                  RepaintBoundary(
                    child: EchoLoopRecordingProgress(targetSec: loopSeconds),
                  ),
                ],
              ],
            ),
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
        if (!recording && echo.endLineIndex + 1 < lines.length)
          EchoLoopEdgeRow(
            line: lines[echo.endLineIndex + 1],
            edge: EchoLoopEdge.below,
            canDrop: echo.endLineIndex > echo.startLineIndex,
          ),
        if (showShadow) ...[
          SizedBox(height: density.echoBottomPanelGap),
          if (blurMode)
            EchoRegionDictationAttempts(
              region: region,
              onNextLine: () => ref.read(playerInteractionsProvider).nextLine(),
            ),
          ShadowReadingPanel(
            mediaId: mediaId,
            targetType: region.targetType,
            language: region.language,
            startSec: echo.startTimeSeconds,
            endSec: echo.endTimeSeconds,
            referenceText: region.referenceText,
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
