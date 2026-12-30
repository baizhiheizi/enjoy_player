import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '_arch_scanner.dart';

const String _hapticsOwner = 'lib/core/interaction/haptics.dart';
const String _jsonMapOwner = 'lib/core/json/json_cast.dart';
const String _mediaKitInitOwner = 'lib/core/audio/media_kit_init.dart';
const String _modalOwner = 'lib/core/theme/widgets/enjoy_modal.dart';
const String _noticeOwner = 'lib/core/notices/app_notice.dart';
const String _lruStoreOwner = 'lib/core/cache/lru_store.dart';

const Set<String> _mediaKitPlayerOwners = {
  'lib/features/player/application/engines/media_kit/media_kit_player_engine.dart',
  'lib/core/audio/recording_preview_player.dart',
};

const Set<String> _apiClientOwners = {
  'lib/data/api/api_client.dart',
  'lib/data/api/api_client_provider.dart',
};

const Set<String> _rawSqlOutsideDbAllowlist = {
  'lib/data/files/app_managed_media_gc.dart',
  'lib/features/sync/data/sync_queue_repository.dart',
};

final RegExp _kIsWebPattern = RegExp(r'\bkIsWeb\b');
final RegExp _hapticPattern = RegExp(r'\bHapticFeedback\.');
final RegExp _jsonMapTypedefPattern = RegExp(r'\btypedef\s+JsonMap\b');
final RegExp _playerCtorPattern = RegExp(r'(?<![A-Za-z0-9_])Player\s*\(');
final RegExp _mediaKitEnsureInitPattern = RegExp(
  r'\bMediaKit\.ensureInitialized\b',
);
final RegExp _rawModalPattern = RegExp(
  r'\b(?:showDialog|showGeneralDialog|showModalBottomSheet|'
  r'showCupertinoDialog|showCupertinoModalPopup)\s*[<(]',
);
final RegExp _scaffoldMessengerPattern = RegExp(
  r'\bScaffoldMessenger\.(?:of|maybeOf)\b',
);
final RegExp _rawSqlPattern = RegExp(
  r'\b(?:customSelect|customStatement|customUpdate|sqlite3\.open)\b',
);
final RegExp _apiClientCtorPattern = RegExp(r'(?<![A-Za-z0-9_])ApiClient\s*\(');
final RegExp _apiClassPattern = RegExp(r'\bclass\s+(\w*Api)\b([^\{]*)');
final RegExp _extendsRestApiPattern = RegExp(r'\bextends\s+RestApi\b');
final RegExp _linkedHashMapPattern = RegExp(r'\bLinkedHashMap\b');
final RegExp _fakeClassPattern = RegExp(r'\bclass\s+Fake[A-Z]\w*');
final RegExp _presentationDirPattern = RegExp(
  r'^lib/features/[^/]+/presentation/',
);

List<String> _findCodeMatches(
  ArchScanner scanner,
  List<String> files,
  RegExp pattern, {
  Set<String> allowFiles = const {},
}) {
  final offenders = <String>[];
  for (final file in files) {
    if (allowFiles.contains(file)) continue;
    final code = scanner.codeOnly(file);
    for (final match in pattern.allMatches(code)) {
      final line = ArchScanner.lineNumberAt(code, match.start);
      offenders.add('$file:$line (${match.group(0)!.trim()})');
    }
  }
  return offenders;
}

