/// Heuristics for linking vs copying local media into app storage.
library;

import 'dart:io';

import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/data/files/app_directories.dart';
import 'package:path/path.dart' as p;

final _log = logNamed('files.lasting_local_access');

/// True when [absolutePath] is a durable filesystem path suitable for storing
/// as `localUri` without copying into app `media/`.
///
/// Rejects empty paths, missing files, and paths under OS temp/cache (typical
/// ephemeral picker caches on mobile). See research D1–D2.
Future<bool> canLinkExternally(String absolutePath) async {
  if (absolutePath.isEmpty) return false;
  if (!p.isAbsolute(absolutePath)) return false;

  final file = File(absolutePath);
  if (!await file.exists()) return false;

  final normalized = p.normalize(absolutePath);
  final ephemeralRoots = await _ephemeralRoots();
  for (final root in ephemeralRoots) {
    if (_isUnderOrEqual(root, normalized)) return false;
  }
  return true;
}

/// True when [pathOrFileUri] resolves under `{documents}/media/`.
Future<bool> isAppManagedMediaPath(String pathOrFileUri) async {
  if (pathOrFileUri.isEmpty) return false;
  try {
    final absolute = _absolutePathFrom(pathOrFileUri);
    if (absolute == null) return false;
    final docs = await cachedApplicationDocumentsDirectory();
    final mediaDir = p.normalize(p.join(docs.path, 'media'));
    return _isUnderOrEqual(mediaDir, p.normalize(absolute));
  } on Object {
    return false;
  }
}

Future<List<String>> _ephemeralRoots() async {
  final roots = <String>[];
  try {
    roots.add(p.normalize((await cachedTemporaryDirectory()).path));
  } on Object catch (e, st) {
    _log.fine('failed to resolve temporary directory', e, st);
  }
  try {
    final cache = await cachedApplicationCacheDirectory();
    roots.add(p.normalize(cache.path));
  } on Object catch (e, st) {
    _log.fine('failed to resolve application cache directory', e, st);
  }
  return roots;
}

String? _absolutePathFrom(String pathOrFileUri) {
  if (pathOrFileUri.startsWith('file:')) {
    return File.fromUri(Uri.parse(pathOrFileUri)).path;
  }
  return pathOrFileUri;
}

bool _isUnderOrEqual(String root, String candidate) {
  final r = p.normalize(root);
  final c = p.normalize(candidate);
  if (p.equals(r, c)) return true;
  return p.isWithin(r, c);
}
