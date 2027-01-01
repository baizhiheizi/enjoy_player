/// Playback and record controls for a focused Craft entry card, including
/// the retry-assessment and inline Azure metrics strips below the row.
library;

import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/presentation/loading_icon.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_entry_assessment_strips.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_recording_practice_bar.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

class CraftEntryPlaybackControls extends StatelessWidget {
  const CraftEntryPlaybackControls({
    required this.isPlaying,
    required this.isLoadingAudio,
    required this.isRecordingEcho,
    required this.isAssessingEcho,
    required this.isEchoBusy,
    required this.isPlayingTake,
    required this.speedIsSlow,
    required this.hasTake,
    required this.bestPronunciationScore,
    required this.practiceCount,
    required this.hasAssessmentDetail,
    required this.assessmentAccuracy,
    required this.assessmentCompleteness,
    required this.assessmentFluency,
    required this.assessmentProsody,
    this.isWide = false,
    this.playTooltip,
    this.recordTooltip,
    this.replayTooltip,
    this.assessmentTooltip,
    required this.onTriggerPlay,
    required this.onToggleSpeed,
    required this.onToggleMiniEcho,
    this.onCancelMiniEcho,
    required this.onToggleTakePlayback,
    required this.onViewAssessment,
    super.key,
  });

  final bool isPlaying;
  final bool isLoadingAudio;
  final bool isRecordingEcho;
  final bool isAssessingEcho;
  final bool isEchoBusy;
  final bool isPlayingTake;
  final bool speedIsSlow;
  final bool hasTake;
  final double? bestPronunciationScore;
  final int practiceCount;
  final bool hasAssessmentDetail;
  final int assessmentAccuracy;
  final int assessmentCompleteness;
  final int assessmentFluency;
  final int? assessmentProsody;
  final bool isWide;
  final String? playTooltip;
  final String? recordTooltip;
  final String? replayTooltip;
  final String? assessmentTooltip;
  final VoidCallback onTriggerPlay;
  final VoidCallback onToggleSpeed;
  final VoidCallback onToggleMiniEcho;
  final VoidCallback? onCancelMiniEcho;
  final VoidCallback onToggleTakePlayback;
  final ValueChanged<int?> onViewAssessment;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context)!;
    final primarySize = isWide ? 40.0 : 44.0;
    final secondaryHeight = isWide ? 36.0 : 40.0;
    final rateText = speedIsSlow ? '0.85' : '1.0';
    final hasSecondary = hasTake || bestPronunciationScore != null;

    final primaryControls = Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: t.space8,
      runSpacing: t.space8,
      children: [
        Tooltip(
          message: playTooltip ?? l10n.play,
          child: EnjoyPressable(
            onTap: isLoadingAudio ? null : onTriggerPlay,
            shape: const CircleBorder(),
            pressedScale: 0.94,
            semanticsLabel: playTooltip ?? l10n.play,
            child: Container(
              width: primarySize,
              height: primarySize,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: t.originalSoft,
                shape: BoxShape.circle,
              ),
              child: isLoadingAudio
                  ? LoadingIcon(size: 16, color: t.originalInk)
                  : Icon(
                      isPlaying ? EnjoyIcons.pause : EnjoyIcons.play,
                      size: 18,
                      color: t.originalInk,
                    ),
            ),
          ),
        ),
        Tooltip(
          message: recordTooltip ?? l10n.craftMiniEchoTooltip,
          child: EnjoyPressable(
            key: const ValueKey('craft-shadow-record-pill'),
            onTap: (isAssessingEcho || isEchoBusy) ? null : onToggleMiniEcho,
            borderRadius: BorderRadius.circular(t.radiusFull),
            pressedScale: 0.95,
            semanticsLabel: recordTooltip ?? l10n.craftMiniEchoTooltip,
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: primarySize),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                decoration: ShapeDecoration(
                  color: t.youSoft,
                  shape: StadiumBorder(side: BorderSide(color: t.youLine)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (isAssessingEcho)
                      LoadingIcon(size: 15, color: t.youInk)
                    else
                      Icon(EnjoyIcons.mic, size: 16, color: t.youInk),
                    const SizedBox(width: 6),
                    Text(
                      l10n.craftTapRecordHint,
                      style: tt.labelMedium?.copyWith(
                        color: t.youInk,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        Tooltip(
          message: l10n.speed,
          child: EnjoyPressable(
            key: const ValueKey('craft-speed-pill'),
            onTap: isLoadingAudio ? null : onToggleSpeed,
            borderRadius: BorderRadius.circular(t.radiusFull),
            semanticsLabel: l10n.playbackRateTimes(rateText),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minWidth: 46,
                minHeight: secondaryHeight,
              ),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: ShapeDecoration(
                  color: speedIsSlow ? t.originalSoft : Colors.transparent,
                  shape: StadiumBorder(
                    side: BorderSide(
                      color: speedIsSlow ? t.originalLine : t.line,
                    ),
                  ),
                ),
                child: Center(
                  widthFactor: 1,
                  heightFactor: 1,
                  child: Text(
                    '$rateText×',
                    style: enjoyMonoStyle(
                      context,
                      size: 12.5,
                      weight: speedIsSlow ? FontWeight.w600 : FontWeight.w500,
                      color: speedIsSlow ? t.originalInk : t.ink3,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );

    final secondaryControls = Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 6,
      runSpacing: t.space8,
      children: [
        if (hasTake)
          Tooltip(
            message: replayTooltip ?? l10n.assessmentPlayMyRecording,
            child: EnjoyPressable(
              onTap: onToggleTakePlayback,
              shape: const CircleBorder(),
              pressedScale: 0.94,
              semanticsLabel: replayTooltip ?? l10n.assessmentPlayMyRecording,
              child: Container(
                width: isWide ? 36 : 44,
                height: isWide ? 36 : 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: isPlayingTake ? t.you : t.youSoft,
                  shape: BoxShape.circle,
                  border: isPlayingTake ? null : Border.all(color: t.youLine),
                ),
                child: Icon(
                  isPlayingTake ? EnjoyIcons.stop : EnjoyIcons.play,
                  size: 14,
                  color: isPlayingTake ? t.onYou : t.youInk,
                ),
              ),
            ),
          ),
        if (bestPronunciationScore != null)
          Tooltip(
            message: assessmentTooltip ?? l10n.assessmentView,
            child: EnjoyPressable(
              onTap: () => onViewAssessment(null),
              borderRadius: BorderRadius.circular(t.radiusFull),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: secondaryHeight),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: ShapeDecoration(
                    color: t.ground,
                    shape: StadiumBorder(side: BorderSide(color: t.line)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${bestPronunciationScore!.round()}',
                        style: enjoyMonoStyle(
                          context,
                          size: 13,
                          weight: FontWeight.w600,
                          color: t.ink,
                        ),
                      ),
                      const SizedBox(width: 5),
                      CraftScoreFourBarMeter(score: bestPronunciationScore!),
                      const SizedBox(width: 5),
                      Text(
                        '×$practiceCount',
                        style: enjoyMonoStyle(
                          context,
                          size: 11,
                          weight: FontWeight.w500,
                          color: t.ink3,
                        ),
                      ),
                      const SizedBox(width: 2),
                      Icon(
                        EnjoyIcons.chevronRightDirectional,
                        size: 12,
                        color: t.ink3,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (isRecordingEcho)
          CraftRecordingPracticeBar(
            onCancel: onCancelMiniEcho ?? onToggleMiniEcho,
            onStop: onToggleMiniEcho,
          )
        else
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: t.space8,
              runSpacing: t.space8,
              children: [primaryControls, if (hasSecondary) secondaryControls],
            ),
          ),
        if (hasTake &&
            !hasAssessmentDetail &&
            bestPronunciationScore == null &&
            !isRecordingEcho) ...[
          const SizedBox(height: 10),
          CraftRetryAssessmentStrip(
            isAssessing: isAssessingEcho,
            isDisabled: isAssessingEcho || isEchoBusy,
            label: l10n.assessmentRun,
            tooltip: assessmentTooltip ?? l10n.assessmentRun,
            onTap: () => onViewAssessment(null),
          ),
        ],
        if (hasAssessmentDetail && !isRecordingEcho) ...[
          const SizedBox(height: 10),
          CraftInlineAzureMetricsStrip(
            accuracy: assessmentAccuracy,
            completeness: assessmentCompleteness,
            fluency: assessmentFluency,
            prosody: assessmentProsody,
            compact: !isWide,
            onOpenReport: () => onViewAssessment(null),
          ),
        ],
      ],
    );
  }
}