void main() {
  final scanner = ArchScanner();
  final libFiles = scanner.libFiles;

  test('no package:flutter/material.dart or cupertino.dart in lib/', () {
    const banned = {
      'package:flutter/material.dart',
      'package:flutter/cupertino.dart',
    };
    final offenders = <String>[];
    for (final file in libFiles) {
      for (final d in scanner.directivesOf(file)) {
        if (banned.contains(d.uri)) {
          offenders.add('$file:${d.line} -> ${d.uri}');
        }
      }
    }
    expect(
      offenders,
      isEmpty,
      reason:
          'Use package:material_ui and package:cupertino_ui:\n${offenders.join('\n')}',
    );
  });

  test('native only: no kIsWeb in lib/ and no root web/ directory', () {
    final webDir = Directory(p.join(scanner.root.path, 'web'));
    expect(
      webDir.existsSync(),
      isFalse,
      reason: 'Flutter web/ target directory must not exist.',
    );
    final offenders = _findCodeMatches(scanner, libFiles, _kIsWebPattern);
    expect(offenders, isEmpty, reason: offenders.join('\n'));
  });

  test('HapticFeedback is only used in $_hapticsOwner', () {
    final offenders = _findCodeMatches(
      scanner,
      libFiles,
      _hapticPattern,
      allowFiles: const {_hapticsOwner},
    );
    expect(offenders, isEmpty, reason: offenders.join('\n'));
  });

  test('typedef JsonMap is only declared in $_jsonMapOwner', () {
    final offenders = _findCodeMatches(
      scanner,
      libFiles,
      _jsonMapTypedefPattern,
      allowFiles: const {_jsonMapOwner},
    );
    expect(offenders, isEmpty, reason: offenders.join('\n'));
  });

  test('media_kit Player() is only constructed in its approved owners', () {
    final offenders = _findCodeMatches(
      scanner,
      libFiles,
      _playerCtorPattern,
      allowFiles: _mediaKitPlayerOwners,
    );
    expect(offenders, isEmpty, reason: offenders.join('\n'));
  });

  test('MediaKit.ensureInitialized is only used in $_mediaKitInitOwner', () {
    final offenders = _findCodeMatches(
      scanner,
      libFiles,
      _mediaKitEnsureInitPattern,
      allowFiles: const {_mediaKitInitOwner},
    );
    expect(offenders, isEmpty, reason: offenders.join('\n'));
  });

  test('raw dialog and bottom-sheet calls stay inside $_modalOwner', () {
    final offenders = _findCodeMatches(
      scanner,
      libFiles,
      _rawModalPattern,
      allowFiles: const {_modalOwner},
    );
    expect(offenders, isEmpty, reason: offenders.join('\n'));
  });

  test('ScaffoldMessenger lookups stay inside $_noticeOwner', () {
    final offenders = _findCodeMatches(
      scanner,
      libFiles,
      _scaffoldMessengerPattern,
      allowFiles: const {_noticeOwner},
    );
    expect(offenders, isEmpty, reason: offenders.join('\n'));
  });

  test('raw SQL stays in lib/data/db/ or the explicit allowlist', () {
    final nonDbFiles = [
      for (final file in libFiles)
        if (!file.startsWith('lib/data/db/')) file,
    ];
    final offenders = _findCodeMatches(
      scanner,
      nonDbFiles,
      _rawSqlPattern,
      allowFiles: _rawSqlOutsideDbAllowlist,
    );
    expect(offenders, isEmpty, reason: offenders.join('\n'));
  });

  test('ApiClient() is only constructed in api_client_provider.dart', () {
    final offenders = _findCodeMatches(
      scanner,
      libFiles,
      _apiClientCtorPattern,
      allowFiles: _apiClientOwners,
    );
    expect(offenders, isEmpty, reason: offenders.join('\n'));
  });

  test('every *Api class in lib/data/api/services/ extends RestApi', () {
    final offenders = <String>[];
    var count = 0;
    for (final file in libFiles) {
      if (!file.startsWith('lib/data/api/services/')) continue;
      final code = scanner.codeOnly(file);
      for (final match in _apiClassPattern.allMatches(code)) {
        count++;
        final className = match.group(1)!;
        final header = match.group(2)!;
        if (!_extendsRestApiPattern.hasMatch(header)) {
          final line = ArchScanner.lineNumberAt(code, match.start);
          offenders.add('$file:$line ($className)');
        }
      }
    }
    expect(count, greaterThan(15));
    expect(offenders, isEmpty, reason: offenders.join('\n'));
  });

  test('LinkedHashMap is only used in $_lruStoreOwner', () {
    final offenders = _findCodeMatches(
      scanner,
      libFiles,
      _linkedHashMapPattern,
      allowFiles: const {_lruStoreOwner},
    );
    expect(offenders, isEmpty, reason: offenders.join('\n'));
  });

  test('no class Fake[A-Z]* test doubles live in lib/', () {
    final offenders = _findCodeMatches(scanner, libFiles, _fakeClassPattern);
    expect(offenders, isEmpty, reason: offenders.join('\n'));
  });

  test(
    'no relative ../ imports or exports in presentation/, lib/core/, or lib/data/',
    () {
      final offenders = <String>[];
      for (final file in libFiles) {
        final guarded =
            file.startsWith('lib/core/') ||
            file.startsWith('lib/data/') ||
            _presentationDirPattern.hasMatch(file);
        if (!guarded) continue;
        for (final d in scanner.directivesOf(file)) {
          if (d.kind != 'import' && d.kind != 'export') continue;
          if (d.uri.startsWith('../')) {
            offenders.add('$file:${d.line} (${d.kind}) -> ${d.uri}');
          }
        }
      }
      expect(offenders, isEmpty, reason: offenders.join('\n'));
    },
  );
}
