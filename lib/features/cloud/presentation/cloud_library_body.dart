/// Remote cloud index tab bodies (paginated audio / video).
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:enjoy_player/core/application/app_language_catalog.dart';
import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/core/notices/app_notice.dart';
import 'package:enjoy_player/core/presentation/language_labels.dart';
import 'package:enjoy_player/core/presentation/loading_icon.dart';
import 'package:enjoy_player/core/routing/player_navigation.dart';
import 'package:enjoy_player/core/theme/enjoy_icons.dart';
import 'package:enjoy_player/core/theme/enjoy_tokens.dart';
import 'package:enjoy_player/core/theme/generative_media_cover.dart';
import 'package:enjoy_player/core/theme/widgets/empty_state.dart';
import 'package:enjoy_player/core/theme/widgets/enjoy_refresh_indicator.dart';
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
  const CloudLibraryBody({required this.tabController, super.key});

  final TabController tabController;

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
            contentBuilder: _cloudVideoPageContent,
          ),
          _CloudPagedMedia(
            page: _audios,
            resetGeneration: _audios.resetGeneration,
            onLoadMore: () => _loadAudioPage(reset: false),
            onRefresh: () => _loadAudioPage(reset: true),
            skeleton: const SkeletonMediaList(),
            emptyTitle: l10n.cloudEmptyAudioTitle,
            emptySubtitle: l10n.cloudEmptyAudioSubtitle,
            contentBuilder: _cloudAudioPageContent,
          ),
        ],
      ),
    );
  }
}

const _kCloudVideoKeyPrefix = 'cloud-video-';
const _kCloudAudioKeyPrefix = 'cloud-audio-';

Widget _cloudVideoPageContent(
  BuildContext context,
  ScrollController scroll,
  _CloudPagedList page,
) {
  final t = EnjoyThemeTokens.of(context);
  return LayoutBuilder(
    builder: (context, constraints) {
      final crossAxisExtent = constraints.maxWidth - t.space16 * 2;
      return GridView.builder(
        controller: scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.all(t.space16),
        gridDelegate: mediaCardTileGridDelegateForMaxTileWidth(
          crossAxisExtent: crossAxisExtent,
        ),
        itemCount: page.items.length + (page.loading && !page.done ? 1 : 0),
        findChildIndexCallback: (key) => findSliverIndexByPrefixedId(
          items: page.items,
          key: key,
          prefix: _kCloudVideoKeyPrefix,
          idOf: (item) => item.id,
        ),
        itemBuilder: (context, index) {
          if (index >= page.items.length) {
            return Center(
              child: Padding(
                padding: EdgeInsets.all(t.space24),
                child: Skeleton.circle(diameter: 32),
              ),
            );
          }
          final item = page.items[index];
          return Align(
            key: ValueKey<String>('$_kCloudVideoKeyPrefix${item.id}'),
            alignment: Alignment.topCenter,
            child: _CloudVideoTile(item: item),
          );
        },
      );
    },
  );
}

Widget _cloudAudioPageContent(
  BuildContext context,
  ScrollController scroll,
  _CloudPagedList page,
) {
  final t = EnjoyThemeTokens.of(context);
  return ListView.custom(
    controller: scroll,
    physics: const AlwaysScrollableScrollPhysics(),
    padding: EdgeInsets.fromLTRB(t.space16, t.space8, t.space16, t.space24),
    childrenDelegate: SliverChildBuilderDelegate(
      (context, index) {
        if (index == page.items.length * 2) {
          if (page.loading) {
            return Padding(
              padding: EdgeInsets.all(t.space16),
              child: Center(child: Skeleton.circle(diameter: 28)),
            );
          }
          return const SizedBox.shrink();
        }
        if (index.isOdd) return SizedBox(height: t.space8);
        final item = page.items[index ~/ 2];
        return _CloudAudioRow(
          key: ValueKey<String>('$_kCloudAudioKeyPrefix${item.id}'),
          item: item,
        );
      },
      childCount: page.items.length * 2 + 1,
      findChildIndexCallback: sliverPrefixedIdLookup<RemoteLibraryItem>(
        items: page.items,
        prefix: _kCloudAudioKeyPrefix,
        idOf: (item) => item.id,
        indexMapper: (itemIndex) => itemIndex * 2,
      ),
    ),
  );
}
