part of 'subscription_status_card.dart';

/// Flat four-cell summary card (the `Subscription` board's status strip).
class _PlanSummaryStrip extends StatelessWidget {
  const _PlanSummaryStrip({
    required this.plan,
    required this.active,
    required this.expiration,
    required this.creditsLabel,
    this.trailing,
  });

  final String plan;
  final bool active;
  final String expiration;
  final String creditsLabel;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    return EnjoyCard(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 22),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final cells = <Widget>[
              _SummaryCell(
                overline: l10n.subscriptionSummaryCurrentPlan,
                child: Wrap(
                  spacing: 10,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      plan,
                      style: enjoyDisplayStyle(
                        context,
                        size: 26,
                        color: t.ink,
                        height: 1.2,
                      ),
                    ),
                    ?trailing,
                  ],
                ),
              ),
              _SummaryCell(
                overline: l10n.subscriptionSummaryStatus,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: active ? t.original : t.ink3,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 7),
                    Flexible(
                      child: Text(
                        active
                            ? l10n.subscriptionActive
                            : l10n.subscriptionInactive,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: tt.titleMedium?.copyWith(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: t.ink,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              _SummaryCell(
                overline: l10n.subscriptionSummaryExpiration,
                child: Text(
                  expiration,
                  style: tt.titleMedium?.copyWith(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: t.ink,
                  ),
                ),
              ),
              _SummaryCell(
                overline: l10n.subscriptionSummaryDailyCredits,
                child: Text(
                  creditsLabel,
                  style: enjoyMonoStyle(context, size: 15, color: t.ink),
                ),
              ),
            ];
            if (constraints.maxWidth < 560) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final (i, cell) in cells.indexed) ...[
                    if (i > 0) const SizedBox(height: 16),
                    cell,
                  ],
                ],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (i, cell) in cells.indexed) ...[
                  if (i > 0) const SizedBox(width: 24),
                  Expanded(child: cell),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _SummaryCell extends StatelessWidget {
  const _SummaryCell({required this.overline, required this.child});

  final String overline;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [EnjoyOverline(overline), const SizedBox(height: 14), child],
    );
  }
}
