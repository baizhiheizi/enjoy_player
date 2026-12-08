# Auth & profile (Enjoy account)

## Behavior

Native-first sign-in ([ADR-0027](../decisions/0027-native-auth-v2.md)) with **login-only app access** ([ADR-0031](../decisions/0031-login-only-access.md)):

- **Login gate**: Signed-out users can only open `/sign-in` and `/sign-in/email`. Home, library, discover, player, settings, profile, credits, and YouTube login routes redirect to sign-in until authenticated. While the initial auth state is loading, no redirect fires: the app stays on the boot skeleton (issue #810 B2), so a returning signed-in user never flashes through `/sign-in`, and a cold-start deep link (e.g. `/player/:id`) is preserved instead of being rewritten to `/sign-in?from=…`.
- **Cold start**: `loadInitialAuthState` reads the access token, token expiry, and cached profile from secure storage **in parallel**. With an access token plus cached profile the app enters the signed-in state immediately — an expired access token is refreshed by `refreshSession()` **in the background**, so first paint of home is never gated on a network round trip. The session flips to signed-out only when that background refresh is actually revoked (401/403, which clears the tokens). A transient failure — network error, timeout (each attempt is bounded at 15 s), or 5xx — keeps the signed-in state and schedules one delayed retry 30 s later; after that, recovery is left to the 401-refresh path on the next API call. Without a cached profile the refresh and profile fetch stay awaited (a profile is required to render signed-in).
- **Welcome sign-in hub**: Single screen with welcome copy plus **Continue with Google** (Android always; iOS/macOS only once `kGoogleNativeSignInConfiguredOnApple` is flipped to `true` — see [Google OAuth client setup](#google-oauth-client-setup-manual-one-time); **hidden on Windows and Linux**), **Apple** (iOS/macOS), **Email OTP**, or **Other sign-in options** (OAuth PKCE). No guest mode, skip, or cancel-to-home. At ≥ 960 px (`kSignInBrandPanelMinWidth`) `SignInFlowScaffold` adds the Duet brand panel beside the form — dark `AppColors.brandArtGround`, the logo's three triangles at large scale in the logo gradient, and the "First the original voice. Then yours." headline (`authBrandHeadline` / `authBrandBody`); narrow windows and app-bar flows show the form alone.
- **Post-sign-in navigation**: Redirects preserve the intended destination via `?from=` (e.g. `profile`, `credits`, or an encoded path).
- **Email OTP**: Single screen at `/sign-in/email` — enter email, then verify with a 6-digit pin on the same page. Shows the target email, supports resend with server-driven cooldown, and **Change email** to edit and resend. If the user opens the hub mid-OTP, a resume card links back to the email flow.
- **No WebView poll flow** for Enjoy account auth — legacy `start_auth` + InAppWebView verification is removed from the client.
- **Bearer + refresh tokens** in **flutter_secure_storage** (not Drift). On API `401`, the client refreshes once via `POST /api/v1/auth/refresh` before signing out. Concurrent 401s from a burst of parallel requests (e.g. opening a screen that fans out several signed-in calls after the access JWT's 1-hour `exp`) share a single in-flight refresh via the shared single-flight slot (`InFlightOp`) in `AuthRepository.refreshSession()` — without that single-flight guard, the backend's eager refresh-token rotation would surface the second/third concurrent refresh as `401 Invalid refresh token` and `clearSession()` would fire, signing the user out. `refreshSession()` answers with a `bool` on every path — a secure-storage read failure included — so a storage error surfaces as `false`, never as a thrown error shared with the joiners.
- **Centralized bearer acquisition** ([`ApiClient._ensureAuthenticated`](../../lib/data/api/api_client.dart)): the three call sites that previously each independently resolved bearer tokens (Rails API, AI API, auth API clients) now delegate to a single `_ensureAuthenticated(bool requireAuth)` method on the shared `ApiClient`. The method reads the cached access token; if missing or empty it attempts a single `refreshAccessToken()` call and re-reads. If still unauthenticated after the refresh attempt, it throws `ApiException(statusCode: 401)` — matching the contract callers relied on before deduplication. Callers that pass `requireAuth: false` (public endpoints) skip the entire lookup. See [rest-services.md](../api/rest-services.md#bearer-auth) for the `*ApiClient` provider hierarchy.
- **One owner for the transport-failure mapping**: every user-facing auth call — profile, avatar, OTP request, and sign-in — runs through [`AuthRepository._guardApi`](../../lib/features/auth/data/auth_repository.dart), which turns an `ApiException` into an [`AuthFailure`](../../lib/core/errors/app_failure.dart) with a code (`sessionRevoked` for 401/403, `rateLimited` for 429, `serverError` for 5xx, `invalidCredentials` for 400/404/422). A **session-rejected response (401 or 403) clears the local session** — the same policy `refreshSession()` applies and the one `AuthFailureCode.sessionRevoked` documents. Transient failures (network, 5xx) keep the session so the next request can retry. Sign-in and OTP requests run the same mapping *without* the session clear — including the profile fetch that follows a sign-in whose token response carried no `user` — because there is no established session to revoke yet. `refreshSession()` is the one deliberate exception: it answers with a `bool` instead of throwing, so it keeps its own handler rather than producing an `AuthFailure`.
- Last **profile snapshot** cached in secure storage for fast cold start ([ADR-0012](../decisions/0012-per-user-sqlite-isolation.md)).
- **Profile** via `GET/PATCH /api/v1/profile` (camelCase JSON over the wire from the client’s perspective).
- **Locale / learning / native language** applied from server profile on login and refresh (unchanged).
- **Sign out** revokes the server-side refresh session best-effort via `POST /api/v1/auth/logout` before clearing local secrets, then returns to the welcome sign-in screen; the app is not usable without re-authenticating. The revocation policy has one owner: [`AuthRepository.revokeRefreshTokenBestEffort`](../../lib/features/auth/data/auth_repository.dart) skips an absent or empty token, bounds the request with a 3 s timeout, and logs `server logout revoke failed` — it never throws, so `AuthCtrl.signOut` fires it in the background without a second guard. Native PKCE sign-in sends `prompt=select_account` so re-authenticating users can switch accounts on `enjoy.bot` instead of silently re-binding the previous browser session.

YouTube account login remains a separate WebView flow ([features/youtube.md](youtube.md), ADR-0015), reachable after Enjoy account sign-in.

## Account-gated screens

Screens that need a signed-in account (`/subscription`, `/credits`, `/settings/sync`, the Cloud library, `/profile/edit`, and `/profile/preferences`) mount `SignedInGate`. It owns the `authCtrlProvider` branch: the signed-in body, a per-screen loading placeholder, and the full `AuthRequiredCallout` for signed-out users. Auth load failures render the localized `errorGenericLoadFailed` message instead of a raw exception. The callout's sign-in CTA carries a surface tag (`subscription`, `credits`, `sync`, `cloud`, `profile_edit`, `profile_preferences`) so `resolvePostSignInPath` returns the user to the same screen after authentication.

## Profile

The `/profile` route (`ProfileScreen`) is a top-level shell tab (4th nav destination on both the bottom bar and sidebar). It renders `ProfileContent` (`lib/features/auth/presentation/widgets/profile_content.dart`) directly without its own `Scaffold`/`AppBar` — the shell provides page chrome, consistent with `HomeScreen`/`DiscoverScreen`/`LibraryScreen`. The chrome-free body follows the Duet `Profile` board: the hero card (logo-ring avatar, Literata name + tier chip, **Enjoy ID** in mono groups `1048 2231` with copy — not email, **Edit profile** and **Upgrade to Pro** buttons for Free), then the **Practice** card (`12 min` / `1h 48m` / `6h 02m` Literata figures, "Synced from your account") beside **Credits today** (figure / limit, logo-gradient meter, permanent-credits caption, Usage link; at ≥90% of the daily pool — `creditsLow` in [`lib/features/credits/domain/credits_thresholds.dart`](../../lib/features/credits/domain/credits_thresholds.dart) — the meter switches to the danger color with a `profileCreditsRunningLow` caption, and on the Free tier an inline **Upgrade** button appears beside the overline), then one list — **Vocabulary** (`n due` value, brand tile), **Subscription** (brand), **Credits usage**, **Preferences** (value `15 min · English`), **Edit profile**, **Settings** — and a danger **Sign out** button. `ProfileContent` is a single-consumer widget and always uses pull-to-refresh.

### `/profile/edit` — `ProfileEditScreen`

Dedicated identity editor (`lib/features/auth/presentation/profile_edit_screen.dart`):

- **Avatar** — pick JPEG/PNG/WebP (max 2 MiB) via `file_picker`; preview locally; persist with Active Storage direct upload (`POST /api/v1/direct_uploads` → PUT bytes → `PATCH /api/v1/profile` with `user.avatar` signed_id). Server contract: a blank `avatar` (`""`) on `PATCH /api/v1/profile` clears the attachment and resets the default `avatarUrl` — the seam for a future "remove avatar" action.
- **Username** — required text field; saved as profile `name` via `PATCH /api/v1/profile`.
- **Read-only** — Enjoy ID (`id`), email, Mixin ID (or “not linked” when `mixinId` is absent). Optional copy affordance.

Successful saves update `authCtrlProvider` and the secure-storage profile cache so the hero and sidebar chip refresh without an app restart.

### `/profile/preferences` — `ProfilePreferencesScreen`

Learning/display preferences only (username/avatar live on Edit profile):

- **Daily goal** — numeric text field; empty input sends `null`.
- **Display language** — `kAppDisplayLocales` → `appPreferencesCtrlProvider.setLocale(...)`.
- **Learning language** — `kSupportedFocusLanguageTags` (read-only helper copy).
- **Native language** — `allowedNativeTags(learnTag)`.

Save submits `UpdateProfileRequest(goal: …)` (and locale/language prefs via local providers as before).

## API endpoints (client)

| Method | Path | Purpose |
|--------|------|---------|
| POST | `/api/v1/auth/google` | Exchange Google `idToken` |
| POST | `/api/v1/auth/apple` | Exchange Apple credentials |
| POST | `/api/v1/auth/otp/send` | Send email OTP |
| POST | `/api/v1/auth/otp/verify` | Verify OTP → session |
| GET | `/api/v1/auth/authorize` | Start PKCE web fallback (`prompt=select_account`) |
| POST | `/api/v1/auth/token` | Exchange auth code (PKCE) |
| POST | `/api/v1/auth/refresh` | Rotate refresh token |
| POST | `/api/v1/auth/logout` | Best-effort server session revocation on sign-out |
| GET | `/api/v1/profile` | Current profile (includes `mixinId`) |
| PATCH | `/api/v1/profile` | Update name / goal / languages / `avatar` signed_id |
| POST | `/api/v1/direct_uploads` | Active Storage direct-upload create (avatar bytes) |

OpenAPI contract: [native-auth-v2.openapi.yaml](../api/native-auth-v2.openapi.yaml).

## Deep links (PKCE callback & checkout return)

- **PKCE auth callback**: `enjoyplayer://auth/callback` (the only redirect URI whitelisted in enjoy_web's `config/native_auth_clients.yml`; a universal/app link was dropped to avoid hosting `apple-app-site-association` / `assetlinks.json`).
- **Stripe checkout return**: `enjoyplayer://checkout/return?result=...&kind=...` (opened by `enjoy.bot/checkout/return` when Stripe finishes or cancels a payment created with `client=enjoy_player`; `AuthDeepLinkListener` and `app_router.dart` route `credits_package` to `/credits` and other purchases to `/subscription`).

The scheme and the billing route paths each have one home: `kEnjoyPlayerUrlScheme` in [`app_links.dart`](../../lib/core/application/app_links.dart) — used by the PKCE redirect URI (`auth_platform_support.dart`), the deep-link matcher (`auth_redirect.dart`), the PKCE callback parser (`auth_callback.dart`) and the Linux scheme handler — and `kCreditsRoutePath` / `kSubscriptionRoutePath` in [`route_paths.dart`](../../lib/core/routing/route_paths.dart) — used by `checkoutReturnTarget`, the sign-in redirect helpers, the router registration, the account-tab route prefixes and the credits-package link.

| Platform | Custom-scheme registration | Paths matched |
|----------|----------------------------|---------------|
| Android | [`AndroidManifest.xml`](../../android/app/src/main/AndroidManifest.xml) (`<intent-filter>`) | `host="auth" path="/callback"` and `host="checkout" path="/return"` |
| iOS & macOS | [`ios/Runner/Info.plist`](../../ios/Runner/Info.plist), [`macos/Runner/Info.plist`](../../macos/Runner/Info.plist) (`CFBundleURLSchemes`) | All `enjoyplayer://` paths |
| Windows | [`windows/installer/enjoy_player.iss`](../../windows/installer/enjoy_player.iss) (`enjoyplayer` protocol) | All `enjoyplayer://` paths |
| Linux | User desktop entry (`MimeType=x-scheme-handler/enjoyplayer`, [ADR-0084](../decisions/0084-linux-google-signin-off-and-pkce-deeplink.md)) | All `enjoyplayer://` paths |

On Linux the app **self-registers** a user-level handler (desktop entry + `xdg-mime`) at startup and before every web PKCE attempt, so plain AppImage runs and dev builds need no manual step ([ADR-0084](../decisions/0084-linux-google-signin-off-and-pkce-deeplink.md)).

**Windows single-instance forwarding**: Windows always launches a *new* `enjoy_player.exe` process to handle a registered `enjoyplayer://` URL — there is no OS-level concept of routing it to an already-running instance. [`windows/runner/main.cpp`](../../windows/runner/main.cpp) therefore calls `SendAppLinkToInstance()` before creating any window: it looks up the existing top-level window (class `FLUTTER_RUNNER_WIN32_WINDOW`, title `Enjoy Player`) with `FindWindow`, and if found, forwards the new process's command-line URI to it via `app_links`'s exported `SendAppLink()` (a `WM_COPYDATA` message the plugin already listens for on the first instance), restores/foregrounds that window, and exits immediately. Without this, the second process has no in-memory PKCE state (code verifier / OAuth `state`) and the original instance's `AuthDeepLinkListener` never receives the callback, so sign-in silently stalls until timeout and a stray second window is left open.

**Linux single-instance forwarding**: The GTK runner ([`linux/runner/my_application.cc`](../../linux/runner/my_application.cc)) drops `G_APPLICATION_NON_UNIQUE` for `G_APPLICATION_HANDLES_COMMAND_LINE | G_APPLICATION_HANDLES_OPEN`, so a scheme launch while the app is running becomes a short-lived secondary process that forwards its command line over D-Bus to the unique primary instance and exits. The primary's `GApplication::command-line` handler skips `argv[0]` and invokes method `command-line` on the `gtk/application` `FlMethodChannel` — exactly what `app_links_linux`'s `GtkApplicationNotifier` listens on — so `AppLinks().uriLinkStream` fires and the token exchange completes; `activate()` merely presents the existing window. If the app was *restarted* while the browser was open, the callback lands in a fresh process without PKCE state and is ignored (logged); the user retries sign-in.

## Platform notes

- **Windows**: native Google hidden; email OTP + PKCE fallback.
- **Linux**: native Google hidden (`googleSignInAvailableOnLinux = false`, [ADR-0084](../decisions/0084-linux-google-signin-off-and-pkce-deeplink.md)); email OTP + PKCE fallback. The PKCE callback requires the `enjoyplayer://` handler registration described in [Deep links](#deep-links-pkce-callback) / [linux-platform troubleshooting](linux-platform.md#sign-in-redirect-cant-find-the-app).
- **Android**: no Apple button; Google OAuth client requires release SHA-1 in Google Cloud Console.
- **iOS**: Sign in with Apple required when Google is offered. Enable the capability on App ID `ai.enjoy.player` in Apple Developer, and ship `ios/Runner/Runner.entitlements` with `com.apple.developer.applesignin` referenced from all Runner build configurations (`CODE_SIGN_ENTITLEMENTS`). Missing entitlements surface as `AuthorizationError error 1000` before any API call.
- **macOS**: Sign in with Apple is **iOS-only** in this app. macOS local/Xcode builds use sandbox entitlements without `com.apple.developer.applesignin` (the capability is unsupported for Developer ID distribution and breaks provisioning on macOS). **Developer ID direct-download** releases use `macos/Runner/ReleaseDirect.entitlements` via `notarize_release.sh`. Direct macOS builds hide the Apple button via `nativeAppleSignInSupported`; use Google (when configured), email OTP, or PKCE.

## Google OAuth client setup (manual, one-time)

OAuth client IDs are **public identifiers**, not secrets — they are safe to embed in client code the same way they already ship in `google-services.json` / `GoogleService-Info.plist`. The Web application client ID lives as a named constant, `kGoogleWebClientId` in [`google_auth_config.dart`](../../lib/features/auth/domain/google_auth_config.dart), rather than being inlined at each call site. Rotating any of these client IDs does not affect the `enjoyplayer://auth/callback` redirect URI (see [Deep links](#deep-links-pkce-callback)) — the scheme is stable and only needs to change if the app's URL scheme itself changes.

`GoogleSignInService` and `ios/Runner/Info.plist` / `macos/Runner/Info.plist` currently ship with `REPLACE_WITH_*` placeholders. Someone with access to the Google Cloud project backing `google.client_id` in enjoy_web's Rails credentials must:

1. **Android** — no new OAuth client needed. `GoogleSignInService` already passes the existing **Web application** client ID (`kGoogleWebClientId` in [`google_auth_config.dart`](../../lib/features/auth/domain/google_auth_config.dart)) as `serverClientId`; enjoy_web's `NativeAuth::GoogleIdTokenVerifier` already accepts it for `platform=android` (falls back to `google.client_id` when `google.android_client_id` is unset). You only need to register the app's **SHA-1 fingerprints** (debug + release keystores, `keytool -list -v -keystore <path>`) against package `ai.enjoy.player` in Google Cloud Console → Credentials, or Google Sign-In will reject the app at runtime.
2. **iOS** — create an **iOS** type OAuth client for bundle ID `ai.enjoy.player`. Replace:
   - `ios/Runner/Info.plist`: `GIDClientID` value with the new client ID, and the second `CFBundleURLSchemes` entry with that client ID reversed (e.g. `com.googleusercontent.apps.123456-abc`).
   - enjoy_web Rails credentials: `google.ios_client_id` with the same client ID (`bin/rails credentials:edit`).
3. **macOS** — same as iOS: create a **macOS** (or reuse the iOS) type OAuth client, update `macos/Runner/Info.plist`'s `GIDClientID` + reversed `CFBundleURLSchemes`, and set `google.macos_client_id` in Rails credentials (optional — falls back to `ios_client_id`).
4. **Flip `kGoogleNativeSignInConfiguredOnApple` to `true`** in [`google_auth_config.dart`](../../lib/features/auth/domain/google_auth_config.dart) in the same change as steps 2–3. Until both Info.plist files *and* this flag are updated together, `nativeGoogleSignInSupported` keeps the "Continue with Google" button hidden on iOS/macOS by design: `google_sign_in`'s iOS/macOS implementation reads `GIDClientID` straight from Info.plist and calling `GIDSignIn.signIn()` while it's still the placeholder throws an **uncaught, uncatchable native `NSInvalidArgumentException`** ("Your app is missing support for the following URL schemes: com.googleusercontent.apps...") that kills the whole app process — Dart `try`/`catch` cannot intercept it because the exception fires inside Google's native SDK before control returns to the Flutter engine. `GoogleSignInService.signInForIdToken()` also throws a `StateError` early as defense-in-depth for any call site that bypasses the UI gating.
5. Rebuild the app on each platform and confirm `signInForIdToken()` returns a non-null token, then that `POST /api/v1/auth/google` succeeds.

### Configuration status (as of last doc audit)

The five steps above must land **together**. The current checkout is partially complete — keep this table honest as the missing piece lands:

| Step | State | Notes |
|------|-------|-------|
| 2 — iOS `Info.plist` `GIDClientID` + reversed `CFBundleURLSchemes` | ✅ Configured (`93185289922-ostq1e99j92mq3l5dokeb904rgetkcvu`) | Expect matching `google.ios_client_id` in enjoy_web Rails credentials. |
| 3 — macOS `Info.plist` `GIDClientID` + reversed `CFBundleURLSchemes` | ❌ Still `REPLACE_WITH_MACOS_OAUTH_CLIENT_ID` | First Google sign-in on macOS will crash (see flag caveat below). |
| 4 — `kGoogleNativeSignInConfiguredOnApple = true` | ⚠️ Flipped, but **premature for macOS** | The button is shown on macOS today; macOS Info.plist must be filled in (step 3) in the same change that flipped this flag, or revert this flag until step 3 lands. |

Until step 3 lands, do **not** ship a macOS build with `kGoogleNativeSignInConfiguredOnApple = true` to external testers — the gate's purpose is to keep the placeholder from triggering an uncatchable native crash. If macOS must ship before the OAuth client exists, revert the flag; the button hides itself again.

## Apple Sign-In setup (manual, one-time)

Apple Sign-In fails **on the device** with `com.apple.AuthenticationServices.AuthorizationError error 1000` when the app binary is not signed with the Sign in with Apple entitlement — this happens inside `SignInWithApple.getAppleIDCredential()` **before** `POST /api/v1/auth/apple`, so backend credentials cannot fix it.

### Apple Developer portal

1. [Identifiers](https://developer.apple.com/account/resources/identifiers/list) → App ID **`ai.enjoy.player`** → enable **Sign in with Apple** → Save.
2. Create a **Sign in with Apple** key (`.p8`) if enjoy_web needs server-to-server token exchange; note **Key ID** and **Team ID**.

### This repo (client)

| Platform | File | What to verify |
|----------|------|----------------|
| **iOS** | `ios/Runner/Runner.entitlements` | `com.apple.developer.applesignin` → `Default` |
| **iOS** | `ios/Runner.xcodeproj` | `CODE_SIGN_ENTITLEMENTS = Runner/Runner.entitlements` on Debug/Release/Profile |
| **macOS (Xcode / local)** | `macos/Runner/DebugProfile.entitlements` + `Release.entitlements` | sandbox + network (no Apple Sign-In on macOS) |
| **macOS (Developer ID zip)** | `macos/Runner/ReleaseDirect.entitlements` via `notarize_release.sh` | sandbox + network, **no keychain access group** (no Apple Sign-In entitlement) |

After editing entitlements, do a **clean rebuild** (`flutter clean && flutter run`) so Xcode regenerates the provisioning profile that includes the capability. If error 1000 persists on a physical device, open `ios/Runner.xcworkspace` (or `macos/Runner.xcworkspace`) → Runner target → **Signing & Capabilities** and confirm **Sign in with Apple** appears; toggle it off/on to refresh the profile.

### enjoy_web (backend)

Configure Apple verification credentials in Rails (`bin/rails credentials:edit`) — typically team ID, key ID, `.p8` private key, and bundle ID `ai.enjoy.player`. Backend issues only matter **after** the native sheet returns tokens; a 401 from `POST /api/v1/auth/apple` with a successful sheet means fix the server config, not entitlements.

## Secure storage configuration

[`SecureTokenStore`](../../lib/data/api/secure_token_store.dart) and [`ByokSecretStore`](../../lib/data/api/byok_secret_store.dart) share one backend, [`secureStorageBackend`](../../lib/data/api/secure_storage_options.dart), which pins platform-specific `flutter_secure_storage` options rather than relying on defaults:

- **Android** — `AndroidOptions()` (Keystore v10 with RSA-OAEP / AES-GCM). Tokens written by older builds with legacy ciphers are auto-migrated on first read; the migration is logged at info level so support can spot tenants on stale ciphers.
- **iOS** — `IOSOptions(accessibility: KeychainAccessibility.first_unlock)` so tokens survive reboot but are gated on the first device unlock after boot, matching Apple's recommended posture for non-background tokens.
- **macOS** — `MacOsOptions(accessibility: KeychainAccessibility.first_unlock, usesDataProtectionKeychain: false)`. The macOS **data-protection** keychain requires a `keychain-access-groups` entitlement; a Developer ID direct-download build cannot carry one (adding it makes AMFI kill the app at launch with `-413 "No matching profile found"` — the "launch error 163" the release script warns about), and the data-protection keychain then fails every call with `-34018`. The legacy keychain needs no entitlement, so every macOS build stores its secrets there. See [ADR-0100](../decisions/0100-macos-direct-download-keychain.md).

If you need to add a new platform-specific option, add a constant in `secure_storage_options.dart` and document the migration story here — do not change the default globally.

### Deleting a key that is already gone

`flutter_secure_storage_darwin` deletes an item by probing the synchronizable keychain domain first. On the direct-download channel that probe returns `-34018` instead of "not found", so deleting an **absent** key reports a failure even though nothing was left behind. `deleteSecureStorageKey` ([`secure_storage_guard.dart`](../../lib/data/api/secure_storage_guard.dart)) treats `-34018` as "already absent" and lets every other status through, so the cold-start profile cleanup no longer logs a false "secure storage delete failed" warning while a genuinely broken keyring still surfaces.

### Healing a stale keychain item

`writeSecureStorageKey` (same module) writes through the same guard: when the platform layer reports `errSecDuplicateItem` (-25299) — a leftover item stored under a different accessibility, which reads as absent while the write still collides — the key is deleted and the write is retried once. Both the auth token store and the BYOK store use it, so a key that cannot be re-saved is cleared instead of failing the save.

### Self-healing keychain writes (iOS/macOS)

All writes go through `SecureTokenStore._writeResilient()`, which retries once after deleting the key if the platform layer reports `errSecDuplicateItem` (-25299, "The specified item already exists in the keychain."). This is a real gap in `flutter_secure_storage_darwin`'s `write()`: its existence check queries with `kSecAttrAccessible` included, but that attribute isn't part of a keychain item's primary key — so a leftover item stored under a *different* accessibility (an older app build, or a process killed mid-write) makes the existence check report "not found" while the subsequent `SecItemAdd` still collides on account/service, surfacing as an uncaught `PlatformException` that otherwise permanently blocks sign-in. Deleting-then-retrying searches without the accessibility filter, so it clears the stale item regardless of its accessibility level. `AuthCtrl.handleAuthCallbackUri` also catches any non-`AuthFailure` error from the token exchange (not just this one) and resets state to `AuthSignedOut` instead of leaving the flow stuck on the "waiting for browser" pane.

### Linux keyring edge cases

The vendored Linux backend (`packages/flutter_secure_storage_linux`, see its `CHANGELOG.md`) keeps all keys in one libsecret item.

**Nothing stored yet.** On a profile where nothing was ever stored, `secret_password_lookupv_sync` returns NULL without a `GError` — libsecret's documented "no matching item" outcome. `readFromKeyring()` used to treat that NULL like the failed-transfer empty string, retry it 8×, then fail, which aborted the process during `loadInitialAuthState` before the window could appear (SIGABRT on the v0.11.0 AppImage with libsecret 0.21.8.2 / gnome-keyring 51.1). A NULL lookup now returns the empty blob immediately — the same state a fresh profile without a default collection already produced — so a first launch cold-starts signed out.

**A poisoned item.** An item that exists with an **empty secret** (a failed secret transfer) is retried 8×/25 ms and then reported as a method-channel error with code `KeyringSecretEmpty`; a stored blob that is not a JSON object reports `KeyringSecretUnreadable`. `loadInitialAuthState` maps either to `null` through `_readOrNull`, so the app cold-starts signed out with a `libsecret_error: …` warning instead of failing to start, and the unreadable item is left alone — a phantom-empty read-modify-write would wipe tokens that are still stored. `addItem` rebuilds the blob from scratch on the next write, so signing in repairs the item; `secret-tool clear account ai.enjoy.player.enjoy_player.secureStorage` clears it manually.

**Errors are never C++ exceptions.** The backend reports failures by value and converts them into `fl_method_error_response_new`. It has to: the engine's `libflutter_linux_gtk.so` exports its own `_Unwind_*` symbols, so a `throw` from a Linux plugin unwinds with the engine's unwinder, never reaches a `catch` — not even in the same function — and aborts the process ([ADR-0110](../decisions/0110-linux-native-backends-no-cpp-exceptions.md)).

## Deep link lifecycle

The PKCE callback stream is owned by the auth controller and is now properly **cancelled in `dispose()`** — previously a late deep link arriving after a widget unmount could call into a torn-down controller. `getInitialLink()` also has an `onError` handler that swallows platform-channel errors and falls through to the "no pending link" path so a broken platform implementation does not block the sign-in hub.

`AuthDeepLinkListener` (via `app_links`) is the **only** owner of `enjoyplayer://` callbacks. Flutter's own native deep-link auto-forwarding is explicitly disabled (`flutter_deeplinking_enabled=false` on Android, `FlutterDeepLinkingEnabled=false` on iOS/macOS) — otherwise the OS delivers the same callback intent/URL to *both* `app_links` and Flutter's navigation channel, and go_router sees it as an unmatched `/callback` route (no such path exists) and briefly renders the "Page not found" screen even though the token exchange completes successfully in the background. As a defense in depth, `isNativeAuthCallbackArtifact` in [`auth_redirect.dart`](../../lib/core/routing/auth_redirect.dart) also makes go_router treat a stray `/callback` location like `/` instead of falling through to the not-found screen, in case any platform still forwards it.

### Email OTP — BackButton always cancels

`EmailEntryScreen`'s `AppBar` `BackButton` unconditionally calls `AuthCtrl.cancelSignIn()` before popping, instead of only doing so when the flow state was `AuthAwaitingOtp`. The previous gating left a stale in-flight OTP request (and its `resendAfterSeconds` cooldown) alive in `AuthCtrl` state after backing out of the email entry step itself, which the resume card on the sign-in hub would then surface as if the OTP flow were still active. Cancelling unconditionally on back-navigation matches the explicit **Cancel** button's behavior in the same flow.

## Related ADRs

- [ADR-0006](../decisions/0006-auth-and-profile-sync.md)
- [ADR-0012](../decisions/0012-per-user-sqlite-isolation.md)
- [ADR-0016](../decisions/0016-enjoy-account-webview-sign-in.md) — superseded for Enjoy account delivery
- [ADR-0027](../decisions/0027-native-auth-v2.md) — §Decision 2 (redirect URI) superseded by ADR-0034
- [ADR-0031](../decisions/0031-login-only-access.md)
- [ADR-0034](../decisions/0034-custom-scheme-only-pkce-callback.md) — custom-scheme-only PKCE callback, drops the universal/app-link alternative
- [ADR-0084](../decisions/0084-linux-google-signin-off-and-pkce-deeplink.md) — Linux: Google Sign-In disabled; GTK single-instance PKCE callback plumbing
