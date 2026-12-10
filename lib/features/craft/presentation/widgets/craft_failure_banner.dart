/// Dismissible error banner above the Craft feed, wrapping [CraftInlineFailure].
library;

import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_card.dart';
import 'package:enjoy_player/features/craft/domain/craft_failure.dart';
import 'package:enjoy_player/features/craft/presentation/widgets/craft_failure_card.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

class CraftFailureBanner extends StatelessWidget {
  const CraftFailureBanner({
    required this.failure,
    required this.l10n,
    required this.onDismiss,
    super.key,
  });

  final CraftFailure failure;
  final AppLocalizations l10n;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    return EnjoyCard(
      elevated: false,
      color: Theme.of(context).colorScheme.errorContainer,
      padding: EdgeInsets.symmetric(horizontal: t.space12, vertical: t.space8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: CraftInlineFailure(failure: failure, l10n: l10n),
          ),
          EnjoyIconButton(
            icon: EnjoyIcons.close,
            tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
            onPressed: onDismiss,
          ),
        ],
      ),
    );
  }
}
