# Linux Platform

Linux is a **first-class supported desktop platform** since v0.5.0 (ADR-0048). The Linux build produces an AppImage that runs on Ubuntu 22.04 LTS, Fedora 39, and Debian 12 without `apt install` of project-specific dependencies.

## Supported distributions

| Distribution | Status |
|-------------|--------|
| Ubuntu 22.04 LTS (jammy) | Supported (x86_64) |
| Ubuntu 24.04 LTS (noble) | Supported (x86_64) |
| Fedora 39+ | Supported (x86_64) |
| Debian 12 (bookworm) | Supported (x86_64) |
| Arch Linux | Best-effort (x86_64) |
| Other x86_64 distros with glibc 2.35+ and GTK 3 | Should work; not regularly tested |

AArch64 (ARM64) Linux is **not supported** for v1. A follow-up ADR will add multi-arch support.

## Download and install

### Command-line install (recommended)

```bash
curl -fsSL https://player.enjoy.bot/install.sh | sh
```

This installs the AppImage to `~/.local/opt/enjoy-player`, creates a `~/.local/bin/enjoy-player` wrapper (falling back to `APPIMAGE_EXTRACT_AND_RUN=1` automatically when `libfuse.so.2` or `/dev/fuse` is absent), and registers the desktop entry, icon, and `enjoyplayer://` handler. Pass `--uninstall` (`curl -fsSL https://player.enjoy.bot/install.sh | sh -s -- --uninstall`) to remove it cleanly.

### Manual AppImage install

