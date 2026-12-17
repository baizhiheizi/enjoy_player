# ADR-0117: Omarchy and Hyprland Linux Desktop Integration

## Status
Accepted

## Context
Enjoy Player treats Linux as a first-class desktop platform (ADR-0048), and many Linux users run tiling Wayland compositors such as Hyprland on Omarchy. Out of the box, the generic GTK3 runner and Duet theme showed several desktop mismatches on Omarchy:

1. **CSD titlebars and rigid minimum size:** `my_application.cc` enabled a `GtkHeaderBar` on all Wayland sessions, and `main.dart` enforced an `880×560` minimum size that broke narrow tiling splits.
2. **Static theme and startup flash:** `ThemeMode.system` only switched between fixed Duet light and dark palettes instead of following `~/.local/state/omarchy/current/theme/colors.toml` and Hyprland's `decoration:rounding`, and the `FlView` cleared to `#000000` before the first Flutter frame.
3. **Missing desktop session hooks:** `~/.config/omarchy/language` was ignored on first run, hardware/Omarchy media keys could not control playback via MPRIS2, and long video playback did not inhibit `org.freedesktop.ScreenSaver`.

## Decision
Add first-class Omarchy and tiling Wayland integration scoped to Linux while keeping stock Duet behavior intact on other platforms and under explicit `Light`/`Dark` theme overrides:

1. **Native windowing & D-Bus bridge (`linux/runner/`):**
   - `my_application.cc` suppresses GTK header bars and window decorations (`gtk_window_set_decorated(window, FALSE)`) when running on tiling Wayland compositors (`HYPRLAND_INSTANCE_SIGNATURE` or `XDG_CURRENT_DESKTOP` matching `hyprland`, `sway`, `niri`, `river`, `wlroots`), and seeds the initial `FlView` background color from Omarchy's `colors.toml` (defaulting to `#0E1014`).
   - `linux_desktop_bridge.{h,cc}` implements a pure-GIO/GLib C++14 bridge (no C++ exceptions, per ADR-0110) over `enjoy_player/linux_desktop` that exposes `org.mpris.MediaPlayer2.enjoy_player` (Play, Pause, PlayPause, Stop, Next, Previous, Raise) and manages `org.freedesktop.ScreenSaver` `Inhibit`/`UnInhibit` cookies.
2. **Tiling minimum window size (`lib/core/window/desktop_window.dart`):**
   - Lower the minimum window size to `360×480` on Linux tiling desktops (`kMinAppViewportWidth = 360`), keeping `880×560` elsewhere.
3. **Event-driven Omarchy theme engine (`lib/core/theme/omarchy_*.dart`, `lib/app.dart`):**
   - Under `ThemeMode.system`, `OmarchyThemeWatcher` watches `~/.local/state/omarchy/current` (`Directory.watch` with re-arming across symlink swaps) and Hyprland's `.socket2.sock` (`configreloaded>>` -> `hyprctl getoption decoration:rounding -j`), mapping `colors.toml` and corner rounding onto `ColorScheme` and `EnjoyThemeTokens` with WCAG contrast checks.
4. **Locale & playback wiring (`lib/core/platform/omarchy_locale.dart`, `linux_desktop_bridge.dart`, `root_shell.dart`):**
   - Prepend `~/.config/omarchy/language` in `deviceLocalesProvider`.
   - `RootShell` drives `linuxDesktopIntegrationProvider` so active video playback (not audio-only or paused states) inhibits `org.freedesktop.ScreenSaver` and MPRIS2 commands never allocate `MediaKitPlayerEngine` lazily while no session is open.
5. **Packaging (`linux/packaging/`):**
   - Add `StartupNotify=true` and `StartupWMClass=ai.enjoy.player.enjoy_player` to `make_appimage.sh` and provide `install_omarchy.sh` for `~/.local` launcher installation.

## Consequences
- Omarchy users get native frameless tiling, live theme/rounding sync, media key control, video idle inhibition, and localized launcher integration without altering their `~/.config/hypr/` configuration.
- `omarchyPaletteProvider`, `readOmarchyLanguage()`, and `linuxDesktopIntegrationProvider` short-circuit when `FLUTTER_TEST` is set (unless explicitly overridden) so host Omarchy state never leaks into widget tests.
- Follow-up: live desktop text scaling (`~/.config/omarchy/shell.toml` `base-size`) can be layered onto `EnjoyApp` if dynamic desktop font-scale overrides are desired later.
