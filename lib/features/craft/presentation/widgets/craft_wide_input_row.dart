/// Wide-pane Craft input row: long-text hint plus the inline quick-type card.
library;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_card.dart';
import 'package:enjoy_player/features/craft/domain/craft_request.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_capturing_row.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

class CraftWideInputRow extends StatelessWidget {
  const CraftWideInputRow({
    required this.controller,
    required this.isBusy,
    required this.voiceBlocked,
    required this.isCaptureActive,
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
            border: InputBorder.none,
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
                        style: Theme.of(
                          context,
                        ).textTheme.bodySmall?.copyWith(color: t.brandInk),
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
                      isLimitReached: isVoiceLimitReached,
                      onCancel: onCancelCapture,
                      onStop: onStopCapture,
                    )
                  : Row(
                      children: [
                        EnjoyPressable(
                          onTap: voiceBlocked ? null : onStartCapture,
                          borderRadius: BorderRadius.circular(t.radiusControl),
                          child: Container(
                            height: 40,
                            padding: const EdgeInsets.symmetric(horizontal: 14),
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
                                  style: Theme.of(context).textTheme.labelLarge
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
                            onPressed: canSubmitText ? onSubmittedText : null,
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
