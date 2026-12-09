# Self-hosted CI runners

All GitHub Actions workflows in this repo run on **self-hosted** runners, in two groups — the one exception being [release_publish.yml](../.github/workflows/release_publish.yml), which finalizes GitHub Release drafts from GitHub-hosted `ubuntu-latest`. The Linux jobs run in the gh-sr **container** pool; there dependency caches go through **`actions/cache`** — served by the LAN **`gh-sr-cache`** server rather than GitHub's storage, so restores cost no proxy bytes (see [ADR-0097](decisions/0097-ci-dependency-cache-and-cn-mirrors.md)). The macOS and Windows jobs run on **native** runners, whose filesystem persists between jobs; their dependency caches live on local disk and they use no `actions/cache` at all (see [ADR-0099](decisions/0099-native-runner-dependency-cache.md)). Build outputs are **not** uploaded as cache; release binaries go to **dl.enjoy.bot** (S3/R2) when publish is enabled, or remain on the runner workspace until the job ends.

The earlier rule — *never* use `actions/cache`, because dependencies persist on the runner's disk between jobs — is correct for exactly one of those groups. Gh-sr **container** jobs get their inner environment reset to a pristine state before every run (only the image cache survives), so `~/.pub-cache`, `~/.gradle` and the CocoaPods stores do **not** persist and must be restored with `actions/cache`; only installs under `RUNNER_TOOL_CACHE` / `~/.local/share/mise` survive. **Native** jobs (macOS, Windows) run directly as the host user with no reset, so `$HOME` / `%USERPROFILE%` does persist: `~/.pub-cache`, `~/.cocoapods`, `~/Library/Caches/CocoaPods` and `%LOCALAPPDATA%\Pub\Cache` carry over between jobs, and their workflows deliberately cache nothing (a GitHub-cache restore round-trip through the WAN proxy cost more in time and traffic than the disk read it replaced).

