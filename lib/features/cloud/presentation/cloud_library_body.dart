/// Remote cloud index tab bodies (paginated audio / video).
library;

import 'dart:async';

import 'package:enjoy_player/core/application/app_language_catalog.dart';
import 'package:enjoy_player/core/layout/enjoy_page_kind.dart';
import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/core/presentation/language_labels.dart';
import 'package:enjoy_player/core/presentation/loading_icon.dart';
import 'package:enjoy_player/core/presentation/relative_day_label.dart';
import 'package:enjoy_player/core/routing/player_navigation.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/generative_media_cover.dart';
import 'package:enjoy_player/core/theme/widgets/empty_state.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_button.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_refresh_indicator.dart';
import 'package:enjoy_player/core/theme/widgets/error_state.dart';
import 'package:enjoy_player/core/theme/widgets/media_card.dart';
import 'package:enjoy_player/core/theme/widgets/skeleton.dart';
import 'package:enjoy_player/core/utils/remote_thumbnail_url.dart';
import 'package:enjoy_player/core/utils/sliver_key_index.dart';
import 'package:enjoy_player/core/utils/time_format.dart';
import 'package:enjoy_player/core/utils/youtube_video_identity.dart';
import 'package:enjoy_player/features/auth/application/auth_controller.dart';
import 'package:enjoy_player/features/auth/domain/auth_state.dart';
import 'package:enjoy_player/features/auth/presentation/widgets/auth_required_callout.dart';
import 'package:enjoy_player/features/auth/presentation/widgets/signed_in_gate.dart';
import 'package:enjoy_player/features/cloud/application/cloud_providers.dart';
import 'package:enjoy_player/features/cloud/domain/cloud_pagination.dart';
import 'package:enjoy_player/features/cloud/domain/cloud_sort_order.dart';
import 'package:enjoy_player/features/cloud/domain/remote_library_item.dart';
import 'package:enjoy_player/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

part 'cloud_library_body_paged_list.dart';
part 'cloud_library_body_paged_media.dart';
part 'cloud_library_body_tiles.dart';

final _log = logNamed('CloudLibraryBody');

/// Current active playback media ID used to avoid duplicate hero artwork tags.
///
/// Wired in `app_composition_overrides.dart` so `cloud` does not import `player`.
final activePlaybackMediaIdProvider = Provider<String?>((ref) => null);

/// Paginated cloud catalog mounted inside the unified Library shell.
class CloudLibraryBody extends ConsumerStatefulWidget {
  const CloudLibraryBody({
    required this.tabController,
    this.horizontalInset,
    this.paneWidth,
    super.key,
  });

  final TabController tabController;
  final double? horizontalInset;
  final double? paneWidth;

  @override
  ConsumerState<CloudLibraryBody> createState() => CloudLibraryBodyState();
}

class CloudLibraryBodyState extends ConsumerState<CloudLibraryBody> {
  final _audios = _CloudPagedList();
  final _videos = _CloudPagedList();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_loadInitial());
    });
  }

  Future<void> _loadInitial() async {
    await Future.wait([
      _loadAudioPage(reset: true),
      _loadVideoPage(reset: true),
    ]);
  }

  Future<void> _loadAudioPage({required bool reset}) {
    final sortOrder = ref.read(cloudSortOrderProvider);
    return _loadPage(
      page: _audios,
      reset: reset,
      sortOrder: sortOrder,
      fetch: (page) => ref
          .read(cloudIndexRepositoryProvider)
          .fetchAudios(page: page, sortOrder: sortOrder),
    );
  }

  Future<void> _loadVideoPage({required bool reset}) {
    final sortOrder = ref.read(cloudSortOrderProvider);
    return _loadPage(
      page: _videos,
      reset: reset,
      sortOrder: sortOrder,
      fetch: (page) => ref
          .read(cloudIndexRepositoryProvider)
          .fetchVideos(page: page, sortOrder: sortOrder),
    );
  }

  Future<void> _loadPage({
    required _CloudPagedList page,
    required bool reset,
    required CloudSortOrder sortOrder,
    required Future<List<RemoteLibraryItem>> Function(int page) fetch,
  }) async {
    final auth = ref.read(authCtrlProvider).value;
    if (auth is! AuthSignedIn) return;
    await page.load(
      reset: reset,
      sortOrder: sortOrder,
      isMounted: () => mounted,
      setState: setState,
      fetch: fetch,
    );
  }

  /// Refreshes the video or audio tab matching [tabController.index].
  void refreshActiveTab() {
    if (widget.tabController.index == 0) {
      unawaited(_loadVideoPage(reset: true));
    } else {
      unawaited(_loadAudioPage(reset: true));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final resolvedPaneWidth =
        widget.paneWidth ?? MediaQuery.sizeOf(context).width;
    final resolvedInset =
        widget.horizontalInset ??
        EnjoyPageMetrics.of(
          context,
          kind: EnjoyPageKind.browse,
          paneWidth: resolvedPaneWidth,
        ).horizontalInset;
    ref.listen<CloudSortOrder>(cloudSortOrderProvider, (previous, next) {
      if (previous != next) unawaited(_loadInitial());
    });
    return SignedInGate(
      surface: AuthRequiredSurface.cloud,
      loading: const SkeletonMediaList(),
      builder: (context, _) => TabBarView(
        controller: widget.tabController,
        children: [
          _CloudPagedMedia(
            page: _videos,
            resetGeneration: _videos.resetGeneration,
            onLoadMore: () => _loadVideoPage(reset: false),
            onRefresh: () => _loadVideoPage(reset: true),
            skeleton: const SkeletonMediaGrid(),
            emptyTitle: l10n.cloudEmptyVideoTitle,
            emptySubtitle: l10n.cloudEmptyVideoSubtitle,
            contentBuilder: (context, scroll, page, onLoadMore) =>
                _cloudVideoPageContent(
                  context,
                  scroll,
                  page,
                  inset: resolvedInset,
                  paneWidth: resolvedPaneWidth,
                  onRetryLoadMore: onLoadMore,
                ),
          ),
          _CloudPagedMedia(
            page: _audios,
            resetGeneration: _audios.resetGeneration,
            onLoadMore: () => _loadAudioPage(reset: false),
            onRefresh: () => _loadAudioPage(reset: true),
            skeleton: const SkeletonMediaList(),
            emptyTitle: l10n.cloudEmptyAudioTitle,
            emptySubtitle: l10n.cloudEmptyAudioSubtitle,
            contentBuilder: (context, scroll, page, onLoadMore) =>
                _cloudAudioPageContent(
                  context,
                  scroll,
                  page,
                  inset: resolvedInset,
                  onRetryLoadMore: onLoadMore,
                ),
          ),
        ],
      ),
    );
  }
}

