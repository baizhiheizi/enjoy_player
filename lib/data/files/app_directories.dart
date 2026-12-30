/// Process-level memoization for `path_provider` directories.
library;

import 'dart:async' show unawaited;
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:meta/meta.dart';
import 'package:path_provider/path_provider.dart';

/// Abstraction over platform directory resolution for Riverpod callers and tests.
abstract interface class AppDirectories {
  Future<Directory> applicationDocumentsDirectory();
  Future<Directory> temporaryDirectory();
  Future<Directory> applicationCacheDirectory();
}

final class _CachedDirSlot {
  Future<Directory>? _value;

  Future<Directory> load(Future<Directory> Function() fetcher) {
    if (Platform.environment.containsKey('FLUTTER_TEST')) {
      return fetcher();
    }
    final existing = _value;
    if (existing != null) return existing;
    final future = fetcher();
    _value = future;
    unawaited(
      future.catchError((Object _, StackTrace _) {
        if (identical(_value, future)) {
          _value = null;
        }
        return Directory('');
      }),
    );
    return future;
  }

  void reset() {
    _value = null;
  }
}

final _CachedDirSlot _docsDir = _CachedDirSlot();
final _CachedDirSlot _tempDir = _CachedDirSlot();
final _CachedDirSlot _cacheDir = _CachedDirSlot();

/// Default [AppDirectories] backed by process-memoized `path_provider` calls.
final class DefaultAppDirectories implements AppDirectories {
  const DefaultAppDirectories();

  @override
  Future<Directory> applicationDocumentsDirectory() =>
      cachedApplicationDocumentsDirectory();

  @override
  Future<Directory> temporaryDirectory() => cachedTemporaryDirectory();

  @override
  Future<Directory> applicationCacheDirectory() =>
      cachedApplicationCacheDirectory();
}

final appDirectoriesProvider = Provider<AppDirectories>(
  (ref) => const DefaultAppDirectories(),
);

Future<Directory> cachedApplicationDocumentsDirectory() =>
    _docsDir.load(getApplicationDocumentsDirectory);

Future<Directory> cachedTemporaryDirectory() =>
    _tempDir.load(getTemporaryDirectory);

Future<Directory> cachedApplicationCacheDirectory() =>
    _cacheDir.load(getApplicationCacheDirectory);

@visibleForTesting
void resetCachedAppDirectoriesForTesting() {
  _docsDir.reset();
  _tempDir.reset();
  _cacheDir.reset();
}
