/// Narrow-pane Craft input row: hold-to-talk pill plus the keyboard button.
library;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_capture_meter.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_capturing_row.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_wide_input_row.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

class CraftNarrowInputRow extends StatelessWidget {
  const CraftNarrowInputRow({
    required this.isBusy,
    required this.voiceBlocked,
    required this.showCapturingRow,
    this.isCapturing = false,
    this.isPaused = false,
    this.maxSeconds = craftCaptureLimitSeconds,
    this.asrCreditsPerMinute = 640,
    this.hasExtendedVoiceLimit = false,
    this.reviewBeforeCraft = false,
    this.getElapsedMs,
    this.onToggleReviewBeforeCraft,
    this.onPauseCapture,
    this.onResumeCapture,
    this.onUpgradeVoiceLimit,
    required this.amplitude,
    required this.isVoiceLimitReached,
    required this.onCancelCapture,
    required this.onStopCapture,
    required this.onLongPressStart,
    required this.onLongPressMoveUpdate,
    required this.onLongPressEnd,
    required this.onLongPressCancel,
    required this.onOpenTextComposer,
    super.key,
  });

  final bool isBusy;
  final bool voiceBlocked;
  final bool showCapturingRow;
  final bool isCapturing;
  final bool isPaused;
  final int maxSeconds;
  final int asrCreditsPerMinute;
  final bool hasExtendedVoiceLimit;
  final bool reviewBeforeCraft;
  final int Function()? getElapsedMs;
  final VoidCallback? onToggleReviewBeforeCraft;
  final VoidCallback? onPauseCapture;
  final VoidCallback? onResumeCapture;
  final VoidCallback? onUpgradeVoiceLimit;
  final ValueListenable<double> amplitude;
  final bool isVoiceLimitReached;
  final VoidCallback onCancelCapture;
  final VoidCallback onStopCapture;
  final GestureLongPressStartCallback onLongPressStart;
  final GestureLongPressMoveUpdateCallback onLongPressMoveUpdate;
  final GestureLongPressEndCallback onLongPressEnd;
  final GestureLongPressCancelCallback onLongPressCancel;
  final VoidCallback onOpenTextComposer;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final l10n = AppLocalizations.of(context)!;

    return Container(
      padding: EdgeInsets.fromLTRB(
        t.space12,
        t.space8,
        t.space12,
        MediaQuery.paddingOf(context).bottom + t.space12,
      ),
      decoration: BoxDecoration(
        color: t.paper,
        border: Border(top: BorderSide(color: t.line)),
      ),
      child: showCapturingRow
          ? CraftCapturingRow(
              amplitude: amplitude,
              maxSeconds: maxSeconds,
              asrCreditsPerMinute: asrCreditsPerMinute,
              hasExtendedVoiceLimit: hasExtendedVoiceLimit,
              isCapturing: isCapturing,
              isPaused: isPaused,
              isLimitReached: isVoiceLimitReached,
              getElapsedMs: getElapsedMs,
              onPause: onPauseCapture,
              onResume: onResumeCapture,
              onUpgradeVoiceLimit: onUpgradeVoiceLimit,
              onCancel: onCancelCapture,
              onStop: onStopCapture,
            )
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Semantics(
                        button: true,
                        label: l10n.craftHoldToTalk,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: voiceBlocked
                              ? null
                              : () => AppNotice.info(
                                  context,
                                  l10n.craftVoiceHoldHint,
                                ),
                          onLongPressStart: voiceBlocked
                              ? null
                              : onLongPressStart,
                          onLongPressMoveUpdate: onLongPressMoveUpdate,
                          onLongPressEnd: onLongPressEnd,
                          onLongPressCancel: onLongPressCancel,
                          child: Container(
                            height: 44,
                            alignment: Alignment.center,
                            decoration: ShapeDecoration(
                              color: t.sunk,
                              shape: RoundedSuperellipseBorder(
                                borderRadius: BorderRadius.circular(
                                  t.radiusTile,
                                ),
                                side: BorderSide(color: t.line),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  EnjoyIcons.micFill,
                                  size: 17,
                                  color: t.you,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  l10n.craftHoldToTalk,
                                  style: Theme.of(context).textTheme.labelLarge
                                      ?.copyWith(
                                        color: voiceBlocked ? t.ink3 : t.ink,
                                        fontWeight: FontWeight.w600,
                                      ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(width: t.space8),
                    Tooltip(
                      message: l10n.craftOpenTextComposer,
                      child: EnjoyPressable(
                        key: const ValueKey('craft-open-text-composer'),
                        onTap: isBusy ? null : onOpenTextComposer,
                        borderRadius: BorderRadius.circular(t.radiusTile),
                        semanticsLabel: l10n.craftOpenTextComposer,
                        child: Container(
                          width: 44,
                          height: 44,
                          alignment: Alignment.center,
                          decoration: ShapeDecoration(
                            color: t.paper,
                            shape: RoundedSuperellipseBorder(
                              borderRadius: BorderRadius.circular(t.radiusTile),
                              side: BorderSide(color: t.line),
                            ),
                          ),
                          child: Icon(
                            EnjoyIcons.keyboard,
                            size: 20,
                            color: t.ink2,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                if (onToggleReviewBeforeCraft != null) ...[
                  SizedBox(height: t.space4),
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: CraftReviewBeforeTogglePill(
                      enabled: reviewBeforeCraft,
                      onTap: onToggleReviewBeforeCraft!,
                    ),
                  ),
                ],
              ],
            ),
    );
  }
}
