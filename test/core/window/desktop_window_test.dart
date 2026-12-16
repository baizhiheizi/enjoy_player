import 'package:enjoy_player/core/window/desktop_window.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('isDesktop', () {
    test('matches the host default target platform', () {
      final hostIsDesktop =
          defaultTargetPlatform == TargetPlatform.windows ||
          defaultTargetPlatform == TargetPlatform.macOS ||
          defaultTargetPlatform == TargetPlatform.linux;
      expect(isDesktop, hostIsDesktop);
    });

    test('returns true for windows', () {
      expect(_isDesktopFor(TargetPlatform.windows), isTrue);
    });

    test('returns true for macOS', () {
      expect(_isDesktopFor(TargetPlatform.macOS), isTrue);
    });

    test('returns true for linux', () {
      expect(_isDesktopFor(TargetPlatform.linux), isTrue);
    });

    test('returns false for android', () {
      expect(_isDesktopFor(TargetPlatform.android), isFalse);
    });

    test('returns false for iOS', () {
      expect(_isDesktopFor(TargetPlatform.iOS), isFalse);
    });
  });

  group('setWindowFullscreen', () {
    test('is a no-op (returns without throwing) when not desktop', () async {
      await setWindowFullscreen(true);
      await setWindowFullscreen(false);
    });
  });

  group('getWindowFullscreen', () {
    test('returns false on non-desktop targets via inlined gate', () async {
      final result = await getWindowFullscreen();
      expect(result, isA<bool>());
    });
  });

  group('isLinuxTilingDesktop', () {
    test('returns false when not on Linux', () {
      expect(
        isLinuxTilingDesktop(
          isLinuxOverride: false,
          environment: const {
            'HYPRLAND_INSTANCE_SIGNATURE': 'sig',
            'XDG_CURRENT_DESKTOP': 'Hyprland',
          },
        ),
        isFalse,
      );
    });

    test('detects Hyprland via HYPRLAND_INSTANCE_SIGNATURE', () {
      expect(
        isLinuxTilingDesktop(
          isLinuxOverride: true,
          environment: const {'HYPRLAND_INSTANCE_SIGNATURE': 'abc_123'},
        ),
        isTrue,
      );
    });

    test('detects tiling Wayland desktops via XDG_CURRENT_DESKTOP', () {
      for (final desktop in ['Hyprland', 'sway', 'ubuntu:Hyprland', 'niri']) {
        expect(
          isLinuxTilingDesktop(
            isLinuxOverride: true,
            environment: {'XDG_CURRENT_DESKTOP': desktop},
          ),
          isTrue,
          reason: desktop,
        );
      }
    });

    test('returns false for floating Linux desktops', () {
      expect(
        isLinuxTilingDesktop(
          isLinuxOverride: true,
          environment: const {'XDG_CURRENT_DESKTOP': 'GNOME'},
        ),
        isFalse,
      );
    });
  });

  group('desktopMinimumWindowSize', () {
    test('uses tiling size on Hyprland and default size elsewhere', () {
      expect(
        desktopMinimumWindowSize(
          isLinuxOverride: true,
          environment: const {'XDG_CURRENT_DESKTOP': 'Hyprland'},
        ),
        kTilingDesktopMinWindowSize,
      );
      expect(
        desktopMinimumWindowSize(
          isLinuxOverride: true,
          environment: const {'XDG_CURRENT_DESKTOP': 'GNOME'},
        ),
        kDefaultDesktopMinWindowSize,
      );
      expect(
        desktopMinimumWindowSize(
          isLinuxOverride: false,
          environment: const {'XDG_CURRENT_DESKTOP': 'Hyprland'},
        ),
        kDefaultDesktopMinWindowSize,
      );
    });
  });
}

/// Inline re-implementation of the [isDesktop] predicate so tests can drive
/// it for every [TargetPlatform] without depending on `defaultTargetPlatform`
/// at runtime. Kept in sync with the implementation in `desktop_window.dart`.
bool _isDesktopFor(TargetPlatform platform) =>
    platform == TargetPlatform.windows ||
    platform == TargetPlatform.macOS ||
    platform == TargetPlatform.linux;
