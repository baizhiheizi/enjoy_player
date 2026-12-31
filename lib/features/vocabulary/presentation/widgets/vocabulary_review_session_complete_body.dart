/// Completion screen shown after the last card of a review session is rated.
library;

import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_logo.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Centered completion summary with logo mark, session tallies, and Done CTA.
class VocabularyReviewSessionCompleteBody extends StatelessWidget {
  const VocabularyReviewSessionCompleteBody({
    super.key,
    required this.onDone,
    this.knowWellCount = 0,
    this.knowCount = 0,
    this.dontKnowCount = 0,
  });

  final VoidCallback onDone;
  final int knowWellCount;
  final int knowCount;
  final int dontKnowCount;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final hasTallies = (knowWellCount + knowCount + dontKnowCount) > 0;

    return Center(
      child: SingleChildScrollView(
        padding: EdgeInsets.all(t.space24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const EnjoyLogoMark(size: 56),
              SizedBox(height: t.space20),
              Text(
                l10n.vocabularyReviewComplete,
                textAlign: TextAlign.center,
                style: enjoyDisplayStyle(
                  context,
                  size: 32,
                  color: t.ink,
                  height: 1.12,
                  letterSpacing: -0.6,
                ),
              ),
              SizedBox(height: t.space8),
              Text(
                l10n.vocabularyReviewCompleteDescription,
                textAlign: TextAlign.center,
                style: tt.bodyMedium?.copyWith(color: t.ink2, height: 1.45),
              ),
              if (hasTallies) ...[
                SizedBox(height: t.space24),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: _TallyCard(
                          count: knowWellCount,
                          label: l10n.vocabularyKnowWell,
                          accent: t.scoreGood,
                        ),
                      ),
                      SizedBox(width: t.space8),
                      Expanded(
                        child: _TallyCard(
                          count: knowCount,
                          label: l10n.vocabularyKnow,
                          accent: t.ink,
                        ),
                      ),
                      SizedBox(width: t.space8),
                      Expanded(
                        child: _TallyCard(
                          count: dontKnowCount,
                          label: l10n.vocabularyDontKnow,
                          accent: t.danger,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              SizedBox(height: t.space24),
              EnjoyButton.brand(
                onPressed: onDone,
                child: Text(l10n.vocabularyDone),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TallyCard extends StatelessWidget {
  const _TallyCard({
    required this.count,
    required this.label,
    required this.accent,
  });

  final int count;
  final String label;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: t.paper,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(t.radiusTile),
          side: BorderSide(color: t.line),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              '$count',
              style: enjoyDisplayStyle(
                context,
                size: 26,
                color: accent,
                height: 1.1,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: tt.labelSmall?.copyWith(fontSize: 12, color: t.ink3),
            ),
          ],
        ),
      ),
    );
  }
}
