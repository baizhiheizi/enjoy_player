/// Prefer lasting external links; fall back to copying into app documents.
library;

import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:cross_file/cross_file.dart';
import 'package:crypto/crypto.dart';
import 'package:enjoy_player/core/errors/app_failure.dart';
import 'package:enjoy_player/core/logging/log.dart';
import 'package:enjoy_player/data/files/app_directories.dart';
import 'package:enjoy_player/data/files/chunked_file_hash.dart';
import 'package:enjoy_player/data/files/lasting_local_access.dart';
import 'package:enjoy_player/data/files/security_scoped_bookmark.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

final _log = logNamed('data.file_storage');

final class _ImportCleanupFailure implements Exception {
  const _ImportCleanupFailure(this.original, this.cleanupError);

  final Object original;
  final String cleanupError;
}

class FileImportResult {
  const FileImportResult({
    required this.localPath,
    required this.contentHashHex,
    required this.fileSize,
    required this.title,
    this.mtimeMs,
    this.bookmarkData,
  });

  final String localPath;

  /// Web-aligned partial SHA-256 fingerprint (see [chunkedContentSha256HexFromFileSync]).
  final String contentHashHex;
  final int fileSize;
  final String title;

  /// [File.stat] modified time in ms since epoch when available.
  final int? mtimeMs;

  /// Security-scoped bookmark bytes captured while the implicit
  /// `NSOpenPanel` grant was still alive. Only set on macOS when the file
  /// is *externally linked* (lives outside the app sandbox container);
  /// `null` for files copied into app-managed `media/`, on non-macOS
  /// platforms, and when bookmark creation failed.
  ///
  /// Persist alongside `localUri` so future opens can re-establish the
  /// security scope. See ADR-0060.
  final Uint8List? bookmarkData;

  String get fileUri => Uri.file(localPath).toString();
}

/// Arguments for [_importMediaFileInIsolate]; only plain data for [Isolate.run].
typedef _ImportIsolateArgs = ({
  String sourcePath,
  String mediaDirPath,
  String tempFileName,
  String ext,
  String title,
  String? expectedHashHex,
  bool linkExternally,
});

typedef _ImportIsolateResult = ({
  String localPath,
  String contentHashHex,
  int fileSize,
  String title,
});

_ImportIsolateResult _importMediaFileInIsolate(_ImportIsolateArgs args) {
  final contentHashHex = chunkedContentSha256HexFromFileSync(args.sourcePath);

  final expected = args.expectedHashHex;
  if (expected != null && expected.isNotEmpty && expected != contentHashHex) {
    throw 'HASH_MISMATCH';
  }

  final sourceFile = File(args.sourcePath);
  final sourceLength = sourceFile.lengthSync();

  if (args.linkExternally) {
    return (
      localPath: args.sourcePath,
      contentHashHex: contentHashHex,
      fileSize: sourceLength,
      title: args.title,
    );
  }

  final destPath = p.join(args.mediaDirPath, '$contentHashHex${args.ext}');
  final destFile = File(destPath);
  if (destFile.existsSync()) {
    final existingLength = destFile.lengthSync();
    if (existingLength == sourceLength) {
      return (
        localPath: destPath,
        contentHashHex: contentHashHex,
        fileSize: existingLength,
        title: args.title,
      );
    }
  }

  final tempPath = p.join(args.mediaDirPath, args.tempFileName);
  final tempFile = File(tempPath);
  try {
    sourceFile.copySync(tempPath);
    final writtenLength = tempFile.lengthSync();

    if (destFile.existsSync() && destFile.lengthSync() > 0) {
      tempFile.deleteSync();
      return (
        localPath: destPath,
        contentHashHex: contentHashHex,
        fileSize: destFile.lengthSync(),
        title: args.title,
      );
    }

    tempFile.renameSync(destPath);
    return (
      localPath: destPath,
      contentHashHex: contentHashHex,
      fileSize: writtenLength,
      title: args.title,
    );
  } on Object catch (error, stackTrace) {
    if (tempFile.existsSync()) {
      try {
        tempFile.deleteSync();
      } on Object catch (cleanupError) {
        Error.throwWithStackTrace(
          _ImportCleanupFailure(error, '$cleanupError'),
          stackTrace,
        );
      }
    }
    rethrow;
  }
}

Future<int?> _mtimeMsForPath(String path) async {
  try {
    final stat = await File(path).stat();
    return stat.modified.millisecondsSinceEpoch;
  } on Object {
    return null;
  }
}

class FileStorage {
  static const Uuid _uuid = Uuid();

  /// Prefer lasting external link; otherwise copy into app `media/`.
  ///
  /// When [expectedHashHex] is set, fails with [FileFailure] if the chunked
  /// hash does not match (without leaving orphan `.tmp_` files).
  Future<FileImportResult> importOrLinkPickedFile(
    XFile file, {
    String? expectedHashHex,
  }) async {
    try {
      final path = file.path;
      if (path.isEmpty) {
        throw const FileFailure('Import failed: no file path');
      }

      final docs = await cachedApplicationDocumentsDirectory();
      final mediaDir = Directory(p.join(docs.path, 'media'));
      if (!await mediaDir.exists()) {
        await mediaDir.create(recursive: true);
      }

      final ext = p.extension(file.name).toLowerCase();
      final tempFileName = '.tmp_${_uuid.v4()}$ext';
      final title = p.basenameWithoutExtension(file.name);
      final linkExternally = await canLinkExternally(path);

      final bookmarkData = linkExternally
          ? await SecurityScopedBookmarkChannel.createBookmark(path)
          : null;

      final worker = await Isolate.run(
        () => _importMediaFileInIsolate((
          sourcePath: path,
          mediaDirPath: mediaDir.path,
          tempFileName: tempFileName,
          ext: ext,
          title: title,
          expectedHashHex: expectedHashHex,
          linkExternally: linkExternally,
        )),
      );

      return FileImportResult(
        localPath: worker.localPath,
        contentHashHex: worker.contentHashHex,
        fileSize: worker.fileSize,
        title: worker.title,
        mtimeMs: await _mtimeMsForPath(worker.localPath),
        bookmarkData: bookmarkData,
      );
    } catch (e, st) {
      _rethrowImportFailure(e, st);
    }
  }

