import 'package:drift/drift.dart';
import 'package:enjoy_player/core/utils/stream_distinct.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/tables/youtube_channel_subscriptions.dart';
import 'package:enjoy_player/data/db/youtube_subscription_source.dart';
import 'package:flutter/foundation.dart';

part 'youtube_channel_subscription_dao.g.dart';

@DriftAccessor(tables: [YoutubeChannelSubscriptions])
class YoutubeChannelSubscriptionDao extends DatabaseAccessor<AppDatabase>
    with _$YoutubeChannelSubscriptionDaoMixin {
  YoutubeChannelSubscriptionDao(super.db);

  /// Watches subscriptions ordered by display name and channel ID.
  /// Unbounded by default so subscriptions are never silently dropped.
  Stream<List<YoutubeChannelSubscriptionRow>> watchAll({int? limit}) {
    final query = select(youtubeChannelSubscriptions)
      ..orderBy([
        (t) => OrderingTerm.asc(t.displayName),
        (t) => OrderingTerm.asc(t.channelId),
      ]);
    if (limit != null) {
      query.limit(limit);
    }
    return query.watch().distinctBy(listEquals);
  }

  Future<List<YoutubeChannelSubscriptionRow>> listAll() =>
      select(youtubeChannelSubscriptions).get();

  Future<YoutubeChannelSubscriptionRow?> getByChannelId(String channelId) =>
      (select(
        youtubeChannelSubscriptions,
      )..where((t) => t.channelId.equals(channelId))).getSingleOrNull();

  Future<void> upsert(YoutubeChannelSubscriptionRow row) =>
      into(youtubeChannelSubscriptions)
          .insert(row, mode: InsertMode.insertOrReplace);

  Future<void> deleteChannelId(String channelId) => (delete(
    youtubeChannelSubscriptions,
  )..where((t) => t.channelId.equals(channelId))).go();

  Future<void> _writeForChannel(
    String channelId,
    YoutubeChannelSubscriptionsCompanion fields,
  ) => (update(
    youtubeChannelSubscriptions,
  )..where((t) => t.channelId.equals(channelId))).write(fields);

  Future<void> touchLastFetched(String channelId, DateTime fetchedAt) =>
      _writeForChannel(
        channelId,
        YoutubeChannelSubscriptionsCompanion(lastFetchedAt: Value(fetchedAt)),
      );

  Future<void> updateDisplayName(String channelId, String displayName) =>
      _writeForChannel(
        channelId,
        YoutubeChannelSubscriptionsCompanion(displayName: Value(displayName)),
      );

  Future<void> updateThumbnail(String channelId, String? thumbnailUrl) =>
      _writeForChannel(
        channelId,
        YoutubeChannelSubscriptionsCompanion(thumbnailUrl: Value(thumbnailUrl)),
      );

  Future<void> updateLanguage(String channelId, String language) =>
      _writeForChannel(
        channelId,
        YoutubeChannelSubscriptionsCompanion(language: Value(language)),
      );

  Future<void> updateSourceType(
    String channelId,
    YoutubeSourceType sourceType,
  ) => _writeForChannel(
    channelId,
    YoutubeChannelSubscriptionsCompanion(sourceType: Value(sourceType)),
  );

  Future<void> updateFeedUrl(String channelId, String? feedUrl) =>
      _writeForChannel(
        channelId,
        YoutubeChannelSubscriptionsCompanion(feedUrl: Value(feedUrl)),
      );
}
