# Self-hosted CI runners

The app tests, native builds, and per-platform releases run on **self-hosted** runners. The PR relevance check, required-check verdicts, OpenSpec status check, and GitHub Release finalization run on GitHub-hosted runners. See [Workflows](#workflows) for triggers and job names.

- **Linux containers** reset job state. Selected workflows use `actions/cache` for dependency stores through the LAN `gh-sr-cache` server; Flutter installs persist under `RUNNER_TOOL_CACHE` or the mise install directory ([ADR-0097](decisions/0097-ci-dependency-cache-and-cn-mirrors.md)).
- **Native macOS and Windows** runners keep the host user's pub and, on macOS, CocoaPods caches on disk between jobs ([ADR-0099](decisions/0099-native-runner-dependency-cache.md)).

Runners are managed via **[`gh-sr`](https://github.com/an-lee/gh-sr)** (`~/.gh-sr/runners.yml` on the control machine), except where noted. See that repo's docs for `hosts` / `runners` / `container_runner_image` schema.

Shared workflow pieces:

| Path | Purpose |
|------|---------|
| [`.github/actions/setup-flutter`](../.github/actions/setup-flutter) | Install/pin Flutter from the `flutter` entry in [`mise.toml`](../mise.toml). Installs into a persistent, version-keyed directory on the runner's local disk and **skips the download entirely** when that version is already present — no `subosito/flutter-action` cache, and no Actions cache for the SDK itself (it lands in `RUNNER_TOOL_CACHE`, which survives the container per-job reset and persists on the native runners). Reinstalls if the cached tree is missing `bin/flutter` or a working `.git` (required by `flutter --version`). Honors `FLUTTER_STORAGE_BASE_URL` when it does download. |
| [mise](https://mise.jdx.dev) in [ci.yml](../.github/workflows/ci.yml) | `jdx/mise-action` installs the same `mise.toml` pin for app CI. The workflow resolves `mise which flutter` and prepends its `bin` directory so later steps use the pinned Flutter and Dart. The SDK persists under `~/.local/share/mise`. |
| [`.github/actions/setup-android`](../.github/actions/setup-android) | Install Android cmdline-tools + SDK packages with the flaky runner network in mind. The **mirror path runs first**: a missing `sdkmanager` is bootstrapped from the Tencent mirror zip (`sdk_mirror_base_url`, default `https://mirrors.cloud.tencent.com/AndroidSDK/`) and `sdkmanager` downloads go through `SDK_TEST_BASE_URL` — on this pool `dl.google.com` TLS-resets on a direct route. `android-actions/setup-android` (dl.google.com) is demoted to last-resort fallback, and only runs after the mirror path fails, so a proxy that un-blocks Google cannot win by default and burn proxy quota. Installs are retried with backoff and skipped entirely once the requested packages persist on the runner. |
| [`.github/actions/setup-macos-runner-env`](../.github/actions/setup-macos-runner-env) | Homebrew PATH, UTF-8 locale, curl HTTP/1.1, `GIT_CONFIG_COUNT=0` (SwiftPM-safe) |
| [`.github/scripts/apple_spm_hygiene.sh`](../.github/scripts/apple_spm_hygiene.sh) | Host lock + SPM cache clear + retry helpers for Apple CI/release |
| [`.github/scripts/install_apple_platform.sh`](../.github/scripts/install_apple_platform.sh) | Install the iOS platform for the active Xcode over TCP. `mobileassetd` fetches the asset over QUIC, which this host's route cancels after ~30 s, so the download stalls (it retries, but prints no progress, so it looks hung). The script adds a temporary pf rule that blocks outbound UDP/443, runs the download, then removes the rule, the anchor, and restores pf and `/etc/pf.conf` to their prior state — including the "pf disabled" state macOS ships with. Needs sudo; `--dry-run` validates the ruleset without touching anything. A runner whose platform is already installed exits early. |
| [`.github/scripts/ensure_macos_disk_headroom.sh`](../.github/scripts/ensure_macos_disk_headroom.sh) | Reclaim the disk the Apple build needs and refuse to start without it. `prune` mode drops what CI owns (superseded Flutter SDKs in `RUNNER_TOOL_CACHE`, the workspace's previous `build/ios` / `build/macos` DerivedData) and then requires `APPLE_DISK_HEADROOM_GIB` (default 8, twice the build's ~4 GB peak) of free space on the workspace volume; `check` mode only asserts the headroom. Without it a full volume surfaces as the runner's own `No space left on device` IOException while it writes its log pages, which truncates the job log mid-compile. See [ADR-0106](decisions/0106-self-hosted-ci-disk-headroom-and-job-budgets.md). |
| [`.github/scripts/retry_command.sh`](../.github/scripts/retry_command.sh) | Re-run a command with bounded attempts and escalating backoff; `--clean "<command>"` runs a clean-up before every attempt, so a retry of a build command starts from the same tree the first attempt had. The Linux release compile uses it for **command-level** failures — the compile process killed, a flaky configure step — where the step exits non-zero and the job keeps running. It does not cover a runner that loses contact with GitHub: that ends the job, and the remedy is a job re-run ([ADR-0105](decisions/0105-ci-test-sharding-and-host-lane-budget.md)). |
| [`tool/prefetch_flutter_engine_android_libs.sh`](../tool/prefetch_flutter_engine_android_libs.sh) | Prefetch the Flutter engine Android artifacts (`io.flutter:*` — the embedding plus one `libflutter.so` jar per ABI, ~520 MB) into `build/flutter-engine-maven/`, a local Maven repository that `android/build.gradle.kts` lists first, so Gradle resolves them from disk. Gradle downloads them without a retry and the China mirror resets the TLS handshake in bursts, which fails the whole build. The fetch retries, resumes a truncated transfer via `Range`, and falls back to the upstream bucket. See [ADR-0101](decisions/0101-flutter-engine-artifact-prefetch.md). |
| [`tool/prefetch_gradle_distribution.sh`](../tool/prefetch_gradle_distribution.sh) | Fetch the **Gradle wrapper distribution** with retries and verify the archive. The wrapper downloads it with no retry and no integrity check, so one truncated transfer becomes a persistent `ZipException: zip END header not found` that the `~/.gradle/wrapper/dists` cache restore keeps re-serving. The script deletes a corrupt archive left by a cache restore and downloads a valid one. See [ADR-0107](decisions/0107-gradle-wrapper-distribution-prefetch.md). |
| [`.github/scripts/ensure_linux_tooling.sh`](../.github/scripts/ensure_linux_tooling.sh) | Install apt packages only when missing. On the shared gh-sr container pool these are now normally baked into the container image (see below), so this is usually a fast no-op. Jobs that never compile the Linux desktop app (CI analyze/test, Android smoke + release) pass `--skip-wpe` to skip the WPE WebKit prefix from deb.debian.org; the Linux build/release jobs still fetch it (with retries, extracted atomically so a failed fetch cannot leave a half-populated prefix). |
| [`.github/scripts/run_ci_fanout.sh`](../.github/scripts/run_ci_fanout.sh) | Run every CI leg inside the single pool job, in two waves so no two root-package `flutter test` processes ever share `build/unit_test_assets`. Flutter tests use private loopback via Bubblewrap (`bwrap`, with unprivileged user namespaces enabled on the Linux runner). Dependency resolution and native asset prefetch run before entering the private network. |
| [`.github/scripts/run_codegen_leg.sh`](../.github/scripts/run_codegen_leg.sh) | Run the codegen drift check in a throwaway git worktree, so `check_codegen_drift.sh`'s recovery path cannot discard the `.dart_tool/build` cache the test legs' native-asset hook is using. |
| `AZURE_SPEECH_SDK_CACHE` | Build Windows points the `azure_speech` plugin CMake at `RUNNER_TOOL_CACHE\azure-speech-sdk\` so the Speech SDK NuGet package (~28 s download) is fetched once per version instead of every clean build. The CMake download retries and only marks the SDK extracted once its headers exist. |
| [`windows/scripts/fetch_ffmpeg.ps1`](../windows/scripts/fetch_ffmpeg.ps1) | Build Windows fetches FFmpeg into `RUNNER_TOOL_CACHE\ffmpeg-release-essentials\` (persists on the native runner) and copies it into the staged workspace, instead of re-downloading ~100 MB from gyan.dev each run. Downloads retry with backoff. |
| [`tool/prefetch_media_kit_windows_libs.sh`](../tool/prefetch_media_kit_windows_libs.sh) | Stage `media_kit`'s two Windows archives (`mpv-dev-…`.7z and `ANGLE.7z`) where `media_kit_libs_windows_video`'s `CMAKE_BINARY_DIR` expects them. The plugin downloads each with CMake `file(DOWNLOAD)` — no retry, no resume — so one dropped transfer leaves a truncated body, its MD5 check rejects it, and the build fails with `Integrity check failed` naming a 7z path rather than the network. Because the archives are verified in sequence, a bad route costs one failed job per archive (libmpv first, then ANGLE). Both live under `build/`, which the short-workspace stage excludes and recreates every run, so the failure is not self-healing. The script fetches with curl pinned to HTTP/1.1 with retries, `-C -` so a transfer cut near the end resumes instead of restarting, verifies the plugin's pinned MD5 (stripping the backslash GNU `md5sum` adds for a Windows path), caches the verified files under `RUNNER_TOOL_CACHE`, and copies them into `build/windows/x64/`; the plugin then skips its own downloads. Same shape as [ADR-0101](decisions/0101-flutter-engine-artifact-prefetch.md) and [ADR-0107](decisions/0107-gradle-wrapper-distribution-prefetch.md). `build_windows.yml` and `release_windows.sh` run it before the build. |
| [`.github/scripts/ensure_nuget_feed.ps1`](../.github/scripts/ensure_nuget_feed.ps1) | Ensure NuGet.org feed on Windows |

When you bump Flutter in `mise.toml`, the next workflow run downloads that version once per runner/host and reuses it from local disk afterward.

---

## Dependency caching and mirrors

- **Container dependency stores.** `ci`, `build_linux`, and `android_apk_smoke` restore `~/.pub-cache` through `actions/cache/restore` + `actions/cache/save`, with the save skipping an exact key hit. The Android smoke job also caches Gradle's wrapper distribution and module artifacts and saves them after the build so they capture new downloads. The rest of `~/.gradle` is path-keyed script cache that cannot be replayed into a different workspace, so it is not cached.
- **Android downloads.** [`prefetch_flutter_engine_android_libs.sh`](../tool/prefetch_flutter_engine_android_libs.sh) fetches the `io.flutter:*` engine artifacts with retries into `build/flutter-engine-maven/`. Gradle resolves that repository first, and the smoke workflow keys its cache by Flutter version ([ADR-0101](decisions/0101-flutter-engine-artifact-prefetch.md)). [`prefetch_gradle_distribution.sh`](../tool/prefetch_gradle_distribution.sh) checks the wrapper archive before the build.
- **App CI resolves the lockfile source first.** [`pub_get.sh`](../.github/scripts/pub_get.sh) tries offline with `PUB_HOSTED_URL` unset, then online against `pub.dev`, then the configured mirror as a last resort. The mirror can move versions within dependency constraints because its hosted source does not match the committed lockfile. The fallback logs a warning; look for it when local and CI test results disagree ([ADR-0112](decisions/0112-ci-resolves-the-committed-lockfile.md)).
- **Platform smokes and releases.** The platform smoke workflows try the Flutter community pub mirror first and retry with pub.dev on failure. Release workflows leave `PUB_HOSTED_URL` unset; Apple and Windows releases mirror only the Flutter SDK (`FLUTTER_STORAGE_BASE_URL`). Inspect the workflow when debugging a proxy or download issue.

---

## Baking dependencies into the runner instead of installing them per job

Keep toolchains and OS-level prerequisites in `RUNNER_TOOL_CACHE`, the container image, or the native runner's persistent filesystem. Use the [dependency caches](#dependency-caching-and-mirrors) for job-local package stores on the container pool.

- **Linux (shared gh-sr container pool):** gh-sr builds a Docker image for the `runner_mode: container` runners (the `baizhiheizi` block still carries `profile: agentic` in `runners.yml`; since the agentic workflows were retired — [ADR-0113](decisions/0113-retire-agentic-workflows.md) — it serves only the deterministic jobs). `runners.yml`'s `container_runner_image.extra_apt_packages` bakes the Flutter Linux build packages (`clang`, `cmake`, `ninja-build`, `xz-utils`, `zip`, `libgtk-3-dev`, `liblzma-dev`, `libsqlite3-dev`) into that image, on top of the packages already in gh-sr's own core manifest (`curl`, `git`, `jq`, `pkg-config`, `unzip`, …). This survives `gh sr rebuild` / `gh sr update` (which recreate the container and would otherwise wipe anything installed at runtime by `ensure_linux_tooling.sh`).
- **macOS / Windows (native runners):** gh-sr has no generic dependency-baking mechanism for native runners — the runner's own filesystem just persists between jobs as long as it isn't reinstalled from scratch. Install Flutter's OS-level prerequisites once, manually, per the checklists below; the idempotent scripts (`fetch_ffmpeg.ps1`, `ensure_nuget_feed.ps1`, `ensure_inno_setup.ps1`, `ensure_ios_ci_toolchain.sh`) then skip re-installing on every run.
- **Flutter SDK itself (all platforms):** handled at the workflow level — [`.github/actions/setup-flutter`](../.github/actions/setup-flutter) for the deterministic build/release workflows, `jdx/mise-action` for `ci.yml` — see the table above.

---

## Register runners

Runners are registered via `gh-sr` (`gh sr setup && gh sr up`), except where noted below. Labels must match workflow `runs-on`:

| Workflow | Labels | gh-sr runner block |
|----------|--------|---------------------|
| CI (`ci` job, which runs the codegen drift leg inside it), Build Linux, Release Linux | `self-hosted`, `Linux`, `ci` | `baizhiheizi` (org-scoped) |
| Android APK smoke, Release Android | `self-hosted`, `Linux` | `baizhiheizi` (org-scoped) |
| Build Apple, Release Apple | `self-hosted`, `macos` | `baizhiheizi-mac` (org-scoped, shared) |
| Build Windows, Release Windows | `self-hosted`, `windows`, `flutter` | `enjoy-player-win` (repo-scoped, dedicated) |

The required-check jobs **Analyze & test** and **Codegen drift** are GitHub-hosted zero-step aggregates over the `ci` job's outputs (see [Workflows](#workflows)); they take no runner from this table.

The **`macos`** label (GitHub's default for macOS self-hosted runners) is what Apple workflows target. An optional **`flutter`** custom label can be added to runner blocks for stricter routing, but it is **not** required by [`build_apple.yml`](../.github/workflows/build_apple.yml) or [`release_apple.yml`](../.github/workflows/release_apple.yml).

`enjoy-player-win` is a **dedicated, repo-scoped** native Windows runner (introduced to close the gap where no self-hosted Windows runner previously existed — Release Windows used to run on GitHub-hosted `windows-latest`). Unlike the shared Linux/macOS org pools, it only serves `baizhiheizi/enjoy_player`.

---

## Linux runner disconnects

When GitHub reports **The self-hosted runner lost communication with the server** on a push to `main`, [Retry disconnected Linux runner](../.github/workflows/retry_disconnected_runner.yml) requests one rerun of the affected job and its dependent checks in CI, Build Linux, or Android APK smoke. It runs on GitHub-hosted infrastructure, reads the failed job's check annotations without checking out code, and skips superseded commits and runs already retried. A failed command or empty CI aggregate outputs alone do not trigger a retry.

If the second attempt disconnects, check the shared host and its network before using `gh run rerun RUN_ID --failed`. For PRs and releases, recovery remains manual.

## Linux runner checklist

One machine (the shared gh-sr container pool) serves CI, codegen, and Android smoke jobs.

The Flutter build packages below are baked into the gh-sr container image via `container_runner_image.extra_apt_packages` in `runners.yml` — after `gh sr rebuild`, they no longer need manual installation or a per-job `apt-get`. This list is kept here for reference and for any non-gh-sr / native Linux host:

```bash
# Flutter (pin lives in mise.toml; workflows install it themselves —
# setup-flutter action, or mise in ci.yml)
flutter --version
flutter doctor

# Java 17+ on PATH
java -version

# Android SDK (set in runner service env or ~/.profile)
export ANDROID_SDK_ROOT="$HOME/Android/Sdk"   # example path
sdkmanager "platforms;android-35" "build-tools;35.0.0"

# Build deps — baked into the gh-sr container image; CI also runs
# ensure_linux_tooling.sh idempotently as a safety net.
sudo apt-get install -y \
  clang cmake curl git ninja-build pkg-config unzip xz-utils zip \
  libgtk-3-dev liblzma-dev libsqlite3-dev
```

Ensure the runner service inherits `PATH`, `ANDROID_SDK_ROOT`, and `JAVA_HOME`.

---

## macOS runner checklist

See also [apple-release-ci.md](apple-release-ci.md) for signing secrets and release steps.

```bash
flutter --version
xcodebuild -version
pod --version
brew bundle install --file=macos/Brewfile

# One-time after Xcode upgrade (installs CoreSimulator + CLI components; needs admin once):
sudo xcodebuild -runFirstLaunch

# iOS smoke CI also runs this idempotently; pre-warm to avoid multi-GB downloads mid-job:
xcodebuild -downloadPlatform iOS
```

The **Build Apple** workflow runs [`.github/scripts/ensure_ios_ci_toolchain.sh`](../.github/scripts/ensure_ios_ci_toolchain.sh) before iOS compile smoke. If `xcodebuild -runFirstLaunch` fails with *Authorization is required*, run the `sudo` command above on the runner Mac.

The script's destination check rejects an **ineligible** generic device destination. The placeholder id (`dvtdevice-DVTiPhonePlaceholder-iphoneos:placeholder`) also appears in the "Ineligible destinations" list, where it carries an `error:` clause — "iOS 26.5 is not installed" — so matching the id alone proved nothing and the check passed on a runner whose iOS platform was missing. It now requires the placeholder *without* an error, and prints the destination errors it found.

The script requests the platform's **universal** variant first, because that is the one the generic iOS device destination needs; the arm64 variant is only the simulator runtime. Asking for arm64 alone reported "already present" on a runner that had no device platform at all, and the build then failed much later with "No Xcode build settings have been found". Each request is bounded by `IOS_PLATFORM_TIMEOUT_S` (default 240 s) and retried, because `xcodebuild -downloadPlatform` prints nothing while `mobileassetd` fetches the asset — a download that is progressing looks exactly like one that has hung. The per-attempt timeout is sized against the **job** budget: two variants × three attempts is ~25 min, inside the Apple job's 45 minutes, so the destination check always gets to run. See [ADR-0108](decisions/0108-ios-platform-toolchain-device-variant.md).

If a download genuinely stalls, [`install_apple_platform.sh`](../.github/scripts/install_apple_platform.sh) forces it over TCP and restores the firewall afterwards. Three pf details make it safe and effective: pf is **last-match-wins**, so the block has to be the *last* rule (a trailing `pass out all` would override it and UDP/443 would keep flowing); the running ruleset has to reference the anchor, so the script reloads `/etc/pf.conf` after adding it and asserts with `pfctl -a … -sr` that the block is live before the download starts; and the cleanup restores the configuration **only when a backup was actually taken** — `mktemp` creates the backup file empty, so restoring it unconditionally would replace the host's `pf.conf` with an empty file on the common "already installed → exit early" path.

Runner user must access Keychain certs when using `APPLE_USE_RUNNER_KEYCHAIN=true`. A **locked** login keychain still lists its certificates, so `security find-identity` succeeds and the failure only appears later, as `codesign: errSecInternalComponent` — an error that names neither the keychain nor the lock. The Apple jobs now report that case explicitly; the fix is `security unlock-keychain` on the runner Mac (the keychain re-locks on logout, so a runner that reboots needs it again).

---

## Windows runner checklist

`gh-sr` has no automated dependency-baking for native Windows runners (that's Linux/container-image only — see above), so the following is a **one-time manual setup** on the host before `gh sr setup enjoy-player-win`:

- **Visual Studio Build Tools** with the **"Desktop development with C++"** workload (required by `flutter build windows`), **plus the "C++ ATL for latest v143 build tools" component** — `flutter_secure_storage_windows` compiles `<atlstr.h>`, which ships only with ATL. ATL can silently disappear when Build Tools updates or the host is re-provisioned; both Windows workflows run `ensure_vs_cpp_atl.ps1` to detect this and self-heal (needs an elevated runner service; otherwise install the component manually via the VS Installer).
- **Git** on `PATH`
- **NuGet CLI** on `PATH` (WebView2 / `azure_speech` restore) — `ensure_nuget_feed.ps1` only configures the feed, it does not install `nuget` itself
- **Chocolatey** — `ensure_inno_setup.ps1` falls back to `choco install innosetup` when Inno Setup isn't already present
- **OpenSSH Server**, only if `gh-sr` will reach this host over SSH (not needed when the host's `addr: local`, as with `z13`)

Once those are in place:

```powershell
flutter --version
flutter doctor
nuget help   # NuGet CLI on PATH for azure_speech / WebView2
iscc /?      # Inno Setup, or let ensure_inno_setup.ps1 install it via choco
```

Windows workflows run `windows/scripts/fetch_ffmpeg.ps1`, `ensure_nuget_feed.ps1`, and (for releases) `ensure_inno_setup.ps1` automatically — all idempotent, so after the first run they no-op. For local builds see [packaging.md](packaging.md).

---

## Workflows

| Workflow | Runner | Trigger | Notes |
|----------|--------|---------|-------|
| [ci.yml](../.github/workflows/ci.yml) | GitHub-hosted checks + self-hosted Linux | Every PR, relevant pushes to `main`, manual | One pooled job for relevant changes: fast gates, app suite, isolated codegen drift, path-package tests, DST case. Coverage on push/manual only. |
| [android_apk_smoke.yml](../.github/workflows/android_apk_smoke.yml) | Linux | PR touching `packages/`, `android/`, pubspec; push also on `lib/`; + manual | APK + AAB compile smoke |
| [build_linux.yml](../.github/workflows/build_linux.yml) | Linux | PR touching `packages/`, `linux/`, pubspec or CI setup; push also on `lib/`; + manual | Linux desktop build smoke (debug + release) |
| [build_windows.yml](../.github/workflows/build_windows.yml) | self-hosted Windows | PR touching `packages/`, `windows/`, pubspec; push also on `lib/`; + manual | debug + release smoke |
| [build_apple.yml](../.github/workflows/build_apple.yml) | macOS | PR touching `packages/`, `ios/`, `macos/`, pubspec; push also on `lib/`; + manual | iOS + macOS compile smoke |
| [release_apple.yml](../.github/workflows/release_apple.yml) | macOS | `push: tags: "v*.*.*"` + manual (`workflow_dispatch`) | signed IPA, TestFlight, notarized macOS |
| [release_android.yml](../.github/workflows/release_android.yml) | Linux | `push: tags: "v*.*.*"` + manual (`workflow_dispatch`) | signed AAB/APK for Play / sideload |
| [release_windows.yml](../.github/workflows/release_windows.yml) | self-hosted Windows (`enjoy-player-win`) | `push: tags: "v*.*.*"` + manual (`workflow_dispatch`) | release build + Inno Setup installer |
| [release_linux.yml](../.github/workflows/release_linux.yml) | Linux (`[self-hosted, Linux, ci]`) | `push: tags: "v*.*.*"` + manual (`workflow_dispatch`) | Linux AppImage build + publish |
| [release_publish.yml](../.github/workflows/release_publish.yml) | GitHub-hosted `ubuntu-latest` | manual only (`workflow_dispatch`) | updates / finalizes the GitHub Release notes (drafts → published) |
| [specs_drift.yml](../.github/workflows/specs_drift.yml) | GitHub-hosted `ubuntu-slim` | PRs and `main` pushes touching `openspec/`, manual | Reports CLI status for active OpenSpec changes, when present. |

Each build/smoke workflow owns its `paths` filters for PRs and pushes. Use `workflow_dispatch` to build a branch without a matching path change. See the [packaging runbook](packaging.md#github-actions) for release tag triggers and publishing controls.

**PR vs push scope.** The platform builds (Linux, Windows, Apple, Android) use a narrower `pull_request` path list than `push`: on a PR they run only when native, dependency or build-tooling inputs change (`linux/`, `windows/`, `ios/`, `macos/`, `android/`, `packages/`, pubspec, mise, their scripts/workflow). Dart-only (`lib/**`) PRs are covered by CI (analyze + tests) and get the platform builds on the push to `main`. To build a PR branch on demand: `gh workflow run build_windows.yml --ref <branch>`.

**Required checks.** `changes` lists the PR's files on GitHub-hosted `ubuntu-slim`. If none match, the pooled `ci` job is skipped; an API error runs the job. The GitHub-hosted **Analyze & test** and **Codegen drift** jobs report the appropriate verdicts from `changes` and `ci`. They still report on docs-only PRs, and a codegen-only failure goes red on Codegen drift independently of Analyze & test ([ADR-0111](decisions/0111-single-slot-ci-fan-out.md)).

The `ci` job resolves dependencies in both the app root and `packages/forced_alignment` before running `flutter analyze --no-pub`. Pub does not load a path dependency's dev dependencies from the app root; the forced-alignment test suite needs its own package config to resolve the legacy MFCC reference implementation on a clean runner.

**The relevance filter mirrors the push filter.** `ci.yml` declares a `PATTERN` (the regex the `changes` job matches the PR's file list against) next to a `paths:` filter (the paths that trigger the workflow on a push). The two lists describe the same set of paths, so a pull request touching only a path in the `paths:` filter still runs its checks. `test/ci_workflow_path_filters_test.dart` pins that invariant: every `paths:` entry must be matched by the workflow's `PATTERN`, every literal entry must still exist, and a workflow that declares a `PATTERN` but yields no parsable `paths:` entries fails rather than silently stop guarding.

**Approval gate.** PRs from outside the org (`github-actions[bot]` PRs, Copilot, contributors — `author_association` not `OWNER`/`MEMBER`) resolve the `ci` job's `environment` to the protected [`ci-approval`](https://github.com/baizhiheizi/enjoy_player/settings/environments), so the run sits in **Waiting** until the required reviewer approves it (**Approve and run**). The `changes` job runs in front of it on `ubuntu-slim` and never on the pool, so a PR with nothing relevant changed skips `ci` entirely and never asks for an approval — otherwise a README-only bot PR would sit in Waiting for a reviewer with nothing to approve. Org-member PRs (and agents acting with a member's token), `push` and `workflow_dispatch` resolve to the unprotected `ci-direct` and run immediately. Note this is an org-owned repo, so members report `MEMBER`, not `OWNER`. Reviewers for `ci-approval` are managed under **Settings → Environments → ci-approval**.

## Runner capacity: disk headroom and job budgets

The Apple runner is a **native** runner on a single 228 GiB volume shared with this checkout, the pub cache and the local developer toolchain. The macOS universal (x86_64 + arm64) Release build's DerivedData tree is ~4 GB, and the native runner's workspace and `RUNNER_TOOL_CACHE` persist between jobs — so the volume fills up if nothing reclaims it. It did on 2026-11-24: the macOS smoke job died 8 minutes into the Release compile with the runner's own `System.IO.IOException: No space left on device`, thrown while the runner wrote its own log pages, which truncated the job log mid-`CompileC` with no error line at all.

[ADR-0106](decisions/0106-self-hosted-ci-disk-headroom-and-job-budgets.md) turns that into a policy:

- **Claim the disk before the build.** `ensure_macos_disk_headroom.sh prune` runs at the start of both Apple smoke jobs and in the Apple release job. It removes only what CI owns — the superseded Flutter SDKs in `RUNNER_TOOL_CACHE` (the pinned version always survives) and the workspace's previous `build/ios` / `build/macos` DerivedData — and then requires `APPLE_DISK_HEADROOM_GIB` (default 8 GiB, twice the build's ~4 GB peak) of free space on the workspace volume. A volume that cannot hold the build fails with an `::error::` naming the numbers, before the compile starts.
- **Re-check before the Release build** (`check` mode, no deletion), because the Debug build's DerivedData is still on disk when the Release build starts.
- **Bound every self-hosted job.** The platform builds get 45 minutes (`build_apple.yml`'s two jobs, `build_linux.yml`, `build_windows.yml`); the release builds get 180 minutes for `release_apple.yml` (the heaviest compile on the pool — universal Release, notarization, TestFlight) and 120 for the other three. Self-hosted jobs have no default timeout, so a wedged build could otherwise hold a runner indefinitely.
- **Retry the Linux release compile.** `retry_command.sh` gives the expensive compile three attempts with escalating backoff. It covers **command-level** failures (the compile process killed, a flaky configure step) where the step exits non-zero and the job keeps running. A runner that *loses contact with GitHub* ends the job at the runner level — the step never runs again, and the remedy there is a job re-run, which is what [ADR-0105](decisions/0105-ci-test-sharding-and-host-lane-budget.md) prescribes. Each attempt starts from a **clean release tree**: a build that dies half-way leaves its CMake tree half-configured, and retrying against that tree fails differently and worse than the first attempt did.
- **Never sign with a locked keychain.** A locked login keychain still lists its certificates, so `security find-identity` succeeds and `codesign` fails later with `errSecInternalComponent` — a Security framework error that names neither the keychain nor the lock. `setup_apple_signing.sh` (release) and `packages/forced_alignment/native/bundle_into_app.sh` (local macOS builds) now report the actual cause. Unlocking stays a machine-state operation: `security unlock-keychain`.

## The CI lane budget (one slot, legs fanned out inside it)

Both `ci`-labelled Linux runners live on **one host** (x1, 24 cores / 60 GiB), so any two jobs running at once see each other no matter which runner they landed on. Measured 2026-11-13: a solo `flutter test` at the then-default 12 tester processes finished the app suite in **13.1 minutes**; two overlapping PR runs put 24 testers plus two kernel compilers on the host, drove it into swap and doubled the suite to **28.5 minutes** — with two Drift-backed tests failing on timing inside their 5-minute budgets.

[ADR-0105](decisions/0105-ci-test-sharding-and-host-lane-budget.md) turned that into a workflow property by capping every test leg and splitting the suite 4 ways by **explicit disjoint file lists** — `flutter test`'s own `--total-shards` slices by case inside every file and would still compile the whole suite per shard. [ADR-0111](decisions/0111-single-slot-ci-fan-out.md) keeps the cap and drops the split: the pool is shared with other projects, so a **runner slot** is the scarce resource, and a PR run was spending seven of them (~83 slot-minutes, seven checkouts, seven pub-cache restores, seven `pub get`) for a 65.7-minute median wall clock against ~25 minutes of work.

The budget belongs to the **host**, not to the job count — what collapsed the host in 2026-11-13 was 24 tester processes, not four jobs. So one `ci` job now holds a single slot and runs its legs as background processes ([`run_ci_fanout.sh`](../.github/scripts/run_ci_fanout.sh)) in **two waves**:

- **wave 1** — the whole app suite as **one** `flutter test` process at `CI_TEST_LANES` (default 8), plus the codegen drift check in its own worktree
- **wave 2** — the path-package suites and the DST calendar-label case, after wave 1 has finished

The waves exist because two root-package `flutter test` processes writing `build/unit_test_assets` can disagree about the shader backend. Run 48014315094 lost **62 tests** to `Asset 'packages/material_ui/shaders/ink_sparkle.frag' does not contain appropriate runtime stage data for current backend (SkSL). Found stages: Vulkan` — with zero occurrences when the shards ran in separate workspaces, and no reproduction when four processes shared one workspace locally. One process over the whole suite compiles it once and needs no file partition at all, so `split_test_shards.sh` and `merge_shard_lcov.sh` are gone along with the coverage artifact round trip.

`CI_TEST_LANES` is the true peak because no two root-package test processes overlap. Every leg runs under `CI_NICE_LEVEL` so a CI run cannot starve another project's job on the same host, and under `CI_LEG_TIMEOUT` — the script defaults to 75m, the workflow sets 100m — so a leg stuck in `pub get`, in the frontend server or in a blocked isolate cannot run to the 120-minute job timeout and take every other leg's result with it. The bound is sized against the worst leg measured so far, the uninstrumented pull-request run of `63bf244a` at 73m36s; the instrumented push runs on `main` came in at 38m09s and 57m15s.

Keep the `--concurrency` caps, `CI_TEST_LANES` at or below 12, and one `ci` job per workflow on the pool. [`ci_workflow_lane_budget_test.dart`](../test/ci_workflow_lane_budget_test.dart) checks the budget and job layout. To add capacity, add a second host in `runners.yml` rather than more runners on the saturated host.

## DST-aware tests

The container pool's zone is not pinned anywhere in the CI setup, and a zone that observes no daylight saving (UTC is the common case) would make such a test skip itself. The `dst` leg of [`run_ci_fanout.sh`](../.github/scripts/run_ci_fanout.sh) runs the file under an explicit DST zone:

```bash
TZ=America/New_York REQUIRE_DST_TIMEZONE=1 \
  flutter test test/core/presentation/relative_day_label_test.dart --no-pub
```

The Dart VM reads `TZ` once at process start, so the zone has to be set on the process rather than inside the test. The test skips itself when the local zone has no DST transition; `REQUIRE_DST_TIMEZONE=1` turns that skip into a failure, so a runner whose zone never took effect (missing tzdata) fails loudly instead of silently dropping the case. The `ci` job carries the sqlite3 prefetch the legs need — every root-package `flutter test` builds `package:sqlite3`'s native asset, and without the prefetch its no-retry download is a random red.

The relative-day label is the current case: it counts **calendar days**, and the 23-hour day a spring-forward transition creates is what breaks a count made between two local midnights. See [library.md](features/library.md#relative-day-label).