Runners are managed via **[`gh-sr`](https://github.com/an-lee/gh-sr)** (`~/.gh-sr/runners.yml` on the control machine), except where noted. See that repo's docs for `hosts` / `runners` / `container_runner_image` schema.

Shared workflow pieces:

| Path | Purpose |
|------|---------|
| [`.github/actions/setup-flutter`](../.github/actions/setup-flutter) | Install/pin Flutter from the `flutter` entry in [`mise.toml`](../mise.toml). Installs into a persistent, version-keyed directory on the runner's local disk and **skips the download entirely** when that version is already present — no `subosito/flutter-action` cache, and no Actions cache for the SDK itself (it lands in `RUNNER_TOOL_CACHE`, which survives the container per-job reset and persists on the native runners). Reinstalls if the cached tree is missing `bin/flutter` or a working `.git` (required by `flutter --version`). Honors `FLUTTER_STORAGE_BASE_URL` when it does download. |
| [mise](https://mise.jdx.dev) in [ci.yml](../.github/workflows/ci.yml) | Pilot: [ci.yml](../.github/workflows/ci.yml) installs the same mise.toml pin via `jdx/mise-action` instead of `setup-flutter`. Installs persist under `~/.local/share/mise` on the runner. The **agentic workflows** (`repo-assist` and friends) also install Flutter through `jdx/mise-action` now — see *Agentic workflows* below. If the pilot proves out, the remaining deterministic workflows migrate off `setup-flutter`. |
| [`.github/actions/setup-android`](../.github/actions/setup-android) | Install Android cmdline-tools + SDK packages with the flaky runner network in mind. The **mirror path runs first**: a missing `sdkmanager` is bootstrapped from the Tencent mirror zip (`sdk_mirror_base_url`, default `https://mirrors.cloud.tencent.com/AndroidSDK/`) and `sdkmanager` downloads go through `SDK_TEST_BASE_URL` — on this pool `dl.google.com` TLS-resets on a direct route. `android-actions/setup-android` (dl.google.com) is demoted to last-resort fallback, and only runs after the mirror path fails, so a proxy that un-blocks Google cannot win by default and burn proxy quota. Installs are retried with backoff and skipped entirely once the requested packages persist on the runner. |
| [`.github/actions/setup-macos-runner-env`](../.github/actions/setup-macos-runner-env) | Homebrew PATH, UTF-8 locale, curl HTTP/1.1, `GIT_CONFIG_COUNT=0` (SwiftPM-safe) |
| [`.github/scripts/apple_spm_hygiene.sh`](../.github/scripts/apple_spm_hygiene.sh) | Host lock + SPM cache clear + retry helpers for Apple CI/release |
| [`.github/scripts/install_apple_platform.sh`](../.github/scripts/install_apple_platform.sh) | Install the iOS platform for the active Xcode over TCP. `mobileassetd` fetches the asset over QUIC, which this host's route cancels after ~30 s, so the download stalls (it retries, but prints no progress, so it looks hung). The script adds a temporary pf rule that blocks outbound UDP/443, runs the download, then removes the rule, the anchor, and restores pf and `/etc/pf.conf` to their prior state — including the "pf disabled" state macOS ships with. Needs sudo; `--dry-run` validates the ruleset without touching anything. A runner whose platform is already installed exits early. |
| [`.github/scripts/ensure_macos_disk_headroom.sh`](../.github/scripts/ensure_macos_disk_headroom.sh) | Reclaim the disk the Apple build needs and refuse to start without it. `prune` mode drops what CI owns (superseded Flutter SDKs in `RUNNER_TOOL_CACHE`, the workspace's previous `build/ios` / `build/macos` DerivedData) and then requires `APPLE_DISK_HEADROOM_GIB` (default 8, twice the build's ~4 GB peak) of free space on the workspace volume; `check` mode only asserts the headroom. Without it a full volume surfaces as the runner's own `No space left on device` IOException while it writes its log pages, which truncates the job log mid-compile. See [ADR-0106](decisions/0106-self-hosted-ci-disk-headroom-and-job-budgets.md). |
| [`.github/scripts/retry_command.sh`](../.github/scripts/retry_command.sh) | Re-run a command with bounded attempts and escalating backoff; `--clean "<command>"` runs a clean-up before every attempt, so a retry of a build command starts from the same tree the first attempt had. The Linux release compile uses it for **command-level** failures — the compile process killed, a flaky configure step — where the step exits non-zero and the job keeps running. It does not cover a runner that loses contact with GitHub: that ends the job, and the remedy is a job re-run ([ADR-0105](decisions/0105-ci-test-sharding-and-host-lane-budget.md)). |
| [`tool/prefetch_flutter_engine_android_libs.sh`](../tool/prefetch_flutter_engine_android_libs.sh) | Prefetch the Flutter engine Android artifacts (`io.flutter:*` — the embedding plus one `libflutter.so` jar per ABI, ~520 MB) into `build/flutter-engine-maven/`, a local Maven repository that `android/build.gradle.kts` lists first, so Gradle resolves them from disk. Gradle downloads them without a retry and the China mirror resets the TLS handshake in bursts, which fails the whole build. The fetch retries, resumes a truncated transfer via `Range`, and falls back to the upstream bucket. See [ADR-0101](decisions/0101-flutter-engine-artifact-prefetch.md). |
| [`tool/prefetch_gradle_distribution.sh`](../tool/prefetch_gradle_distribution.sh) | Fetch the **Gradle wrapper distribution** with retries and verify the archive. The wrapper downloads it with no retry and no integrity check, so one truncated transfer becomes a persistent `ZipException: zip END header not found` that the `~/.gradle/wrapper/dists` cache restore keeps re-serving. The script deletes a corrupt archive left by a cache restore and downloads a valid one. See [ADR-0107](decisions/0107-gradle-wrapper-distribution-prefetch.md). |
| [`.github/scripts/ensure_linux_tooling.sh`](../.github/scripts/ensure_linux_tooling.sh) | Install apt packages only when missing. On the shared gh-sr agentic pool these are now normally baked into the container image (see below), so this is usually a fast no-op. Jobs that never compile the Linux desktop app (CI analyze/test, Android smoke + release) pass `--skip-wpe` to skip the WPE WebKit prefix from deb.debian.org; the Linux build/release jobs still fetch it (with retries, extracted atomically so a failed fetch cannot leave a half-populated prefix). |
| [`.github/scripts/run_ci_fanout.sh`](../.github/scripts/run_ci_fanout.sh) | Run every CI leg inside the single pool job, in two waves so no two root-package `flutter test` processes ever share `build/unit_test_assets`. |
| [`.github/scripts/run_codegen_leg.sh`](../.github/scripts/run_codegen_leg.sh) | Run the codegen drift check in a throwaway git worktree, so `check_codegen_drift.sh`'s recovery path cannot discard the `.dart_tool/build` cache the test legs' native-asset hook is using. |
| `AZURE_SPEECH_SDK_CACHE` | Build Windows points the `azure_speech` plugin CMake at `RUNNER_TOOL_CACHE\azure-speech-sdk\` so the Speech SDK NuGet package (~28 s download) is fetched once per version instead of every clean build. The CMake download retries and only marks the SDK extracted once its headers exist. |
| [`windows/scripts/fetch_ffmpeg.ps1`](../windows/scripts/fetch_ffmpeg.ps1) | Build Windows fetches FFmpeg into `RUNNER_TOOL_CACHE\ffmpeg-release-essentials\` (persists on the native runner) and copies it into the staged workspace, instead of re-downloading ~100 MB from gyan.dev each run. Downloads retry with backoff. |
| [`.github/scripts/ensure_nuget_feed.ps1`](../.github/scripts/ensure_nuget_feed.ps1) | Ensure NuGet.org feed on Windows |
| [`.github/workflows/shared/`](../.github/workflows/shared/) + each workflow's own `pre-agent` steps | The shared step files (`engine-*.md`, `formatting.md`, `github-app.md`, `mcp.md`, `reporting.md`) carry the per-engine setup. The **Flutter pre-agent setup now lives in each agentic workflow's own `.md`** (e.g. `repo-assist.md`): `ensure_linux_tooling.sh` → `jdx/mise-action` (installs the `mise.toml` pin) → `flutter --version` → `flutter pub get`. There is no `shared/runtime.md` any more. |

When you bump Flutter in `mise.toml`, the next workflow run downloads that version once per runner/host and reuses it from local disk afterward.

---

## Dependency caching and mirrors

The pool sits behind a per-GB proxy (~55 GB/day of WAN traffic measured). Three mechanisms keep dependency downloads off it — see [ADR-0097](decisions/0097-ci-dependency-cache-and-cn-mirrors.md) for the reasoning:

1. **`actions/cache` for dependency stores — container pool only.** Restore is served from the LAN `gh-sr-cache` server: zero proxy bytes. The three container-pool workflows (`ci`, `build_linux`, `android_apk_smoke`) cache `~/.pub-cache`; `android_apk_smoke` also caches `~/.gradle/wrapper/dists` + `~/.gradle/caches/modules-2`. The native `build_apple` and `build_windows` jobs cache nothing: their pub and CocoaPods stores already persist on the runner disk ([ADR-0099](decisions/0099-native-runner-dependency-cache.md)).

   Caching is split into `actions/cache/restore` + `actions/cache/save` with the save guarded on `cache-hit != 'true'`, so an exact hit never re-uploads ~1.3 GB. Adding a cache means adding **both** steps. The saves run **at the end of the job**, after `flutter pub get` and the Gradle build: a save placed before the build captures only the restored snapshot, so everything the build had just downloaded is discarded and re-fetched on every run. Each save targets the *primary* key — an exact hit skips it, and a prefix restore writes the primary key so the next run hits exactly. The Gradle key also carries the **Flutter version**, because the engine's dependency set follows it: without that dimension a Flutter bump would leave the key unchanged, the save would stay skipped, and the artifacts the build fetched would be re-fetched on every run.

   Two deliberate exclusions:

   - **Not all of `~/.gradle`.** On this project that tree is ~6.1 GB, of which `caches/9.1.0` is ~3.8 GB of path-keyed, per-version script caches that are rebuilt every time and are unsafe to replay onto a different workspace path. Only the downloaded distribution and module artifacts are cached.
   - **Not `~/.android/build-cache`.** `android/gradle.properties` does not enable `buildCache`, so there is nothing to restore. Revisit only if that flag is turned on.

3. **The Flutter engine artifacts are prefetched, not resolved by Gradle.** Gradle downloads the `io.flutter:*` engine artifacts without a retry, and the China mirror resets the TLS handshake often enough to fail a 30-minute build — and because the cache saves ran before the build, they were re-fetched on every run. [`tool/prefetch_flutter_engine_android_libs.sh`](../tool/prefetch_flutter_engine_android_libs.sh) fetches them with curl — retries, `Range` resume, speed limit — into `build/flutter-engine-maven/`, and `android/build.gradle.kts` lists that directory first so Gradle resolves `io.flutter:*` from disk. The prefetched directory gets its own `flutter-engine-<os>-<flutter-version>` cache entry, so the ~520 MB is fetched once per Flutter version rather than once per run. See [ADR-0101](decisions/0101-flutter-engine-artifact-prefetch.md).

2. **China mirrors for cold dependency/SDK fetches.** `PUB_HOSTED_URL` (`https://pub.flutter-io.cn`) and `FLUTTER_STORAGE_BASE_URL` (`https://storage.flutter-io.cn`) are set as workflow-level `env:` on the six build/CI workflows, and `FLUTTER_STORAGE_BASE_URL` alone on the Apple/Windows release workflows; they are routed DIRECT by the local OpenClash rules, so a cold run (cache miss on the container pool, wiped store or new Flutter SDK on a native runner) does not fall back to paying the proxy for pub.dev or `storage.googleapis.com`. `.github/actions/setup-flutter` honors `FLUTTER_STORAGE_BASE_URL` when it has to install an SDK, defaulting to the upstream bucket when unset.

   Every build/CI job retries `flutter pub get` with pub.dev when the mirror fails, and uses pub.dev for the rest of that job. This covers mirror metadata that points to a missing or corrupt archive; pub still verifies package hashes. The mirror's `dartlang-pub-public-packages` archive path can lag behind the metadata it advertises, which surfaces as a `wrong content-hash` failure on the versions a dependency bump just moved to.

   `PUB_HOSTED_URL` changes pub's default hosted source, and a lockfile whose descriptions name `pub.dev` no longer matches it — so `flutter pub get` re-resolves and versions move within their constraints. That is why [`.github/scripts/pub_get.sh`](../.github/scripts/pub_get.sh) resolves **offline first with `PUB_HOSTED_URL` unset**: the cache key is `pub-<os>-<hash(pubspec.lock)>`, so a hit already holds the locked versions and resolving against the lock's own source leaves it byte-identical. A miss falls back to the mirror with an `::warning::` that the lock was not honoured, then to `pub.dev`. Measured on run 48188323092 before the fix: `Changed 237 dependencies!`, `material_ui` 1.11.1 → 1.13.0, and a widget test that passed on every local run failed on four consecutive CI runs — see [ADR-0112](decisions/0112-ci-resolves-the-committed-lockfile.md). The release workflows deliberately leave `PUB_HOSTED_URL` unset so a tag builds exactly the versions pinned in its commit, and only mirror the Flutter SDK download (`FLUTTER_STORAGE_BASE_URL`).

   `pubspec.lock` pins every hosted package by `sha256`, so a mirror that served different bytes fails the hash check instead of installing something else — dependency integrity does not weaken by fetching through a mirror.

**Not yet covered:** the agentic workflows (their gh-aw firewall allow-lists, compiled into the `.lock.yml` files) still resolve from pub.dev directly. Moving them to the mirrors means editing the allow-lists and recompiling the `.lock.yml` files.

---

## Baking dependencies into the runner instead of installing them per job

This applies to **toolchains and OS-level prerequisites**, which land in `RUNNER_TOOL_CACHE` or the container image and therefore survive the per-job environment reset (container) or simply persist on the native runner's disk (macOS, Windows). On the container pool, package-level dependencies (`~/.pub-cache`, `~/.gradle`, CocoaPods) do **not** survive that reset and are handled by `actions/cache` instead; on the native runners they persist on disk and need no cache at all — see *Dependency caching and mirrors* above.

- **Linux (shared gh-sr agentic pool):** gh-sr builds a Docker image for `runner_mode: container` / `profile: agentic` runners. `runners.yml`'s `container_runner_image.extra_apt_packages` bakes the Flutter Linux build packages (`clang`, `cmake`, `ninja-build`, `xz-utils`, `zip`, `libgtk-3-dev`, `liblzma-dev`, `libsqlite3-dev`) into that image, on top of the packages already in gh-sr's own core manifest (`curl`, `git`, `jq`, `pkg-config`, `unzip`, …). This survives `gh sr rebuild` / `gh sr update` (which recreate the container and would otherwise wipe anything installed at runtime by `ensure_linux_tooling.sh`).
- **macOS / Windows (native runners):** gh-sr has no generic dependency-baking mechanism for native runners — the runner's own filesystem just persists between jobs as long as it isn't reinstalled from scratch. Install Flutter's OS-level prerequisites once, manually, per the checklists below; the idempotent scripts (`fetch_ffmpeg.ps1`, `ensure_nuget_feed.ps1`, `ensure_inno_setup.ps1`, `ensure_ios_ci_toolchain.sh`) then skip re-installing on every run.
- **Flutter SDK itself (all platforms):** handled at the workflow level — [`.github/actions/setup-flutter`](../.github/actions/setup-flutter) for the deterministic build/release workflows, `jdx/mise-action` for `ci.yml` and the agentic workflows — see the table above.

---

## Agentic workflows (gh-aw)

GitHub **Agentic Workflows** (`gh-aw`) run on a Linux self-hosted runner with labels **`self-hosted`**, **`linux`**, and **`agentic`**. The same physical machine may also carry the **`Linux`** label used by deterministic CI — that is fine; both share the Flutter pin in [`mise.toml`](../mise.toml).

Each agentic job runs pre-agent steps declared in the workflow's own
`.md` (for example [`repo-assist.md`](../.github/workflows/repo-assist.md))
before the AI engine starts:

1. `ensure_linux_tooling.sh` (apt packages, idempotent)
2. `jdx/mise-action` — installs the Flutter version pinned in [`mise.toml`](../mise.toml)
3. `flutter --version` (probe)
4. `flutter pub get`

**Scope:** AWF requires Linux. Agents can run `flutter analyze`, `flutter test`, and `dart format` here — not iOS/macOS/Windows builds or signed Android releases.

**Network:** the compiled agentic workflow adds the gh-aw `dart` ecosystem (`pub.dev`, Flutter storage) to the firewall allowlist.

**Compile:** After editing workflow `.md` files, run `gh aw compile --validate` and commit the generated `.lock.yml` files.

**Update:** `gh aw update` pulls the upstream prompts and re-pins the referenced actions and container digests. The upstream sources, the update procedure, and the safe-update gate (secrets / actions / redirects / memory validation scripts) are documented in [features/agentic-workflows.md](features/agentic-workflows.md).

Agentic workflow sources: `grumpy-reviewer`, `repo-assist`, `repo-status`, `weekly-repo-map`, `weekly-research`, `perf-improver`, `duplicate-code-detector`, `large-file-simplifier`. The compiled [`agentic_commands.yml`](../.github/workflows/agentic_commands.yml) is the issue-comment slash-command front for all of them (generated by gh-aw, `on: issues`). (The earlier `test-improver` / `issue-triage` / `update-docs` / `agentic-wiki-writer` sources were removed in the 2026-07–09 cleanups.)

**Runner labels.** The sources above declare `runs-on: [self-hosted, linux, agentic]` in their frontmatter. All eight also declare a `runs-on-slim: [self-hosted, linux, slim]` variant, and the compiled `agentic_commands.yml` routes to the **`slim`** label — the lighter gh-sr runner blocks that carry it (see `runners.yml` in the gh-sr repo). The `agentic` and `slim` pools may be different-sized hosts in the same pool family; both share the Flutter pin in `mise.toml`.

---

## Register runners

Runners are registered via `gh-sr` (`gh sr setup && gh sr up`), except where noted below. Labels must match workflow `runs-on`:

| Workflow | Labels | gh-sr runner block |
|----------|--------|---------------------|
| CI, Codegen drift, Android APK smoke, Release Android | `self-hosted`, `Linux` | `baizhiheizi` (org-scoped, `profile: agentic`, shared with gh-aw) |
| gh-aw agentic workflows (grumpy-reviewer, repo-assist, …) | `self-hosted`, `linux`, `agentic` | `baizhiheizi` (same pool as above) |
| Build Apple, Release Apple | `self-hosted`, `macos` | `baizhiheizi-mac` (org-scoped, shared) |
| Build Windows, Release Windows | `self-hosted`, `windows`, `flutter` | `enjoy-player-win` (repo-scoped, dedicated) |

The **`macos`** label (GitHub's default for macOS self-hosted runners) is what Apple workflows target. An optional **`flutter`** custom label can be added to runner blocks for stricter routing, but it is **not** required by [`build_apple.yml`](../.github/workflows/build_apple.yml) or [`release_apple.yml`](../.github/workflows/release_apple.yml).

`enjoy-player-win` is a **dedicated, repo-scoped** native Windows runner (introduced to close the gap where no self-hosted Windows runner previously existed — Release Windows used to run on GitHub-hosted `windows-latest`). Unlike the shared Linux/macOS org pools, it only serves `baizhiheizi/enjoy_player`.

---

## Linux runner checklist

One machine (the shared gh-sr agentic pool) serves CI, codegen, and Android smoke jobs.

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

# Build deps — baked into the gh-sr agentic image; CI also runs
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
| [ci.yml](../.github/workflows/ci.yml) | Linux | every PR (required checks; legs skipped unless `lib/`, `test/`, `packages/`, pubspec or CI setup changed); push touching those + manual | **one job on the shared pool** — fast gates, then every leg fanned out inside it: 4-way sharded tests, codegen drift, path packages, DST case, coverage union merge — see [ADR-0111](decisions/0111-single-slot-ci-fan-out.md) |
| [android_apk_smoke.yml](../.github/workflows/android_apk_smoke.yml) | Linux | PR touching `packages/`, `android/`, pubspec; push also on `lib/`; + manual | APK + AAB compile smoke |
| [build_linux.yml](../.github/workflows/build_linux.yml) | Linux | PR touching `packages/`, `linux/`, pubspec or CI setup; push also on `lib/`; + manual | Linux desktop build smoke (debug + release) |
| [build_windows.yml](../.github/workflows/build_windows.yml) | self-hosted Windows | PR touching `packages/`, `windows/`, pubspec; push also on `lib/`; + manual | debug + release smoke |
| [build_apple.yml](../.github/workflows/build_apple.yml) | macOS | PR touching `packages/`, `ios/`, `macos/`, pubspec; push also on `lib/`; + manual | iOS + macOS compile smoke |
| [release_apple.yml](../.github/workflows/release_apple.yml) | macOS | `push: tags: "v*.*.*"` + manual (`workflow_dispatch`) | signed IPA, TestFlight, notarized macOS |
| [release_android.yml](../.github/workflows/release_android.yml) | Linux | `push: tags: "v*.*.*"` + manual (`workflow_dispatch`) | signed AAB/APK for Play / sideload |
| [release_windows.yml](../.github/workflows/release_windows.yml) | self-hosted Windows (`enjoy-player-win`) | `push: tags: "v*.*.*"` + manual (`workflow_dispatch`) | release build + Inno Setup installer |
| [release_linux.yml](../.github/workflows/release_linux.yml) | Linux (`[self-hosted, Linux, ci]`) | `push: tags: "v*.*.*"` + manual (`workflow_dispatch`) | Linux AppImage build + publish |
| [release_publish.yml](../.github/workflows/release_publish.yml) | GitHub-hosted `ubuntu-latest` | manual only (`workflow_dispatch`) | updates / finalizes the GitHub Release notes (drafts → published) |

Each build/smoke workflow's `paths` filter lives inline in its own file. Path filters only apply to `pull_request`/`push`; `workflow_dispatch` always runs regardless of what changed. The four platform release workflows trigger on a `v*.*.*` tag push (how v0.10.0 shipped) and can also be dispatched manually; their `--publish` behavior is controlled by the `publish` input. `release_publish.yml` is dispatch-only and the repo's one GitHub-hosted workflow.

**PR vs push scope.** The platform builds (Linux, Windows, Apple, Android) use a narrower `pull_request` path list than `push`: on a PR they run only when native, dependency or build-tooling inputs change (`linux/`, `windows/`, `ios/`, `macos/`, `android/`, `packages/`, pubspec, mise, their scripts/workflow). Dart-only (`lib/**`) PRs are covered by CI (analyze + tests) and get the platform builds on the push to `main`. To build a PR branch on demand: `gh workflow run build_windows.yml --ref <branch>`.

**Required checks.** CI (`Analyze & test` and `Codegen drift`) triggers on every PR, so both names always report and can be required by the `main` ruleset. The `ci` job lists the PR's files in its first step and skips every later step when nothing relevant changed — a docs-only PR reports both required checks from one slot held for seconds. An API error runs the checks rather than skipping them. Both required names are zero-step **aggregate** jobs over the `ci` job's `relevant` / `gates` / `tests` / `codegen` outputs, so a codegen-only failure reports green on `Analyze & test` and red on `Codegen drift` — see [ADR-0111](decisions/0111-single-slot-ci-fan-out.md).

The `ci` job resolves dependencies in both the app root and `packages/forced_alignment` before running `flutter analyze --no-pub`. Pub does not load a path dependency's dev dependencies from the app root; the forced-alignment test suite needs its own package config to resolve the legacy MFCC reference implementation on a clean runner.

**The relevance filter mirrors the push filter.** `ci.yml` declares a `PATTERN` (the regex the `changes` job matches the PR's file list against) next to a `paths:` filter (the paths that trigger the workflow on a push). The two lists describe the same set of paths, so a pull request touching only a path in the `paths:` filter still runs its checks. `test/ci_workflow_path_filters_test.dart` pins that invariant: every `paths:` entry must be matched by the workflow's `PATTERN`, every literal entry must still exist, and a workflow that declares a `PATTERN` but yields no parsable `paths:` entries fails rather than silently stop guarding.

**Approval gate.** PRs from outside the org (`github-actions[bot]` agentic PRs, Copilot, contributors — `author_association` not `OWNER`/`MEMBER`) resolve the `ci` job's `environment` to the protected [`ci-approval`](https://github.com/baizhiheizi/enjoy_player/settings/environments), so the run sits in **Waiting** until the required reviewer approves it (**Approve and run**). The `changes` job runs in front of it on `ubuntu-slim` and never on the pool, so a PR with nothing relevant changed skips `ci` entirely and never asks for an approval — otherwise a README-only bot PR would sit in Waiting for a reviewer with nothing to approve. Org-member PRs (and agents acting with a member's token), `push` and `workflow_dispatch` resolve to the unprotected `ci-direct` and run immediately. Note this is an org-owned repo, so members report `MEMBER`, not `OWNER`. Reviewers for `ci-approval` are managed under **Settings → Environments → ci-approval**.

All build/CI workflows above set the China mirror `env:`. The three Linux (container-pool) workflows also cache their dependency stores through the LAN `gh-sr-cache` server; `build_apple` / `build_windows` do not, because their native runners keep those stores on disk. The Apple and Windows release workflows set only `FLUTTER_STORAGE_BASE_URL` (a cold Flutter SDK pulls from the mirror) and deliberately do not cache dependency stores: they run rarely, and a release build must resolve the committed `pubspec.lock` against live upstream indexes rather than a warm cache or a different hosted source.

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

Do not raise `CI_TEST_LANES` past 12 and do not add a second job to the pool — `test/ci_workflow_lane_budget_test.dart` fails on either. Scaling the pool itself is a `runners.yml` change on the control machine: a **second host** with two `ci` instances, not more instances on the same one.

Do not raise the product past 12, and do not remove the `--concurrency` caps — `test/ci_workflow_lane_budget_test.dart` fails when either happens, and it also fails if a second job appears on the pool. Scaling the pool itself is a `runners.yml` change on the control machine: a **second host** with two `ci` instances, not more instances on the same one.

## DST-aware tests

The container pool's zone is not pinned anywhere in the CI setup, and a zone that observes no daylight saving (UTC is the common case) would make such a test skip itself. The `dst` leg of [`run_ci_fanout.sh`](../.github/scripts/run_ci_fanout.sh) runs the file under an explicit DST zone:

```bash
TZ=America/New_York REQUIRE_DST_TIMEZONE=1 \
  flutter test test/core/presentation/relative_day_label_test.dart --no-pub --concurrency="$concurrency"
```

The Dart VM reads `TZ` once at process start, so the zone has to be set on the process rather than inside the test. The test skips itself when the local zone has no DST transition; `REQUIRE_DST_TIMEZONE=1` turns that skip into a failure, so a runner whose zone never took effect (missing tzdata) fails loudly instead of silently dropping the case. The `ci` job carries the sqlite3 prefetch the legs need — every root-package `flutter test` builds `package:sqlite3`'s native asset, and without the prefetch its no-retry download is a random red.

The relative-day label is the current case: it counts **calendar days**, and the 23-hour day a spring-forward transition creates is what breaks a count made between two local midnights. See [library.md](features/library.md#relative-day-label).
