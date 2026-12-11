# Release & packaging

**Verify releases locally first.** GitHub Actions workflows call the same scripts you run on your machine.

## How users get the app

The public download page is at **[https://player.enjoy.bot](https://player.enjoy.bot)**. It detects the visitor's OS and surfaces the correct install action:

| Platform | Install path |
|----------|-------------|
| Windows | Direct download — `.exe` installer from `dl.enjoy.bot` |
| macOS | Direct download — notarized `.zip` from `dl.enjoy.bot` |
| Linux | Direct download — AppImage from `dl.enjoy.bot` (Ubuntu 22.04+, Fedora 39+, Debian 12) |
| Android | APK sideload from `dl.enjoy.bot` **or** Play Store beta enrollment |
| iOS | TestFlight beta invitation |

The page reads the current version from the release manifest (`dl.enjoy.bot/player/latest.json`) via a same-origin proxy, so download links update automatically after each release. Store/TestFlight links are configured in [`landing/config.js`](../landing/config.js).

See [ADR-0024](decisions/0024-download-landing-page.md) for hosting decisions and [Cloudflare Pages deploy](#landing-page-deploy) below for the deploy pipeline.

---

## Quick start

1. Bump `version:` in [`pubspec.yaml`](../pubspec.yaml) and update [`CHANGELOG.md`](../CHANGELOG.md).
2. Sync and verify platform metadata: `bash .github/scripts/sync_release_version.sh`. The script updates the checked-in Windows installer version; every other target derives its version from `pubspec.yaml` during build or packaging.
3. Run the release script for your platform (see [Host matrix](#host-matrix) below).
4. Confirm artifacts in the [output paths](#artifacts).
5. Or run the release from GitHub Actions — see [GitHub Actions](#github-actions).

### Version propagation

`pubspec.yaml` is the source of truth for both the marketing version and build
number (`version: X.Y.Z+N`). Do not hand-edit generated Flutter or Xcode files.

| Platform | Marketing version | Build number |
|----------|-------------------|--------------|
| Android | `versionName` from Flutter at build time | `versionCode` from Flutter at build time |
| iOS | `CFBundleShortVersionString` via `FLUTTER_BUILD_NAME` | `CFBundleVersion` via `FLUTTER_BUILD_NUMBER` |
| macOS | `MARKETING_VERSION` via `FLUTTER_BUILD_NAME` | `CURRENT_PROJECT_VERSION` via `FLUTTER_BUILD_NUMBER` |
| Windows executable | Flutter-generated `FLUTTER_VERSION` macros | Flutter-generated version macros |
| Windows installer | `MyAppVersion`, synced by `sync_release_version.sh` | Not stored separately |
| Linux | Flutter build metadata and AppImage filename from the pubspec version | Flutter build metadata |

---

## Release model

```mermaid
flowchart TD
  WindowsHost["Windows host"] --> WindowsScript["release.ps1"]
  WindowsHost --> AndroidBash["release.sh --platform android"]
  LinuxHost["Linux host"] --> AndroidBash
  LinuxHost --> LinuxBash["release.sh --platform linux"]
  MacHost["macOS host"] --> AppleScript["release.sh --platform apple"]
  WindowsScript --> Dispatcher["release.sh"]
  AndroidBash --> Dispatcher
  LinuxBash --> Dispatcher
  AppleScript --> Dispatcher
  Dispatcher --> PlatformScripts["release_windows / android / linux / apple"]
  PlatformScripts --> Artifacts["Local artifacts"]
  PlatformScripts --> CI["GitHub Actions (same scripts)"]
```

| Script | Role |
|--------|------|
| [`release.ps1`](../release.ps1) | Windows entry point (delegates to `release.sh` via Git Bash) |
| [`.github/scripts/release.sh`](../.github/scripts/release.sh) | Platform dispatcher |
| [`.github/scripts/release_windows.sh`](../.github/scripts/release_windows.sh) | Windows build + installer |
| [`.github/scripts/release_android.sh`](../.github/scripts/release_android.sh) | Play AAB + sideload APKs |
| [`.github/scripts/release_apple.sh`](../.github/scripts/release_apple.sh) | iOS IPA + macOS zip (macOS host only) |
| [`linux/packaging/make_appimage.sh`](../linux/packaging/make_appimage.sh) | Bundles the Linux build output into a self-contained AppImage |

---

## Store uploads & review (fastlane)

Store-facing uploads and App Store review actions run through [fastlane](https://docs.fastlane.tools) ([ADR-0094](decisions/0094-fastlane-store-uploads.md)) — pinned by the root [`Gemfile`](../Gemfile) / `Gemfile.lock`, Ruby 3.4 pinned in `mise.toml`. Builds stay with the platform scripts; fastlane only uploads and talks to the store APIs.

| Lane | What it does | Entry point |
|------|--------------|-------------|
| `android beta` | `upload_to_play_store` — AAB → Play **alpha** track, **draft** | `release.sh --platform android --play` |
| `ios beta` | `pilot` — IPA → TestFlight | `release.sh --platform apple --testflight` |
| `ios review_status` | Print the in-flight App Store version's review state | `bash .github/scripts/fastlane.sh ios review_status` |
| `ios submit_review` | Attach the latest processed build, answer the questionnaire, submit for review | `APP_VERSION="$(bash .github/scripts/read_pubspec_version.sh)" bash .github/scripts/fastlane.sh ios submit_review` |

All lanes read the same credentials as the release scripts (`APP_STORE_CONNECT_*`, `GOOGLE_PLAY_SERVICE_ACCOUNT_JSON*`); local runs pick up `~/.config/enjoy-player/{asc.env,AuthKey_<KEY_ID>.p8}` automatically. Reviewer replies and rejection notes stay manual — Apple's API exposes the review *state*, not the Resolution Center messages.

---

## Host matrix

| Host | Platforms | Command |
|------|-----------|---------|
| **Windows** | Windows installer | `pwsh ./release.ps1` |
| **Windows** | Android (AAB + APKs) | `pwsh ./release.ps1 -Platform android` |
| **Linux** | Android (AAB + APKs) | `bash .github/scripts/release.sh --platform android` |
| **Linux** | Linux (AppImage) | `bash .github/scripts/release.sh --platform linux` |
| **macOS** | iOS + macOS | `bash .github/scripts/release.sh --platform apple --notarize` |
| **macOS** | macOS zip only | `bash .github/scripts/release.sh --platform apple --macos-only --notarize` |

### Common flags

| Flag (PowerShell) | Flag (bash) | Effect |
|-------------------|-------------|--------|
| `-SkipChecks` | `--skip-checks` | Skip `flutter analyze` / `flutter test` |
| `-PublishOnly -Publish` | `--publish-only --publish` | Re-upload existing artifacts (no build, no checks) |
| `-Publish` | `--publish` | Build + upload to `dl.enjoy.bot` |
| `-FeedsOnly` | `--feeds-only` | Build local update feeds only (no S3) |

Android-only flags: `--play` / `-Play` (upload store AAB to Google Play **alpha** track as a **draft**), `--no-apk`, `--no-aab`.

Apple-only flags: `--notarize` (macOS direct download; auto-enabled when `--publish` builds a macOS zip), `--testflight` (upload IPA), `--macos-only` (skip iOS build).

---

## One-time setup

### All platforms

```bash
flutter pub get
```

Pre-release checks, run by the release scripts unless you pass `--skip-checks` (the Android path also runs the [AGP 9 pub-cache patches](#agp-9-pub-cache-patches) first):

```bash
flutter pub get
flutter analyze
flutter test
```

### Windows

- **Git for Windows** (Git Bash) — required by `release.ps1`
- **PowerShell 7+** (`pwsh`)
- **NuGet CLI** on `PATH` — WebView2 native restore ([README](../README.md))
- **Inno Setup 6** — installer build (script can install via Chocolatey on CI)

### Linux (Android)

- **Flutter** + **Android SDK** — Java 17 is pinned as `temurin-17` in [`mise.toml`](../mise.toml) (`mise exec`/`mise install` provides `java` + `JAVA_HOME`; the system JDK is ignored inside the repo)
- After `flutter pub get`, run [`tool/patch_agp9_pub_plugins.sh`](../tool/patch_agp9_pub_plugins.sh) (done automatically by release script) — see [AGP 9 pub-cache patches](#agp-9-pub-cache-patches)

### Linux (AppImage)

- **Flutter** + Linux desktop toolchain:
  ```bash
  sudo apt-get install -y \
    clang cmake curl git jq ninja-build pkg-config unzip xz-utils zip \
    libgtk-3-dev liblzma-dev libsqlite3-dev \
    libgstreamer1.0-dev libgstreamer-plugins-base1.0-dev \
    libsecret-1-dev libmpv-dev ffmpeg
  ```
- **`appimagetool`** — nothing to install: [`make_appimage.sh`](../linux/packaging/make_appimage.sh) provisions its own copy. On first run it downloads the continuous `appimagetool-x86_64.AppImage` into `~/.cache/appimagetool`, extracts it FUSE-less, retries the download, and re-fetches a cached copy that cannot be extracted (#1077).
- The first build downloads the Azure Speech SDK NuGet package (network once, cached under `build/linux/…/plugins/azure_speech`); its Linux libraries land in `bundle/lib` and ship in the AppImage ([ADR-0096](decisions/0096-native-azure-speech-sdk-on-linux.md)).
- No signing key required; AppImage auto-update is intentionally out of scope for v1 (see [ADR-0048](decisions/0048-linux-platform-support.md)).

#### Bundled runtimes (YouTube playback, ADR-0091)

YouTube on Linux renders in the WPE WebKit backend ([ADR-0091](decisions/0091-youtube-linux-playback.md), [ADR-0092](decisions/0092-linux-youtube-host-runtime.md)), so [`linux/packaging/make_appimage.sh`](../linux/packaging/make_appimage.sh) bundles more than the Flutter build output (see [ADR-0091](decisions/0091-youtube-linux-playback.md)):

- **GStreamer runtime + plugin set**: the host's GStreamer plugins directory is copied into `usr/lib/gstreamer-1.0`, and the transitive non-glibc dependency closure of the bundled libraries and plugins is resolved into `usr/lib`. Link-time dependency walkers never see these — WPE `dlopen`s GStreamer plugins at runtime for MSE playback — so the set is an explicit, reviewed list rather than an incidental `linuxdeploy` side effect.
- **AppRun environment wiring**: the generated AppRun exports `GST_PLUGIN_PATH`, `GST_PLUGIN_SYSTEM_PATH`, `GST_PLUGIN_SCANNER` (when the scanner ships), and `LD_LIBRARY_PATH` pointing into the bundle before exec.
- **Host GL / Mesa exclusion**: the `libGL*` / `libEGL*` / `libGLES*` / `libGLX*` / `libGLdispatch*` family and the Mesa DRI/VA drivers stay out of the bundle on purpose — their DRI/VA drivers are `dlopen`ed from compiled-in host paths a bundled copy cannot see, so a bundled Mesa breaks GL entirely (verified: black webview even under `LIBGL_ALWAYS_SOFTWARE=1`).
- **Software GL frame watchdog**: WPE 2.48 / 2.52 hardware frame export stalls on some GPU / compositor combinations. [`YoutubeFrameWatchdog`](../lib/features/player/application/engines/youtube/youtube_frame_watchdog.dart) detects the stall and persists a marker that makes the next launch start with `LIBGL_ALWAYS_SOFTWARE=1` set before any GL context exists ([ADR-0098](decisions/0098-linux-youtube-software-gl-recovery.md)); the flag is ineffective once set mid-session (spec 047 T046 / T047).
- **Budgets, recorded per release**: download delta ≤ +150 MB and cold-start regression ≤ 2 s vs. the previous release, with the bundled WPE WebKit / GStreamer identities, plugin list, and license inventory recorded in this file for every release that ships them (spec 047 contract R5–R7, R9). Failing the clean-VM self-containment gate reopens the route decision rather than relaxing the contract.

### macOS (Apple)

- **Xcode** + **CocoaPods** + Apple Developer team **`46X685R747`**
- **Homebrew** + FFmpeg deps: `brew bundle install --file=macos/Brewfile`
- **Compat dylibs** (see [ADR-0102](decisions/0102-macos-compat-dylibs-macos-12-floor.md)):
  `bash macos/scripts/build_compat_dylibs.sh` — builds every
  Homebrew-referenced dylib from sha256-pinned sources at
  `MACOSX_DEPLOYMENT_TARGET=12.0` into
  `~/Library/Caches/ai.enjoy.player/macos-compat` (cached; re-runs are no-ops).
  Required once per machine: without it the bundler falls back to
  `/opt/homebrew` kegs, whose bottles are built for the current bottle-tag
  macOS (26.0 today) and fail the macOS 12 floor gate (#1187). CI
  (`build_apple.yml`) and `release_apple.sh` run it automatically.
  The prefix wins over the keg on **every** build, so rebuilding the prefix
  (or building it for the first time after a build) is picked up by the next
  build without deleting `build/macos` by hand — the bundler re-resolves the
  `@rpath` references the prefix provides and replaces the bundled copy.
- The Xcode target bundles FFmpeg/media-kit's Homebrew dylib dependencies into
  `Contents/Frameworks/`, resolving each reference from the compat prefix
  first and `/opt/homebrew` kegs only as a dev fallback. This includes
  relocatable references such as
  `/opt/homebrew/*/libssl.3.dylib`; the bundler resolves them through installed
  formula prefixes and rewrites them to `@rpath`, which is required for
  notarized apps because external Homebrew libraries have a different signing
  team.
- The bundler also follows `@rpath/<name>.dylib` load commands: Homebrew's
  relocatable kegs point at their own dependencies that way (`libbrotlidec` →
  `libbrotlicommon`), and such a dependency carries no `/opt/homebrew/` path, so
  it is invisible to a path-prefix scan. Each copied dylib gets `@loader_path`
  added to its `LC_RPATH`, so `@rpath/<name>` resolves inside
  `Contents/Frameworks/`.
- After bundling, the build phase runs a **dylib closure check** over every Mach-O in
  the bundle (all slices of fat binaries): each strong load command —
  `LC_LOAD_DYLIB`, `LC_LOAD_UPWARD_DYLIB`, `LC_REEXPORT_DYLIB` — must resolve to an
  OS library (`/usr/lib`, `/System`, `/usr/libexec`), to a file inside the bundle
  (`Contents/Frameworks/` or `Contents/MacOS/`, including via `@loader_path` /
  `@executable_path` and via `@rpath` resolved against the loading image's `LC_RPATH`
  entries — the main executable's as fallback — the way dyld resolves them), or, for
  Swift back-deployment, to an rpath-located `/usr/lib/swift/libswift*.dylib`. Weak
  links and `LC_ID_DYLIB` install-id lines are exempt: dyld never resolves those at
  runtime, so a missing weak library is legal. An unresolved dependency fails the
  build. A missing `@rpath` dependency otherwise only surfaces as a launch crash on
  the user's machine, long after the pipeline went green (see
  [#1096](https://github.com/baizhiheizi/enjoy_player/issues/1096)).
- Two further gates cover dependencies that *resolve on the build machine but
  not on the user's macOS* ([ADR-0102](decisions/0102-macos-compat-dylibs-macos-12-floor.md),
  [#1187](https://github.com/baizhiheizi/enjoy_player/issues/1187)):
  - **macOS floor gate** — every dylib the bundler copies must have
    `LC_BUILD_VERSION minos ≤ 12.0` on every arch slice. Homebrew bottles
    carry their bottle tag's macOS as minos (26.0 today), and dyld aborts at
    launch on anything older ("built for macOS 26.0 which is newer than
    running OS").
  - **System-dylib allowlist** — every strong `/usr/lib/*` load command in
    every bundled Mach-O must name a dylib that exists on macOS 12 (see the
    allowlist in [`compat_dylibs_env.sh`](../macos/scripts/compat_dylibs_env.sh)).
    `/usr/lib` contents move with OS releases — FreeType ≥ 2.15 bottles link
    the macOS 26-only `/usr/lib/libhvf.dylib` — and a missing strong
    dependency is a launch crash.
- **App Store Connect app** for bundle ID `ai.enjoy.player` (required for full `--platform apple` runs that build iOS)
- **Keychain certs** (OS Keychain, not files in the repo): Apple Distribution (iOS / TestFlight) and Developer ID Application (macOS direct download)
- **Local Apple secrets** (one directory — shared by local release and the self-hosted Mac runner):

  ```
  ~/.config/enjoy-player/
    asc.env                 # APP_STORE_CONNECT_API_KEY_ID + ISSUER_ID
    AuthKey_<KEY_ID>.p8     # App Store Connect API private key (mode 600)
  ```

  Do **not** put ASC keys in `publish_env.local.sh` (that file is for R2/Play). Repo `.apple/` is a legacy fallback only — prefer the config dir above. CI also injects the same values as GitHub Actions secrets; helpers cache them into this directory.

  Preflight: `bash .github/scripts/verify_macos_release_env.sh`

- **Notary credentials** (for `--notarize`), either:
  - **Local (Apple ID)**: store an app-specific password in Keychain as `AC_PASSWORD`, then:
    ```bash
    xcrun notarytool store-credentials "enjoy-notary" \
      --apple-id "you@example.com" \
      --team-id "46X685R747" \
      --password "@keychain:AC_PASSWORD"
    ```
  - **API key** (CI / local — the submit mechanism): the three `APP_STORE_CONNECT_*` values (env or cached under `~/.config/enjoy-player/` as `asc.env` + `AuthKey_<KEY_ID>.p8`). `notarize_release.sh` submits with the cached key as direct `notarytool` arguments (`--key` / `--key-id` / `--issuer`); it uses the stored `enjoy-notary` keychain profile only as a fallback when the ASC env is absent (local keychain-profile workflows). The release script still attempts to register that profile at setup time, but the write is **best-effort** — on macOS 26 `notarytool store-credentials` cannot write the profile headlessly (`errSecInteractionNotAllowed`), and a failed registration no longer fails the release run.
- **TestFlight upload** (for `--testflight`): same ASC credentials; the IPA goes up via fastlane `pilot` ([ADR-0094](decisions/0094-fastlane-store-uploads.md)). `--testflight` fails hard if credentials are still missing (no silent skip). Build outputs (IPA / zip) stay under `build/` and are ephemeral — not part of credential setup.
- **Sparkle auto-update** (before `--publish`): run once on Mac — `dart run auto_updater:generate_keys`, **paste the printed `SUPublicEDKey` into [`macos/Runner/Info.plist`](../macos/Runner/Info.plist)** (private key stays in Keychain), then `bash .github/scripts/verify_sparkle_setup.sh`

### Android signing

1. Create an upload keystore (keep out of git).
2. Copy [`android/key.properties.example`](../android/key.properties.example) → **`android/key.properties`** (gitignored).
3. Fill `storePassword`, `keyPassword`, `keyAlias`, `storeFile` (`storeFile` is relative to `android/`).

**Without `key.properties`, release builds use the debug keystore — do not upload those to Play.**

### Google Play upload (for `--play`)

One-time API access (see [android-release-ci.md](android-release-ci.md#upload-to-google-play)):

1. Enable **Google Play Android Developer API** on a GCP project and create a service account + JSON key.
2. Play Console → **Users and permissions** → invite the service account email with permission to manage closed testing (alpha) releases for `ai.enjoy.player`.
3. Locally set `GOOGLE_PLAY_SERVICE_ACCOUNT_JSON_PATH` to that JSON file (or put the path in `publish_env.local.*`). CI uses secret `GOOGLE_PLAY_SERVICE_ACCOUNT_JSON_BASE64` (`base64 -w0` of the JSON).

Defaults: package `ai.enjoy.player`, track `alpha`, status `draft`. Override with `GOOGLE_PLAY_TRACK` / `GOOGLE_PLAY_RELEASE_STATUS` if needed. The upload runs via fastlane `supply` ([ADR-0094](decisions/0094-fastlane-store-uploads.md)) and needs **Ruby ≥ 3.2** (pinned in [`mise.toml`](../mise.toml); `ensure_fastlane_tooling.sh` installs the `Gemfile.lock`-pinned gems into a repo-local path).

### Apple signing

- **Bundle ID**: `ai.enjoy.player` (ADR-0020)
- iOS: automatic signing in Xcode; export via [`ios/ExportOptions.export.plist`](../ios/ExportOptions.export.plist)
- macOS direct download: compile unsigned, then **Developer ID Application** sign + notarization in post-steps (`build_macos_release.sh` + `notarize_release.sh` using `ReleaseDirect.entitlements`; Debug/Profile keep Apple Development + `DebugProfile.entitlements` for local runs). `ReleaseDirect.entitlements` deliberately carries **no `keychain-access-groups`** and no Sign in with Apple: both are unsupported for Developer ID — a keychain access group makes AMFI kill the app at launch with `-413 "No matching profile found"` (launch error 163), and Sign in with Apple breaks provisioning. Secure storage works on that channel because every macOS build stores its secrets in the legacy keychain instead of the data-protection keychain, which is the only kind a Developer ID build can reach (see [ADR-0100](decisions/0100-macos-direct-download-keychain.md)).

### Publish credentials (optional)

Only needed when uploading to `dl.enjoy.bot`. Install **AWS CLI v2**:

- **macOS**: `brew install awscli`
- **Windows**: `winget install Amazon.AWSCLI`

Credentials are loaded into the shell environment from a **local, gitignored** file
(`publish_env.local.ps1` on Windows, `publish_env.local.sh` elsewhere) or, in CI,
from GitHub Actions secrets. **Never commit real AWS/R2 access keys or secret keys** —
the pre-commit hook ([`.githooks/pre-commit`](../.githooks/pre-commit)) blocks
credential assignments (`AKIA…`, `AWS_SECRET_ACCESS_KEY=`, R2 endpoint tokens),
bare 64-hex values outside digest contexts, and the local credential files
themselves. It scans only added lines. Digest contexts are masked **value by
value, not line by line**, so a `*hash` JSON value such as `computedHash`
needs no `--no-verify`, while a bare
secret sharing a line with a digest is still blocked. `test/` fixtures
are exempt from the shape rule. See
[ADR-0104](decisions/0104-git-hook-gate-layering.md). If you have ever pasted
real keys into a working-tree file, **rotate them in Cloudflare R2** and start
from a clean local copy.

#### Recommended secret sources

Prefer one of these over a plaintext working-tree file so credentials never touch
the repository disk:

| Source | When to use | How to load |
|--------|-------------|-------------|
| **GitHub Actions secrets** | CI releases | Reference as `${{ secrets.R2_ACCESS_KEY_ID }}` in the workflow; the workflow sets the same `AWS_*` / `PUBLISH_*` env vars |
| **Windows Credential Manager** | Local Windows releases | Read into the session before running `release.ps1`, e.g. via `cmdkey` or a vault CLI, exporting the same env vars |
| **1Password CLI** (`op`) | Any local host | `export AWS_SECRET_ACCESS_KEY="$(op read 'op://Private/r2/secret')"` etc. before `release.sh` |

The local `publish_env.local.*` loaders are a convenience for maintainers who
prefer a dotenv-style flow; keep them on disk only, never in git.

#### WinSparkle DSA private key

`sign_sparkle_enclosure.sh` resolves the DSA private key for Windows appcast
signing in this order:

1. `SPARKLE_DSA_PRIV_PEM` env var — used as a **path** when it names an existing
   file; otherwise the value is treated as **raw PEM content** and written to
   `$RUNNER_TEMP/sparkle_dsa_priv.pem`
2. `SPARKLE_DSA_PRIV_PEM_BASE64` env var (base64-encoded key, decoded to a temp file)
3. `dsa_priv.pem` at the **repo root** (auto-detected — the recommended default)

Before signing, the resolved key is paired against the committed
`windows/dsa_pub.pem` with `openssl`: a mismatch fails the release
(`::error` + exit 1) because WinSparkle clients would reject every update it
signs; when the key or the committed public key cannot be read the check
degrades to a warning, and it is skipped entirely when either file or
`openssl` is missing.

Because the repo-root path is auto-detected, **do not hardcode an absolute path**
in your local env file. If the key lives elsewhere, resolve it relative to the
repo root:

```bash
# bash / macOS / Linux
export SPARKLE_DSA_PRIV_PEM="$(git rev-parse --show-toplevel)/keys/dsa_priv.pem"
```

```powershell
# PowerShell
$env:SPARKLE_DSA_PRIV_PEM = Join-Path (git rev-parse --show-toplevel) "keys/dsa_priv.pem"
```

CI passes the registered repository secret as `SPARKLE_DSA_PRIV_PEM` (raw PEM
content — the resolver writes it to a temp file); `SPARKLE_DSA_PRIV_PEM_BASE64`
remains a fallback for locally-provided CI runs (see
[`sign_sparkle_enclosure.sh`](../.github/scripts/sign_sparkle_enclosure.sh)).

#### Update feed gate

`publish_player_release_to_s3.sh` runs
[`verify_update_feeds.sh`](../.github/scripts/verify_update_feeds.sh) on the
generated `latest.json` / `appcast.xml` pair before either is uploaded, and
**refuses to publish a feed** that

- lists a platform in the manifest but not in the appcast, or the other way
  round — the clients of that platform would find no update to install;
- carries an appcast item without its Sparkle signature, or with the wrong
  scheme (macOS expects EdDSA, Windows expects DSA) — Sparkle refuses an
  enclosure it cannot verify.

The gate needs `jq` or `python3` on the publish host. When it fails, the
artifacts are already uploaded but the feed is not: fix the cause and re-run
the publish, or re-publish every platform to rebuild the feed from scratch.

#### Local publish setup

```powershell
# Windows
Copy-Item .github\scripts\publish_env.example.ps1 .github\scripts\publish_env.local.ps1
# edit AWS_* / PUBLISH_* values, then:
pwsh ./release.ps1 -Publish

# Verify credentials (optional)
. .\.github\scripts\publish_env.local.ps1
aws s3 ls "s3://$env:PUBLISH_BUCKET/" --endpoint-url $env:AWS_ENDPOINT_URL_S3
```

```bash
# macOS / Linux / Git Bash
cp .github/scripts/publish_env.example.sh .github/scripts/publish_env.local.sh
# edit values, then:
bash .github/scripts/release.sh --platform apple --publish
```

#### Git hooks (secrets + format)

After cloning, point Git at the repo hooks so credentials cannot be committed
and unformatted Dart cannot be pushed:

```bash
git config core.hooksPath .githooks
```

| Hook | What it blocks |
|------|----------------|
| [`.githooks/pre-commit`](../.githooks/pre-commit) | Credential assignments, R2 endpoint tokens, bare 64-hex values outside digest contexts, and the forbidden local credential / key files |
| [`.githooks/pre-push`](../.githooks/pre-push) | Unformatted Dart (skipped for docs/workflow-only pushes) |

Codegen drift and `flutter analyze` are **not** local push gates: both run
in CI on every relevant PR (as legs of `ci.yml`), and running `build_runner`
on every push rewrote the working tree and could stall for 240s. See
[ADR-0104](decisions/0104-git-hook-gate-layering.md). Run
`bash .github/scripts/validate_ci_gates.sh --all` for the full local mirror
(format, codegen, analyze, tests, coverage gate, path packages), and
`bash .github/scripts/test_git_hooks.sh` for the hook regression suite.

Bypass with `git commit --no-verify` / `git push --no-verify` only for a
known-good false positive, and note it in the commit message. For a public
digest, prefer a `sha256:` prefix, a `*hash` JSON key, a path-keyed JSON
mapping, or a `checksum=` / `digest=` assignment; `test/`
fixtures are exempt as whole files. The scanner masks only the digest's own
hex — a second bare 64-hex on the same line is still blocked.

---

## Local release commands

### Windows installer

```powershell
pwsh ./release.ps1                      # checks + build + installer
pwsh ./release.ps1 -SkipChecks          # faster iteration
```

Builds: `flutter build windows --release`, fetches FFmpeg, runs Inno Setup.

`ensure_inno_setup.ps1` may install Inno Setup via Chocolatey, but on CI it appends
the install directory to `GITHUB_PATH`, which only reaches *later* workflow steps —
a child process cannot modify its parent's environment, and the `iscc` invocation
runs in the same step that spawned the script. `release_windows_iscc_path` therefore
resolves the compiler itself: `command -v iscc` first, then the standard install
directories (`C:\Program Files (x86)\Inno Setup 6`, `C:\Program Files\Inno Setup 6`,
`C:\Program Files\Inno Setup 7`, `%LOCALAPPDATA%\Programs\Inno Setup 6`), failing
loudly when the install came up empty.

### Android (Windows or Linux)

```powershell
# Windows
pwsh ./release.ps1 -Platform android
pwsh ./release.ps1 -Platform android -Play   # also upload AAB to Play (alpha / draft)
```

```bash
# Linux (or Git Bash)
bash .github/scripts/release.sh --platform android
bash .github/scripts/release.sh --platform android --play
# Re-upload an already-built AAB:
bash .github/scripts/release.sh --platform android --publish-only --play
```

Builds:

- **Play AAB**: `flutter build appbundle --release --flavor store`
- **Sideload APKs**: `flutter build apk --release --split-per-abi --flavor direct --dart-define=DISTRIBUTION_CHANNEL=direct`
- **`--play`**: upload the store AAB to Google Play closed testing (**alpha**) as a **draft** (skipped if Play service-account env is unset)

### Linux AppImage

```bash
bash .github/scripts/release.sh --platform linux           # build + AppImage packaging
bash .github/scripts/release.sh --platform linux --publish # build + upload to dl.enjoy.bot
```

Builds: `flutter build linux --release`, then wraps the bundle with `linux/packaging/make_appimage.sh`. The resulting AppImage (`enjoy-player-<version>-x86_64.AppImage`) bundles the Flutter runtime, `media_kit`'s `libmpv`, and the GStreamer plugin set for YouTube playback — no `sudo` or package-manager install needed on the target machine. It does **not** bundle an `ffmpeg` CLI: pitch contours, assessment WAV normalization, ASR audio extraction, and duration probes run `ffmpeg` from the system `PATH` on Linux (see [linux-platform.md](features/linux-platform.md#download-and-install)).

### iOS + macOS (macOS host only)

**macOS direct download** (fastest first local test — skips iOS):

```bash
bash .github/scripts/verify_macos_release_env.sh          # certs, keychain, Homebrew
bash .github/scripts/release.sh --platform apple --macos-only --notarize
bash .github/scripts/release.sh --platform apple --macos-only --notarize --skip-checks  # iteration
```

**Full Apple release** (iOS IPA + TestFlight + notarized macOS zip):

```bash
bash .github/scripts/release.sh --platform apple --notarize --testflight
```

**iOS / TestFlight only** (skip macOS):

```bash
bash .github/scripts/release.sh --platform apple --ios-only --testflight --skip-checks
```

Before the macOS zip is packed, the release runs
[`macos/scripts/smoke_test_launch.sh`](../macos/scripts/smoke_test_launch.sh):
it starts the signed app with an isolated `HOME` and fails the release when the
app dies with a dynamic-linker failure (dyld aborts before `main()`, so the app
can neither render nor report the problem itself) or when the executable never
ran at all (exec-level failure, e.g. a wrong-arch slice). Any other exit
passes, because a build host without a window server makes the app quit for
unrelated reasons. `MACOS_LAUNCH_SMOKE_TIMEOUT` sets how long the app has to
stay up (default 20s).

The default `release_apple.sh` path builds **both** iOS and macOS unless `--macos-only` or `--ios-only` is passed. macOS builds use `--dart-define=DISTRIBUTION_CHANNEL=direct` (Sparkle auto-update). Expect **15–30+ minutes** when notarization is enabled.

---

## Artifacts

Version comes from `pubspec.yaml` (`version: 0.8.1+10` → `0.8.1` in filenames).

| Platform | Output (example at `0.8.1`) |
|----------|-----------------------------|
| Windows installer | `build/windows/installer/EnjoyPlayerSetup-v0.8.1.exe` |
| Android (Play) | `build/app/outputs/bundle/release/EnjoyPlayer-v0.8.1.aab` |
| Android (sideload) | `build/app/outputs/flutter-apk/EnjoyPlayer-v0.8.1-arm64-v8a.apk` (+ `armeabi-v7a`, `x86_64`) |
| iOS | `build/ios/ipa/EnjoyPlayer-v0.8.1.ipa` |
| macOS | `EnjoyPlayer-macOS-v0.8.1.zip` (repo root) |
| Linux AppImage | `enjoy-player-v0.8.1-x86_64.AppImage` (repo root) |

After a successful run, scripts print artifact paths. For manual rename only:

```bash
bash .github/scripts/rename_release_artifacts.sh android   # after flutter build
bash .github/scripts/rename_release_artifacts.sh apple
```

### Dart symbols

Release builds split Dart debug info out of the shipped binary
(`--split-debug-info`), so `libapp.so` / `App.framework` no longer carry DWARF.
The platform scripts write the split symbols to `build/symbols`:

| Platform | Symbols |
|----------|---------|
| Android (Play AAB) | `build/symbols/aab` |
| Android (sideload APKs) | `build/symbols/apk` |
| iOS | `build/symbols/ios` |
| Linux | `build/symbols` |
| Windows | `build/symbols` |

The release workflows upload `build/symbols` as the
`enjoy-player-dart-symbols-<platform>-<sha>` artifact. **Keep that artifact for
the lifetime of the release** — `flutter symbolize` needs it to resolve Dart
stack traces from crash reports.

macOS release is xcodebuild-driven (`flutter build macos --config-only` then
`xcodebuild`), so it does not pass `--split-debug-info` yet; adding it needs
`EXTRA_GEN_SNAPSHOT_OPTIONS` on the `xcodebuild` invocation.

---

## Distribution channels

| Artifact | Channel | Auto-update |
|----------|---------|-------------|
| Play AAB (`store` flavor) | Google Play | No |
| Sideload APK (`direct` flavor) | Direct download | Yes (`ota_update`) |
| Windows installer | Direct download | Yes (WinSparkle) |
| macOS zip | Direct download | Yes (Sparkle) |
| Linux AppImage | Direct download | No (manual update; AppImageUpdate planned per ADR-0048) |
| iOS IPA | TestFlight / App Store | No |

Direct builds check `https://dl.enjoy.bot/player/latest.json` (ADR-0023). Store builds do not.

---

## Publish to dl.enjoy.bot (optional)

Skip this until local builds work. When ready:

```powershell
pwsh ./release.ps1 -Publish             # Windows: build + upload
pwsh ./release.ps1 -PublishOnly -Publish # upload every built artifact (Windows/Android/macOS)
```

Per-platform build + publish:

```powershell
pwsh ./release.ps1 -Platform android -Publish
bash .github/scripts/release.sh --platform apple --publish-only --publish
bash .github/scripts/release.sh --platform all --publish-only --publish
```

When you publish **one platform at a time** for the same semver, the script **merges** into the existing `latest.json` / `appcast.xml` (downloads the public feed from `dl.enjoy.bot`, then overlays the new platform’s assets). Both merges are **unions**: the published version wins for the platform it carries, and a platform this publish does not ship keeps its entry — its `latest.json` asset and, for `appcast.xml`, its item with the Sparkle signature it was published with. A single-platform publish therefore never removes the other platform’s update from the feed. Before upload, `publish_player_release_to_s3.sh` validates each feed with `xmllint` (python3 fallback) and **refuses to publish a non-well-formed feed**; the Cloudflare cache purge afterwards is best-effort — a failed purge warns instead of failing the release, and the feeds carry `max-age=300`, so the CDN serves the previous copy for at most five minutes. Re-publish all platforms after a bad overwrite:

```bash
bash .github/scripts/release.sh --platform all --publish-only --publish
```

Requires **`jq`** on the publish host (`brew install jq` on macOS).

**Test auto-update locally (no S3):**

```powershell
pwsh ./release.ps1 -FeedsOnly
cd build/release/serve && python -m http.server 8787
# feeds at http://127.0.0.1:8787/player
```

Sparkle / WinSparkle keys: see [ADR-0023](decisions/0023-app-update-distribution.md). Verify wiring:

```bash
bash .github/scripts/verify_sparkle_setup.sh
```

---

## GitHub Actions

After local verification, the release workflows call the same platform scripts.

| Workflow | Runner | Local equivalent |
|----------|--------|------------------|
| [`release_windows.yml`](../.github/workflows/release_windows.yml) | self-hosted Windows (`enjoy-player-win`) | `pwsh ./release.ps1` |
| [`release_android.yml`](../.github/workflows/release_android.yml) | self-hosted Linux | `bash .github/scripts/release.sh --platform android --play` |
| [`release_apple.yml`](../.github/workflows/release_apple.yml) | self-hosted macOS | `bash .github/scripts/release.sh --platform apple --notarize --testflight` |
| [`release_linux.yml`](../.github/workflows/release_linux.yml) | self-hosted Linux | `bash .github/scripts/release.sh --platform linux` |
| [`release_publish.yml`](../.github/workflows/release_publish.yml) | `ubuntu-latest` | finalize notes / draft→ready on a tag |

The [`build_linux.yml`](../.github/workflows/build_linux.yml) workflow covers compile smoke on CI; the release AppImage is produced by the dedicated `release_linux.yml` workflow above (or locally via `release.sh --platform linux [--publish]`).

Triggers: both **`workflow_dispatch`** (manual per-platform rerun) and **`push: tags: ['v*.*.*']`** (auto for tag pushes). The four per-platform workflows stay independent because each requires a different self-hosted runner and a different secret surface (Apple keychain + notary creds, Android Play SA + keystore, Windows Sparkle DSA). See [ADR-0067](decisions/0067-github-release-publishing.md) for the design.

### GitHub Release flow

When a tag like `v0.7.3` is pushed, the four `release_*.yml` workflows run in parallel and each uploads its artifacts to a **draft** GitHub Release for that tag using [`softprops/action-gh-release@v2`](https://github.com/softprops/action-gh-release). Re-running any one platform is safe — the action is idempotent and only adds/replaces the named assets.

After all four platforms finish, promote the draft with [`release_publish.yml`](../.github/workflows/release_publish.yml):

1. Actions → **Publish GitHub Release** → **Run workflow**.
2. Leave `tag_name` blank to auto-pick the latest draft, set `notes_file` (default: `docs/releases/<version>.md`, or the `## [<version>]` section of `CHANGELOG.md` at the tag), set **`finalize=true`** to unmark draft.

With `finalize=true` the workflow runs [`release_finalize.sh --check-only`](../.github/scripts/release_finalize.sh) from `main` before promoting, so a draft missing a platform asset fails the run instead of publishing. Tags that predate the script are still checked.

The draft collects one platform's assets at a time, so a release whose Windows or Android job failed looks exactly like a complete one until somebody publishes it. [`release_finalize.sh`](../.github/scripts/release_finalize.sh) compares the attached assets with the expected per-platform set (Windows installer, macOS zip, Linux AppImage, Android AAB) and refuses to promote a release that is missing one:

```bash
bash .github/scripts/release_finalize.sh --tag v0.10.3 --check-only
bash .github/scripts/release_finalize.sh --tag v0.10.3
```

`--require <asset>` adds an asset the release must also carry (the iOS IPA, the sideload APKs), and `--allow-missing <asset>` records a channel that is intentionally skipped.

The same `--publish-github` flag works locally:

```bash
bash .github/scripts/release.sh --platform apple  --publish-only --publish-github
bash .github/scripts/release.sh --platform all    --publish-only --publish-github
```

This calls [`release_lib.sh::release_publish_github`](../.github/scripts/release_lib.sh) which uses `gh release` (authenticate once with `gh auth login`). It creates the release as a draft; promote via the workflow above or `bash .github/scripts/release_finalize.sh --tag vX.Y.Z`, which checks the attached assets before publishing.

Platform CI setup (secrets, runners):

- [windows-release-ci.md](windows-release-ci.md)
- [android-release-ci.md](android-release-ci.md)
- [apple-release-ci.md](apple-release-ci.md)
- [ci-self-hosted-runners.md](ci-self-hosted-runners.md)

---

## Troubleshooting

### Android

- **Release APK crashes immediately with `Wrong full snapshot version`**: Flutter 3.44 Gradle regression when using product flavors (`store` / `direct`) — stale `libapp.so` can be packaged into the APK while `libflutter.so` expects a newer AOT snapshot ([flutter/flutter#187553](https://github.com/flutter/flutter/issues/187553)). Debug builds are unaffected. The project applies a Gradle workaround in [`android/app/build.gradle.kts`](../android/app/build.gradle.kts) and prunes JNI merge intermediates in [`release_android.sh`](../.github/scripts/release_android.sh). Rebuild the direct release APK (`flutter clean` if needed), uninstall the broken install, and reinstall. Remove the Gradle workaround after upgrading to a Flutter stable that includes [flutter/flutter#187688](https://github.com/flutter/flutter/pull/187688).
- **Debug-signed AAB/APK**: missing `android/key.properties` — create from example and rebuild.
- **Gradle / `dl.google.com` TLS**: mirrors are in [`settings.gradle.kts`](../android/settings.gradle.kts); use JDK 17; check VPN/proxy. The mirrors are **opt-in for CI** through `ENABLE_MAVEN_MIRROR=1` (set for the self-hosted Android workflows, where `dl.google.com` resets the handshake); GitHub-hosted runners keep the plain `google()` path, because a mirror 5xx disables the repository and blocks fallback resolution.
- **`media_kit_libs_android_video` / `Connection timed out` downloading `default-*.jar`**: the plugin fetches libmpv JARs from GitHub Releases during Gradle configuration with Java `URL.openStream()` (no retries). A timeout can leave a **0-byte** jar under `build/media_kit_libs_android_video/v1.1.7/`, which then fails MD5 and re-downloads on every evaluate. Run [`tool/prefetch_media_kit_android_libs.sh`](../tool/prefetch_media_kit_android_libs.sh) (curl + retries + MD5; also run by `release_android.sh` and Android smoke CI) before `flutter build`, or delete the empty jars and retry on a stable network. Optional mirror: `MEDIA_KIT_ANDROID_LIBS_BASE_URL`.
- **`packageStoreReleaseBundle` OutOfMemoryError**: the Play AAB is large (~180MB with ffmpeg-kit native libs). The previous `MaxMetaspaceSize=4G` in [`android/gradle.properties`](../android/gradle.properties) let Gradle reserve up to ~12G virtual memory, which often fails after `flutter test` on 16GB Windows hosts. Release scripts stop Gradle daemons before building. If it still fails, close other heavy apps, run `./android/gradlew --stop`, and retry with `pwsh ./release.ps1 -Platform android -SkipChecks`.
- **`lintVitalAnalyze*` / `OutOfMemoryError: Metaspace`**: Android Lint's UAST analysis of plugins (e.g. `PortCleaner.java`) can exhaust the 512m Metaspace cap. [`android/app/build.gradle.kts`](../android/app/build.gradle.kts) sets `lint.checkReleaseBuilds = false` so release AAB/APK packaging skips lintVital. Run `./android/gradlew :app:lint` when you want a dedicated lint pass.
- **AGP 9 plugin errors**: run `tool/patch_agp9_pub_plugins.ps1` (Windows) or `tool/patch_agp9_pub_plugins.sh` (Linux/macOS) after `flutter pub get` — both delegate to one Dart implementation (see [AGP 9 pub-cache patches](#agp-9-pub-cache-patches)). Android release scripts run the bash wrapper automatically before building.
- **`cannot find symbol SharePlusPlugin`**: `share_plus` 13.2+ assumes AGP 9 enables built-in Kotlin and skips applying KGP. This repo keeps `android.builtInKotlin=false`, so the plugin's Kotlin never compiles. Re-run the AGP 9 patch scripts above (they force-apply KGP for `share_plus` and clear stale `build/share_plus` outputs), then rebuild.
- **`file_picker` unresolved `FileUtils` references**: after upgrading `file_picker`, Gradle can retain an incomplete Kotlin source snapshot. The AGP 9 patch scripts clear `build/file_picker`; rerun either patch script above and rebuild.

### Windows

- **`release.ps1` needs Git Bash**: install [Git for Windows](https://git-scm.com/download/win); WSL bash is not supported.
- **NuGet / WebView2 restore fails**: ensure `nuget` on PATH with `nuget.org` source — see [README](../README.md).
- **Missing FFmpeg features**: run `pwsh windows/scripts/fetch_ffmpeg.ps1` before build.
- **WebView2**: required at runtime for YouTube / in-app WebView.

#### Windows FFmpeg provisioning

`ffmpeg_kit_flutter_new` (under `packages/`) ships Android / iOS / macOS
platform implementations but **no Windows or Linux implementation**. The
Windows build does not bundle ffmpeg via a Flutter plugin; instead the release
script downloads a GPL `ffmpeg.exe` into `windows/ffmpeg/` before
`flutter build windows --release`. Linux shares the CLI contract
([`FfmpegMediaProbe`](../lib/data/files/ffmpeg_media_probe.dart) looks for
`ffmpeg` next to the executable or under `lib/`, then on PATH); the AppImage
does not bundle a CLI `ffmpeg` today, so extraction degrades to a no-op on
machines without one.

| Step | Script | Source | Verified by |
|------|--------|--------|-------------|
| Download | [`windows/scripts/fetch_ffmpeg.ps1`](../windows/scripts/fetch_ffmpeg.ps1) | Gyan.dev `ffmpeg-release-essentials.zip` | SHA-256 from `*.sha256` sidecar |
| Bundle | `flutter build windows` includes `windows/ffmpeg/ffmpeg.exe` in the build output | n/a | Inno Setup packs the binary |
| License | `windows/ffmpeg/README.md` | n/a | Reviewed before each public release |

The downloader is idempotent (skips if `ffmpeg.exe -version` already
succeeds) and fails closed on SHA-256 mismatch. The script does **not**
run automatically as part of `flutter pub get`; trigger it explicitly
when setting up a fresh Windows machine or when you need to bump the
bundled FFmpeg. Do not commit `windows/ffmpeg/ffmpeg.exe` — it is
git-ignored.

### Apple

- **macOS DYLD / missing Homebrew dylib**: run `brew bundle install --file=macos/Brewfile` and rebuild; the release bundle must contain the dependency under `Contents/Frameworks/` with an `@rpath` load path.
- **macOS build fails with `unresolved dependency @rpath/<name>`**: the bundler's closure check found a load command that points at a file the bundle does not contain. Read the reported binary and dependency — the usual cause is a Homebrew keg that links its own dependencies by `@rpath` (see [#1096](https://github.com/baizhiheizi/enjoy_player/issues/1096)); install the matching formula (the bundle lists them in `macos/Brewfile`) and rebuild.
- **`Building native assets failed` on `package:sqlite3`** (`Connection terminated during handshake` fetching `libsqlite3.<arch>.macos.dylib`): the `package:sqlite3` build hook downloads its prebuilt library from `github.com` with Dart `HttpClient` (no retries), so a network that drops the TLS handshake fails the whole `flutter build` / `flutter test`. Pre-populate the hook cache with curl (which retries + verifies SHA256), then rebuild:
  ```bash
  bash tool/prefetch_sqlite3_libs.sh macos   # linux / windows / ios / android also accepted
  ```
  `build_macos_ci.sh` and `release_android.sh` already run this automatically (macOS / Android respectively); `build_ios_ci.sh` does the same for iOS, and the Linux CI workflow, `release_linux.sh` and `release_apple.sh` prefetch the slices they need (linux / macos / ios).
- **`Hash of downloaded file libsqlite3.<arch>.<os>.so is <hash>, expected <hash>` on `package:sqlite3`**: the hook's own download (no retries) came back with the wrong bytes — usually because `github.com/…/releases/download/<tag>/<asset>` answered `504` at GitHub's edge for that asset, or the body was truncated on the way through. Run the prefetch, which retries a failed or corrupt download and falls back to the GitHub API asset endpoint (`api.github.com/repos/simolus3/sqlite3.dart/releases/assets/<id>`), which serves the same bytes when the download URL fails:
  ```bash
  bash tool/prefetch_sqlite3_libs.sh linux
  ```
  The prefetch verifies the SHA256 the installed `package:sqlite3` pins before it writes anything into the hook cache, so a wrong body can never poison it. `SQLITE3_BASE_URL` points it at a mirror; `SQLITE3_API_ROOT` (set it empty to switch the fallback off) points the fallback at another API host.
- **Keychain / signing on new Mac**: open `macos/Runner.xcworkspace`, enable automatic signing, team `46X685R747`, build once in Xcode.
- **Notarization fails**: read the auth line from the log first — `==> Notary auth: ASC API key <id> (direct arguments)` means `notarize_release.sh` is submitting with the cached `~/.config/enjoy-player/AuthKey_<KEY_ID>.p8`; verify the three `APP_STORE_CONNECT_*` values and that the `.p8` file is present. `==> Notary auth: keychain profile <name>` means the ASC env was absent and the submit fell back to the stored `NOTARY_PROFILE` (default `enjoy-notary`) — only on that local fallback path does the keychain matter, so unlock the login keychain if `notarytool` reports `keychainLocked` or `errSecInternalComponent`:
  ```bash
  security unlock-keychain login.keychain-db
  bash .github/scripts/release.sh --platform apple --macos-only --notarize --skip-build --skip-checks
  ```
  `keychainLocked` / `errSecInternalComponent` are profile-path failures. On the ASC-key path a `store-credentials` failure during setup (`errSecInteractionNotAllowed` — macOS 26 cannot write the profile headlessly) is best-effort and non-fatal: the submit already uses the cached key.
- **`deadlineExceeded` / `abortedUpload` during notary upload**: signing succeeded; Apple's notary upload timed out (large ~200MB+ bundle, slow/VPN network). Retry upload only:
  ```bash
  ./macos/scripts/notarize_release.sh "build/macos/Build/Products/Release/Enjoy Player.app" --skip-sign
  ```
  The script retries automatically (5 attempts). Disable VPN/proxy if uploads keep failing.
- **No Developer ID identity**: install Developer ID Application cert or set `SIGN_IDENTITY` before running `notarize_release.sh`.
- **`HTTP status code: 403. A required agreement is missing or has expired.`**: not a build problem — the Apple Developer team (`46X685R747`) has an unsigned/expired legal agreement (e.g. annual Program License Agreement or Paid Apps Agreement renewal). Sign in to [App Store Connect](https://appstoreconnect.apple.com) or [developer.apple.com/account](https://developer.apple.com/account) with an Admin/Legal role, accept the pending agreement, then retry the upload only (app is already signed):
  ```bash
  ./macos/scripts/notarize_release.sh "build/macos/Build/Products/Release/Enjoy Player.app" --skip-sign
  ```
- **ITMS-90426 / 90429 Invalid Swift Support**: App Store Connect reports this when a standalone `.dylib` is in `Runner.app/Frameworks/` (TN2435). iOS embeds `eSpeakNG.xcframework`, not `libespeak-ng.dylib`. `check_ios_ipa.sh` fails the release if any naked `.dylib` is present, with **one exemption**: Xcode's own Swift runtime shim `libswiftCompatibilitySpan.dylib` (code-signing identifier `com.apple.dt.runtime.swiftCompatibilitySpan`, which Xcode preserves when re-signing it into the bundle). Apps that link Swift under a Swift 6 toolchain — the case since flutter_inappwebview 6.2.0-beta.3 moved to Swift Package Manager — get this shim embedded; TN2435 exempts the system Swift libraries Xcode provides and App Store Connect accepts the upload (verified with `xcrun altool --validate-app`). Every other naked `.dylib` is still a packaging bug. Do not inject a fake `SwiftSupport/` folder to paper over this.
- **TestFlight credentials missing** (local): put `asc.env` + `AuthKey_<KEY_ID>.p8` under `~/.config/enjoy-player/` (or export the three `APP_STORE_CONNECT_*` env vars), then re-run `bash .github/scripts/verify_macos_release_env.sh`. With `--testflight`, a missing key is a hard error — not a soft skip.
- **TestFlight upload only** (IPA already built):
  ```bash
  bash .github/scripts/release.sh --platform apple --ios-only --testflight --skip-build --skip-checks
  ```

### Publish (R2 / AWS CLI)

- **`SSL: UNEXPECTED_EOF_WHILE_READING`**: the publish script uses CRC32 checksums and single-connection multipart for R2. Try disabling VPN/proxy or updating AWS CLI.
- **`AccessDenied`**: R2 token needs **Object Read & Write** scoped to `PUBLISH_BUCKET`.

### General

- **Low disk space / `No space left on device` during `flutter test`**: macOS releases need several GB free for tests and `xcodebuild` temp files. For `--macos-only`, the release script prunes `build/ios` and `build/test_cache` only when free space drops below 4GB; if still low, run `flutter clean` or free space system-wide. `--skip-build` notarize retries only require ~512MB free.
- **Stale `build/release/pubspec.yaml`**: causes `flutter analyze` path errors — release scripts prune these automatically.
- **Hot restart on macOS**: unreliable with native stack; use hot reload or full restart.

---

## Platform reference

Identity: **`ai.enjoy.player`** everywhere ([ADR-0020](decisions/0020-android-windows-release-identity.md)).

| Platform | Min target | Notes |
|----------|------------|-------|
| Android | minSdk 26, Java 17 | AGP 9; vendored `ffmpeg_kit_flutter_new` |
| iOS | 15.0 | `use_frameworks!` for Azure Speech, FFmpeg |
| macOS | 12.0 | App Sandbox on; GPL FFmpeg bundled; `macos/Podfile` and `MACOSX_DEPLOYMENT_TARGET` both pin 12.0 |
| Windows | x64 | Authenticode signing outside repo |
| Linux | x86_64 | AppImage; bundled `libmpv` and GStreamer plugins, no `ffmpeg` CLI; Ubuntu 22.04+ / Fedora 39+ / Debian 12 |

### Gradle, AGP, and Kotlin versions

The Android toolchain pins live in
[`android/gradle/wrapper/gradle-wrapper.properties`](../android/gradle/wrapper/gradle-wrapper.properties)
(Gradle) and [`android/settings.gradle.kts`](../android/settings.gradle.kts)
(AGP — application and library in lockstep — and `org.jetbrains.kotlin.android`).
Gradle and Kotlin track the `template*` constants the pinned Flutter release
ships in its own SDK (`packages/flutter_tools/lib/src/android/gradle_utils.dart`);
AGP tracks that template's minor line at its latest patch release. `flutter build`
warns once a pin drops below that Flutter's minimum, and a newer release is newer
than the Flutter tooling knows about.

The Kotlin pin has one trap. `:app` does not apply `org.jetbrains.kotlin.android`
itself: the Flutter Gradle plugin applies `kotlin-android` and bundles its own
KGP, and the build settles on whichever of the declared pin and the bundled KGP
is newer. A pin older than the bundled version is therefore silently ignored —
Flutter reports the bundled version as the project's Kotlin version and warns on
it. After a Flutter bump, raise the pin to at least the `kotlin-gradle-plugin`
version in the new SDK's `packages/flutter_tools/gradle/build.gradle.kts`.

### AGP 9 pub-cache patches

AGP 9 ships Kotlin built in, but this repo keeps `android.builtInKotlin=false`
in [`android/gradle.properties`](../android/gradle.properties), so a plugin
that wires up the Kotlin Gradle plugin itself breaks the Android build. The
patcher edits the plugin's Gradle file **inside the pub cache** after
`flutter pub get`:

| Package | Patch |
|---|---|
| `package_info_plus`, `wakelock_plus` | Drop the `kotlin-android` plugin, the KGP classpath, the Kotlin stdlib dependency, `ext.kotlin_version`, and the `kotlinOptions { }` block from `android/build.gradle` |
| `url_launcher_android` | Drop the `id("kotlin-android")` plugin and the KGP classpath from `android/build.gradle.kts` |
| `share_plus` | Force-apply KGP — 13.2+ skips it when `agpMajor >= 9`, so `SharePlusPlugin` never compiles (`cannot find symbol SharePlusPlugin`) |
| `jni` | Drop the dead `kotlin { }` block — the Kotlin DSL is unavailable without KGP, and jni ships no Android Kotlin sources |
| `flutter_inappwebview_android` | Point at `proguard-android-optimize.txt` |

The patcher has **one implementation**:
[`tool/patch_agp9_pub_plugins.dart`](../tool/patch_agp9_pub_plugins.dart).
[`tool/patch_agp9_pub_plugins.sh`](../tool/patch_agp9_pub_plugins.sh) (bash) and
[`tool/patch_agp9_pub_plugins.ps1`](../tool/patch_agp9_pub_plugins.ps1) (Windows)
are thin wrappers around it, so the two shells cannot drift apart.

Targets are matched by **package name** and globbed by version, so bumping a
dependency never needs an edit. A wrapper locates the Dart SDK from `PATH`, or
from the Flutter SDK that `flutter` on `PATH` points at.

Run it after every `flutter pub get`:

```bash
bash tool/patch_agp9_pub_plugins.sh    # Linux / macOS / Git Bash
pwsh tool/patch_agp9_pub_plugins.ps1   # Windows
```

Android release scripts run the bash wrapper automatically. The fixture test
[`test/tool/patch_agp9_pub_plugins_test.dart`](../test/tool/patch_agp9_pub_plugins_test.dart)
patches a fake pub cache and asserts every patch lands, so a regression fails
CI on every platform.

### eSpeak-NG (alignment reference)

`packages/forced_alignment` may load a vendored **libespeak-ng** plus a trimmed
`espeak-ng-data` tree from `packages/forced_alignment/native/` (lazy
`DynamicLibrary.open`). This is an internal alignment input only — it is never
played to the learner and does not replace Craft/library audio.

- Missing lib or data at runtime → `spokenReferenceUnavailable` (not a test
  failure).
- Binaries are vendored from official eSpeak-NG 1.52.0 sources for
  `windows/`, `linux/` (x86_64), `macos/` (universal), `android/`
  (arm64-v8a, armeabi-v7a, x86_64; 16 KB page-aligned for Play), and
  `ios/` (iphoneos arm64 + iphonesimulator universal). Provenance and
  rebuild notes live in `packages/forced_alignment/native/README.md`.
  iOS rebuilds run `native/build_ios.sh` on a macOS host with Xcode.
- macOS and iOS app targets copy `espeak-ng-data` into the `.app` via
  `native/bundle_into_app.sh` (Xcode "Bundle eSpeak-NG" phase) so packaged
  `align` / `alignSegments` can `DynamicLibrary.open` without the source
  tree. **The native library is embedded by the Xcode "Embed Frameworks"
  `CopyFiles` build phase** (`dstSubfolderSpec = 10`, `Frameworks/`):
  macOS copies `libespeak-ng.dylib`; iOS copies `eSpeakNG.xcframework`
  (`CodeSignOnCopy` / `RemoveHeadersOnCopy`). A naked `.dylib` in an iOS
  `Frameworks/` folder is not supported (TN2435) and App Store Connect
  reports it as ITMS-90426 ("SwiftSupport folder is missing") or
  ITMS-90429. The bundle script verifies the embedded binary is present
  so a missing library fails the build instead of silently dropping the
  spoken-reference at runtime (`spokenReferenceUnavailable` → "failed to
  generate, tap to retry"). It does not mutate or re-sign nested code
  after Embed Frameworks. Release packaging also removes an empty iOS
  `Contents/Resources/` container that Xcode can leave behind and that
  `codesign` rejects as unsealed root content. The exported IPA is
  checked for `eSpeakNG.framework`, no standalone `.dylib` files under
  `Frameworks/` except Xcode's Swift runtime shim
  (`com.apple.dt.runtime.swiftCompatibilitySpan` — see the ITMS-90426
  troubleshooting entry above), `MinimumOSVersion` 15.0, and strict
  code-sign verification.
  Android ships the per-ABI `.so` through jniLibs and `espeak-ng-data`
  as Flutter assets extracted at startup
  (`lib/core/platform/espeak_android_provisioner.dart`). The provisioning
  itself runs **off the startup critical path** (`unawaited`, issue #810 B1)
  and the 31-file synchronous extraction runs under `Isolate.run` (issue
  #818), so first install and every `kEspeakDataRevision` bump can no longer
  jank the UI isolate. Flutter does **not** recurse directory assets —
  `pubspec.yaml` must list `espeak-ng-data/` **and**
  `espeak-ng-data/lang/` or `espeak_SetVoiceByName(en-us)` fails on device
  while Windows (source-tree files) still works. Windows/Linux desktop app
  bundles remain a follow-up.
- **CI gates**: unit tests assert iOS (`Runner.app/espeak-ng-data`) and macOS
  (`Contents/Resources/espeak-ng-data`) layouts include every mapped `lang/`
  voice and can phonemize `en-US`. [Build Apple](../.github/workflows/build_apple.yml)
  runs `.github/scripts/check_bundled_espeak_data.sh` on the compiled `.app`,
  passing both the data directory and the native library path so a
  missing embed fails the gate. iOS asserts
  `Frameworks/eSpeakNG.framework/eSpeakNG`; macOS asserts
  `Contents/Frameworks/libespeak-ng.dylib`.
  [Android APK smoke](../.github/workflows/android_apk_smoke.yml) greps the
  APK for `lang/en-us`, not only `phontab`.
- `packages/forced_alignment`'s eSpeak FFI tests run unconditionally on
  vendored host platforms — a load failure is a regression, not a skip.
- eSpeak-NG is GPL-3.0; linking into this AGPL-3.0 app is recorded in
  [ADR-0072](decisions/0072-spoken-alignment-reference.md).
- Do not compile eSpeak-NG from source on every `flutter test`.

Further reading: [architecture.md](architecture.md), [testing.md](testing.md), platform folders under `android/`, `ios/`, `macos/`, `windows/`.

---

## Landing page deploy

The landing page lives in [`landing/`](../landing/) — a standalone static site (not a Flutter web build). It is deployed independently of the app.

### Deploys

The Cloudflare Pages project `enjoy-player` builds `landing/` through its Git integration: every push to `main` deploys production; there is no GitHub Actions workflow and no repository secret for it. Details, previews and troubleshooting: [features/landing.md § Deployment](features/landing.md#deployment--cloudflare-pages-git-integration).

### Manual local deploy

```bash
cd landing
npx wrangler login   # once
npx wrangler pages deploy . --project-name enjoy-player --branch main
```

### Updating store links

When the TestFlight invite URL changes or the Play beta URL changes, edit [`landing/config.js`](../landing/config.js) and push to `main`. The Pages Git integration deploys it.

`testFlightUrl` and `playBetaUrl` accept only `https://testflight.apple.com/join/...` and `https://play.google.com/...` respectively — anything else (including `null` or empty string) disables the matching store button. When disabled, the card stays visible with a **Coming soon** label, `btn--disabled` styling, and `aria-disabled="true"`, so users can still see the platform exists without being sent to a broken link. Direct-download buttons (Windows, macOS, Android APK) are never disabled by this — they always come from `dl.enjoy.bot/player/latest.json`.

### Custom domain

`player.enjoy.bot` is attached to the `enjoy-player` Pages project as a custom domain; `enjoy-player.pages.dev` serves the same production deployment.
