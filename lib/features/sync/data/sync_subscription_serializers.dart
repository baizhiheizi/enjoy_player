/// Subscription sync serializers.
library;

import 'package:enjoy_player/data/db/app_database.dart';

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
