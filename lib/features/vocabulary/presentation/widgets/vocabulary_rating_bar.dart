/// Session-level Don't Know / Know / Know Well rating cards with computed
/// SRS next-review intervals, desktop 1/2/3 keycaps, and Skip action.
library;

import 'package:enjoy_player/core/interaction/enjoy_pressable.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_avatar.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/window/desktop_window.dart';
import 'package:enjoy_player/features/vocabulary/domain/vocabulary_models.dart';
import 'package:enjoy_player/features/vocabulary/domain/vocabulary_srs.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Three equal-height Duet paper rating cards + optional Skip action.
class VocabularyRatingBar extends StatelessWidget {
  const VocabularyRatingBar({
    super.key,
    required this.item,
    required this.ratingInFlight,
    required this.onRate,
    this.onSkip,
    this.now,
  });

  final VocabularyItem item;
  final bool ratingInFlight;
  final ValueChanged<VocabularyRating> onRate;
  final VoidCallback? onSkip;
  final DateTime? now;

  int _nextIntervalDays(VocabularyRating rating) {
    final update = calculateNextReview(
      easeFactor: item.easeFactor,
      interval: item.interval,
      reviewsCount: item.reviewsCount,
      status: item.status,
      rating: rating,
      now: now ?? DateTime.now(),
    );
    return update.interval;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final width = MediaQuery.sizeOf(context).width;
    final wide = width >= t.breakpointCompact;
    final gap = width < 360 ? t.space4 : t.space8;

    final cards = IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _RatingCard(
              label: l10n.vocabularyDontKnow,
              intervalLabel: l10n.vocabularyIntervalDays(
                _nextIntervalDays(VocabularyRating.dontKnow),
              ),
              barsFilled: 1,
              accent: t.danger,
              keycap: isDesktop ? '1' : null,
              onPressed: ratingInFlight
                  ? null
                  : () => onRate(VocabularyRating.dontKnow),
            ),
          ),
          SizedBox(width: gap),
          Expanded(
            child: _RatingCard(
              label: l10n.vocabularyKnow,
              intervalLabel: l10n.vocabularyIntervalDays(
                _nextIntervalDays(VocabularyRating.know),
              ),
              barsFilled: 2,
              accent: t.ink2,
              keycap: isDesktop ? '2' : null,
              onPressed: ratingInFlight
                  ? null
                  : () => onRate(VocabularyRating.know),
            ),
          ),
          SizedBox(width: gap),
          Expanded(
            child: _RatingCard(
              label: l10n.vocabularyKnowWell,
              intervalLabel: l10n.vocabularyIntervalDays(
                _nextIntervalDays(VocabularyRating.knowWell),
              ),
              barsFilled: 3,
              accent: t.scoreGood,
              keycap: isDesktop ? '3' : null,
              onPressed: ratingInFlight
                  ? null
                  : () => onRate(VocabularyRating.knowWell),
            ),
          ),
        ],
      ),
    );

    final skipButton = onSkip == null
        ? null
        : EnjoyButton.ghost(
            size: EnjoyButtonSize.small,
            onPressed: ratingInFlight ? null : onSkip,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(l10n.vocabularySkip),
                if (wide) ...[
                  const SizedBox(width: 4),
                  Icon(
                    EnjoyIcons.chevronRightDirectional,
                    size: 14,
                    color: t.ink3,
                  ),
                ],
              ],
            ),
          );

    if (wide && skipButton != null) {
      return Align(
        alignment: Alignment.center,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: t.transcriptMaxListen + 96),
          child: Row(
            children: [
              Expanded(child: cards),
              SizedBox(width: t.space12),
              skipButton,
            ],
          ),
        ),
      );
    }

    return Align(
      alignment: Alignment.center,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: t.transcriptMaxListen),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            cards,
            if (skipButton != null) ...[const SizedBox(height: 6), skipButton],
          ],
        ),
      ),
    );
  }
}

class _RatingCard extends StatelessWidget {
  const _RatingCard({
    required this.label,
    required this.intervalLabel,
    required this.barsFilled,
    required this.accent,
    required this.keycap,
    required this.onPressed,
  });

  final String label;
  final String intervalLabel;
  final int barsFilled;
  final Color accent;
  final String? keycap;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final enabled = onPressed != null;
    final radius = BorderRadius.circular(t.radiusTile);

    return Semantics(
      button: true,
      enabled: enabled,
      label: '$label, $intervalLabel',
      excludeSemantics: true,
      child: EnjoyPressable(
        onTap: onPressed,
        borderRadius: radius,
        pressedScale: 0.96,
        washColor: accent,
        child: AnimatedOpacity(
          duration: enjoyMotionDuration(context, t.motionFast),
          opacity: enabled ? 1 : 0.45,
          child: Container(
            constraints: const BoxConstraints(minHeight: 64),
            padding: EdgeInsets.symmetric(
              horizontal: t.space8 + 2,
              vertical: t.space12 - 2,
            ),
            decoration: ShapeDecoration(
              color: t.paper,
              shape: RoundedSuperellipseBorder(
                borderRadius: radius,
                side: BorderSide(color: t.line),
              ),
              shadows: t.shadowLift,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _StrengthBars(filled: barsFilled, activeColor: accent),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: tt.labelMedium?.copyWith(
                          fontSize: 13.5,
                          color: t.ink,
                          fontWeight: FontWeight.w600,
                          height: 1.2,
                        ),
                      ),
                    ),
                    if (keycap != null) ...[
                      const SizedBox(width: 6),
                      EnjoyKeycap(label: keycap!),
                    ],
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  intervalLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: tt.labelSmall?.copyWith(
                    fontSize: 11.5,
                    color: t.ink3,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StrengthBars extends StatelessWidget {
  const _StrengthBars({required this.filled, required this.activeColor});

  final int filled;
  final Color activeColor;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    const heights = [6.0, 9.0, 12.0];
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (var i = 0; i < 3; i++) ...[
          if (i > 0) const SizedBox(width: 2),
          Container(
            width: 3,
            height: heights[i],
            decoration: BoxDecoration(
              color: i < filled ? activeColor : t.line,
              borderRadius: BorderRadius.circular(1.5),
            ),
          ),
        ],
      ],
    );
  }
}
