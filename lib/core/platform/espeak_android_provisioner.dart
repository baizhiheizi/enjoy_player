import 'dart:io';
import 'dart:isolate';

import 'package:flutter/services.dart';
import 'package:forced_alignment/forced_alignment.dart'
    show
        kEspeakAndroidSoname,
        kEspeakRequiredDataRelativePaths,
        missingEspeakRequiredDataFiles,
        setEspeakNativePathOverrides;
import 'package:path_provider/path_provider.dart';

import 'package:enjoy_player/core/logging/log.dart';

final _log = logNamed('espeak.provision');

/// Bump when the vendored `espeak-ng-data` tree changes so installed apps
/// re-extract on next launch.
///
/// `1.52.0-3`: Norwegian Bokmål (ADR-0087) vendored `lang/nb` + `no_dict`.
/// The required-files check (`lang/nb` joined
/// [kEspeakRequiredDataRelativePaths]) already forces re-extraction, but the
/// revision bump is the documented mechanism — keep both in lockstep.
const kEspeakDataRevision = '1.52.0-3';

const _channelName = 'ai.enjoy.player/espeak';
const _assetPrefix = 'packages/forced_alignment/native/espeak-ng-data/';
const _dataDirName = 'espeak-ng-data';

/// Vendored data files keyed by path relative to `espeak-ng-data/`.
typedef EspeakDataLoader = Future<Map<String, Uint8List>> Function();

/// Loads every `espeak-ng-data` asset from [bundle].
Future<Map<String, Uint8List>> loadEspeakDataAssets([
  AssetBundle? bundle,
]) async {
  final source = bundle ?? rootBundle;
  final manifest = await AssetManifest.loadFromAssetBundle(source);
  final files = <String, Uint8List>{};
  for (final key in manifest.listAssets()) {
    if (!key.startsWith(_assetPrefix)) continue;
    final bytes = await source.load(key);
    files[key.substring(_assetPrefix.length)] = bytes.buffer.asUint8List(
      bytes.offsetInBytes,
      bytes.lengthInBytes,
    );
  }
  return files;
}

/// Provisions the eSpeak-NG runtime on Android.
///
/// Locates the vendored `libespeak-ng.so` shipped via jniLibs (through the
/// `ai.enjoy.player/espeak` channel) and extracts the `espeak-ng-data`
/// Flutter assets into app-support storage, then pins both paths into
/// `package:forced_alignment`. Returns `true` when alignment can now load
/// eSpeak; on any failure returns `false` and leaves the package fail-closed
/// (`spokenReferenceUnavailable`). Never throws.
Future<bool> ensureAndroidEspeakRuntime({
  MethodChannel? channel,
  EspeakDataLoader? loadData,
}) async {
  try {
    final messenger = channel ?? const MethodChannel(_channelName);
    final nativeLibDir = await messenger.invokeMethod<String>(
      'getNativeLibraryDir',
    );
    if (nativeLibDir == null || nativeLibDir.isEmpty) {
      _log.warning('native library dir unavailable; eSpeak stays disabled');
      return false;
    }
    final sep = Platform.pathSeparator;
    final support = await getApplicationSupportDirectory();
    final revisionsRootPath = '${support.path}${sep}espeak-ng';
    final revisionDirPath = '$revisionsRootPath$sep$kEspeakDataRevision';
    final dataDirPath = '$revisionDirPath$sep$_dataDirName';

    final probe = await Isolate.run(() {
      var resolvedLibPath =
          '$nativeLibDir${Platform.pathSeparator}libespeak-ng.so';
      String? missingLibListing;
      String? listingError;
      if (!File(resolvedLibPath).existsSync()) {
        missingLibListing = 'unreadable';
        try {
          final dir = Directory(nativeLibDir);
          missingLibListing = dir.existsSync()
              ? dir.listSync().map((e) => e.path).join(', ')
              : 'dir missing';
        } on Object catch (e) {
          listingError = '$e';
        }
        resolvedLibPath = kEspeakAndroidSoname;
      }
      final provisioned = _isProvisioned(Directory(revisionDirPath));
      return (
        libPath: resolvedLibPath,
        missingLibListing: missingLibListing,
        listingError: listingError,
        provisioned: provisioned,
      );
    });

    if (probe.listingError != null) {
      _log.fine('failed to list $nativeLibDir: ${probe.listingError}');
    }
    if (probe.missingLibListing != null) {
      _log.warning(
        'libespeak-ng.so not a regular file at '
        '$nativeLibDir${sep}libespeak-ng.so '
        '(listing: ${probe.missingLibListing}); pinning Android soname for dlopen',
      );
    }

    if (!probe.provisioned) {
      final files = await (loadData ?? loadEspeakDataAssets)();
      if (!_hasRequiredRelativeFiles(files.keys)) {
        _log.warning(
          'espeak-ng-data assets missing phontab or lang voices; '
          'keys=${files.keys.toList()..sort()}',
        );
        return false;
      }
      await _installEspeakRevision(
        revisionsRootPath: revisionsRootPath,
        revisionDirPath: revisionDirPath,
        dataDirPath: dataDirPath,
        files: files,
      );
    }

    setEspeakNativePathOverrides(
      libraryPath: probe.libPath,
      dataPath: dataDirPath,
    );
    _log.info('eSpeak runtime provisioned (revision $kEspeakDataRevision)');
    return true;
  } on Object catch (e, st) {
    _log.warning(
      'eSpeak provisioning failed; alignment stays fail-closed',
      e,
      st,
    );
    return false;
  }
}

/// A complete revision carries `phontab`, mapped `lang/` voices, and the
/// `.provisioned` marker, so warm launches skip asset enumeration.
bool _isProvisioned(Directory revisionDir) {
  final sep = Platform.pathSeparator;
  final dataDir = Directory('${revisionDir.path}$sep$_dataDirName');
  if (!File('${revisionDir.path}$sep.provisioned').existsSync()) return false;
  return missingEspeakRequiredDataFiles(dataDir.path).isEmpty;
}

bool _hasRequiredRelativeFiles(Iterable<String> relativePaths) {
  final keys = relativePaths.toSet();
  return kEspeakRequiredDataRelativePaths.every(keys.contains);
}

/// Prunes every stale revision, then materializes [files] into this revision.
///
/// Runs under [Isolate.run] because the `dart:io` file API is isolate-safe
/// while the 31-file synchronous extraction of the vendored tree would
/// otherwise hold the UI isolate for a visible window on first install and
/// after every data-revision bump. Only sendable values (path strings and
/// `Uint8List` payloads) cross the boundary.
Future<void> _installEspeakRevision({
  required String revisionsRootPath,
  required String revisionDirPath,
  required String dataDirPath,
  required Map<String, Uint8List> files,
}) {
  return Isolate.run(() {
    final sep = Platform.pathSeparator;
    final revisionsRoot = Directory(revisionsRootPath);
    if (revisionsRoot.existsSync()) {
      for (final entry in revisionsRoot.listSync()) {
        if (entry is Directory) entry.deleteSync(recursive: true);
      }
    }
    for (final entry in files.entries) {
      final file = File('$dataDirPath$sep${entry.key}');
      file.parent.createSync(recursive: true);
      file.writeAsBytesSync(entry.value);
    }
    File(
      '$revisionDirPath$sep.provisioned',
    ).writeAsStringSync('${files.length}');
  });
}
