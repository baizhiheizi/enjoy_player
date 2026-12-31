/// Shared shell for the tier catalog's Free / Lite / Pro cards plus the
/// feature-row bullet they render.
library;

import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_card.dart';
import 'package:material_ui/material_ui.dart';

/// Minimum badge-row height so Free / Lite / Pro titles align in the wide row
/// without vertically clipping badges at larger text scales.
const double kTierBadgeSlotHeight = 28;

/// Tappable-pill padding for the catalog's badges (rides `EnjoyTierBadge`).
const EdgeInsets kCatalogPillPadding = EdgeInsets.symmetric(
  horizontal: 10,
  vertical: 4,
);

/// Price display size shared by the Free and paid tier cards.
const double kTierPriceSize = 38;

/// Card shell: reserved badge slot, feature list, and (when [expand] is true)
/// a spacer that pins the CTA to the bottom so wide-layout cards stretch to
/// equal height.
class TierCardScaffold extends StatelessWidget {
  const TierCardScaffold({
    required this.expand,
    required this.badges,
    required this.title,
    required this.description,
    required this.price,
    required this.dailyCredits,
    this.intervalLine,
    required this.features,
    required this.emphasizeFeatures,
    required this.cta,
    this.elevated = true,
    super.key,
  });

  final bool expand;
  final Widget? badges;
  final String title;
  final String description;
  final Widget price;
  final String dailyCredits;
  final String? intervalLine;
  final List<String> features;
  final bool emphasizeFeatures;
  final Widget cta;
  final bool elevated;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;

    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      children: [
        if (expand || badges != null) ...[
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: kTierBadgeSlotHeight),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: badges ?? const SizedBox.shrink(),
            ),
          ),
          SizedBox(height: t.space12),
        ],
        Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: tt.titleLarge?.copyWith(
            fontWeight: FontWeight.w600,
            color: t.ink,
          ),
        ),
        SizedBox(height: t.space4),
        ConstrainedBox(
          constraints: BoxConstraints(minHeight: expand ? 36 : 0),
          child: Text(
            description,
            style: tt.bodySmall?.copyWith(color: t.ink3),
          ),
        ),
        SizedBox(height: t.space16),
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 42),
          child: Align(
            alignment: AlignmentDirectional.bottomStart,
            child: price,
          ),
        ),
        SizedBox(height: t.space8),
        ConstrainedBox(
          constraints: BoxConstraints(minHeight: expand ? 40 : 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                dailyCredits,
                style: tt.bodySmall?.copyWith(
                  color: t.ink2,
                  fontWeight: FontWeight.w600,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              if (intervalLine != null) ...[
                SizedBox(height: t.space4),
                Text(
                  intervalLine!,
                  style: tt.bodySmall?.copyWith(
                    color: t.ink3,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ],
          ),
        ),
        SizedBox(height: t.space16),
        for (final feature in features) ...[
          TierFeatureBullet(
            text: feature,
            emphasize: emphasizeFeatures,
            tt: tt,
          ),
          SizedBox(height: t.space8),
        ],
        if (expand) const Spacer() else SizedBox(height: t.space16),
        cta,
      ],
    );

    return EnjoyCard(
      radius: t.radiusCard,
      elevated: elevated,
      padding: EdgeInsets.all(t.space20),
      child: body,
    );
  }
}

class TierFeatureBullet extends StatelessWidget {
  const TierFeatureBullet({
    required this.text,
    required this.emphasize,
    required this.tt,
    super.key,
  });

  final String text;
  final bool emphasize;
  final TextTheme tt;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(
            EnjoyIcons.check,
            size: 15,
            color: emphasize ? t.brandInk : t.ink3,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(child: Text(text, style: tt.bodyMedium)),
      ],
    );
  }
}