const _kCloudVideoKeyPrefix = 'cloud-video-';
const _kCloudAudioKeyPrefix = 'cloud-audio-';

Widget _cloudPaginationFooterSliver(
  BuildContext context,
  _CloudPagedList page,
  Future<void> Function() onRetryLoadMore,
) {
  final t = EnjoyThemeTokens.of(context);
  final l10n = AppLocalizations.of(context)!;
  if (page.loading && !page.done) {
    return SliverToBoxAdapter(
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: t.space16),
        child: const Center(child: LoadingIcon(size: 20)),
      ),
    );
  }
  if (page.error != null) {
    return SliverToBoxAdapter(
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: t.space12),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Flexible(
              child: Text(
                l10n.cloudLoadMoreFailed,
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: t.ink2),
              ),
            ),
            SizedBox(width: t.space8),
            EnjoyButton.ghost(
              size: EnjoyButtonSize.small,
              onPressed: () => unawaited(onRetryLoadMore()),
              child: Text(l10n.retry),
            ),
          ],
        ),
      ),
    );
  }
  return const SliverToBoxAdapter(child: SizedBox.shrink());
}

Widget _cloudVideoPageContent(
  BuildContext context,
  ScrollController scroll,
  _CloudPagedList page, {
  required double inset,
  required double paneWidth,
  required Future<void> Function() onRetryLoadMore,
}) {
  final t = EnjoyThemeTokens.of(context);
  final crossAxisExtent = (paneWidth - inset * 2).clamp(160.0, double.infinity);
  return CustomScrollView(
    controller: scroll,
    physics: const AlwaysScrollableScrollPhysics(),
    slivers: [
      SliverPadding(
        padding: EdgeInsets.fromLTRB(inset, t.space4, inset, t.space32),
        sliver: SliverGrid(
          gridDelegate: mediaCardTileGridDelegateForMinTileWidth(
            crossAxisExtent: crossAxisExtent,
            textScaler: MediaQuery.textScalerOf(context),
          ),
          delegate: mediaCardKeyedDelegate(
            items: page.items,
            keyPrefix: _kCloudVideoKeyPrefix,
            idOf: (item) => item.id,
            tileBuilder: (context, item) => _CloudVideoTile(item: item),
          ),
        ),
      ),
      _cloudPaginationFooterSliver(context, page, onRetryLoadMore),
    ],
  );
}

Widget _cloudAudioPageContent(
  BuildContext context,
  ScrollController scroll,
  _CloudPagedList page, {
  required double inset,
  required Future<void> Function() onRetryLoadMore,
}) {
  final t = EnjoyThemeTokens.of(context);
  return CustomScrollView(
    controller: scroll,
    physics: const AlwaysScrollableScrollPhysics(),
    slivers: [
      SliverPadding(
        padding: EdgeInsets.fromLTRB(inset, t.space4, inset, t.space32),
        sliver: DecoratedSliver(
          decoration: ShapeDecoration(
            color: t.paper,
            shape: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(t.radiusCard),
              side: BorderSide(color: t.line),
            ),
          ),
          sliver: SliverList(
            delegate: SliverChildBuilderDelegate(
              (context, index) {
                if (index.isOdd) {
                  return Divider(height: 1, thickness: 1, color: t.line);
                }
                final item = page.items[index ~/ 2];
                return _CloudAudioRow(
                  key: ValueKey<String>('$_kCloudAudioKeyPrefix${item.id}'),
                  item: item,
                );
              },
              childCount: page.items.isEmpty ? 0 : page.items.length * 2 - 1,
              findChildIndexCallback: sliverPrefixedIdLookup<RemoteLibraryItem>(
                items: page.items,
                prefix: _kCloudAudioKeyPrefix,
                idOf: (item) => item.id,
                indexMapper: (itemIndex) => itemIndex * 2,
              ),
            ),
          ),
        ),
      ),
      _cloudPaginationFooterSliver(context, page, onRetryLoadMore),
    ],
  );
}
