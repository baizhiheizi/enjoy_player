import 'dart:io';

import 'package:forced_alignment/src/language_map.dart';
import 'package:meta/meta.dart';

String? _libraryPathOverride;
String? _dataPathOverride;
String? _resolvedExecutableOverride;
bool _hasCachedLibraryPath = false;
String? _cachedLibraryPath;
bool _hasCachedDataPath = false;
String? _cachedDataPath;
int _debugLibraryResolveCount = 0;
int _debugDataResolveCount = 0;

/// Android linker soname. `dlopen` can resolve this even when the `.so` is
/// not a regular file under `nativeLibraryDir` (uncompressed in the APK).
const kEspeakAndroidSoname = 'libespeak-ng.so';

/// Pin resolved native paths for a worker isolate (sendable strings).
void setEspeakNativePathOverrides({String? libraryPath, String? dataPath}) {
  _libraryPathOverride = libraryPath;
  _dataPathOverride = dataPath;
  _hasCachedLibraryPath = false;
  _cachedLibraryPath = null;
  _hasCachedDataPath = false;
  _cachedDataPath = null;
}

/// Test harness: pretend [Platform.resolvedExecutable] is an app binary.
@visibleForTesting
void debugSetEspeakResolvedExecutable(String? path) {
  _resolvedExecutableOverride = path;
  _hasCachedLibraryPath = false;
  _cachedLibraryPath = null;
  _hasCachedDataPath = false;
  _cachedDataPath = null;
}

@visibleForTesting
int get debugEspeakLibraryResolveCount => _debugLibraryResolveCount;

@visibleForTesting
int get debugEspeakDataResolveCount => _debugDataResolveCount;

@visibleForTesting
void debugResetEspeakPathCache() {
  _hasCachedLibraryPath = false;
  _cachedLibraryPath = null;
  _hasCachedDataPath = false;
  _cachedDataPath = null;
  _debugLibraryResolveCount = 0;
  _debugDataResolveCount = 0;
}

String _resolvedExecutable() =>
    _resolvedExecutableOverride ?? Platform.resolvedExecutable;

/// Candidate directories that may contain vendored `libespeak-ng` + data.
List<String> espeakNativeSearchRoots() {
  final cwd = Directory.current.path;
  final sep = Platform.pathSeparator;
  return [
    '$cwd${sep}packages${sep}forced_alignment${sep}native',
    '$cwd${sep}native',
  ];
}

List<String> espeakLibraryFileNames() {
  if (Platform.isWindows) {
    return const ['libespeak-ng.dll', 'libespeak_ng.dll'];
  }
  if (Platform.isMacOS || Platform.isIOS) {
    return const ['libespeak-ng.dylib', 'libespeak_ng.dylib'];
  }
  return const ['libespeak-ng.so', 'libespeak_ng.so'];
}

String espeakOsFolderName() {
  if (Platform.isWindows) return 'windows';
  if (Platform.isMacOS) return 'macos';
  if (Platform.isIOS) return 'ios';
  if (Platform.isAndroid) return 'android';
  return 'linux';
}

/// App-bundle library paths derived from the running executable.
///
/// macOS: `App.app/Contents/MacOS/<exe>` → `Contents/Frameworks/libespeak-ng.dylib`
/// iOS: `Runner.app/<exe>` → `Frameworks/eSpeakNG.framework/eSpeakNG`
@visibleForTesting
List<String> espeakBundleLibraryCandidates({
  String? resolvedExecutable,
  String? osFolder,
}) {
  final exe = resolvedExecutable ?? _resolvedExecutable();
  final exeDir = File(exe).parent.path;
  final sep = Platform.pathSeparator;
  switch (osFolder ?? espeakOsFolderName()) {
    case 'macos':
      final contents = Directory(exeDir).parent.path;
      return [
        '$contents${sep}Frameworks${sep}libespeak-ng.dylib',
        '$contents${sep}Frameworks${sep}libespeak_ng.dylib',
      ];
    case 'ios':
      return [
        '$exeDir${sep}Frameworks${sep}eSpeakNG.framework${sep}eSpeakNG',
        '$exeDir${sep}Frameworks${sep}libespeak-ng.dylib',
        '$exeDir${sep}Frameworks${sep}libespeak_ng.dylib',
      ];
    default:
      return const [];
  }
}

/// App-bundle `espeak-ng-data` directories derived from the running executable.
@visibleForTesting
List<String> espeakBundleDataCandidates({
  String? resolvedExecutable,
  String? osFolder,
}) {
  final exe = resolvedExecutable ?? _resolvedExecutable();
  final exeDir = File(exe).parent.path;
  final sep = Platform.pathSeparator;
  switch (osFolder ?? espeakOsFolderName()) {
    case 'macos':
      final contents = Directory(exeDir).parent.path;
      return ['$contents${sep}Resources${sep}espeak-ng-data'];
    case 'ios':
      return [
        '$exeDir${sep}espeak-ng-data',
        '$exeDir${sep}Frameworks${sep}espeak-ng-data',
      ];
    default:
      return const [];
  }
}

bool _isUsableDataDir(String path) {
  final dir = Directory(path);
  if (!dir.existsSync()) return false;
  return dir.listSync().any(
    (e) => e.path.split(Platform.pathSeparator).last != '.gitkeep',
  );
}

Future<bool> _isUsableDataDirAsync(String path) async {
  final dir = Directory(path);
  if (!await dir.exists()) return false;
  return dir.list().any(
    (e) => e.path.split(Platform.pathSeparator).last != '.gitkeep',
  );
}

