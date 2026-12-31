import 'package:enjoy_player/features/discover/application/discover_providers.dart';
import 'package:enjoy_player/features/discover/data/discover_repository.dart';
import 'package:enjoy_player/features/discover/domain/discover_channel.dart';
import 'package:enjoy_player/features/discover/domain/feed_entry.dart';

/// Offline [DiscoverRepository] exposing configurable streams and tracking
/// unsubscribe calls.
class FakeDiscoverRepository extends DiscoverRepository {
  FakeDiscoverRepository(
    super.db, {
    required super.libraryRepository,
    this.subscriptionsStream,
    this.timelineStream,
    this.channelFeedStream,
  });

  final Stream<List<DiscoverChannel>>? subscriptionsStream;
  final Stream<List<FeedEntry>>? timelineStream;
  final Stream<List<FeedEntry>>? channelFeedStream;
  int unsubscribeCalls = 0;

  @override
  Stream<List<DiscoverChannel>> watchSubscriptions() =>
      subscriptionsStream ?? const Stream.empty();

  @override
  Stream<List<FeedEntry>> watchTimeline() =>
      timelineStream ?? const Stream.empty();

  @override
  Stream<List<FeedEntry>> watchChannelFeed(String channelId) =>
      channelFeedStream ?? const Stream.empty();

  @override
  Future<void> unsubscribe(String channelId) async {
    unsubscribeCalls++;
  }
}

/// Inert [DiscoverRefreshState] that reports zero refreshed channels.
class FakeDiscoverRefreshState extends DiscoverRefreshState {
  FakeDiscoverRefreshState({this.refreshing = false});

  final bool refreshing;

  @override
  bool build() => refreshing;

  @override
  Future<DiscoverRefreshResult> refresh({bool force = false}) async =>
      const DiscoverRefreshResult(refreshedChannels: 0, failedChannelIds: []);
}
