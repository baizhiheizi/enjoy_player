part of 'home_screen.dart';

/// Home editorial header — a time-of-day greeting under a date overline,
/// with the Craft + Import actions (icon-only on narrow panes). Shared by the
/// loaded and loading scroll views so both stay in sync.
class _HomeHeader extends ConsumerWidget {
  const _HomeHeader({required this.metrics});

  final EnjoyPageMetrics metrics;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final now = DateTime.now();
    final greeting = now.hour < 12
        ? l10n.homeGreetingMorning
        : now.hour < 18
        ? l10n.homeGreetingAfternoon
        : l10n.homeGreetingEvening;
    final name = ref.watch(
      authCtrlProvider.select(
        (a) => a.maybeWhen(
          data: (s) => s is AuthSignedIn ? s.profile.name.trim() : null,
          orElse: () => null,
        ),
      ),
    );
    final firstName = (name == null || name.isEmpty)
        ? null
        : name.split(_homeNameWhitespaceRegExp).first;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final narrow = metrics.paneWidth < t.breakpointCompact;
    final scaleNamedGreeting = metrics.paneWidth < 400 && firstName != null;

    final header = EditorialHeader(
      metrics: metrics,
      widthMode: EditorialHeaderWidthMode.browse,
      compact: scaleNamedGreeting,
      padding: scaleNamedGreeting
          ? EdgeInsets.fromLTRB(
              metrics.horizontalInset,
              t.space20,
              metrics.horizontalInset,
              t.space20,
            )
          : null,
      overline: cachedDateFormat('MMMMEEEEd', locale).format(now),
      title: firstName == null
          ? greeting
          : l10n.homeGreetingNamed(greeting, firstName),
      trailing: _HomeHeaderActions(
        narrow: narrow,
        onCraft: () => context.push('/craft'),
        onImport: (anchor) => showImportChooser(context, ref, anchor: anchor),
      ),
    );

    if (!scaleNamedGreeting) return header;
    final theme = Theme.of(context);
    return Theme(
      data: theme.copyWith(
        textTheme: theme.textTheme.copyWith(
          headlineMedium: enjoyDisplayStyle(context, size: 28, height: 1.12),
        ),
      ),
      child: header,
    );
  }
}

final RegExp _homeNameWhitespaceRegExp = RegExp(r'\s+');

/// Home header trailing actions — Craft entry + Import.
class _HomeHeaderActions extends ConsumerWidget {
  const _HomeHeaderActions({
    required this.narrow,
    required this.onCraft,
    required this.onImport,
  });

  final bool narrow;
  final VoidCallback onCraft;
  final void Function(BuildContext? anchor) onImport;

  void _act(WidgetRef ref, OnboardingTipId tip, VoidCallback action) {
    unawaited(
      ref.read(onboardingControllerProvider.notifier).onTargetActed(tip),
    );
    action();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    void craft() => _act(ref, OnboardingTipId.homeCraft, onCraft);
    void import(BuildContext anchor) =>
        _act(ref, OnboardingTipId.homeImport, () => onImport(anchor));
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        OnboardingTarget(
          tipId: OnboardingTipId.homeCraft,
          onTargetAction: onCraft,
          child: narrow
              ? EnjoyIconButton(
                  icon: EnjoyIcons.pencil,
                  tooltip: l10n.homeCraftAction,
                  onPressed: craft,
                )
              : EnjoyButton.secondary(
                  icon: EnjoyIcons.pencil,
                  onPressed: craft,
                  child: Text(l10n.homeCraftAction),
                ),
        ),
        SizedBox(width: t.space8),
        OnboardingTarget(
          tipId: OnboardingTipId.homeImport,
          onTargetAction: () => onImport(null),
          child: Builder(
            builder: (anchor) => narrow
                ? EnjoyIconButton(
                    icon: EnjoyIcons.add,
                    tooltip: l10n.actionImport,
                    variant: EnjoyButtonVariant.primary,
                    onPressed: () => import(anchor),
                  )
                : EnjoyButton.primary(
                    icon: EnjoyIcons.add,
                    onPressed: () => import(anchor),
                    child: Text(l10n.actionImport),
                  ),
          ),
        ),
      ],
    );
  }
}