  /// Unwraps cleanup failures while preserving `FileFailure` and `HASH_MISMATCH`.
  static Never _rethrowImportFailure(Object e, StackTrace st) {
    final Object cause;
    if (e is _ImportCleanupFailure) {
      _log.fine('failed to clean up temp import file: ${e.cleanupError}');
      cause = e.original;
    } else {
      cause = e;
    }
    if (cause is FileFailure) {
      Error.throwWithStackTrace(cause, st);
    }
    if (cause == 'HASH_MISMATCH') {
      Error.throwWithStackTrace(
        const FileFailure('Hash mismatch: file does not match synced media.'),
        st,
      );
    }
    Error.throwWithStackTrace(FileFailure('Import failed: $cause'), st);
  }

  @visibleForTesting
  static Never rethrowImportCleanupFailureForTest(
    Object original,
    String cleanupError,
    StackTrace st,
  ) => _rethrowImportFailure(_ImportCleanupFailure(original, cleanupError), st);

  /// Best-effort delete when [fileUri] points at app-managed `media/`.
  /// No-op for external links, null, or missing files.
  Future<void> deleteAppManagedMedia(String? fileUri) async {
    if (fileUri == null || fileUri.isEmpty) return;
    if (!await isAppManagedMediaPath(fileUri)) return;
    try {
      final file = File.fromUri(Uri.parse(fileUri));
      if (await file.exists()) {
        await file.delete();
      }
    } on Object catch (e, st) {
      _log.fine('failed to delete app-managed media $fileUri', e, st);
    }
  }

  /// Reads the bytes of an app-managed media file off the main isolate.
  ///
  /// Best-effort: returns `null` for null/empty input, non-managed paths,
  /// zero-length files, and missing files. Used by the Crafted Audio Cloud
  /// Sync flow to read `localUri` bytes for upload via
  /// [DirectUploadsApi.uploadBlob] without blocking the main isolate on
  /// multi-MB reads.
  ///
  /// Zero-length files are treated as missing (return `null`) so the caller
  /// does not upload an empty blob — the row would be falsely marked
  /// `syncStatus: 'synced'` and short-circuit future re-upload attempts.
  Future<Uint8List?> readAppManagedMedia(String? fileUri) async {
    if (fileUri == null || fileUri.isEmpty) return null;
    if (!await isAppManagedMediaPath(fileUri)) return null;
    try {
      final path = Uri.parse(fileUri).toFilePath();
      return await Isolate.run(() async {
        final file = File(path);
        if (!await file.exists()) return null;
        final length = await file.length();
        if (length == 0) return null;
        final raf = await file.open();
        try {
          return await raf.read(length);
        } finally {
          await raf.close();
        }
      });
    } on Object {
      return null;
    }
  }

  /// Writes raw bytes (e.g. synthesized TTS audio) into app media storage
  /// and returns the same [FileImportResult] shape as file-based imports.
  ///
  /// Used by the Craft from text flow to persist TTS audio bytes alongside
  /// regular media imports so the same playback / sync path applies.
  /// The SHA-256 is computed from the raw bytes directly (not chunked file
  /// hash) because the bytes never exist on disk before this call.
  Future<FileImportResult> importBytes(
    Uint8List bytes, {
    required String extension,
    String title = 'Crafted audio',
  }) async {
    try {
      if (bytes.isEmpty) {
        throw const FileFailure('Import failed: empty audio bytes');
      }

      final docs = await cachedApplicationDocumentsDirectory();
      final mediaDir = Directory(p.join(docs.path, 'media'));
      if (!await mediaDir.exists()) {
        await mediaDir.create(recursive: true);
      }

      final ext = extension.startsWith('.') ? extension : '.$extension';
      final tempFileName = '.tmp_${_uuid.v4()}$ext';
      final mediaDirPath = mediaDir.path;
      final worker = await Isolate.run(() async {
        final contentHashHex = sha256.convert(bytes).toString();
        final destPath = p.join(mediaDirPath, '$contentHashHex$ext');
        final destFile = File(destPath);
        if (!await destFile.exists()) {
          final tempPath = p.join(mediaDirPath, tempFileName);
          final tempFile = File(tempPath);
          try {
            final raf = await tempFile.open(mode: FileMode.write);
            try {
              await raf.writeFrom(bytes);
              await raf.flush();
            } finally {
              await raf.close();
            }
            if (await destFile.exists() && await destFile.length() > 0) {
              await tempFile.delete();
            } else {
              await tempFile.rename(destPath);
            }
          } on Object catch (error, stackTrace) {
            if (await tempFile.exists()) {
              try {
                await tempFile.delete();
              } on Object catch (cleanupError) {
                Error.throwWithStackTrace(
                  _ImportCleanupFailure(error, '$cleanupError'),
                  stackTrace,
                );
              }
            }
            rethrow;
          }
        }
        return (
          localPath: destPath,
          contentHashHex: contentHashHex,
          mtimeMs: await _mtimeMsForPath(destPath),
        );
      });

      return FileImportResult(
        localPath: worker.localPath,
        contentHashHex: worker.contentHashHex,
        fileSize: bytes.length,
        title: title,
        mtimeMs: worker.mtimeMs,
      );
    } catch (e, st) {
      _rethrowImportFailure(e, st);
    }
  }
}
