import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_card.dart';
import 'package:enjoy_player/features/craft/domain/craft_request.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

class CraftInputDock extends StatelessWidget {
  const CraftInputDock({
    super.key,
    required this.controller,
    required this.textValue,
    required this.isCapturing,
    required this.isBusy,
    required this.amplitudeDb,
    required this.onSubmittedText,
    required this.onStartCapture,
    required this.onStopCapture,
    required this.onCancelCapture,
  });

  final TextEditingController controller;
  final String textValue;
  final bool isCapturing;
  final bool isBusy;
  final double amplitudeDb;
  final VoidCallback onSubmittedText;
  final VoidCallback onStartCapture;
  final VoidCallback onStopCapture;
  final VoidCallback onCancelCapture;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final l10n = AppLocalizations.of(context)!;
    final canSubmitText = !isBusy && meetsCraftMinTextLength(textValue);
    final isLong = isCraftLongText(textValue);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (isLong && !isCapturing)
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
          child: isCapturing
              ? _CapturingRow(
                  amplitudeDb: amplitudeDb,
                  onCancel: onCancelCapture,
                  onStop: onStopCapture,
                )
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: TextField(
                        controller: controller,
                        enabled: !isBusy,
                        minLines: 1,
                        maxLines: 4,
                        textInputAction: TextInputAction.send,
                        onSubmitted: (_) {
                          if (canSubmitText) onSubmittedText();
                        },
                        decoration: InputDecoration(
                          hintText: l10n.craftInputPlaceholder,
                          border: InputBorder.none,
                          isDense: true,
                        ),
                      ),
                    ),
                    SizedBox(width: t.space8),
                    if (textValue.trim().isNotEmpty)
                      EnjoyIconButton(
                        icon: EnjoyIcons.arrowRightDirectional,
                        tooltip: l10n.craftSendAction,
                        variant: canSubmitText
                            ? EnjoyButtonVariant.brand
                            : EnjoyButtonVariant.secondary,
                        onPressed: canSubmitText ? onSubmittedText : null,
                      )
                    else
                      EnjoyButton.brand(
                        size: EnjoyButtonSize.small,
                        icon: EnjoyIcons.micFill,
                        onPressed: isBusy ? null : onStartCapture,
                        child: Text(l10n.craftVoiceLabel),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}

class _CapturingRow extends StatelessWidget {
  const _CapturingRow({
    required this.amplitudeDb,
    required this.onCancel,
    required this.onStop,
  });

  final double amplitudeDb;
  final VoidCallback onCancel;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final l10n = AppLocalizations.of(context)!;
    final normalizedLevel = ((amplitudeDb + 60) / 60).clamp(0.15, 1.0);
    return Row(
      children: [
        EnjoyIconButton(
          icon: EnjoyIcons.close,
          tooltip: l10n.craftCaptureCancel,
          variant: EnjoyButtonVariant.ghost,
          onPressed: onCancel,
        ),
        SizedBox(width: t.space8),
        Expanded(
          child: Row(
            children: [
              Icon(EnjoyIcons.waveformFill, size: 18, color: t.brandInk),
              SizedBox(width: t.space8),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(t.radiusFull),
                  child: LinearProgressIndicator(
                    value: normalizedLevel,
                    minHeight: 6,
                    color: t.brandInk,
                    backgroundColor: t.sunk,
                  ),
                ),
              ),
            ],
          ),
        ),
        SizedBox(width: t.space8),
        EnjoyButton.brand(
          size: EnjoyButtonSize.small,
          icon: EnjoyIcons.stop,
          onPressed: onStop,
          child: Text(l10n.craftCaptureStop),
        ),
      ],
    );
  }
}
