import 'package:enjoy_player/features/discover/application/discover_providers.dart';
import 'package:enjoy_player/features/discover/data/discover_repository.dart';
import 'package:enjoy_player/features/discover/domain/discover_channel.dart';
import 'package:enjoy_player/features/discover/domain/feed_entry.dart';

/// Offline [DiscoverRepository] exposing empty streams by default.
class FakeDiscoverRepository extends DiscoverRepository {
  FakeDiscoverRepository(super.db, {required super.libraryRepository});

  @override
  Stream<List<DiscoverChannel>> watchSubscriptions() => const Stream.empty();

  @override
  Stream<List<FeedEntry>> watchTimeline() => const Stream.empty();

  @override
  Stream<List<FeedEntry>> watchChannelFeed(String channelId) =>
      const Stream.empty();
}

/// Inert [DiscoverRefreshState] that reports zero refreshed channels.
class FakeDiscoverRefreshState extends DiscoverRefreshState {
  @override
  bool build() => false;

  @override
  Future<DiscoverRefreshResult> refresh({bool force = false}) async =>
      const DiscoverRefreshResult(refreshedChannels: 0, failedChannelIds: []);
}
