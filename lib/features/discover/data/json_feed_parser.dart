/// JSON Feed v1.1 parser for RSSHub YouTube feeds.
library;

import 'dart:convert';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:enjoy_player/core/json/gated_json_decode.dart';
import 'package:enjoy_player/core/utils/youtube_video_identity.dart';
import 'package:enjoy_player/features/discover/domain/feed_entry.dart';

/// Matches the YouTube watch URL query parameter.
final RegExp _kYTUrlV = RegExp(r'[?&]v=([a-zA-Z0-9_-]{11})');

/// Matches a youtu.be short URL path component.
final RegExp _kYTShort = RegExp(r'youtu\.be/([a-zA-Z0-9_-]{11})');

/// Parsed result from a JSON Feed v1.1 worker response.
class JsonFeedResult {
  const JsonFeedResult({
    required this.displayName,
    required this.homePageUrl,
    this.iconUrl,
    required this.entries,
  });

  /// Source display name (e.g. "TED" from "TED - YouTube").
  final String displayName;

  /// YouTube source URL (e.g. "https://www.youtube.com/channel/UC...").
  final String homePageUrl;

  /// Avatar URL from feed-level `icon`.
  final String? iconUrl;

  /// Parsed video entries.
  final List<FeedEntry> entries;
}

/// Extracts video ID from a YouTube watch URL or returns the input if
/// it's already a bare ID.
String extractVideoId(Object? idValue) {
  if (idValue == null) return '';
  final idStr = idValue.toString().trim();
  final urlMatch = _kYTUrlV.firstMatch(idStr);
  if (urlMatch != null) return urlMatch.group(1)!;
  if (bareYoutubeIdRegExp.hasMatch(idStr)) return idStr;
  final shortMatch = _kYTShort.firstMatch(idStr);
  if (shortMatch != null) return shortMatch.group(1)!;
  return idStr;
}

/// Strips " - YouTube" suffix from feed title.
String _stripYouTubeSuffix(String title) {
  const suffix = ' - YouTube';
  if (title.endsWith(suffix)) {
    return title.substring(0, title.length - suffix.length);
  }
  return title;
}

final Converter<List<int>, Object?> _utf8JsonDecoder = utf8.decoder.fuse(
  json.decoder,
);

/// Parses a JSON Feed v1.1 response body into a [JsonFeedResult].
///
/// Throws [FormatException] if the JSON structure is invalid or
/// required fields are missing.
class JsonFeedParser {
  JsonFeedResult parse(String jsonBody) => parseJsonFeed(jsonBody);

  /// [parse] for feed bodies large enough (a merged channel feed reaches a
  /// few hundred KB) to justify decoding + mapping off the UI isolate via
  /// [Isolate.run], gated by the shared [kGatedJsonDecodeChars] threshold.
  Future<JsonFeedResult> parseGated(String jsonBody) {
    if (jsonBody.length <= kGatedJsonDecodeChars) {
      return Future<JsonFeedResult>.value(parseJsonFeed(jsonBody));
    }
    return Isolate.run(
      () => parseJsonFeed(jsonBody),
      debugName: 'json-feed-parse',
    );
  }

  Future<JsonFeedResult> parseBytesGated(Uint8List bytes) {
    if (bytes.length <= kGatedJsonDecodeChars) {
      return Future<JsonFeedResult>.value(parseJsonFeedBytes(bytes));
    }
    return Isolate.run(
      () => parseJsonFeedBytes(bytes),
      debugName: 'json-feed-bytes-parse',
    );
  }
}

JsonFeedResult parseJsonFeed(String jsonBody) {
  final Object? decoded;
  try {
    decoded = jsonDecode(jsonBody);
  } catch (e) {
    throw FormatException('Invalid JSON: $e');
  }
  return _parseJsonFeedDecoded(decoded);
}

JsonFeedResult parseJsonFeedBytes(Uint8List bytes) {
  final Object? decoded;
  try {
    decoded = _utf8JsonDecoder.convert(bytes);
  } catch (e) {
    throw FormatException('Invalid JSON: $e');
  }
  return _parseJsonFeedDecoded(decoded);
}

JsonFeedResult _parseJsonFeedDecoded(Object? decoded) {
  if (decoded is! Map<String, dynamic>) {
    throw const FormatException('JSON Feed must be a JSON object');
  }
  final data = decoded;

  final version = data['version'] as String?;
  if (version == null || !version.contains('jsonfeed.org')) {
    throw FormatException('Not a JSON Feed response: $version');
  }

  final title = data['title'] as String?;
  if (title == null || title.isEmpty) {
    throw const FormatException('Missing feed title');
  }
  final displayName = _stripYouTubeSuffix(title);

  final homePageUrl = data['home_page_url'] as String? ?? '';
  final iconUrl = data['icon'] as String?;

  final items = data['items'];
  if (items is! List) {
    throw const FormatException('Missing items array in JSON Feed');
  }

  final entries = <FeedEntry>[];
  final now = DateTime.now();

  for (final item in items) {
    if (item is! Map<String, dynamic>) continue;

    final videoId = extractVideoId(item['id']);
    if (videoId.isEmpty) continue;

    final entryTitle = item['title'] as String? ?? '';
    final image = item['image'] as String?;

    DateTime? publishedAt;
    final dateStr = item['date_published'] as String?;
    if (dateStr != null) {
      publishedAt = DateTime.tryParse(dateStr);
    }

    int? durationSeconds;
    final attachments = item['attachments'];
    if (attachments is List && attachments.isNotEmpty) {
      for (final att in attachments) {
        if (att is Map<String, dynamic>) {
          final dur = att['duration_in_seconds'];
          if (dur is int && dur > 0) {
            durationSeconds = dur;
            break;
          }
          if (dur is double && dur > 0) {
            durationSeconds = dur.round();
            break;
          }
        }
      }
    }

    const channelId = '';

    entries.add(
      FeedEntry(
        videoId: videoId,
        channelId: channelId,
        title: entryTitle,
        thumbnailUrl: image,
        durationSeconds: durationSeconds,
        publishedAt: publishedAt ?? now,
      ),
    );
  }

  return JsonFeedResult(
    displayName: displayName,
    homePageUrl: homePageUrl,
    iconUrl: iconUrl,
    entries: entries,
  );
}
