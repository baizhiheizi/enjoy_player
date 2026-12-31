/// Dismissible error banner above the Craft feed, wrapping [CraftInlineFailure].
library;

import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_card.dart';
import 'package:enjoy_player/features/craft/domain/craft_failure.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_failure_card.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

class CraftFailureBanner extends StatelessWidget {
  const CraftFailureBanner({
    required this.failure,
    required this.l10n,
    required this.onDismiss,
    this.onRetryLongAudio,
    this.onDiscardLongAudio,
    super.key,
  });

  final CraftFailure failure;
  final AppLocalizations l10n;
  final VoidCallback onDismiss;
  final VoidCallback? onRetryLongAudio;
  final VoidCallback? onDiscardLongAudio;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final isFault = isCraftFaultFailure(failure);
    return EnjoyCard(
      elevated: false,
      color: isFault ? Theme.of(context).colorScheme.errorContainer : t.sunk,
      padding: EdgeInsets.all(t.space12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                CraftInlineFailure(failure: failure, l10n: l10n),
                if (onRetryLongAudio != null || onDiscardLongAudio != null) ...[
                  SizedBox(height: t.space8),
                  Wrap(
                    spacing: t.space8,
                    runSpacing: t.space4,
                    children: [
                      if (onRetryLongAudio != null)
                        EnjoyButton.secondary(
                          key: const ValueKey('craft-retry-long-audio'),
                          size: EnjoyButtonSize.small,
                          onPressed: onRetryLongAudio,
                          child: Text(l10n.craftRetryUpload),
                        ),
                      if (onDiscardLongAudio != null)
                        EnjoyButton.ghost(
                          key: const ValueKey('craft-discard-long-audio'),
                          size: EnjoyButtonSize.small,
                          onPressed: onDiscardLongAudio,
                          child: Text(l10n.craftDiscardUpload),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          SizedBox(width: t.space8),
          EnjoyIconButton(
            icon: EnjoyIcons.close,
            tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
            variant: EnjoyButtonVariant.ghost,
            size: 36,
            onPressed: onDismiss,
          ),
        ],
      ),
    );
  }
}
