/// Balance → Credits conversion card.
///
/// The actual balance → credits conversion runs server-side; this widget is a
/// discoverable pointer to the dedicated flow on the credits page.
///
/// When the desktop credits transfer page is not yet wired up, tapping the CTA
/// surfaces a "coming soon" notice so users still see the path exists. The
/// card only renders when the user's profile carries a transferable balance
/// (legacy USD balance > 0). When `forceShow` is true, it renders in an empty
/// state explaining how the flow will appear once a balance is present.
library;

import 'package:enjoy_player/core/format/cached_number_format.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/typography.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_card.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_modal.dart';
import 'package:enjoy_player/core/theme/widgets/skeleton.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Published transfer rate: $1 legacy balance → this many permanent credits.
/// Mirrors `TRANSFER_CREDITS_PER_USD` on the web app (credits-helpers.ts).
const int kBalanceToCreditsRate = 100000;

/// Returns the permanent credits preview for the given USD balance (floor).
int previewBalanceToCredits(double usd) {
  if (!usd.isFinite || usd <= 0) return 0;
  return (usd * kBalanceToCreditsRate).floor();
}

/// True when the legacy USD balance can yield at least 1 permanent credit.
bool isTransferableBalance(double usd) => previewBalanceToCredits(usd) >= 1;

class BalanceToCredits extends ConsumerWidget {
  const BalanceToCredits({super.key, this.forceShow = false});

  /// Render the card even when balance is 0 — used to teach users about the
  /// upcoming flow.
  final bool forceShow;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authCtrlProvider);
    final balance = auth.value is AuthSignedIn
        ? (auth.value as AuthSignedIn).profile.balance ?? 0
        : 0.0;

    if (auth.isLoading) {
      return const _BalanceToCreditsSkeleton();
    }

    final transferable = isTransferableBalance(balance);
    if (!transferable && !forceShow) {
      return const SizedBox.shrink();
    }

    final locale = Localizations.localeOf(context).toString();
    final usdLabel = cachedSimpleCurrency(
      locale: locale,
      name: 'USD',
    ).format(balance);
    final previewCredits = previewBalanceToCredits(balance);
    final formattedCredits = cachedDecimalPattern(locale)
        .format(previewCredits);

    return EnjoyCard(
      padding: EdgeInsets.zero,
      child: Padding(
        padding: EdgeInsets.all(EnjoyThemeTokens.of(context).space16),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 520;
            final body = _BalanceToCreditsBody(
              usdLabel: usdLabel,
              formattedCredits: formattedCredits,
              transferable: transferable,
            );
            final cta = _BalanceToCreditsCta(
              enabled: transferable,
              onPressed: transferable
                  ? () => _openTransferFlow(context, usdLabel)
                  : null,
            );
            if (wide) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(child: body),
                  SizedBox(width: EnjoyThemeTokens.of(context).space16),
                  cta,
                ],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                body,
                SizedBox(height: EnjoyThemeTokens.of(context).space16),
                Align(alignment: AlignmentDirectional.centerEnd, child: cta),
              ],
            );
          },
        ),
      ),
    );
  }

  Future<void> _openTransferFlow(BuildContext context, String usdLabel) async {
    final l10n = AppLocalizations.of(context)!;
    await showEnjoyAlertDialog<void>(
      context: context,
      title: Text(l10n.subscriptionBalanceToCreditsComingSoonTitle),
      content: Text(
        l10n.subscriptionBalanceToCreditsComingSoonMessage(usdLabel),
      ),
      actionsBuilder: (ctx) => [
        EnjoyButton.primary(
          onPressed: () => Navigator.of(ctx).pop(),
          child: Text(MaterialLocalizations.of(context).okButtonLabel),
        ),
      ],
    );
  }
}

class _BalanceToCreditsBody extends StatelessWidget {
  const _BalanceToCreditsBody({
    required this.usdLabel,
    required this.formattedCredits,
    required this.transferable,
  });

  final String usdLabel;
  final String formattedCredits;
  final bool transferable;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;

    final description = transferable
        ? l10n.subscriptionBalanceToCreditsDescriptionWithPreview(
            usdLabel,
            formattedCredits,
          )
        : l10n.subscriptionBalanceToCreditsDescriptionEmpty;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _IconBadge(icon: EnjoyIcons.wallet),
        SizedBox(width: t.space12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Wrap(
                spacing: t.space8,
                runSpacing: t.space4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    l10n.subscriptionBalanceToCreditsTitle,
                    style: tt.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: t.ink,
                    ),
                  ),
                  if (transferable) _BalanceBadge(label: usdLabel),
                ],
              ),
              SizedBox(height: t.space4),
              Text(description, style: tt.bodyMedium?.copyWith(color: t.ink2)),
            ],
          ),
        ),
      ],
    );
  }
}

class _BalanceToCreditsCta extends StatelessWidget {
  const _BalanceToCreditsCta({required this.enabled, required this.onPressed});

  final bool enabled;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return EnjoyButton.secondary(
      onPressed: enabled ? onPressed : null,
      icon: EnjoyIcons.arrowRightDirectional,
      child: Text(l10n.subscriptionBalanceToCreditsCta),
    );
  }
}

class _IconBadge extends StatelessWidget {
  const _IconBadge({required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: t.brandSoft,
        borderRadius: BorderRadius.circular(t.radiusFull),
      ),
      child: Padding(
        padding: EdgeInsets.all(t.space12),
        child: Icon(icon, color: t.brandInk, size: 22),
      ),
    );
  }
}

class _BalanceBadge extends StatelessWidget {
  const _BalanceBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: ShapeDecoration(
        color: t.sunk,
        shape: StadiumBorder(side: BorderSide(color: t.line)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(EnjoyIcons.savings, size: 12, color: t.ink2),
          const SizedBox(width: 4),
          Text(
            label,
            style: enjoyMonoStyle(
              context,
              size: 11.5,
              weight: FontWeight.w600,
              color: t.ink2,
            ),
          ),
        ],
      ),
    );
  }
}

class _BalanceToCreditsSkeleton extends StatelessWidget {
  const _BalanceToCreditsSkeleton();

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    return SkeletonTickerHost(
      child: EnjoyCard(
        child: Padding(
          padding: EdgeInsets.all(t.space16),
          child: Row(
            children: [
              Skeleton.circle(diameter: 46),
              SizedBox(width: t.space12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Skeleton.line(
                      width: 180,
                      height: 14,
                      borderRadius: BorderRadius.circular(t.radiusSm),
                    ),
                    SizedBox(height: t.space8),
                    Skeleton.line(
                      width: double.infinity,
                      height: 10,
                      borderRadius: BorderRadius.circular(t.radiusSm),
                    ),
                  ],
                ),
              ),
              SizedBox(width: t.space12),
              Skeleton.line(
                width: 120,
                height: 36,
                borderRadius: BorderRadius.circular(t.radiusControl),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
