part of 'vocabulary_screen.dart';

class _HeaderActions extends ConsumerWidget {
  const _HeaderActions({
    required this.due,
    required this.compact,
    required this.signedIn,
    required this.syncing,
    required this.onRefresh,
    required this.onMobileSync,
  });

  final int due;
  final bool compact;
  final bool signedIn;
  final bool syncing;
  final VoidCallback onRefresh;
  final VoidCallback onMobileSync;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);

    if (compact) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          EnjoyIconButton(
            key: const ValueKey('vocabulary-mobile-add'),
            icon: EnjoyIcons.add,
            variant: EnjoyButtonVariant.secondary,
            size: t.iconButtonSizePhone,
            tooltip: l10n.vocabularyAddWord,
            onPressed: () => unawaited(showVocabularyAddWordSheet(context)),
          ),
          const SizedBox(width: 6),
          _MobileOverflowMenu(
            syncing: syncing,
            onSync: onMobileSync,
            onExportAnki: () =>
                unawaited(showVocabularyAnkiExportDialog(context)),
          ),
        ],
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (isDesktop && signedIn) ...[
          _DesktopSyncButton(syncing: syncing, onRefresh: onRefresh),
          const SizedBox(width: 8),
        ],
        EnjoyButton.secondary(
          icon: EnjoyIcons.add,
          onPressed: () => unawaited(showVocabularyAddWordSheet(context)),
          child: Text(l10n.vocabularyAddWord),
        ),
        const SizedBox(width: 8),
        _AnkiExportButton(
          onPressed: () => unawaited(showVocabularyAnkiExportDialog(context)),
        ),
        if (due > 0) ...[
          const SizedBox(width: 8),
          EnjoyButton.brand(
            onPressed: () => startVocabularyReview(
              context,
              ref,
              const ReviewSelectionOptions(mode: VocabularyReviewMode.due),
            ),
            child: Text(l10n.vocabularyReviewDueAction(due)),
          ),
        ],
      ],
    );
  }
}

class _HeaderActionsWrap extends ConsumerWidget {
  const _HeaderActionsWrap({
    required this.due,
    required this.signedIn,
    required this.syncing,
    required this.onRefresh,
  });

  final int due;
  final bool signedIn;
  final bool syncing;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (due > 0)
          EnjoyButton.brand(
            onPressed: () => startVocabularyReview(
              context,
              ref,
              const ReviewSelectionOptions(mode: VocabularyReviewMode.due),
            ),
            child: Text(l10n.vocabularyReviewDueAction(due)),
          ),
        EnjoyButton.secondary(
          icon: EnjoyIcons.add,
          onPressed: () => unawaited(showVocabularyAddWordSheet(context)),
          child: Text(l10n.vocabularyAddWord),
        ),
        _AnkiExportButton(
          onPressed: () => unawaited(showVocabularyAnkiExportDialog(context)),
        ),
        if (isDesktop && signedIn)
          _DesktopSyncButton(syncing: syncing, onRefresh: onRefresh),
      ],
    );
  }
}

class _DesktopSyncButton extends StatelessWidget {
  const _DesktopSyncButton({required this.syncing, required this.onRefresh});

  final bool syncing;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    if (syncing) {
      return SizedBox(
        width: 40,
        height: 40,
        child: Center(child: LoadingIcon(size: 18, color: t.brandInk)),
      );
    }
    return EnjoyIconButton(
      icon: EnjoyIcons.refresh,
      tooltip: l10n.lookupRefresh,
      onPressed: onRefresh,
    );
  }
}

class _AnkiExportButton extends StatelessWidget {
  const _AnkiExportButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return EnjoyButton.secondary(
      icon: EnjoyIcons.download,
      onPressed: onPressed,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(l10n.vocabularyExportToAnki),
          const SizedBox(width: 8),
          EnjoyTierBadge(
            label: l10n.vocabularyProBadge,
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
          ),
        ],
      ),
    );
  }
}

