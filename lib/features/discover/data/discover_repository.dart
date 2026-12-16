/// Discover feeds: subscriptions, RSS refresh, add-to-library bridge.
library;

import 'dart:async';

import 'package:enjoy_player/core/application/app_language_catalog.dart';
import 'package:enjoy_player/core/cache/lru_store.dart';
import 'package:enjoy_player/core/logging/log.dart';
import 'package:flutter/foundation.dart';
import 'package:enjoy_player/core/utils/stream_distinct.dart';
import 'package:enjoy_player/data/api/services/ai/youtube_feed_api.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/media_registry.dart';
import 'package:enjoy_player/data/db/youtube_subscription_source.dart';
import 'package:enjoy_player/features/library/data/library_repository.dart';
import 'package:http/http.dart' as http;

import '../domain/discover_channel.dart';
import '../domain/feed_entry.dart';
import '../domain/recommended_channel.dart';
import '../domain/youtube_source.dart';
import 'discover_feed_refresh.dart';
import 'recommended_channels_loader.dart';
import 'youtube_url_parser.dart';

export 'discover_feed_refresh.dart'
    show DiscoverRefreshResult, YoutubeFeedFetchException;

final _log = logNamed('discover.repository');

/// Maximum number of distinct channel avatars to keep in memory.
/// LinkedHashMap-based LRU; oldest unread entry is evicted on insert.
const int _kAvatarCacheCapacity = 256;

class DiscoverRepository {
  /// [libraryRepository] is required: "add feed entry to library" is a core
  /// discover action, and the old `bindLibraryRepository` let a repository
  /// exist unwired until something called it (issue #764 candidate 6).
  DiscoverRepository(
    this._db, {
    required MediaLibraryRepository libraryRepository,
    http.Client? httpClient,
    RecommendedChannelsLoader? recommendedLoader,
    YoutubeFeedClient? feedClient,
    YoutubeUrlParser? urlParser,
    // ignore: prefer_initializing_formals
  }) : _libraryRepository = libraryRepository,
       _recommendedLoader = recommendedLoader ?? RecommendedChannelsLoader(),
       _feedClient = feedClient ?? YoutubeFeedClient(httpClient: httpClient),
       _urlParser = urlParser ?? YoutubeUrlParser();

  final AppDatabase _db;
  final RecommendedChannelsLoader _recommendedLoader;
  final YoutubeFeedClient _feedClient;
  final YoutubeUrlParser _urlParser;
  final MediaLibraryRepository _libraryRepository;

  /// Bounded LRU cache for channel avatar URLs. TTL is generous: avatar
  /// URLs change only when the channel owner swaps their photo, which is
  /// effectively never at app-runtime. Prevents unbounded growth on a
  /// user who subscribes / unsubscribes many channels.
  final L1Store<String, String> _avatarUrlCache = L1Store<String, String>(
    capacity: _kAvatarCacheCapacity,
    ttl: _avatarCacheTtl,
  );

  static const Duration _avatarCacheTtl = Duration(hours: 6);

  static const minRefreshInterval = Duration(hours: 1);
  static const rssFeedBase =
      'https://www.youtube.com/feeds/videos.xml?channel_id=';

  Future<List<RecommendedChannel>> loadRecommendedChannels() =>
      _recommendedLoader.load();

  Stream<List<DiscoverChannel>> watchSubscriptions() {
    return _db.youtubeChannelSubscriptionDao
        .watchAll()
        .map((rows) => rows.map(_mapSubscription).toList(growable: false))
        .distinctBy(listEquals);
  }

  Stream<List<FeedEntry>> watchTimeline() {
    return _db.youtubeFeedEntryDao
        .watchTimeline()
        .map((rows) => rows.map(_mapFeedEntry).toList(growable: false))
        .distinctBy(listEquals);
  }

  Stream<List<FeedEntry>> watchChannelFeed(String channelId) {
    return _db.youtubeFeedEntryDao
        .watchForChannel(channelId)
        .map((rows) => rows.map(_mapFeedEntry).toList(growable: false))
        .distinctBy(listEquals);
  }

  Future<DiscoverChannel?> getSubscription(String channelId) async {
    final row = await _db.youtubeChannelSubscriptionDao.getByChannelId(
      channelId,
    );
    return row == null ? null : _mapSubscription(row);
  }

  Future<void> subscribeRecommended(RecommendedChannel channel) async {
    await subscribeChannel(
      channelId: channel.channelId,
      displayName: channel.name,
      source: YoutubeSubscriptionSource.recommended,
      sourceType: YoutubeSourceType.channel,
      feedUrl:
          '${_urlParser.workerBaseUrl}/api/v1/youtube/channel/${channel.channelId}?format=json',
      language: channel.language,
    );
  }

