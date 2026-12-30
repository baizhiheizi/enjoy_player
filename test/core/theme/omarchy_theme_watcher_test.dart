import 'dart:async';
import 'dart:io';

import 'package:enjoy_player/core/theme/omarchy_palette.dart';
import 'package:enjoy_player/core/theme/omarchy_theme_watcher.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../../helpers/temp_dir_cleanup.dart';

Future<OmarchyPalette?> _nextMatching(
  Stream<OmarchyPalette?> stream,
  bool Function(OmarchyPalette? palette) predicate, {
  Duration timeout = const Duration(seconds: 5),
}) => stream.firstWhere(predicate).timeout(timeout);

void main() {
  group('parseHyprctlRoundingJson', () {
    test('parses integer rounding option and clamps negatives', () {
      expect(
        parseHyprctlRoundingJson('{"option": "decoration:rounding", "int": 8}'),
        8,
      );
      expect(
        parseHyprctlRoundingJson(
          '{"option": "decoration:rounding", "int": -2}',
        ),
        0,
      );
      expect(parseHyprctlRoundingJson('not json'), isNull);
    });
  });

  group('OmarchyThemeWatcher', () {
    late Directory tempRoot;
    late Directory currentDir;

    setUp(() {
      tempRoot = Directory.systemTemp.createTempSync('omarchy_watcher_test');
      currentDir = Directory(p.join(tempRoot.path, 'current'));
    });

    tearDown(() {
      deleteTempDir(tempRoot);
    });

    test(
      'emits initial theme, updates on symlink swap, and reacts to Hyprland events',
      () async {
        final themeA = Directory(p.join(tempRoot.path, 'theme-a'))
          ..createSync();
        File(p.join(themeA.path, 'colors.toml')).writeAsStringSync('''
mode = "dark"
background = "#2e3440"
foreground = "#d8dee9"
accent = "#81a1c1"
''');
        currentDir.createSync(recursive: true);
        final linkPath = p.join(currentDir.path, 'theme');
        Link(linkPath).createSync(themeA.path);

        final sockPath = p.join(tempRoot.path, 'hypr.sock');
        final server = await ServerSocket.bind(
          InternetAddress(sockPath, type: InternetAddressType.unix),
          0,
        );
        final clientSockets = <Socket>[];
        final socketConnected = Completer<Socket>();
        final serverSub = server.listen((socket) {
          clientSockets.add(socket);
          if (!socketConnected.isCompleted) {
            socketConnected.complete(socket);
          }
        });

        var rounding = 0;
        final watcher = OmarchyThemeWatcher(
          currentDirOverride: currentDir,
          hyprlandEventSocketPathOverride: sockPath,
          queryRoundingOverride: () async => rounding,
          isLinuxOverride: true,
        );

        final emissions = <OmarchyPalette?>[];
        final initialFuture = _nextMatching(
          watcher.stream,
          (p) => p?.background == const Color(0xFF2E3440),
        );
        final sub = watcher.stream.listen(emissions.add);
        addTearDown(() async {
          await sub.cancel();
          await watcher.dispose();
          for (final s in clientSockets) {
            s.destroy();
          }
          await serverSub.cancel();
          await server.close();
        });

        final initial = await initialFuture;
        expect(initial?.background, const Color(0xFF2E3440));
        expect(initial?.rounding, 0);

        final client = await socketConnected.future.timeout(
          const Duration(seconds: 5),
        );
        addTearDown(client.close);

        final themeB = Directory(p.join(tempRoot.path, 'theme-b'))
          ..createSync();
        File(p.join(themeB.path, 'colors.toml')).writeAsStringSync('''
mode = "light"
background = "#eff1f5"
foreground = "#4c4f69"
accent = "#1e66f5"
''');
        final swappedFuture = _nextMatching(
          watcher.stream,
          (p) =>
              p?.brightness == Brightness.light &&
              p?.background == const Color(0xFFEFF1F5),
        );
        Link(linkPath).deleteSync();
        Link(linkPath).createSync(themeB.path);

        final swapped = await swappedFuture;
        expect(swapped?.brightness, Brightness.light);
        expect(swapped?.background, const Color(0xFFEFF1F5));

        final reloadedFuture = _nextMatching(
          watcher.stream,
          (p) => p?.rounding == 10,
        );
        rounding = 10;
        client.write('configreloaded>>\n');
        await client.flush();

        final reloaded = await reloadedFuture;
        expect(reloaded?.rounding, 10);
      },
      skip: !Platform.isLinux,
    );

    test(
      'stays inactive without arming watches when Omarchy is absent',
      () async {
        final emptyHome = Directory.systemTemp.createTempSync(
          'non_omarchy_home',
        );
        addTearDown(() => deleteTempDir(emptyHome));

        final watcher = OmarchyThemeWatcher(
          isLinuxOverride: true,
          environmentOverride: {
            'HOME': emptyHome.path,
            'XDG_STATE_HOME': p.join(emptyHome.path, '.local', 'state'),
            'XDG_CONFIG_HOME': p.join(emptyHome.path, '.config'),
          },
        );
        final emissions = <OmarchyPalette?>[];
        final firstEmission = Completer<void>();
        final sub = watcher.stream.listen((palette) {
          emissions.add(palette);
          if (!firstEmission.isCompleted) {
            firstEmission.complete();
          }
        });
        addTearDown(() async {
          await sub.cancel();
          await watcher.dispose();
        });

        await firstEmission.future.timeout(const Duration(seconds: 5));
        expect(emissions, [null]);
        expect(watcher.activeWatchCount, 0);
      },
    );
  });
}
