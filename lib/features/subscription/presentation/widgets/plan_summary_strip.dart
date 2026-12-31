part of 'subscription_status_card.dart';

/// Flat four-cell summary card (the `Subscription` board's status strip).
class _PlanSummaryStrip extends StatelessWidget {
  const _PlanSummaryStrip({
    required this.plan,
    required this.active,
    required this.expiration,
    required this.creditsLabel,
    this.trailing,
    this.footer,
  });

  final String plan;
  final bool active;
  final String expiration;
  final String creditsLabel;
  final Widget? trailing;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    final valueStyle = tt.titleMedium?.copyWith(
      fontSize: 15,
      fontWeight: FontWeight.w600,
      color: t.ink,
      height: 1.25,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    return EnjoyCard(
      clip: true,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 560;
          final hPad = compact ? 18.0 : 24.0;
          final vPad = compact ? 18.0 : 22.0;

          final cells = <Widget>[
            _SummaryCell(
              overline: l10n.subscriptionSummaryCurrentPlan,
              alignBaseline: !compact,
              child: Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    plan,
                    style: enjoyDisplayStyle(
                      context,
                      size: compact ? 22 : 26,
                      color: t.ink,
                      height: 1.15,
                    ),
                  ),
                  ?trailing,
                ],
              ),
            ),
            _SummaryCell(
              overline: l10n.subscriptionSummaryStatus,
              alignBaseline: !compact,
              child: Padding(
                padding: EdgeInsets.only(bottom: compact ? 0 : 2),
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
                        style: valueStyle,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            _SummaryCell(
              overline: l10n.subscriptionSummaryExpiration,
              alignBaseline: !compact,
              child: Padding(
                padding: EdgeInsets.only(bottom: compact ? 0 : 2),
                child: Text(
                  expiration,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: valueStyle,
                ),
              ),
            ),
            _SummaryCell(
              overline: l10n.subscriptionSummaryDailyCredits,
              alignBaseline: !compact,
              child: Padding(
                padding: EdgeInsets.only(bottom: compact ? 0 : 2),
                child: Text(
                  creditsLabel,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: valueStyle,
                ),
              ),
            ),
          ];

          final Widget grid = compact
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: cells[0]),
                        SizedBox(width: t.space16),
                        Expanded(child: cells[1]),
                      ],
                    ),
                    SizedBox(height: t.space16),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: cells[2]),
                        SizedBox(width: t.space16),
                        Expanded(child: cells[3]),
                      ],
                    ),
                  ],
                )
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final (i, cell) in cells.indexed) ...[
                      if (i > 0) const SizedBox(width: 24),
                      Expanded(child: cell),
                    ],
                  ],
                );

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: EdgeInsets.symmetric(horizontal: hPad, vertical: vPad),
                child: grid,
              ),
              if (footer != null) ...[
                Divider(height: 1, thickness: 1, color: t.line),
                Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: hPad,
                    vertical: t.space16,
                  ),
                  child: footer!,
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _SummaryCell extends StatelessWidget {
  const _SummaryCell({
    required this.overline,
    required this.child,
    required this.alignBaseline,
  });

  final String overline;
  final Widget child;
  final bool alignBaseline;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        EnjoyOverline(overline),
        SizedBox(height: alignBaseline ? 10 : 8),
        if (alignBaseline)
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 32),
            child: Align(
              alignment: AlignmentDirectional.bottomStart,
              child: child,
            ),
          )
        else
          child,
      ],
    );
  }
}
