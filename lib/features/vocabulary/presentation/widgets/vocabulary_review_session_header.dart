/// Progress chrome for the review session: exit, bar, counter, skip, undo.
library;

import 'package:material_ui/material_ui.dart';

import 'package:enjoy_player/core/interaction/enjoy_tappable.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';

/// Close button, animated progress bar, counter, skip and undo controls.
class VocabularyReviewSessionHeader extends StatelessWidget {
  const VocabularyReviewSessionHeader({
    super.key,
    required this.current,
    required this.total,
    required this.canUndo,
    required this.ratingInFlight,
    required this.onClose,
    required this.onUndo,
    required this.onSkip,
  });

  final int current;
  final int total;
  final bool canUndo;
  final bool ratingInFlight;
  final VoidCallback onClose;
  final VoidCallback onUndo;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final cs = Theme.of(context).colorScheme;
    final type = TranscriptTypographyTokens.of(context);
    final progress = total <= 0 ? 0.0 : current / total;

    return Padding(
      padding: EdgeInsets.fromLTRB(t.space8, t.space8, t.space8, t.space4),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(EnjoyIcons.close),
            tooltip: l10n.vocabularyExitReview,
            onPressed: onClose,
          ),
          Expanded(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: t.space12),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: TweenAnimationBuilder<double>(
                  tween: Tween<double>(begin: 0, end: progress),
                  duration: t.motionStandard,
                  curve: Curves.easeOutCubic,
                  builder: (context, value, _) {
                    return LinearProgressIndicator(
                      value: value,
                      minHeight: 5,
                      backgroundColor: cs.surfaceContainerHighest.withValues(
                        alpha: 0.55,
                      ),
                      color: cs.primary,
                    );
                  },
                ),
              ),
            ),
          ),
          Text(
            l10n.vocabularyProgress(current, total),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: type.monoStyle.copyWith(
              fontSize: 12,
              color: cs.onSurfaceVariant,
            ),
          ),
          TextButton(
            style: TextButton.styleFrom(
              visualDensity: VisualDensity.compact,
              foregroundColor: cs.onSurfaceVariant,
              textStyle: Theme.of(context).textTheme.labelMedium,
            ),
            onPressed: ratingInFlight ? null : onSkip,
            child: Text(l10n.vocabularySkip),
          ),
          if (canUndo)
            EnjoyTappableIcon(
              icon: EnjoyIcons.undo,
              tooltip: l10n.vocabularyUndo,
              onPressed: onUndo,
            ),
        ],
      ),
    );
  }
}
