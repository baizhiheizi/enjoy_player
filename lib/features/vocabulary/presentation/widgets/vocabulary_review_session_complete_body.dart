/// Card shown after the last card of a review session is rated.
library;

import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_card.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

/// Centered completion card with a Done action.
class VocabularyReviewSessionCompleteBody extends StatelessWidget {
  const VocabularyReviewSessionCompleteBody({super.key, required this.onDone});

  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);

    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: t.transcriptMaxListen),
        child: Padding(
          padding: EdgeInsets.all(t.space24),
          child: EnjoyCard(
            padding: EdgeInsets.all(t.space32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  EnjoyIcons.checkCircle,
                  size: 40,
                  color: Theme.of(context).colorScheme.primary,
                ),
                SizedBox(height: t.space16),
                Text(
                  l10n.vocabularyReviewComplete,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.4,
                  ),
                ),
                SizedBox(height: t.space8),
                Text(
                  l10n.vocabularyReviewCompleteDescription,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    height: 1.4,
                  ),
                ),
                SizedBox(height: t.space24),
                EnjoyButton.brand(
                  onPressed: onDone,
                  child: Text(l10n.vocabularyDone),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
