# ADR-0110: Linux native backends report errors by value, never by throwing

## Status

Accepted

## Context

`flutter run -d linux` on a developer profile died during the first
secure-storage read of a cold start:

```
[INFO] auth: auth: loadInitialAuthState start
terminate called after throwing an instance of 'LibsecretError'
terminate called recursively
Lost connection to device.
```

The vendored `flutter_secure_storage_linux` backend
(`packages/flutter_secure_storage_linux`) reported keyring failures by
throwing `LibsecretError` from `SecretStorage::readFromKeyring()` and catching
it in `flutter_secure_storage_linux_plugin_handle_method_call()`. That catch
can never run inside a Flutter Linux app:

- `libflutter_linux_gtk.so` exports its **own** `_Unwind_*` symbols (a bundled
  libunwind — `nm -D libflutter_linux_gtk.so | grep _Unwind` lists
  `_Unwind_RaiseException`, `_Unwind_Resume`, `_Unwind_GetIPInfo`, …), and it
  precedes `libgcc_s.so.1` in the global symbol scope;
- so `__cxa_throw` unwinds with the engine's unwinder instead of libgcc's. A
  gdb run with a breakpoint on `__gxx_personality_v0` shows the personality
  routine is consulted for the **throwing frame only**
  (`SecretStorage::readFromKeyring`), never for `getItem`, `read`, or
  `handle_method_call`, and then calls `__cxa_call_terminate` →
  `std::terminate` → `SIGABRT`.

The trigger was a libsecret item whose secret was **empty** (the failed
secret-transfer state gnome-keyring can leave behind): `readFromKeyring()`
retried 8×/25 ms and then threw. Any other keyring failure — locked
collection, no Secret Service — would have aborted the process the same way,
because no `catch` in the plugin is reachable.

## Decision

1. Native Linux code this repository owns — the vendored plugin under
   `packages/`, other `packages/*/linux` plugins, and `linux/runner` — reports
   failures **by value** (out-parameters, `GError`, return codes) and never
   relies on a C++ exception crossing a function boundary. An uncaught C++
   exception in a Flutter Linux process is a process abort, not a Dart error.
2. `flutter_secure_storage_linux` 3.0.2+enjoy.3 does exactly that:
   `SecretStorage` takes a `KeyringError` out-parameter, the method-call
   handler converts it into `fl_method_error_response_new` (a Dart
   `PlatformException`), no `throw` remains, and JSON parsing/dumping run in
   no-throw mode (`json::parse(..., allow_exceptions = false)`,
   `dump(..., error_handler_t::replace)`).
3. Keyring failures stay non-fatal for cold start. An item whose secret is
   persistently empty reports `KeyringSecretEmpty`; a blob that is not a JSON
   object reports `KeyringSecretUnreadable`. `AuthRepository._readOrNull`
   maps either to `null`, so the app cold-starts signed out, and `addItem`
   rebuilds the blob from scratch and heals the item on the next write — the
   phantom-empty read-modify-write that could wipe stored tokens is still
   refused.

## Consequences

- A broken or locked keyring degrades to a signed-out cold start with a
  `libsecret_error: …` warning in the log instead of killing the process.
- A profile whose item is poisoned keeps its (unreadable) item until the next
  successful write heals it; `secret-tool clear account
  ai.enjoy.player.enjoy_player.secureStorage` clears it manually.
- The plugin's native tests assert on `KeyringError` instead of
  `EXPECT_NO_THROW`, and cover the empty-secret and unreadable-blob paths.
- The rule is a property of this engine build, not of one plugin: any new
  Linux native dependency must be reviewed for `throw` before it ships.

## References

- Vendored backend changelog: `packages/flutter_secure_storage_linux/CHANGELOG.md`
- Feature: [docs/features/auth.md](../features/auth.md) — Linux keyring edge cases
- Platform: [docs/features/linux-platform.md](../features/linux-platform.md) — troubleshooting
