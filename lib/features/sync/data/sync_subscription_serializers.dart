/// Subscription sync serializers.
library;

import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/db/youtube_subscription_source.dart';
import 'package:enjoy_player/features/sync/data/sync_wire_helpers.dart';

/// Serializes a YouTube subscription for cloud sync.
Map<String, dynamic> prepareForSyncSubscriptionMap(
  YoutubeChannelSubscriptionRow row,
) {
  return <String, dynamic>{
    'channelId': row.channelId,
    'displayName': row.displayName,
    if (row.thumbnailUrl != null) 'thumbnailUrl': row.thumbnailUrl,
    'source': row.source.name,
    'sourceType': row.sourceType.name,
    if (row.feedUrl != null) 'feedUrl': row.feedUrl,
    'language': row.language,
    'subscribedAt': row.subscribedAt.toUtc().toIso8601String(),
    if (row.lastFetchedAt != null)
      'lastFetchedAt': row.lastFetchedAt!.toUtc().toIso8601String(),
  };
}

/// Deserializes a YouTube subscription from server sync JSON.
YoutubeChannelSubscriptionRow subscriptionRowFromServerJson(
  Map<String, dynamic> json,
) {
  final now = DateTime.now();
  final subscribedAt = requireIsoDate(json['subscribedAt'], now);
  final lastFetchedAt = parseIsoDate(json['lastFetchedAt']);
  return YoutubeChannelSubscriptionRow(
    channelId: json['channelId'] as String,
    displayName: json['displayName'] as String? ?? '',
    thumbnailUrl: json['thumbnailUrl'] as String?,
    source: YoutubeSubscriptionSource.values.firstWhere(
      (e) => e.name == json['source'],
      orElse: () => YoutubeSubscriptionSource.user,
    ),
    sourceType: YoutubeSourceType.values.firstWhere(
      (e) => e.name == json['sourceType'],
      orElse: () => YoutubeSourceType.channel,
    ),
    feedUrl: json['feedUrl'] as String?,
    language: json['language'] as String? ?? 'und',
    subscribedAt: subscribedAt,
    lastFetchedAt: lastFetchedAt,
  );
}
