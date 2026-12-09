# Production diagnostics

Diagnostic logs stay on the device. Use **Settings → About → Export diagnostic report** to share a copy for support.

## Default logging

[`LogFileSink`](../../lib/core/logging/log_file_sink.dart) writes redacted logs to `{applicationSupport}/logs/enjoy-player.log`. It keeps the active file and two rotations (`enjoy-player.log.1` and `.2`), about 2 MiB each. The default tier persists **INFO** and above, plus records carrying an error or stack trace.

| Platform | Usual log directory |
| --- | --- |
| Windows | `%APPDATA%\Enjoy\Enjoy Player\logs\` |
| macOS | `~/Library/Containers/ai.enjoy.player/Data/Library/Application Support/ai.enjoy.player/logs/` in the sandbox; `~/Library/Application Support/ai.enjoy.player/logs/` outside it |
| Linux | `$XDG_DATA_HOME/ai.enjoy.player.enjoy_player/logs/` (`$XDG_DATA_HOME` defaults to `~/.local/share`) |
| Android, iOS | App sandbox; use [report export](#export-diagnostic-report). |

### Identify the session

Find the nearest preceding `[INFO] session:` banner and use it to correlate a report with a specific cold start:

```text
[INFO] session: app=<version>+<build> platform=<os> mode=<debug|profile|release> channel=<store|direct> locale=<locale> diagnosticVerbose=<bool> exe=<path>
```

Windows can also include `webViewUserData=`. The [banner](../../lib/core/logging/diagnostic_session_header.dart) waits for the device-global verbosity flag and the shared WebView2 environment on Windows. Records emitted while it is being prepared are flushed after it, so the banner is the first line of the **session**, even when the file contains older sessions. Until the flag has loaded, early FINE records are subject to the default tier.

## Diagnostic logging toggle

Settings → About → **Diagnostic logging** (off by default).

When enabled, the [`DiagnosticLogConfig`](../../lib/core/logging/diagnostic_log_config.dart) allowlist also persists **FINE** and higher records: any `YouTube` prefix, plus the exact names `WebViewEnvironment`, `sync`, `api`, `auth`, and `update`. Matching is case-sensitive.

## Export diagnostic report

Settings → About → **Export diagnostic report**.

Builds a zip containing:

- Rotated log files under `logs/`
- `manifest.json` (app version, build number, platform, distribution channel, build mode, export time, verbose flag, optional locale)

Default filename: `EnjoyPlayer-diagnostics-<date>.zip`. On iOS and Android, the system share sheet is used (save to Files, AirDrop, etc.). On desktop, the user chooses save location via the platform file picker.

## Privacy

- Authorization headers, bearer tokens, and common cookie names are redacted before write.
- Long absolute paths are truncated to `.../<basename>`.
- Logs may include YouTube video IDs and media UUIDs needed for playback/sync debugging.
- Turn off diagnostic logging after collecting a report unless actively troubleshooting.

## Framework error routing

`lib/main.dart` wraps the entire bootstrap in `runZonedGuarded(_bootstrap, _onZoneError)` and installs `FlutterError.onError` + `PlatformDispatcher.instance.onError` before running the app. This means widget-tree errors (`FlutterError.onError`), engine/platform-channel errors (`PlatformDispatcher.onError`), and any uncaught error in the bootstrap zone (`_onZoneError`) all funnel through the same [`logNamed('bootstrap')`](../../lib/core/logging/log.dart) (`package:logging`) pipeline instead of crashing silently or only surfacing in the debug console. `FlutterError.onError` still calls `FlutterError.presentError` afterward, so the existing red error box / release banner behavior is unchanged — the handler adds logging, it does not suppress the error.

In a diagnostic zip (see **Export diagnostic report** above), look for `severe`-level `FlutterError:` or `PlatformDispatcher error` lines in the rotated log files to find a framework-level crash that a user reported.

## YouTube stall warning

If YouTube page load completes (`load_stop`) but playback never reaches `first_playing` within 12 seconds, one **WARNING** is logged at default tier:

`youtube playback stalled after load_stop vid=<id>`

The stall path may perform **one** watch-page reload, then nudge `play()` only (see [youtube.md](youtube.md#playback-stall-detection)). Explicit user play cancels this assist.

With diagnostic logging enabled, YouTube startup also records play/pause/`playOrPause` commands, authoritative `playing` events, rejected HTML5 `play()` promises, progress-gated volume restore, poll-confirmed pauses, and `youtube immediate pause` when pause is confirmed within ~2 s of `playing`. This distinguishes autoplay rejection from an unmute/policy pause or a detached WebView.

This surfaces release-only WebView stalls without enabling verbose mode.

## Network proxy line

At startup and whenever the resolved system proxy changes, an INFO line `network proxy: <direct|proxy> source=<scutil|registry|none> http=host:port https=host:port` is logged (credentials never included). See [network-proxy.md](network-proxy.md).

## Related docs

- [ADR-0026](../decisions/0026-local-production-diagnostics.md) — local-only default, opt-in verbose
- [YouTube playback](youtube.md) — WebView engine and navigation policy
