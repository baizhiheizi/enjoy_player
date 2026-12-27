part of 'home_screen.dart';

const double _kOverviewSplitMinWidth = 856;
const double _kSideColumnMinWidth = 300;
const double _kSideCardsPairMinWidth = 560;
const double _kHeroStackBelow = 600;

/// Continue practicing (or the empty-library card) beside Today's goal and
/// Community; the side cards wrap below the hero on narrower panes. [width]
/// is the band's content width from the page metrics.
class _HomeOverview extends ConsumerWidget {
  const _HomeOverview({required this.hasRecents, required this.width});

  final bool hasRecents;
  final double width;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isSignedIn = ref.watch(authIsSignedInProvider);
    final resume = ref.watch(continuePracticeResumeProvider);

    final Widget? hero = resume != null
        ? ContinuePracticeCard(
            resume: resume,
            stacked: width < _kHeroStackBelow,
          )
        : hasRecents
        ? null
        : const _HomeEmptyCard();
    const goal = TodaysGoalCard();
    const community = CommunityActivityCard(outerPadding: EdgeInsets.zero);
    const todayFive = TodayFiveCard();
    const speechDna = SpeechDnaHomeEntryCard();

    if (!isSignedIn) return hero ?? const SizedBox.shrink();

    if (hero != null && width >= _kOverviewSplitMinWidth) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          todayFive,
          const SizedBox(height: 20),
          speechDna,
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(flex: 165, child: hero),
                const SizedBox(width: 20),
                Expanded(
                  flex: 100,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minWidth: _kSideColumnMinWidth,
                    ),
                    child: const Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [goal, SizedBox(height: 20), community],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    }

    final side = width >= _kSideCardsPairMinWidth
        ? const IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: goal),
                SizedBox(width: 20),
                Expanded(child: community),
              ],
            ),
          )
        : const Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [goal, SizedBox(height: 16), community],
          );
    final isFirstRun = resume == null && !hasRecents;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!isFirstRun) ...[todayFive, const SizedBox(height: 16), speechDna],
        if (hero != null) ...[hero, const SizedBox(height: 20)],
        if (isFirstRun) ...[todayFive, const SizedBox(height: 16), speechDna],
        side,
      ],
    );
  }
}

class _HomeEmptyCard extends ConsumerWidget {
  const _HomeEmptyCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final tt = Theme.of(context).textTheme;
    return EnjoyCard(
      radius: t.radiusCardLarge,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              l10n.homeEmptyTitle,
              style: enjoyDisplayStyle(context, size: 24, color: t.ink),
            ),
            const SizedBox(height: 8),
            Text(
              l10n.homeEmptyHint,
              style: tt.bodyMedium?.copyWith(fontSize: 14.5, color: t.ink2),
            ),
            const SizedBox(height: 18),
            EnjoyOptionRow(
              key: const ValueKey<String>('home-entry-sample'),
              leading: const EnjoyIconTile(
                icon: EnjoyIcons.playCircle,
                tone: EnjoyIconTileTone.brand,
              ),
              title: l10n.homeEntrySampleTitle,
              subtitle: l10n.homeEntrySampleHint,
              showSelectedCheck: false,
              trailing: Icon(
                EnjoyIcons.chevronRightDirectional,
                size: 16,
                color: t.ink3,
              ),
              onTap: () => unawaited(launchStarterSample(context, ref)),
            ),
            Divider(height: 1, thickness: 1, color: t.line),
            EnjoyOptionRow(
              key: const ValueKey<String>('home-entry-craft'),
              leading: const EnjoyIconTile(
                icon: EnjoyIcons.sparkle,
                tone: EnjoyIconTileTone.original,
              ),
              title: l10n.homeEntryCraftTitle,
              subtitle: l10n.homeEntryCraftHint,
              showSelectedCheck: false,
              trailing: Icon(
                EnjoyIcons.chevronRightDirectional,
                size: 16,
                color: t.ink3,
              ),
              onTap: () {
                logHomeEntrySelected('craft', ref: ref);
                unawaited(context.push('/craft'));
              },
            ),
            Divider(height: 1, thickness: 1, color: t.line),
            Builder(
              builder: (anchor) => EnjoyOptionRow(
                key: const ValueKey<String>('home-entry-own-media'),
                leading: const EnjoyIconTile(
                  icon: EnjoyIcons.folder,
                  tone: EnjoyIconTileTone.neutral,
                ),
                title: l10n.homeEntryOwnMediaTitle,
                subtitle: l10n.homeEntryOwnMediaHint,
                showSelectedCheck: false,
                trailing: Icon(
                  EnjoyIcons.chevronRightDirectional,
                  size: 16,
                  color: t.ink3,
                ),
                onTap: () {
                  logHomeEntrySelected('own_media', ref: ref);
                  unawaited(showImportChooser(context, ref, anchor: anchor));
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
