/// Inline dictation status, error banner, and footer for the Craft composer sheet.
library;

import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/core/presentation/loading_icon.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/features/craft/domain/craft_failure.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_failure_card.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

class CraftComposerDictationNotices extends StatelessWidget {
  const CraftComposerDictationNotices({
    required this.error,
    this.failure,
    required this.isDictating,
    required this.isPreparing,
    super.key,
  });

  final String? error;
  final CraftFailure? failure;
  final bool isDictating;
  final bool isPreparing;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context)!;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (failure != null) ...[
          SizedBox(height: t.space8),
          Container(
            padding: EdgeInsets.fromLTRB(t.space12, 0, t.space12, t.space8),
            decoration: ShapeDecoration(
              color: Theme.of(context).colorScheme.errorContainer,
              shape: RoundedSuperellipseBorder(
                borderRadius: BorderRadius.circular(t.radiusControl),
              ),
            ),
            child: CraftInlineFailure(failure: failure!, l10n: l10n),
          ),
        ] else if (error != null) ...[
          SizedBox(height: t.space8),
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: t.space12,
              vertical: t.space8,
            ),
            decoration: ShapeDecoration(
              color: Theme.of(context).colorScheme.errorContainer,
              shape: RoundedSuperellipseBorder(
                borderRadius: BorderRadius.circular(t.radiusControl),
              ),
            ),
            child: Text(error!, style: tt.bodySmall?.copyWith(color: t.danger)),
          ),
        ],
        if (isDictating || isPreparing) ...[
          SizedBox(height: t.space8),
          Container(
            key: const ValueKey('craft-composer-dictation-status'),
            padding: EdgeInsets.symmetric(
              horizontal: t.space12,
              vertical: t.space8,
            ),
            decoration: ShapeDecoration(
              color: t.brandSoft,
              shape: RoundedSuperellipseBorder(
                borderRadius: BorderRadius.circular(t.radiusControl),
              ),
            ),
            child: Row(
              children: [
                if (isPreparing)
                  LoadingIcon(size: 14, color: t.brandInk)
                else
                  Icon(EnjoyIcons.micFill, size: 14, color: t.brandInk),
                SizedBox(width: t.space8),
                Text(
                  isPreparing
                      ? l10n.craftPreparingDraftStatus
                      : l10n.craftRecordingLabel,
                  style: tt.bodySmall?.copyWith(color: t.brandInk),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class CraftComposerFooter extends StatelessWidget {
  const CraftComposerFooter({
    required this.isLong,
    required this.charCount,
    required this.isDictating,
    required this.isPreparing,
    required this.canSubmit,
    required this.bottomPadding,
    required this.onPaste,
    required this.onToggleDictation,
    required this.onSubmit,
    super.key,
  });

  final bool isLong;
  final int charCount;
  final bool isDictating;
  final bool isPreparing;
  final bool canSubmit;
  final double bottomPadding;
  final VoidCallback onPaste;
  final VoidCallback onToggleDictation;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context)!;
    return Container(
      padding: EdgeInsets.fromLTRB(
        t.space16,
        t.space12,
        t.space16,
        bottomPadding + t.space16,
      ),
      decoration: BoxDecoration(
        color: t.ground,
        border: Border(top: BorderSide(color: t.line)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: t.space12,
              vertical: t.space8,
            ),
            decoration: ShapeDecoration(
              color: isLong ? t.originalSoft : t.paper,
              shape: RoundedSuperellipseBorder(
                borderRadius: BorderRadius.circular(t.radiusControl),
                side: BorderSide(color: isLong ? t.originalLine : t.line),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    isLong
                        ? l10n.craftLongTextHint
                        : l10n.craftComposerShortHint,
                    style: tt.bodySmall?.copyWith(
                      color: isLong ? t.originalInk : t.ink2,
                    ),
                  ),
                ),
                SizedBox(width: t.space8),
                Text(
                  '$charCount',
                  style: enjoyMonoStyle(
                    context,
                    size: 11.5,
                    weight: FontWeight.w500,
                    color: isLong ? t.originalInk : t.ink3,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: t.space12),
          Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: t.space8,
                  runSpacing: t.space8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    EnjoyButton.secondary(
                      size: EnjoyButtonSize.small,
                      icon: EnjoyIcons.paste,
                      onPressed: onPaste,
                      child: Text(
                        l10n.craftPasteFromClipboard,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    EnjoyIconButton(
                      key: const ValueKey('craft-composer-mic'),
                      icon: isDictating ? EnjoyIcons.stop : EnjoyIcons.micFill,
                      tooltip: isDictating
                          ? l10n.craftCaptureStop
                          : l10n.craftVoiceLabel,
                      variant: isDictating
                          ? EnjoyButtonVariant.brand
                          : EnjoyButtonVariant.secondary,
                      size: 34,
                      onPressed: isPreparing ? null : onToggleDictation,
                    ),
                  ],
                ),
              ),
              SizedBox(width: t.space8),
              EnjoyButton.brand(
                size: EnjoyButtonSize.medium,
                onPressed: canSubmit ? onSubmit : null,
                child: Text(l10n.craftSendAction),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
