/// Discover adjacent `.srt` / `.vtt` / `.ass` / `.ssa` sidecar files for local media.
library;

import 'dart:io';

import 'package:path/path.dart' as p;

const Set<String> kSidecarSubtitleExtensions = <String>{
  '.srt',
  '.vtt',
  '.ass',
  '.ssa',
};

/// Returns sidecar subtitle files in the same directory as [mediaUri].
///
/// Matches `movie.srt`, `movie.vtt`, `movie.ass`, `movie.ssa`, `movie.en.srt`,
/// etc. for `movie.mp4`.
Future<List<File>> discoverSidecarSubtitleFiles(String mediaUri) async {
  Uri uri;
  try {
    uri = Uri.parse(mediaUri);
  } on Object {
    return const [];
  }
  if (uri.scheme != 'file') return const [];

  final mediaFile = File.fromUri(uri);
  if (!await mediaFile.exists()) return const [];

  final dir = mediaFile.parent;
  if (!await dir.exists()) return const [];

  final baseName = p.basenameWithoutExtension(mediaFile.path).toLowerCase();
  final results = <File>[];

  await for (final entity in dir.list(followLinks: false)) {
    if (entity is! File) continue;
    final ext = p.extension(entity.path).toLowerCase();
    if (!kSidecarSubtitleExtensions.contains(ext)) continue;
    final fileBase = p.basenameWithoutExtension(entity.path).toLowerCase();
    if (fileBase == baseName || fileBase.startsWith('$baseName.')) {
      results.add(entity);
    }
  }

  results.sort((a, b) => a.path.compareTo(b.path));
  return results;
}
