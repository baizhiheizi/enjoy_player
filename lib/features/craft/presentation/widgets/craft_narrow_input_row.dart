/// Narrow-pane Craft input row: hold-to-talk pill plus the keyboard button.
library;

import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_capture_meter.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_capturing_row.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

class CraftNarrowInputRow extends StatefulWidget {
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
  State<CraftNarrowInputRow> createState() => _CraftNarrowInputRowState();
}

class _CraftNarrowInputRowState extends State<CraftNarrowInputRow> {
  bool _holdPressed = false;

  void _setPressed(bool value) {
    if (_holdPressed == value) return;
    setState(() => _holdPressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final l10n = AppLocalizations.of(context)!;
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return Container(
      padding: EdgeInsets.fromLTRB(
        t.space12,
        t.space8,
        t.space12,
        bottomInset + t.space8,
      ),
      decoration: BoxDecoration(
        color: t.paper,
        border: Border(top: BorderSide(color: t.line)),
      ),
      child: widget.showCapturingRow
          ? CraftCapturingRow(
              amplitude: widget.amplitude,
              maxSeconds: widget.maxSeconds,
              asrCreditsPerMinute: widget.asrCreditsPerMinute,
              hasExtendedVoiceLimit: widget.hasExtendedVoiceLimit,
              isCapturing: widget.isCapturing,
              isPaused: widget.isPaused,
              isLimitReached: widget.isVoiceLimitReached,
              getElapsedMs: widget.getElapsedMs,
              onPause: widget.onPauseCapture,
              onResume: widget.onResumeCapture,
              onUpgradeVoiceLimit: widget.onUpgradeVoiceLimit,
              onCancel: widget.onCancelCapture,
              onStop: widget.onStopCapture,
            )
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (widget.reviewBeforeCraft &&
                    widget.onToggleReviewBeforeCraft != null) ...[
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Semantics(
                      button: true,
                      toggled: true,
                      label: l10n.craftReviewBeforeTranslatingToggle,
                      child: EnjoyPressable(
                        key: const ValueKey('craft-review-active-chip'),
                        onTap: widget.onToggleReviewBeforeCraft,
                        borderRadius: BorderRadius.circular(t.radiusFull),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: ShapeDecoration(
                            color: t.brandSoft,
                            shape: StadiumBorder(
                              side: BorderSide(
                                color: t.brandInk.withValues(alpha: 0.35),
                              ),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(EnjoyIcons.eye, size: 12, color: t.brandInk),
                              const SizedBox(width: 5),
                              Text(
                                l10n.craftReviewBeforeTranslatingToggle,
                                style: Theme.of(context).textTheme.labelSmall
                                    ?.copyWith(
                                      color: t.brandInk,
                                      fontWeight: FontWeight.w600,
                                    ),
                              ),
                              const SizedBox(width: 4),
                              Icon(
                                EnjoyIcons.close,
                                size: 11,
                                color: t.brandInk,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  SizedBox(height: t.space8),
                ],
                Row(
                  children: [
                    Expanded(
                      child: Semantics(
                        button: true,
                        label: l10n.craftHoldToTalk,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTapDown: widget.voiceBlocked
                              ? null
                              : (_) => _setPressed(true),
                          onTapUp: (_) => _setPressed(false),
                          onTapCancel: () => _setPressed(false),
                          onTap: widget.voiceBlocked
                              ? null
                              : () => AppNotice.info(
                                  context,
                                  l10n.craftVoiceHoldHint,
                                ),
                          onLongPressStart: widget.voiceBlocked
                              ? null
                              : (details) {
                                  _setPressed(true);
                                  widget.onLongPressStart(details);
                                },
                          onLongPressMoveUpdate: widget.onLongPressMoveUpdate,
                          onLongPressEnd: (details) {
                            _setPressed(false);
                            widget.onLongPressEnd(details);
                          },
                          onLongPressCancel: () {
                            _setPressed(false);
                            widget.onLongPressCancel();
                          },
                          child: AnimatedScale(
                            scale: _holdPressed ? 0.985 : 1.0,
                            duration: enjoyMotionDuration(
                              context,
                              t.motionFast,
                            ),
                            curve: EnjoyThemeTokens.ease,
                            child: AnimatedContainer(
                              duration: enjoyMotionDuration(
                                context,
                                t.motionFast,
                              ),
                              height: 44,
                              alignment: Alignment.center,
                              decoration: ShapeDecoration(
                                color: _holdPressed ? t.youSoft : t.sunk,
                                shape: RoundedSuperellipseBorder(
                                  borderRadius: BorderRadius.circular(
                                    t.radiusTile,
                                  ),
                                  side: BorderSide(
                                    color: _holdPressed ? t.youLine : t.line,
                                  ),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    EnjoyIcons.micFill,
                                    size: 17,
                                    color: _holdPressed ? t.youInk : t.you,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    l10n.craftHoldToTalk,
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelLarge
                                        ?.copyWith(
                                          color: widget.voiceBlocked
                                              ? t.ink3
                                              : (_holdPressed
                                                    ? t.youInk
                                                    : t.ink),
                                          fontWeight: FontWeight.w600,
                                        ),
                                  ),
                                ],
                              ),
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
                        onTap: widget.isBusy ? null : widget.onOpenTextComposer,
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
              ],
            ),
    );
  }
}