bool _libraryPathIsUsable(String path) {
  if (File(path).existsSync()) return true;
  return path == kEspeakAndroidSoname;
}

Future<bool> _libraryPathIsUsableAsync(String path) async {
  if (path == kEspeakAndroidSoname) return true;
  return File(path).exists();
}

/// First existing library path, or null.
String? resolveEspeakLibraryPath() {
  if (_hasCachedLibraryPath) return _cachedLibraryPath;
  _debugLibraryResolveCount++;
  _cachedLibraryPath = _resolveEspeakLibraryPathUncached();
  _hasCachedLibraryPath = true;
  return _cachedLibraryPath;
}

/// Async counterpart of [resolveEspeakLibraryPath], sharing the same cache.
Future<String?> resolveEspeakLibraryPathAsync() async {
  if (_hasCachedLibraryPath) return _cachedLibraryPath;
  _debugLibraryResolveCount++;
  final resolved = await _resolveEspeakLibraryPathUncachedAsync();
  if (!_hasCachedLibraryPath) {
    _cachedLibraryPath = resolved;
    _hasCachedLibraryPath = true;
  }
  return _cachedLibraryPath;
}

String? _resolveEspeakLibraryPathUncached() {
  if (_libraryPathOverride != null &&
      _libraryPathIsUsable(_libraryPathOverride!)) {
    return _libraryPathOverride;
  }
  final os = espeakOsFolderName();
  for (final root in espeakNativeSearchRoots()) {
    for (final name in espeakLibraryFileNames()) {
      final candidate =
          '$root${Platform.pathSeparator}$os${Platform.pathSeparator}$name';
      if (File(candidate).existsSync()) return candidate;
      final flat = '$root${Platform.pathSeparator}$name';
      if (File(flat).existsSync()) return flat;
    }
  }
  for (final candidate in espeakBundleLibraryCandidates()) {
    if (File(candidate).existsSync()) return candidate;
  }
  return null;
}

Future<String?> _resolveEspeakLibraryPathUncachedAsync() async {
  if (_libraryPathOverride != null &&
      await _libraryPathIsUsableAsync(_libraryPathOverride!)) {
    return _libraryPathOverride;
  }
  final os = espeakOsFolderName();
  for (final root in espeakNativeSearchRoots()) {
    for (final name in espeakLibraryFileNames()) {
      final candidate =
          '$root${Platform.pathSeparator}$os${Platform.pathSeparator}$name';
      if (await File(candidate).exists()) return candidate;
      final flat = '$root${Platform.pathSeparator}$name';
      if (await File(flat).exists()) return flat;
    }
  }
  for (final candidate in espeakBundleLibraryCandidates()) {
    if (await File(candidate).exists()) return candidate;
  }
  return null;
}

/// First existing `espeak-ng-data` directory, or null.
String? resolveEspeakDataPath() {
  if (_hasCachedDataPath) return _cachedDataPath;
  _debugDataResolveCount++;
  _cachedDataPath = _resolveEspeakDataPathUncached();
  _hasCachedDataPath = true;
  return _cachedDataPath;
}

/// Async counterpart of [resolveEspeakDataPath], sharing the same cache.
Future<String?> resolveEspeakDataPathAsync() async {
  if (_hasCachedDataPath) return _cachedDataPath;
  _debugDataResolveCount++;
  final resolved = await _resolveEspeakDataPathUncachedAsync();
  if (!_hasCachedDataPath) {
    _cachedDataPath = resolved;
    _hasCachedDataPath = true;
  }
  return _cachedDataPath;
}

String? _resolveEspeakDataPathUncached() {
  if (_dataPathOverride != null && Directory(_dataPathOverride!).existsSync()) {
    return _dataPathOverride;
  }
  for (final root in espeakNativeSearchRoots()) {
    final candidate = '$root${Platform.pathSeparator}espeak-ng-data';
    if (_isUsableDataDir(candidate)) return candidate;
  }
  for (final candidate in espeakBundleDataCandidates()) {
    if (_isUsableDataDir(candidate)) return candidate;
  }
  return null;
}

Future<String?> _resolveEspeakDataPathUncachedAsync() async {
  if (_dataPathOverride != null &&
      await Directory(_dataPathOverride!).exists()) {
    return _dataPathOverride;
  }
  for (final root in espeakNativeSearchRoots()) {
    final candidate = '$root${Platform.pathSeparator}espeak-ng-data';
    if (await _isUsableDataDirAsync(candidate)) return candidate;
  }
  for (final candidate in espeakBundleDataCandidates()) {
    if (await _isUsableDataDirAsync(candidate)) return candidate;
  }
  return null;
}

/// Relative paths from [kEspeakRequiredDataRelativePaths] that are missing
/// under [dataDir]. Empty means focus voices can resolve via SetVoiceByName.
List<String> missingEspeakRequiredDataFiles(String dataDir) {
  final sep = Platform.pathSeparator;
  return [
    for (final rel in kEspeakRequiredDataRelativePaths)
      if (!File('$dataDir$sep${rel.replaceAll('/', sep)}').existsSync()) rel,
  ];
}

/// Async counterpart of [missingEspeakRequiredDataFiles].
Future<List<String>> missingEspeakRequiredDataFilesAsync(String dataDir) async {
  final sep = Platform.pathSeparator;
  final missing = <String>[];
  for (final rel in kEspeakRequiredDataRelativePaths) {
    if (!await File('$dataDir$sep${rel.replaceAll('/', sep)}').exists()) {
      missing.add(rel);
    }
  }
  return missing;
}
