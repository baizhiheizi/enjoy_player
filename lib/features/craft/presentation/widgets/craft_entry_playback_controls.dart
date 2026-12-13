/// Playback and record controls for a focused Craft entry card, including
/// the retry-assessment and inline Azure metrics strips below the row.
library;

import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_entry_assessment_strips.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_recording_practice_bar.dart';
import 'package:enjoy_player/features/player/presentation/widgets/player_dock_record_controls.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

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
          Row(
            children: [
              Tooltip(
                message: playTooltip ?? '',
                child: EnjoyPressable(
                  onTap: isLoadingAudio ? null : onTriggerPlay,
                  borderRadius: BorderRadius.circular(21),
                  pressedScale: 0.94,
                  semanticsLabel: playTooltip ?? l10n.play,
                  child: Container(
                    width: 42,
                    height: 42,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: t.originalSoft,
                      shape: BoxShape.circle,
                    ),
                    child: isLoadingAudio
                        ? Icon(
                            EnjoyIcons.hourglass,
                            size: 18,
                            color: t.originalInk,
                          )
                        : Icon(
                            isPlaying ? EnjoyIcons.pause : EnjoyIcons.play,
                            size: 18,
                            color: t.originalInk,
                          ),
                  ),
                ),
              ),
              SizedBox(width: t.space8),
              Tooltip(
                message: recordTooltip ?? l10n.craftMiniEchoTooltip,
                child: EnjoyPressable(
                  onTap: (isAssessingEcho || isEchoBusy)
                      ? null
                      : onToggleMiniEcho,
                  borderRadius: BorderRadius.circular(22),
                  pressedScale: 0.94,
                  semanticsLabel: recordTooltip ?? l10n.craftMiniEchoTooltip,
                  child: SizedBox(
                    width: 44,
                    height: 44,
                    child: Center(
                      child: isAssessingEcho
                          ? Icon(
                              EnjoyIcons.hourglass,
                              size: 20,
                              color: t.youInk,
                            )
                          : const DockRecordRing(
                              diskSize: 44,
                              dotShape: DockRecordDotShape.circle,
                            ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Tooltip(
                message: l10n.speed,
                child: EnjoyPressable(
                  onTap: isLoadingAudio ? null : onToggleSpeed,
                  borderRadius: BorderRadius.circular(t.radiusControl),
                  washColor: t.sunk,
                  child: Container(
                    height: 34,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    alignment: Alignment.center,
                    decoration: ShapeDecoration(
                      color: speedIsSlow ? t.originalSoft : Colors.transparent,
                      shape: RoundedSuperellipseBorder(
                        borderRadius: BorderRadius.circular(t.radiusControl),
                      ),
                    ),
                    child: Text(
                      l10n.playbackRateTimes(speedIsSlow ? '0.85' : '1.0'),
                      style: enjoyMonoStyle(
                        context,
                        size: 12.5,
                        weight: FontWeight.w600,
                        color: speedIsSlow ? t.originalInk : t.ink2,
                      ),
                    ),
                  ),
                ),
              ),
              const Spacer(),
              if (hasTake) ...[
                Tooltip(
                  message: replayTooltip ?? l10n.assessmentPlayMyRecording,
                  child: Semantics(
                    button: true,
                    label: l10n.assessmentPlayMyRecording,
                    child: EnjoyPressable(
                      onTap: onToggleTakePlayback,
                      borderRadius: BorderRadius.circular(17),
                      pressedScale: 0.94,
                      child: Container(
                        width: 34,
                        height: 34,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: t.you,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          isPlayingTake ? EnjoyIcons.stop : EnjoyIcons.play,
                          size: 13,
                          color: t.onYou,
                        ),
                      ),
                    ),
                  ),
                ),
                if (bestPronunciationScore != null) const SizedBox(width: 6),
              ],
              if (bestPronunciationScore != null)
                Tooltip(
                  message: assessmentTooltip ?? l10n.assessmentView,
                  child: EnjoyPressable(
                    onTap: () => onViewAssessment(null),
                    borderRadius: BorderRadius.circular(t.radiusFull),
                    child: Container(
                      height: 34,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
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
                          CraftScoreFourBarMeter(
                            score: bestPronunciationScore!,
                          ),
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
                )
              else if (!hasTake)
                Flexible(
                  child: Text(
                    l10n.craftTapRecordHint,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.end,
                    style: tt.labelSmall?.copyWith(color: t.ink3),
                  ),
                ),
            ],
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
            onOpenReport: () => onViewAssessment(null),
          ),
        ],
      ],
    );
  }
}
