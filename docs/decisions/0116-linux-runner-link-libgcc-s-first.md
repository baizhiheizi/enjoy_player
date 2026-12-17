# ADR-0116: Link `libgcc_s` ahead of `libflutter_linux_gtk.so` on Linux

## Status

Accepted

## Context

During local Linux video playback, `enjoy_player` crashed with `SIGSEGV` (`SI_KERNEL`) on mpv's `lua/stats` thread (`lj_record_ins` → `rec_loop_interp` → `lj_trace_err` → `lj_err_throw` → `err_raise_ext` → `_Unwind_RaiseException` → `lj_err_unwind_dwarf` → `err_unwind`) when LuaJIT raised a trace-abort exception (`0x4c55414a49543202`, `"LUAJIT2\x02"`).

Inspection of the ELF symbols and dynamic linker bindings (`readelf`, `LD_DEBUG=bindings`) confirmed a split-unwinder collision:

- `libflutter_linux_gtk.so` exports an incomplete, unversioned subset of 10 `_Unwind_*` symbols from its statically linked LLVM libunwind (`_Unwind_RaiseException`, `_Unwind_Resume`, `_Unwind_GetIP`, `_Unwind_SetIP`, `_Unwind_GetGR`, `_Unwind_SetGR`, `_Unwind_GetRegionStart`, `_Unwind_GetLanguageSpecificData`, `_Unwind_ForcedUnwind`, `_Unwind_DeleteException`), and does **not** export `_Unwind_GetCFA`, `_Unwind_GetIPInfo`, `_Unwind_GetDataRelBase`, `_Unwind_GetTextRelBase`, or `_Unwind_Resume_or_Rethrow`.
- Because CMake links plugins and `libflutter_linux_gtk.so` before the compiler driver appends `-lgcc_s`, `libflutter_linux_gtk.so` appeared ahead of `libgcc_s.so.1` in `enjoy_player`'s `DT_NEEDED` list.
- In glibc `ld.so`, an unversioned definition in an earlier library satisfies versioned `@GCC_3.0` references. Every library loaded in the process — `libluajit-5.1.so.2` (pulled in by `libmpv.so.2`), `libstdc++.so.6`, system libraries, and even `libgcc_s.so.1` itself — therefore bound `_Unwind_RaiseException` / `_Unwind_Resume` / `_Unwind_GetIP` to `libflutter_linux_gtk.so` while binding `_Unwind_GetCFA` (used by LuaJIT's `err_unwind`) and `_Unwind_GetIPInfo` (used by `libstdc++`) to `libgcc_s.so.1`.
- Passing LLVM libunwind's cursor as `_Unwind_Context*` into `libgcc_s`'s `_Unwind_GetCFA` caused LuaJIT's personality handler to decode a garbage `lua_State*` and dereference a non-canonical address (`SIGSEGV`). This is the same split-unwinder mechanism documented in [ADR-0110](0110-linux-native-backends-no-cpp-exceptions.md).

## Decision

1. **Link `libgcc_s` first in `linux/runner/CMakeLists.txt`:**
   Add `target_link_options(${BINARY_NAME} PRIVATE -Wl,--push-state,--no-as-needed,-lgcc_s,--pop-state)` before `target_link_libraries` on `${BINARY_NAME}` so `libgcc_s.so.1` is emitted ahead of `libflutter_linux_gtk.so` (and all plugin `.so`s) in `enjoy_player`'s `DT_NEEDED` table.
   - Because glibc's breadth-first global symbol lookup searches `DT_NEEDED` entries of the main executable in order, `libgcc_s.so.1` wins all `_Unwind_*` bindings across the entire process — including `libluajit-5.1.so.2`, `libstdc++.so.6`, and `libflutter_linux_gtk.so`'s own PLT slots — without an `LD_PRELOAD` wrapper, covering `flutter run -d linux`, debug/release bundles, and the AppImage uniformly.
   - `--push-state`/`--pop-state` preserves the toolchain's prior `--as-needed` state, and `--no-as-needed` guarantees `libgcc_s.so.1` stays at that early `DT_NEEDED` position even though the runner binary itself does not call `_Unwind_*` directly.
2. **Guard `DT_NEEDED` ordering in CI:**
   `.github/scripts/check_linux_unwind_order.sh` inspects `readelf -d` on the built `enjoy_player` binary and fails if `libgcc_s.so.1` does not appear strictly before `libflutter_linux_gtk.so`. [`.github/workflows/build_linux.yml`](../../.github/workflows/build_linux.yml) runs this check after both the debug and release builds.
3. **Keep ADR-0110 as defense-in-depth:**
   Repo-owned Linux plugins (`packages/`) and `linux/runner/` continue to report errors by value and avoid C++ exceptions per [ADR-0110](0110-linux-native-backends-no-cpp-exceptions.md); this decision eliminates split-unwinder crashes in third-party and system libraries (`libmpv`/`libluajit`, `libstdc++`, speech/WebKit dependencies) that cannot be rewritten to avoid unwinding.

## Consequences

- `enjoy_player` depends on `libgcc_s.so.1` at `DT_NEEDED` index #1 instead of near the end of `DT_NEEDED` (no new runtime dependency is introduced; `libgcc_s.so.1` was already required by `enjoy_player` and every plugin).
- Every `_Unwind_*` symbol in the process resolves consistently to `libgcc_s.so.1`, eliminating LuaJIT trace-abort crashes during `mpv` playback and C++ unwind mismatches in third-party libraries.
- Any future CMake or Flutter Linux toolchain change that reorders `DT_NEEDED` will be caught immediately by `check_linux_unwind_order.sh` in `build_linux.yml`.

## References

- Runner link configuration: [`linux/runner/CMakeLists.txt`](../../linux/runner/CMakeLists.txt)
- CI check: [`.github/scripts/check_linux_unwind_order.sh`](../../.github/scripts/check_linux_unwind_order.sh)
- Related policy: [ADR-0110](0110-linux-native-backends-no-cpp-exceptions.md)
- Platform guide: [docs/features/linux-platform.md](../features/linux-platform.md)
