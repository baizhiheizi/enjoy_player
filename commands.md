# Validated commands

- `flutter pub get` — resolves against pub.dev; cold pub-cache download can exceed 10 min (re-run resumes from warm cache). On a fresh runner: budget with run_in_background + max timeout. 2026-11-29: cache was warm — resolved in ~2 min.
- `flutter analyze` — must pass with zero issues. Path packages (e.g. packages/forced_alignment dev-dep mcfcc_nsn) need their own pub get before root analyze sees them (else 4 uri_does_not_exist errors).
- `flutter test` — full app suite (~20 min on this runner; 7622 passing / 83 skipped as of 2026-11-29). MUST run with the writable SDK FIRST ON PATH (not just absolute-path invocation): `PATH=<sdk>/bin:$PATH flutter test` — test/tool/patch_agp9_pub_plugins_test.dart shells out to bare `flutter`; without the PATH prefix it hits the read-only 3.47.6 toolcache and fails 3 tests (engine.stamp Read-only file system) — sandbox artifact, not a regression. The sqlite3 system-lib pubspec workaround (`hooks: user_defines: sqlite3: source: system`) must stay in pubspec.yaml for the WHOLE verify pass (pub get AND test — native assets build the sqlite3 hook during flutter test); revert before `git add`.
- Path packages: CI's "Flutter test (path packages)" job runs `cd packages/<pkg> && flutter pub get && flutter test` for every package with a test dir — package-local benches + tests belong in packages/<pkg>/test/.
- Pinned-SDK download: ~1 GB takes ~45 min on this sandbox's throttled link; `curl -C - -o flutter.tar.xz <url>` resumes a killed download. Since 2026-11-27 the toolcache carries 3.50.1 read-only — copy instead of download.
- `flutter test --run-skipped <file>` — runs the repo's local-only microbenchmarks; select one with `--plain-name '<name>'` (`-n` does not exist on the pinned Flutter). Run A/B arms sequentially, ONE implementation per fresh process — for async provider benches a mode-env-switch test body works: `MODE=shared|legacy flutter test --run-skipped --plain-name '<name>' <file>` (2026-12-01 pattern: `MEDIA_OPEN_PROBE_BENCH_MODE`).
- `dart format lib test packages/*/lib packages/*/test` — the formatter (`flutter format` does not exist).
- `dart run build_runner build --delete-conflicting-outputs` — regenerate Drift/Riverpod/Freezed outputs (~41 s warm).
- `bash .github/scripts/validate_ci_gates.sh` — format + codegen drift + gates (`--fix`, `--analyze`, `--test`, `--all`).
- `bash .github/scripts/check_dart_format.sh` / `check_codegen_drift.sh` — individual gates, both green 2026-11-29 (run both with `PATH=<writable sdk>/bin:$PATH`).

## SDK / sandbox setup (refreshed 2026-11-29)

- `main` pins Flutter **3.50.1** via `mise.toml`; the toolcache carries `flutter-3.50.1-stable` READ-ONLY. Copy recipe (2026-11-29 corrected): `cp -r --no-preserve=mode,ownership <src>/flutter <dst>` — this STRIPS ALL MODES (every file 644), so `find -perm /111` exec-bit mirroring matches NOTHING. Instead: `chmod -R u+w <dst>` then `find <dst>/bin -type f -exec chmod u+x {} +` (covers bin/internal/*.sh, bin/cache/dart-sdk/bin/dart+dartaotruntime, bin/flutter, bin/dart), then call by ABSOLUTE path; the flutter tool self-builds on first run (~1 min). A `PATH=` prefix alone falls through to the old toolcache wrapper until the new bin/flutter is +x.
- `package:sqlite3` (3.9.1) downloads its prebuilt Linux library from github.com and the TLS-intercepting proxy breaks it for curl AND Dart HttpClient (self-signed cert). Working workaround: temporary top-level pubspec.yaml block
  ```yaml
  hooks:
    user_defines:
      sqlite3:
        source: system
  ```
  (ONE nesting level under `user_defines:` — a second `sqlite3:` level is silently ignored, hook keeps downloading). NEVER commit it; revert before `git add`. System libsqlite3 ran the full suite.
- 2026-11-30: SDK copy reused at /tmp/gh-aw/agent/sdk/flutter (this run's copy recipe executed from scratch — ~2 min). Full suite on pinned 3.50.1: 7633 passed / 87 skipped, ZERO failures with `PATH=/tmp/gh-aw/agent/sdk/flutter/bin:$PATH flutter test` (the patch_agp9 artifact did NOT recur with the PATH prefix set for the whole run). Codegen drift gate green (no annotation changes). Pub get warm-cache ~fast; azure_speech + forced_alignment path-package pub gets both clean, no stray pubspec.lock files this time.
