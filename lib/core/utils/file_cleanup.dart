/// Best-effort file deletion shared by capture and take stores.
library;

import 'dart:io';

import 'package:logging/logging.dart';

/// Deletes [path] when it exists. A null or empty path is a no-op, and a
/// failure lands in [log] at fine level instead of propagating.
Future<void> deleteFileIfExists(String? path, {required Logger log}) async {
  if (path == null || path.isEmpty) return;
  try {
    final file = File(path);
    if (await file.exists()) await file.delete();
  } catch (e, st) {
    log.fine('best-effort file delete failed: $path', e, st);
  }
}