1. Go to **[https://player.enjoy.bot](https://player.enjoy.bot)** on your Linux machine.
2. Download the AppImage (`enjoy-player-<version>-x86_64.AppImage`).
3. Make it executable:
   ```bash
   chmod +x enjoy-player-*.AppImage
   ```
4. Run it:
   ```bash
   ./enjoy-player-*.AppImage
   ```

No `apt install`, no `sudo`, no Snap/Flatpak abstraction layer. The AppImage includes the Flutter runtime and `media_kit`'s `libmpv`. FFmpeg work — the Echo pitch contour, pronunciation-assessment WAV normalization, AI transcript audio extraction, import duration probes and video posters — runs the `ffmpeg` CLI, resolved from the app's `lib/` first and then the system `PATH` (`FfmpegMediaProbe.resolveFfmpegExecutable`); the AppImage does not bundle one today, so those features need a system `ffmpeg`.

## What works

| Feature | Linux status |
|---------|-------------|
| Local audio/video playback | Full support (same engine as Windows/macOS) |
| Transcripts (SRT/VTT) | Full support |
| Echo mode (shadow reading) | Works; recording via `record: ^7.0.0` is enabled. Disabled gracefully if the PulseAudio/PipeWire backend is unavailable. |
| Dictionary lookup | Full support |
| Library management | Full support (import, delete, sort, tag) |
| Cloud sync (Enjoy account) | Full support (metadata sync, re-download manifests). Sign-in via **email OTP** or **Other sign-in options** (web PKCE); native Google is hidden ([ADR-0084](../decisions/0084-linux-google-signin-off-and-pkce-deeplink.md)). |
| Recording uploads | Upload `client_platform=linux` to the existing endpoint |
| Keyboard hotkeys | Full support (desktop shortcuts) |
| Settings / preferences | Full support (libsecret / GNOME Keyring backed secure storage) |
| YouTube import / playback | **Supported** (rolling out — [ADR-0091](../decisions/0091-youtube-linux-playback.md), [ADR-0092](../decisions/0092-linux-youtube-host-runtime.md)). The same embedded-browser engine as Windows/macOS. The GStreamer codec set ships inside the AppImage; the WPE WebKit runtime itself is resolved from the host — install `wpewebkit` (Arch) / `wpewebkit` + GStreamer plugins (Ubuntu/Debian) if YouTube shows the unavailable notice. Availability is decided at runtime, and systems without a usable runtime show a localized notice with an "open in browser" fallback. YouTube sign-in stays disabled on Linux for now. |

## What is not yet available

| Feature | Linux status |
|---------|-------------|
| **YouTube sign-in screen** | **Disabled.** In-player anonymous playback is the supported YouTube posture ([ADR-0025](../decisions/0025-youtube-player-block-google-signin-nav.md)); enabling the sign-in WebView on Linux is a follow-up ([ADR-0091](../decisions/0091-youtube-linux-playback.md)). |
| **In-app auto-update** | **Not available.** The `auto_updater: ^1.0.0` plugin is Windows/macOS-only. To update, download a new AppImage from the landing page. AppImageUpdate integration is planned for a future release. |
| **Package manager installs (.deb / .rpm / Flatpak / snap)** | Not available. Only AppImage for v1. |

## Developer setup (build from source)

Install the full set of Linux build packages:

```bash
sudo apt-get install -y \
  clang cmake curl git jq ninja-build pkg-config unzip xz-utils zip \
  libgtk-3-dev liblzma-dev libsqlite3-dev \
  libgstreamer1.0-dev libgstreamer-plugins-base1.0-dev \
  libsecret-1-dev libmpv-dev ffmpeg \
  libwpewebkit-2.0-dev libwpe-1.0-1 libwpebackend-fdo-1.0-dev
```

The trailing WPE line is required by the `flutter_inappwebview_linux` plugin
(YouTube playback, [ADR-0091](../decisions/0091-youtube-linux-playback.md)) —
build-time only; release artifacts bundle the runtime. On Arch:
`wpewebkit libwpe wpebackend-fdo`. The plugin references
`WPE_SETTING_DISABLE_ANIMATIONS`; wpe-webkit ≥ 2.54 renamed that settings key
to `WPE_SETTING_REDUCED_MOTION`. When the installed header lacks the old key,
`linux/CMakeLists.txt` injects the same compile-time definition the CI WPE
prefix patch applies in `ensure_linux_tooling.sh`, so both old and new
wpewebkit build without extra steps. At runtime, YouTube playback also needs the
GStreamer plugin set (`gst-plugins-good`, `gst-plugins-bad`, `gst-libav`) —
bundled inside the release AppImage, so the packages above are for source
builds and debugging only.

Then follow the standard README build instructions:

```bash
flutter pub get
flutter build linux --debug   # debug build
flutter build linux --release # release build
```

The binary is produced at `build/linux/x64/release/bundle/enjoy_player`.

## Release packaging

The release pipeline produces a single AppImage:

```bash
bash .github/scripts/release.sh --platform linux
```

The AppImage is published at `dl.enjoy.bot/player/v<version>/enjoy-player-<version>-x86_64.AppImage` and listed in the release manifest `dl.enjoy.bot/player/latest.json` under the `"linux"` key.

## Omarchy & Hyprland integration

On Omarchy and other tiling Wayland compositors (`HYPRLAND_INSTANCE_SIGNATURE` or `XDG_CURRENT_DESKTOP` matching `Hyprland`, `sway`, `niri`, `river`, `wlroots`), Enjoy Player adapts natively ([ADR-0117](../decisions/0117-omarchy-linux-desktop-integration.md)):

- **Frameless tiling windowing & minimum size:** The GTK runner drops CSD titlebars (`gtk_window_set_decorated(window, FALSE)`) on tiling Wayland sessions and lowers the minimum window size from `880×560` to `360×480` so narrow Hyprland splits stay tiled cleanly without overflowing.
- **Live Omarchy theme & Hyprland corner rounding:** When Settings → Appearance → Theme is set to `System`, the app watches `~/.local/state/omarchy/current/theme/colors.toml` (and `light.mode`) and listens to Hyprland's `.socket2.sock` `configreloaded>>` events (`hyprctl getoption decoration:rounding -j`), re-skinning surfaces, accent contrast, and card/dialog/button corners live without polling timers. Explicit `Light` or `Dark` keeps the stock Duet theme. At startup, the native runner also seeds the GTK `FlView` background from `colors.toml` to avoid a black flash.
- **Desktop language:** First-run locale resolution prepends `~/.config/omarchy/language` ahead of system locales.
- **Media keys (MPRIS2) & idle inhibition:** `RootShell` publishes playback metadata/status over `org.mpris.MediaPlayer2.enjoy_player` (Play, Pause, PlayPause, Stop, Next/Previous sentence, Raise) and inhibits `org.freedesktop.ScreenSaver` only during active video playback (audio-only playback allows idle/lock).
- **Local Omarchy launcher install:** After building (`flutter build linux --release`), run:

```bash
bash linux/packaging/install_omarchy.sh
```

This installs the bundle to `~/.local/opt/enjoy-player`, symlinks `~/.local/bin/enjoy-player`, installs the scalable SVG icon and localized `.desktop` entry (`StartupWMClass=ai.enjoy.player.enjoy_player`, `x-scheme-handler/enjoyplayer`), and refreshes desktop caches. Pass `--uninstall` to remove it cleanly.

## Performance

| Metric | Target | Measured (v0.5.0, Ubuntu 22.04 LTS) |
|--------|--------|--------------------------------------|
| Cold-start to window | ≤ 6 s (median) | TBD — first release |
| CI Linux build wall time | ≤ 15 min | TBD — first CI run |

Performance budgets for playback, scrolling, and transcript rendering are identical to Windows/macOS — the same engine (`media_kit`), the same widget tree, and the same Drift queries are used on all desktops.

## Troubleshooting

### "YouTube is not available on this device"

YouTube availability is decided at runtime ([ADR-0091](../decisions/0091-youtube-linux-playback.md)): the app probes the bundled WPE WebKit runtime the first time a YouTube flow runs. When the probe fails — damaged bundle, missing system graphics stack — every YouTube entry point shows this notice with an **Open in browser** action, and the rest of the app keeps working. The open fails **before any engine swap**: a YouTube open never installs the WebView engine and never disposes the running `media_kit` engine, so audio/video playback opened afterwards keeps working (the 2026-08-29 regression briefly left every later open stuck on the loading skeleton after a failed YouTube open). Local/URL opens are additionally bounded by a 30 s `engine.open` timeout that surfaces a wedged native layer as an open failure instead of an infinite spinner. If the notice appears on a stock install of the official AppImage, file a report with the diagnostic log (Settings → About → Export diagnostic report).

### YouTube plays audio but the video area is black

Some GPU driver + compositor combinations hit a WPE WebKit hardware frame
export stall (verified on AMD + Hyprland with wpewebkit 2.48–2.52). When the
built-in frame watchdog detects the stall — playing video whose texture stays
near-black and static — it arms software GL for the **next launch**: the
verdict persists a marker file, and the Linux runner sets
`LIBGL_ALWAYS_SOFTWARE=1` before the engine creates any GL context, the only
point where the flag is effective ([ADR-0098](../decisions/0098-linux-youtube-software-gl-recovery.md)).
The stalled session keeps playing audio; the stage raises a notice asking you
to relaunch, and the next launch renders the video.

To reset after a driver or compositor fix, delete
`~/.local/share/ai.enjoy.player.enjoy_player/webview_software_gl`. Launching
with the flag preset also works — an explicitly set `LIBGL_ALWAYS_SOFTWARE`
always wins:

```bash
LIBGL_ALWAYS_SOFTWARE=1 ./enjoy-player-*.AppImage
```

If YouTube shows the unavailable notice instead, install the runtime: `wpewebkit`
plus `gst-plugins-good gst-plugins-bad gst-libav` ([ADR-0092](../decisions/0092-linux-youtube-host-runtime.md)).

The availability probe also asks the WebView's `MediaSource` whether it can
play a YouTube video codec (H.264, VP9, or AV1) and audio codec (AAC or Opus).
When the GStreamer demuxer/decoder plugins are missing — the common case for
source builds, which use the host GStreamer instead of the AppImage's bundled
set — the player shows the "codecs missing" notice naming those packages
instead of loading a watch page whose `<video>` never leaves `readyState 0`.
Check a host with `gst-inspect-1.0 qtdemux matroskademux avdec_h264`.

### AppImage won't run: "Permission denied"

Run `chmod +x enjoy-player-*.AppImage` first.

### Black video screen / EGL_BAD_DISPLAY on Wayland

The app uses `hwdec: 'auto-safe'` and `enableHardwareAcceleration: false` for the `media_kit` video output on Linux — the same software path as Windows and macOS. If the screen is still black, try running:

```bash
__GLX_VENDOR_LIBRARY_NAME=mesa ./enjoy-player-*.AppImage
```

If the issue persists, open a GitHub issue with your distribution, GPU model, and windowing system (X11 / Wayland).

### Echo recording doesn't work

Recording may fail if PulseAudio/PipeWire is not running or the microphone permission is denied. The echo practice flow will still work without recording (shadow reading without feedback). Check your sound settings.

### Sign-in redirect can't find the app

After completing "Other sign-in options" in the browser, the browser opens `enjoyplayer://auth/callback`. If it reports "No application can open this link", the URL-scheme handler is not registered. The app registers it automatically when it starts (and again right before opening the sign-in browser), so:

1. Start the app once after installing/updating, then retry sign-in from the app (don't reuse an old browser tab).
2. Verify the registration:

```bash
gio mime x-scheme-handler/enjoyplayer
# → Default application for “x-scheme-handler/enjoyplayer”: enjoy-player-scheme.desktop
```

3. Manual repair (e.g. `$XDG_DATA_HOME` on a non-standard location):

```bash
xdg-mime default enjoy-player-scheme.desktop x-scheme-handler/enjoyplayer
```

If clicking “Open Enjoy Player” on the sign-in completion page opens a **new browser tab** instead of the app, the desktop entry's `Exec=` is quoted: the generic `xdg-open` handler looks up the first `Exec` word (quotes included) with `command -v`, finds nothing, and falls back to `$BROWSER`. The app writes the target unquoted unless the path needs quoting — check `~/.local/share/applications/enjoy-player-scheme.desktop` and, if `Exec="…"` appears on a path without spaces or reserved characters, fix it by hand or restart the app so it rewrites the entry.

The app must be running when you finish sign-in in the browser — the running instance receives the callback (a fresh launch forwards to it over D-Bus and exits). If the app was closed mid-sign-in, the flow cannot resume (the one-time code verifier lived in memory); start sign-in again from the app.

The scheme literal has one home: `kEnjoyPlayerUrlScheme` in [`app_links.dart`](../../lib/core/application/app_links.dart), shared by the desktop-entry writer, the deep-link matcher, the PKCE callback parser and the PKCE redirect URI.

### Signed out after every restart / `libsecret_error: … empty secret`

Secure storage on Linux is one libsecret item per application id
(`ai.enjoy.player.enjoy_player.secureStorage`). If a secret transfer failed
while that item was written, the item survives with an **empty secret** and
every read reports `KeyringSecretEmpty` (an unreadable blob reports
`KeyringSecretUnreadable`). The app keeps starting — it cold-starts signed
out and logs a `libsecret_error:` warning — but the stored session is gone
and the warning repeats on every launch until the item is repaired.

Signing in again rewrites the blob and heals the item. To clear it by hand:

```bash
secret-tool clear account ai.enjoy.player.enjoy_player.secureStorage
```

See [ADR-0110](../decisions/0110-linux-native-backends-no-cpp-exceptions.md)
and [Auth — Linux keyring edge cases](auth.md#linux-keyring-edge-cases).

### Database won't open ("corrupt local database")

The recovery surface works on Linux — it uses `xdg-open` to reveal the database directory (same code path as macOS uses `open` and Windows uses `explorer`). Tap "Copy error" or "Open logs folder" as needed.

## See also

- [ADR-0048: Linux as a first-class supported desktop platform](../decisions/0048-linux-platform-support.md)
- [ADR-0084: Linux Google Sign-In off + PKCE deep-link plumbing](../decisions/0084-linux-google-signin-off-and-pkce-deeplink.md)
- [ADR-0116: Link `libgcc_s` ahead of `libflutter_linux_gtk.so` on Linux](../decisions/0116-linux-runner-link-libgcc-s-first.md)
- [Auth — Deep links (PKCE callback)](auth.md#deep-links-pkce-callback--checkout-return)
- [Packaging — Linux AppImage](../packaging.md#linux-appimage)
- [CI — build_linux.yml and the self-hosted Linux runner](../ci-self-hosted-runners.md)
