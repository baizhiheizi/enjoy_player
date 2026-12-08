# Changelog

## 3.0.2+enjoy.3

### Fixed: a keyring error aborted the process instead of reaching Dart

The plugin reported failures by throwing `LibsecretError` and catching it in
`flutter_secure_storage_linux_plugin_handle_method_call`. That catch can
never run inside a Flutter Linux app: `libflutter_linux_gtk.so` exports its
own `_Unwind_*` symbols (a bundled libunwind), so `__cxa_throw` unwinds with
the engine's unwinder instead of libgcc's. `__gxx_personality_v0` is
consulted for the throwing frame only — `getItem`, `read`, and
`handle_method_call` are never visited — and calls `__cxa_call_terminate`,
which aborts the process:

```
terminate called after throwing an instance of 'LibsecretError'
terminate called recursively
Lost connection to device.
```

Any keyring error was therefore fatal, and the very first secure-storage read
of a cold start (`enjoy_player.access_token`) hit it whenever the stored item
was in a state the plugin refuses to read (see below). Reproduced on a
profile whose libsecret item existed with an **empty secret**; the throw site
is `Secret.hpp` `readFromKeyring()` after the 8×/25 ms retry window.

Failures are now reported by value through a `KeyringError` out-parameter and
converted into `fl_method_error_response_new` (a Dart `PlatformException`), so
`loadInitialAuthState` degrades to signed-out instead of dying. No `throw`
remains in the plugin, and JSON parsing/dumping run in no-throw mode
(`json::parse(..., allow_exceptions = false)`,
`dump(..., error_handler_t::replace)`).

Behaviour that changes with it:

- a persistently empty item secret now surfaces as a method error with code
  `KeyringSecretEmpty` (previously an abort); `addItem` still rebuilds the
  blob from scratch and heals the item, so the next sign-in repairs the
  keyring;
- a stored blob that is not a JSON object reports the new
  `KeyringSecretUnreadable` code instead of relying on a `json::parse_error`
  reaching a `catch`; `addItem` heals it the same way.

`LibsecretError` is gone; the native tests in
`linux/test/flutter_secure_storage_linux_plugin_test.cc` assert on
`KeyringError` instead of `EXPECT_NO_THROW`.

## 3.0.2+enjoy.2

### Fixed: first launch aborted when no credential was ever stored

On a profile where Enjoy Player had never stored anything,
`secret_password_lookupv_sync` returned NULL **without** a `GError` —
libsecret's documented outcome for "no matching item". `readFromKeyring()`
treated that NULL the same as the failed-transfer empty string, retried it
8×/25 ms, then threw `LibsecretError(code: "KeyringSecretEmpty")`, which
aborted the process during `loadInitialAuthState` before the window could
appear (SIGABRT on the official v0.11.0 AppImage, observed with libsecret
0.21.8.2 and gnome-keyring 51.1; see #1559, where the reporter also
verified this fix locally).

A NULL lookup result now returns the empty JSON object immediately — the
same state `warmupKeyring()` already returns for a fresh profile without a
default collection, and consistent with `storeToKeyring`'s verification
loop, which treats a NULL read-back as "the store did not land". The
non-NULL empty-string retry/throw for failed secret transfers is
unchanged, and so is the store-verification loop, where a NULL read-back
after a store genuinely means failure.

## 3.0.2+enjoy.1

Vendored copy of upstream `flutter_secure_storage_linux` **3.0.2** with the
fixes below; drop this package and the `dependency_overrides` entry once an
upstream release ships both (upstream master still has them as of 3.0.2).
The only file modified versus upstream 3.0.2 is
`linux/include/Secret.hpp`; `resolution: workspace` was removed from
`pubspec.yaml` because it only applies inside upstream's melos workspace.

### Fixed: garbage `xdg:schema` attribute breaks session persistence

`SecretStorage`'s constructor built the libsecret schema from
`label.c_str()` while the label still held the short default (`"default"`),
so `the_schema.name` pointed into the `std::string`'s SSO buffer. The later
`setLabel(<application id>/FlutterSecureStorage)` call — issued from
`register_with_registrar` on every startup — moves the string to the heap
whenever the label exceeds 15 characters, and libstdc++ overwrites the old
SSO bytes with the string's capacity. Every subsequent store/lookup then
used that capacity byte as the schema name (e.g. `"1"` for a 49-char label),
so items were written with a garbage `xdg:schema` attribute:

- items could not be found again on the next cold start (sign-in silently
  lost on restart),
- re-stores never matched the existing item, so gnome-keyring received
  repeated colliding creates ("asked to register item … but it's already
  registered").

The schema name is now the static-storage string literal `"default"`, which
also matches what short-application-id installs were already storing, so no
migration is needed for them. Items previously written with a garbage schema
attribute are unreadable by any version and must be removed once (e.g. with
`secret-tool clear account <application id>.secureStorage`).

### Fixed: silently-empty item secret destroys the stored session

Under a burst of stores, gnome-keyring can report a successful
`SecretPasswordStore` while leaving the item's secret **empty** (daemon logs
"asked to register item … but it's already registered" at the same moment).
Every subsequent lookup then returns a non-NULL empty string, which the
plugin misread as "no data". Because all keys live in that single JSON blob,
the next read-modify-write rebuilt the blob from the phantom-empty state and
wiped the tokens that were actually written seconds earlier — observed as a
login that the server accepted, followed by an immediate silent sign-out.

The plugin now:

- treats a non-NULL **empty** lookup result as a failed secret transfer
  (never a legitimate state — the blob is always a JSON object, at minimum
  `{}`) and retries the lookup ~8×/25 ms before throwing
  `LibsecretError(code: "KeyringSecretEmpty")` instead of handing callers a
  phantom-empty blob;
- verifies every store by reading the secret back and retries the store
  (3 attempts) when it did not land;
- lets `addItem` rebuild from an empty base when the existing item is
  persistently poisoned, healing the item instead of blocking writes
  (app-level serialization in `enjoy_player` guarantees no concurrent
  operation is reading the blob meanwhile).
