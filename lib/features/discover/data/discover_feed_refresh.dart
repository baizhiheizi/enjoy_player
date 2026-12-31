/// Discover feed refresh pipeline and batch feed-entry persistence.
library;

import 'dart:async';

import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/features/discover/data/youtube_feed_api.dart';
import 'package:enjoy_player/features/discover/data/youtube_url_parser.dart';
import 'package:enjoy_player/features/discover/domain/feed_entry.dart';
import 'package:enjoy_player/features/discover/domain/worker_feed_exception.dart';

final _log = logNamed('discover.refresh');

const int _kRefreshChannelConcurrency = 4;

class DiscoverRefreshResult {
  const DiscoverRefreshResult({
    required this.refreshedChannels,
    required this.failedChannelIds,
  });

  final int refreshedChannels;
  final List<String> failedChannelIds;

  bool get hasFailures => failedChannelIds.isNotEmpty;
}

class YoutubeFeedFetchException implements Exception {
  YoutubeFeedFetchException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

/// Batch-upserts [entries] as feed rows for [channelId] in one SQLite commit.
Future<void> upsertDiscoverFeedEntries(
  AppDatabase db,
  String channelId,
  Iterable<FeedEntry> entries,
  DateTime fetchedAt,
) async {
  if (entries.isEmpty) return;
  await db.youtubeFeedEntryDao.upsertEntries([
    for (final entry in entries)
      YoutubeFeedEntryRow(
        videoId: entry.videoId,
        channelId: channelId,
        title: entry.title,
        thumbnailUrl: entry.thumbnailUrl,
        durationSeconds: entry.durationSeconds,
        publishedAt: entry.publishedAt,
        fetchedAt: fetchedAt,
      ),
  ]);
}

class DiscoverFeedRefresher {
  const DiscoverFeedRefresher({
    required this.db,
    required this.feedClient,
    required this.urlParser,
    required this.minRefreshInterval,
  });

  final AppDatabase db;
  final YoutubeFeedClient feedClient;
  final YoutubeUrlParser urlParser;
  final Duration minRefreshInterval;

  Future<DiscoverRefreshResult> refreshFeeds({bool force = false}) async {
    final subs = await db.youtubeChannelSubscriptionDao.listAll();
    if (subs.isEmpty) {
      return const DiscoverRefreshResult(
        refreshedChannels: 0,
        failedChannelIds: [],
      );
    }

    final now = DateTime.now();
    final work = <YoutubeChannelSubscriptionRow>[];
    for (final sub in subs) {
      if (!force &&
          sub.lastFetchedAt != null &&
          now.difference(sub.lastFetchedAt!) < minRefreshInterval) {
        continue;
      }
      work.add(sub);
    }
    if (work.isEmpty) {
      return const DiscoverRefreshResult(
        refreshedChannels: 0,
        failedChannelIds: [],
      );
    }

    final results = <(String, bool)>[];
    for (var i = 0; i < work.length; i += _kRefreshChannelConcurrency) {
      final batch = work.sublist(
        i,
        i + _kRefreshChannelConcurrency > work.length
            ? work.length
            : i + _kRefreshChannelConcurrency,
      );
      results.addAll(
        await Future.wait(
          batch.map((sub) => _refreshSingleSource(sub, fetchedAt: now)),
        ),
      );
    }

    var refreshed = 0;
    final failed = <String>[];
    for (final (channelId, success) in results) {
      if (success) {
        refreshed++;
      } else {
        failed.add(channelId);
      }
    }

    return DiscoverRefreshResult(
      refreshedChannels: refreshed,
      failedChannelIds: List.unmodifiable(failed),
    );
  }

  Future<(String, bool)> _refreshSingleSource(
    YoutubeChannelSubscriptionRow sub, {
    required DateTime fetchedAt,
  }) async {
    final id = sub.channelId;
    var feedUrl = sub.feedUrl;
    if (feedUrl == null || feedUrl.isEmpty) {
      feedUrl =
          '${urlParser.workerBaseUrl}/api/v1/youtube/channel/$id?format=json';
      _log.info('Repairing missing feed URL for subscription $id');
      await db.youtubeChannelSubscriptionDao.updateFeedUrl(id, feedUrl);
    }

    try {
      final result = await feedClient.fetchFeed(feedUrl);

      await db.transaction(() async {
        await upsertDiscoverFeedEntries(
          db,
          id,
          result.feedResult.entries,
          fetchedAt,
        );

        await db.youtubeChannelSubscriptionDao.upsert(
          YoutubeChannelSubscriptionRow(
            channelId: id,
            displayName: result.feedResult.displayName,
            thumbnailUrl: result.feedResult.iconUrl ?? sub.thumbnailUrl,
            source: sub.source,
            sourceType: sub.sourceType,
            feedUrl: feedUrl,
            subscribedAt: sub.subscribedAt,
            lastFetchedAt: fetchedAt,
            language: sub.language,
          ),
        );
      });

      return (id, true);
    } on WorkerFeedException catch (e) {
      _log.warning('Worker refresh failed for $id: ${e.message}');
      return (id, false);
    } catch (e, st) {
      _log.warning('Refresh failed for $id', e, st);
      return (id, false);
    }
  }
}
