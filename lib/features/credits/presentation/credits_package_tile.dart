/// Package tile and permanent-credits availability pill for [CreditsPackagesCard].
library;

import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_avatar.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

class PermanentCreditsPill extends StatelessWidget {
  const PermanentCreditsPill({required this.countLabel, super.key});

  final String countLabel;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    const sentinel = '\u0000';
    final parts = l10n.creditsPermanentAvailable(sentinel).split(sentinel);
    final proseStyle = tt.labelSmall?.copyWith(
      fontSize: 12.5,
      fontWeight: FontWeight.w600,
      color: t.brandInk,
    );
    final monoStyle = enjoyMonoStyle(
      context,
      size: 13,
      weight: FontWeight.w600,
      color: t.brandInk,
    );

    return Container(
      key: const ValueKey('permanent-credits-pill'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: ShapeDecoration(
        color: t.brandSoft,
        shape: const StadiumBorder(),
      ),
      child: Text.rich(
        TextSpan(
          style: proseStyle,
          children: [
            if (parts.isNotEmpty && parts.first.isNotEmpty)
              TextSpan(text: parts.first),
            TextSpan(text: countLabel, style: monoStyle),
            if (parts.length > 1 && parts[1].isNotEmpty)
              TextSpan(text: parts[1]),
          ],
        ),
      ),
    );
  }
}

class CreditsPackageSpec {
  const CreditsPackageSpec({
    required this.credits,
    required this.price,
    required this.busy,
    required this.onBuy,
    this.name,
    this.unitValue,
    this.bonusPercent,
    this.recommended = false,
  });

  final String? name;
  final String credits;
  final String price;
  final String? unitValue;
  final int? bonusPercent;
  final bool recommended;
  final bool busy;
  final VoidCallback onBuy;
}

class CreditsPackageTile extends StatelessWidget {
  const CreditsPackageTile({
    required this.spec,
    required this.stacked,
    super.key,
  });

  final CreditsPackageSpec spec;
  final bool stacked;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final light = Theme.of(context).brightness == Brightness.light;
    final hasName = spec.name != null && spec.name!.trim().isNotEmpty;
    final hasBonus = spec.bonusPercent != null && spec.bonusPercent! > 0;
    final hasHeader = hasName || spec.recommended || hasBonus;

    final header = hasHeader
        ? Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (hasName)
                Text(
                  spec.name!,
                  style: tt.labelLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: t.ink,
                  ),
                ),
              if (spec.recommended)
                EnjoyTierBadge(
                  label: l10n.subscriptionTierCatalogRecommended,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                ),
              if (hasBonus)
                EnjoyTierBadge(
                  label: l10n.creditsPackageBonusBadge(
                    spec.bonusPercent.toString(),
                  ),
                  color: t.brandSoft,
                  textColor: t.brandInk,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                ),
            ],
          )
        : null;

    final creditsBlock = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Text(
            spec.credits,
            maxLines: 1,
            softWrap: false,
            style: enjoyDisplayStyle(
              context,
              size: 26,
              color: t.ink,
              height: 1.1,
            ),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          l10n.creditsPackageCreditsUnit,
          style: tt.bodySmall?.copyWith(fontSize: 12.5, color: t.ink3),
        ),
      ],
    );

    final priceBlock = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          spec.price,
          style: enjoyMonoStyle(
            context,
            size: 13.5,
            weight: FontWeight.w600,
            color: t.ink,
          ),
        ),
        if (spec.unitValue != null) ...[
          const SizedBox(height: 2),
          Text(
            spec.unitValue!,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: tt.bodySmall?.copyWith(
              fontSize: 12,
              color: t.ink3,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ],
    );

    final buyButton = spec.recommended
        ? EnjoyButton.primary(
            size: EnjoyButtonSize.small,
            expand: stacked,
            onPressed: spec.busy ? null : spec.onBuy,
            child: Text(l10n.creditsPackageBuy),
          )
        : EnjoyButton.secondary(
            size: EnjoyButtonSize.small,
            expand: stacked,
            onPressed: spec.busy ? null : spec.onBuy,
            child: Text(l10n.creditsPackageBuy),
          );

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: ShapeDecoration(
        color: t.paper,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: spec.recommended ? t.brandInk : t.line,
            width: spec.recommended ? 1.5 : 1,
          ),
        ),
        shadows: light && spec.recommended ? t.shadowLift : const [],
      ),
      child: stacked
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (header != null) ...[header, const SizedBox(height: 12)],
                creditsBlock,
                const SizedBox(height: 10),
                priceBlock,
                const Spacer(),
                const SizedBox(height: 14),
                buyButton,
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (header != null) ...[header, const SizedBox(height: 10)],
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          creditsBlock,
                          const SizedBox(height: 6),
                          priceBlock,
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    buyButton,
                  ],
                ),
              ],
            ),
    );
  }
}
