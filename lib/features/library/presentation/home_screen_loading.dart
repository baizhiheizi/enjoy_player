part of 'home_screen.dart';

/// Home layout while [libraryHomeRecentsProvider] has not emitted yet — mirrors
/// the loaded overview band and recent media grid without firing insight DB
/// queries before media emits.
class _HomeLoadingScrollView extends ConsumerWidget {
  const _HomeLoadingScrollView({required this.metrics});

  final EnjoyPageMetrics metrics;

  static const int _kSkeletonTileCount = 8;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final t = EnjoyThemeTokens.of(context);
    final gutter = metrics.horizontalInset;
    final contentWidth = math.max(0.0, metrics.paneWidth - gutter * 2);

    return SkeletonTickerHost(
      child: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(child: _HomeHeader(metrics: metrics)),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(gutter, t.space12, gutter, 0),
            sliver: SliverToBoxAdapter(
              child: _HomeOverviewSkeleton(width: contentWidth),
            ),
          ),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(gutter, 44, gutter, 18),
            sliver: SliverToBoxAdapter(
              child: EnjoySectionHeader(title: l10n.homeRecentMedia),
            ),
          ),
          SliverPadding(
            padding: EdgeInsets.symmetric(horizontal: gutter),
            sliver: SliverLayoutBuilder(
              builder: (context, gridConstraints) {
                return SliverGrid(
                  gridDelegate: mediaCardTileGridDelegateForMinTileWidth(
                    crossAxisExtent: gridConstraints.crossAxisExtent,
                    textScaler: MediaQuery.textScalerOf(context),
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (context, index) => const _HomeRecentGridSkeletonTile(),
                    childCount: _kSkeletonTileCount,
                  ),
                );
              },
            ),
          ),
          SliverToBoxAdapter(child: SizedBox(height: t.space24)),
        ],
      ),
    );
  }
}

class _HomeOverviewSkeleton extends StatelessWidget {
  const _HomeOverviewSkeleton({required this.width});

  final double width;

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    final compact = width < t.breakpointCompact;
    final pad = compact ? t.space16 : t.space20;

    final hero = EnjoyCard(
      radius: t.radiusCardLarge,
      child: Padding(
        padding: EdgeInsets.all(pad),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Skeleton.line(width: 96, height: 11),
            SizedBox(height: t.space12),
            Skeleton.line(width: double.infinity, height: 20),
            SizedBox(height: t.space8),
            Skeleton.line(width: 180, height: 13),
            SizedBox(height: t.space16),
            Skeleton.line(width: double.infinity, height: 16),
            SizedBox(height: t.space8),
            Skeleton.line(width: 220, height: 16),
            SizedBox(height: t.space20),
            Skeleton.box(
              width: 112,
              height: t.controlHeight,
              borderRadius: BorderRadius.circular(t.radiusControl),
            ),
          ],
        ),
      ),
    );

    Widget insightSkeleton() => EnjoyCard(
      child: Padding(
        padding: EdgeInsets.all(pad),
        child: Row(
          children: [
            Skeleton.circle(diameter: 56),
            SizedBox(width: t.space16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Skeleton.line(width: 84, height: 11),
                  SizedBox(height: t.space8),
                  Skeleton.line(width: double.infinity, height: 15),
                  SizedBox(height: t.space8),
                  Skeleton.line(width: 110, height: 12),
                ],
              ),
            ),
          ],
        ),
      ),
    );

    if (width >= _kOverviewSplitMinWidth) {
      return KeyedSubtree(
        key: const ValueKey<String>('home-loading-overview'),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: _kHeroFlex, child: hero),
            const SizedBox(width: 20),
            Expanded(
              flex: _kSideFlex,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  insightSkeleton(),
                  const SizedBox(height: 20),
                  insightSkeleton(),
                ],
              ),
            ),
          ],
        ),
      );
    }

    final side = width >= _kSideCardsPairMinWidth
        ? Row(
            children: [
              Expanded(child: insightSkeleton()),
              const SizedBox(width: 20),
              Expanded(child: insightSkeleton()),
            ],
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              insightSkeleton(),
              const SizedBox(height: 16),
              insightSkeleton(),
            ],
          );

    return KeyedSubtree(
      key: const ValueKey<String>('home-loading-overview'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [hero, const SizedBox(height: 16), side],
      ),
    );
  }
}

class _HomeRecentGridSkeletonTile extends StatelessWidget {
  const _HomeRecentGridSkeletonTile();

  @override
  Widget build(BuildContext context) {
    final t = EnjoyThemeTokens.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        AspectRatio(
          aspectRatio: 16 / 9,
          child: ClipRSuperellipse(
            borderRadius: BorderRadius.circular(t.radiusTile),
            child: Skeleton.box(
              width: double.infinity,
              height: double.infinity,
            ),
          ),
        ),
        const SizedBox(height: 10),
        Skeleton.line(width: double.infinity, height: 14),
        SizedBox(height: t.space4 + 2),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: Skeleton.line(width: 88, height: 12),
        ),
      ],
    );
  }
}
