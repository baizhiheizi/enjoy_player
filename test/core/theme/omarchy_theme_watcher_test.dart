import 'dart:io';

import 'package:enjoy_player/core/theme/omarchy_palette.dart';
import 'package:enjoy_player/core/theme/omarchy_theme_watcher.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../../helpers/temp_dir_cleanup.dart';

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
        final serverSub = server.listen(clientSockets.add);

        var rounding = 0;
        final watcher = OmarchyThemeWatcher(
          currentDirOverride: currentDir,
          hyprlandEventSocketPathOverride: sockPath,
          queryRoundingOverride: () async => rounding,
          isLinuxOverride: true,
        );

        final emissions = <OmarchyPalette?>[];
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

        await Future<void>.delayed(const Duration(milliseconds: 120));
        expect(emissions, isNotEmpty);
        expect(emissions.last?.background, const Color(0xFF2E3440));
        expect(emissions.last?.rounding, 0);

        final themeB = Directory(p.join(tempRoot.path, 'theme-b'))
          ..createSync();
        File(p.join(themeB.path, 'colors.toml')).writeAsStringSync('''
mode = "light"
background = "#eff1f5"
foreground = "#4c4f69"
accent = "#1e66f5"
''');
        Link(linkPath).deleteSync();
        Link(linkPath).createSync(themeB.path);

        await Future<void>.delayed(const Duration(milliseconds: 220));
        expect(emissions.last?.brightness, Brightness.light);
        expect(emissions.last?.background, const Color(0xFFEFF1F5));

        rounding = 10;
        expect(clientSockets, isNotEmpty);
        clientSockets.first.write('configreloaded>>\n');
        await clientSockets.first.flush();

        await Future<void>.delayed(const Duration(milliseconds: 150));
        expect(emissions.last?.rounding, 10);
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
        final sub = watcher.stream.listen(emissions.add);
        addTearDown(() async {
          await sub.cancel();
          await watcher.dispose();
        });

        await Future<void>.delayed(const Duration(milliseconds: 60));
        expect(emissions, [null]);
        expect(watcher.activeWatchCount, 0);
      },
    );
  });
}