  Future<void> subscribeFromUserInput(String rawInput) async {
    ParsedYoutubeUrl parsed;
    try {
      parsed = _urlParser.parse(rawInput);
    } on FormatException {
      rethrow;
    }

    final fetchResult = await _feedClient.fetchFeed(parsed.feedUrl);
    final feedResult = fetchResult.feedResult;

    final canonicalId = fetchResult.canonicalChannelId ?? parsed.canonicalId;
    var sourceType = parsed.sourceType;
    var feedUrl = parsed.feedUrl;
    if (fetchResult.canonicalChannelId != null) {
      sourceType = YoutubeSourceType.channel;
      feedUrl =
          '${_urlParser.workerBaseUrl}/api/v1/youtube/channel/$canonicalId?format=json';
    }

    final now = DateTime.now();
    final existing = await _db.youtubeChannelSubscriptionDao.getByChannelId(
      canonicalId,
    );
    if (existing != null) {
      await _db.youtubeChannelSubscriptionDao.upsert(
        YoutubeChannelSubscriptionRow(
          channelId: canonicalId,
          displayName: feedResult.displayName,
          thumbnailUrl: feedResult.iconUrl ?? existing.thumbnailUrl,
          source: YoutubeSubscriptionSource.user,
          sourceType: sourceType,
          feedUrl: feedUrl,
          subscribedAt: existing.subscribedAt,
          lastFetchedAt: now,
          language: existing.language,
        ),
      );
    } else {
      await _db.youtubeChannelSubscriptionDao.upsert(
        YoutubeChannelSubscriptionRow(
          channelId: canonicalId,
          displayName: feedResult.displayName,
          thumbnailUrl: feedResult.iconUrl,
          source: YoutubeSubscriptionSource.user,
          sourceType: sourceType,
          feedUrl: feedUrl,
          subscribedAt: now,
          lastFetchedAt: now,
          language: 'und',
        ),
      );
    }

    await upsertDiscoverFeedEntries(_db, canonicalId, feedResult.entries, now);
  }

  Future<void> subscribeChannel({
    required String channelId,
    required String displayName,
    required YoutubeSubscriptionSource source,
    String? thumbnailUrl,
    YoutubeSourceType sourceType = YoutubeSourceType.channel,
    String? feedUrl,
    String? language,
  }) async {
    final existing = await _db.youtubeChannelSubscriptionDao.getByChannelId(
      channelId,
    );
    final now = DateTime.now();
    final resolvedLanguage =
        language != null && !isUnknownMediaLanguageTag(language)
        ? canonicalMediaLanguageTag(language)
        : (existing?.language ?? kUnknownMediaLanguageTag);
    await _db.youtubeChannelSubscriptionDao.upsert(
      YoutubeChannelSubscriptionRow(
        channelId: channelId,
        displayName: displayName,
        thumbnailUrl: thumbnailUrl ?? existing?.thumbnailUrl,
        source: source,
        sourceType: sourceType,
        feedUrl: feedUrl ?? existing?.feedUrl,
        subscribedAt: existing?.subscribedAt ?? now,
        lastFetchedAt: existing?.lastFetchedAt,
        language: resolvedLanguage,
      ),
    );
  }

  Future<void> unsubscribe(String channelId) => _db.transaction(() async {
    await _db.youtubeChannelSubscriptionDao.deleteChannelId(channelId);
    await _db.youtubeFeedEntryDao.deleteForChannel(channelId);
  });

  Future<bool> isVideoInLibrary(String videoId) async {
    final row = await MediaRegistry(_db).getYoutubeVideoByVid(videoId);
    return row != null;
  }

  /// Channel profile photo from the cached feed data.
  /// With the worker RSSHub proxy, avatars come from the feed `icon` field
  /// and are already stored in the subscription row on subscribe.
  /// This method returns the cached value from the local database.
  Future<String?> fetchChannelAvatarUrl(String channelId) async {
    final cached = _avatarUrlCache.peek(channelId);
    if (cached != null) return cached;

    try {
      final row = await _db.youtubeChannelSubscriptionDao.getByChannelId(
        channelId,
      );
      final url = row?.thumbnailUrl;
      if (url != null && url.isNotEmpty) {
        _avatarUrlCache.put(channelId, url);
      }
      return url;
    } catch (e, st) {
      _log.fine('channel avatar fetch failed for $channelId', e, st);
      return null;
    }
  }

  Future<String> addFeedEntryToLibrary(
    FeedEntry entry, {
    String? contentLanguage,
  }) async {
    var resolvedLanguage = kUnknownMediaLanguageTag;
    if (contentLanguage != null &&
        !isUnknownMediaLanguageTag(contentLanguage)) {
      resolvedLanguage = contentLanguage;
    } else if (entry.channelId.isNotEmpty) {
      final sub = await _db.youtubeChannelSubscriptionDao.getByChannelId(
        entry.channelId,
      );
      if (sub != null && !isUnknownMediaLanguageTag(sub.language)) {
        resolvedLanguage = sub.language;
      }
    }
    return _libraryRepository.importYoutubeVideo(
      entry.videoId,
      prefetchedTitle: entry.title,
      prefetchedThumbnailUrl: entry.thumbnailUrl,
      contentLanguage: resolvedLanguage,
    );
  }

  /// Fetches fresh video entries for all subscribed sources from the worker.
  /// Automatically skips sources that were fetched within [minRefreshInterval]
  /// unless [force] is true.
  Future<DiscoverRefreshResult> refreshFeeds({bool force = false}) =>
      DiscoverFeedRefresher(
        db: _db,
        feedClient: _feedClient,
        urlParser: _urlParser,
        minRefreshInterval: minRefreshInterval,
      ).refreshFeeds(force: force);

  DiscoverChannel _mapSubscription(YoutubeChannelSubscriptionRow row) {
    return DiscoverChannel(
      channelId: row.channelId,
      displayName: row.displayName,
      thumbnailUrl: row.thumbnailUrl,
      source: row.source,
      sourceType: row.sourceType,
      feedUrl: row.feedUrl,
      subscribedAt: row.subscribedAt,
      lastFetchedAt: row.lastFetchedAt,
      language: row.language,
    );
  }

  FeedEntry _mapFeedEntry(YoutubeFeedEntryRow row) {
    return FeedEntry(
      videoId: row.videoId,
      channelId: row.channelId,
      title: row.title,
      thumbnailUrl: row.thumbnailUrl,
      durationSeconds: row.durationSeconds,
      publishedAt: row.publishedAt,
    );
  }

  static bool looksLikeVideoThumbnail(String? url) {
    if (url == null || url.isEmpty) return false;
    return url.contains('i.ytimg.com/vi/');
  }
}
