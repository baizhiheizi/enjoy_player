/// Poster storage key, path, and seek-time helpers for local video thumbnails.
library;

import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:enjoy_player/data/db/app_database.dart';
import 'package:enjoy_player/data/files/app_directories.dart';
import 'package:path/path.dart' as p;

/// Stable key for `media_thumbs/<hex>.jpg` (content hash, else SHA-256 of row id).
String posterStorageKeyHexForVideo(VideoRow row) {
  final m = row.md5;
  if (m != null && m.isNotEmpty) return m;
  return sha256.convert(utf8.encode(row.id)).toString();
}

/// Ensures `media_thumbs/` under app documents exists and returns
/// `…/media_thumbs/<contentHashHex>.jpg`.
Future<String> videoThumbnailPathForContentHash(String contentHashHex) async {
  final docs = await cachedApplicationDocumentsDirectory();
  final dir = Directory(p.join(docs.path, 'media_thumbs'));
  if (!await dir.exists()) {
    await dir.create(recursive: true);
  }
  return p.join(dir.path, '$contentHashHex.jpg');
}

/// Chooses a timestamp (seconds) to sample for a poster — avoids t≈0 and t≈1
/// where many encodes are black, logos, or keyframe-snapped to black.
///
/// When [durationSeconds] is null/unknown, uses a fixed ~6s past typical fades.
double posterSeekSeconds(int? durationSeconds) {
  if (durationSeconds != null && durationSeconds > 0) {
    final d = durationSeconds.toDouble();
    if (d <= 2) {
      return (d * 0.45).clamp(0.1, d - 0.05);
    }
    final fromPercent = d * 0.12;
    final bounded = fromPercent.clamp(2.5, d - 0.25);
    return bounded > 90 ? 90.0 : bounded;
  }
  return 6.0;
}