class _MobileOverflowMenu extends StatelessWidget {
  const _MobileOverflowMenu({
    required this.syncing,
    required this.onSync,
    required this.onExportAnki,
  });

  final bool syncing;
  final VoidCallback onSync;
  final VoidCallback onExportAnki;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final cs = Theme.of(context).colorScheme;
    final size = t.iconButtonSizePhone;
    final radius = size * 0.32;
    return Material(
      color: t.paper,
      shape: RoundedSuperellipseBorder(
        borderRadius: BorderRadius.circular(radius),
        side: BorderSide(color: t.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: PopupMenuButton<String>(
        key: const ValueKey('vocabulary-mobile-more'),
        tooltip: l10n.playerMore,
        onSelected: (value) {
          if (value == 'export') {
            onExportAnki();
          } else if (value == 'sync') {
            onSync();
          }
        },
        itemBuilder: (context) => [
          PopupMenuItem<String>(
            value: 'export',
            child: Row(
              children: [
                Icon(EnjoyIcons.download, size: 18, color: t.ink2),
                const SizedBox(width: 10),
                Flexible(child: Text(l10n.vocabularyExportToAnki)),
                const SizedBox(width: 8),
                EnjoyTierBadge(
                  label: l10n.vocabularyProBadge,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                ),
              ],
            ),
          ),
          PopupMenuItem<String>(
            value: 'sync',
            enabled: !syncing,
            child: Row(
              children: [
                if (syncing)
                  LoadingIcon(size: 16, strokeWidth: 2, color: t.brandInk)
                else
                  Icon(EnjoyIcons.refresh, size: 18, color: t.ink2),
                const SizedBox(width: 10),
                Flexible(child: Text(l10n.lookupRefresh)),
              ],
            ),
          ),
        ],
        child: SizedBox(
          width: size,
          height: size,
          child: Center(
            child: Icon(
              EnjoyIcons.more,
              size: size * 0.48,
              color: cs.onSurface,
            ),
          ),
        ),
      ),
    );
  }
}

class _VocabularyLoadingSkeleton extends StatelessWidget {
  const _VocabularyLoadingSkeleton({required this.narrow});

  final bool narrow;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final duePlaceholder = EnjoyCard(
      padding: EdgeInsets.all(t.space20),
      child: Row(
        children: [
          Skeleton.box(
            width: narrow ? 52 : 72,
            height: narrow ? 52 : 72,
            borderRadius: BorderRadius.circular(t.radiusTile),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Skeleton.line(width: 120, height: 28),
                const SizedBox(height: 10),
                Skeleton.line(width: 180, height: 12),
              ],
            ),
          ),
        ],
      ),
    );
    final statsPlaceholder = EnjoyCard(
      padding: EdgeInsets.all(t.space20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Skeleton.line(width: 100, height: 12),
          const SizedBox(height: 14),
          Skeleton.box(
            width: double.infinity,
            height: 10,
            borderRadius: BorderRadius.circular(5),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(child: Skeleton.line(width: 60, height: 22)),
              const SizedBox(width: 12),
              Expanded(child: Skeleton.line(width: 60, height: 22)),
            ],
          ),
        ],
      ),
    );

    return SkeletonTickerHost(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (narrow) ...[
            duePlaceholder,
            const SizedBox(height: 16),
            statsPlaceholder,
          ] else
            Row(
              children: [
                Expanded(flex: 12, child: duePlaceholder),
                const SizedBox(width: 20),
                Expanded(flex: 20, child: statsPlaceholder),
              ],
            ),
          const SizedBox(height: 24),
          EnjoyCard(
            child: Column(
              children: [
                for (var i = 0; i < 4; i++)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 16,
                    ),
                    decoration: BoxDecoration(
                      border: i == 3
                          ? null
                          : Border(bottom: BorderSide(color: t.line)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Skeleton.line(width: 140, height: 18),
                        const SizedBox(height: 8),
                        Skeleton.line(width: 240, height: 12),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
