/// Wide-pane Craft input row: long-text hint plus the inline quick-type card.
library;

import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_card.dart';
import 'package:enjoy_player/features/craft/domain/craft_request.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_capture_meter.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_capturing_row.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:material_ui/material_ui.dart';

class CraftWideInputRow extends StatelessWidget {
  const CraftWideInputRow({
    required this.controller,
    required this.isBusy,
    required this.voiceBlocked,
    required this.isCaptureActive,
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
    required this.onStartCapture,
    required this.onStopCapture,
    required this.onCancelCapture,
    required this.onSubmittedText,
    required this.onOpenTextComposer,
    super.key,
  });

  final TextEditingController controller;
  final bool isBusy;
  final bool voiceBlocked;
  final bool isCaptureActive;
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
  final VoidCallback onStartCapture;
  final VoidCallback onStopCapture;
  final VoidCallback onCancelCapture;
  final VoidCallback onSubmittedText;
  final VoidCallback onOpenTextComposer;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final l10n = AppLocalizations.of(context)!;

    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      child: Expanded(
        child: TextField(
          controller: controller,
          enabled: !isBusy,
          minLines: 1,
          maxLines: 2,
          textInputAction: TextInputAction.send,
          onSubmitted: (_) {
            if (!isBusy && meetsCraftMinTextLength(controller.text)) {
              onSubmittedText();
            }
          },
          decoration: InputDecoration(
            hintText: l10n.craftInputPlaceholder,
            filled: false,
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            disabledBorder: InputBorder.none,
            errorBorder: InputBorder.none,
            focusedErrorBorder: InputBorder.none,
            contentPadding: EdgeInsets.zero,
            isDense: true,
          ),
        ),
      ),
      builder: (context, value, textFieldChild) {
        final textValue = value.text;
        final canSubmitText = !isBusy && meetsCraftMinTextLength(textValue);
        final isLong = isCraftLongText(textValue);

        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (isLong && !isCaptureActive)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  children: [
                    Icon(EnjoyIcons.info, size: 14, color: t.brandInk),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        l10n.craftLongTextHint,
                        style: Theme.of(context).textTheme.bodySmall
                            ?.copyWith(color: t.brandInk),
                      ),
                    ),
                  ],
                ),
              ),
            EnjoyCard(
              elevated: true,
              radius: t.radiusCard,
              padding: EdgeInsets.symmetric(
                horizontal: t.space12,
                vertical: t.space8,
              ),
              child: isCaptureActive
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
                            EnjoyPressable(
                              onTap: voiceBlocked ? null : onStartCapture,
                              borderRadius: BorderRadius.circular(
                                t.radiusControl,
                              ),
                              child: Container(
                                height: 40,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                ),
                                alignment: Alignment.center,
                                decoration: ShapeDecoration(
                                  color: t.you,
                                  shape: RoundedSuperellipseBorder(
                                    borderRadius: BorderRadius.circular(
                                      t.radiusControl,
                                    ),
                                  ),
                                  shadows: t.shadowRecordButton,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      EnjoyIcons.micFill,
                                      size: 16,
                                      color: t.onYou,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      l10n.craftClickToSpeak,
                                      style: Theme.of(context)
                                          .textTheme
                                          .labelLarge
                                          ?.copyWith(
                                            color: t.onYou,
                                            fontWeight: FontWeight.w600,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            SizedBox(width: t.space8),
                            textFieldChild!,
                            SizedBox(width: t.space8),
                            EnjoyIconButton(
                              key: const ValueKey('craft-open-text-composer'),
                              icon: EnjoyIcons.expand,
                              tooltip: l10n.craftComposerExpand,
                              variant: EnjoyButtonVariant.ghost,
                              size: 36,
                              onPressed: isBusy ? null : onOpenTextComposer,
                            ),
                            if (textValue.trim().isNotEmpty) ...[
                              const SizedBox(width: 4),
                              EnjoyIconButton(
                                icon: EnjoyIcons.arrowRightDirectional,
                                tooltip: l10n.craftSendAction,
                                variant: canSubmitText
                                    ? EnjoyButtonVariant.brand
                                    : EnjoyButtonVariant.secondary,
                                size: 36,
                                onPressed: canSubmitText
                                    ? onSubmittedText
                                    : null,
                              ),
                            ],
                          ],
                        ),
                        if (onToggleReviewBeforeCraft != null) ...[
                          SizedBox(height: t.space4),
                          Align(
                            alignment: AlignmentDirectional.centerEnd,
                            child: CraftReviewBeforeTogglePill(
                              key: const ValueKey('craft-review-toggle'),
                              enabled: reviewBeforeCraft,
                              onTap: onToggleReviewBeforeCraft!,
                            ),
                          ),
                        ],
                      ],
                    ),
            ),
          ],
        );
      },
    );
  }
}

class CraftReviewBeforeTogglePill extends StatelessWidget {
  const CraftReviewBeforeTogglePill({
    required this.enabled,
    required this.onTap,
    super.key,
  });

  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final l10n = AppLocalizations.of(context)!;
    return Semantics(
      toggled: enabled,
      button: true,
      label: l10n.craftReviewBeforeTranslatingToggle,
      child: EnjoyPressable(
        onTap: onTap,
        borderRadius: BorderRadius.circular(t.radiusFull),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: ShapeDecoration(
            color: enabled ? t.brandSoft : t.paper,
            shape: StadiumBorder(
              side: BorderSide(
                color: enabled ? t.brandInk.withValues(alpha: 0.4) : t.line,
              ),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 14,
                height: 14,
                alignment: Alignment.center,
                decoration: ShapeDecoration(
                  color: enabled ? t.brandInk : Colors.transparent,
                  shape: RoundedSuperellipseBorder(
                    borderRadius: BorderRadius.circular(4),
                    side: BorderSide(
                      color: enabled ? t.brandInk : t.ink3,
                      width: 1.2,
                    ),
                  ),
                ),
                child: enabled
                    ? Icon(
                        EnjoyIcons.check,
                        size: 10,
                        color: Theme.of(context).colorScheme.onPrimary,
                      )
                    : null,
              ),
              const SizedBox(width: 6),
              Text(
                l10n.craftReviewBeforeTranslatingToggle,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: enabled ? t.brandInk : t.ink2,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
