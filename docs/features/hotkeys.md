# Hotkeys

Keyboard shortcuts mirror the Enjoy web app defaults (`stores/hotkeys.ts`). Custom bindings are stored in Drift settings KV under key `hotkeys_custom_bindings` as JSON `{ "actionId": "ctrl+k", ... }`.

## Behavior

- **Global** shortcuts are evaluated whenever no editable field has focus (`EditableText`).
- **Modal / Escape**: When the shortcuts cheatsheet is open, `Escape` dismisses it via the root `Navigator`. On desktop, if the window is fullscreen, `Escape` exits fullscreen next. While a shadow-reading take is actively recording (including mic permission / start pending), `Escape` cancels that recording (discard temp WAV). When a modal bottom sheet or dialog is open, `Escape` pops the top **`PopupRoute`** — first on the **shell** nested navigator (`enjoyShellNavigatorKey`), then on the root navigator. Pushed GoRouter pages alone are **not** treated as overlays. **Escape does not collapse the expanded player** when no overlay applies — use the collapse chevron or `player.toggleExpand` (default `Ctrl+Shift+P`). On non-player routes, `Escape` may still pop the GoRouter stack when nothing else applies. Mobile system Back does not use this ladder; it follows normal Navigator pop semantics.
- **Help / cheatsheet**: `global.help` (default `Shift+/` → `?`) opens `HotkeysHelpDialog`; pressing the same chord again closes it. Open state is tracked via `hotkeysCheatsheetOpen` (`lib/features/hotkeys/application/hotkeys_cheatsheet_open.dart`) so the hotkey and Settings “Open shortcuts cheatsheet” stay in sync. The cheatsheet also handles `Escape` in its focus scope. UI is search-first (autofocus filter, compact title + close), with muted scope labels and an adaptive **one- or two-column** shortcut grid (two columns when the list is wide enough). Footer keeps the open-list hint and **Customize shortcuts**.
- **Library** `/`: on desktop shell browse routes (Home, Library, Cloud, Settings — not the expanded player), focuses library search and navigates to `/library` when needed so filtered results are visible. On **wide** layouts the sidebar field receives focus; on **narrow** layouts the compact Library search field receives focus after navigation. Clicking or tabbing into the sidebar search also navigates to Library.
- **Player** shortcuts apply when a playback session exists (`playerControllerProvider`).
- **Echo brackets**: expand/shrink apply only when Echo mode is active (handled inside `PlayerInteractions`).
- **Shadow reading**: `R` / `G` / `P` / `V` pulse a Riverpod bus consumed by `ShadowReadingPanel` / `PitchContourSection`. `Escape` during an active recording cancels via the same bus (`recordingCancel` / `isRecordingActive`). Assessment (`V`) runs the same flow as the shadow-reading **assess** control (view result if already assessed, otherwise run). `H` toggles the Dictate lens (hide text; the listening-focus / blur-practice mode). The lenses are exclusive: `H` leaves Echo and `E` leaves Dictate.
- **Craft** (`craft` scope, issue [#1644](https://github.com/baizhiheizi/enjoy_player/issues/1644)): on `/craft`, `craft.togglePlay` (Space), `craft.toggleRecording` (R), `craft.playRecording` (G) and `craft.toggleAssessment` (V) act on the workbench's focused entry (the highlighted card; newest by default, follows card interaction and Daily Echo navigation). The commands register ahead of the shadow-reading/player keys, so on the workbench they win even when a player session exists elsewhere; off `/craft`, or with no focused entry / no retained take, their gates fail and the key falls through. `Escape` during a Mini-Echo recording cancels the take (the controller publishes it through the same `craftCaptureActive` flag as the voice-dock capture), leaving the route mid-take discards it, and no command fires while a popup/dialog is on top. Card button tooltips carry the same keycaps. See [Craft](craft.md#craft-20-enjoy-cloud-native).

## Customization

Settings → **Keyboard shortcuts** → **Customize shortcuts** opens `/settings/keyboard` with filter, per-row edit/reset, and reset-all in the app bar (confirmation required). From the cheatsheet, **Customize shortcuts** navigates to the same screen. Legacy `/settings?section=keyboard` redirects to `/settings/keyboard` on desktop. The capture dialog shows **live chord text** (including invalid attempts) with screen-reader semantics. Reset per row or reset all restores defaults. The cheatsheet dialog is up to **`contentMaxWidth` (720)** wide and **85%** of viewport height so the two-column grid and large text scales remain usable.

### Duet layout (ADR-0093, issue #793)

`/settings/keyboard` follows the Settings/Profile **grouped inset list** rhythm rather than a flat column:

- Each hotkey **scope** (`global`, `player`, `library`, `craft`, `modal`) is one group: an `EnjoyIconTile` (colored, glyph + tint per scope, defined once in `hotkeys_settings_section.dart`) beside an `EnjoySectionHeader` carrying the scope label and a count, followed by an `EnjoyCard` holding that scope's rows. Only scopes that still have **customizable** definitions after filtering are rendered.
- Rows are separated by `SettingsRowDivider(insetForLeading: false)` and are **not** individually inset, so the card reads as one unit. A group is omitted entirely when no row matches the filter.
- Each row is an `EnjoyPressable` (press-scale, quiet hover wash, focus ring) — **no ink ripple**. The two trailing actions are `EnjoyIconButton`s; reset stays in place but disabled when the binding is still the default, so the edit/reset column keeps its alignment.
- The chord is rendered by `KbdChordRow`, which composes the shared **`EnjoyKeycap`** primitive — the app has exactly **one** keycap style. The pre-Aurora `KbdChip` (and its `fontFamily: 'monospace'`, which resolved to an arbitrary system face) was removed. `KbdChordRow`'s public API is unchanged, so the cheatsheet dialog and the Settings **Keyboard shortcuts** row share this renderer.
- A customized binding is marked with a muted **`EnjoyTierBadge`** reading “Custom” (not a Material `Chip`); default bindings show no badge and a disabled reset.
- The filter field **is** the shared `SettingsSearchInput` (the raw field behind the Settings hub's `SettingsSearchField` — muted leading glyph, soft fill, `radiusLg`, clear suffix) wired to a section-local controller, and gains a clear action once a query is typed. Reset-all is an `EnjoyButton.ghost` in the app bar. The page keeps `EnjoyPageKind.hub`.

## Implementation entry points

- Definitions: `lib/features/hotkeys/domain/hotkey_definitions.dart`
- Persistence: `lib/features/hotkeys/application/hotkeys_ctrl.dart`
- Dispatch: `lib/features/hotkeys/presentation/app_hotkeys_keyboard_listener.dart` (`HardwareKeyboard.addHandler`); Escape priority in `lib/features/hotkeys/application/escape_dismissal.dart` (`navigatorHasTopPopupRoute` on shell then root via `GlobalKey.currentState`). Shell key: `enjoyShellNavigatorKey` in `lib/core/routing/app_router.dart`. Mounted via **`MaterialApp.router`'s `builder`** so the listener sits **under** `MaterialApp` / GoRouter (valid overlay + `ref.read(appRouterProvider)` for path/navigation — avoids `GoRouterState.of(context)` when context was above the router).
- Player collapse helper: `lib/features/player/application/player_collapse.dart`
- Cheatsheet UI: `lib/features/hotkeys/presentation/hotkeys_help_dialog.dart` (`showHotkeysHelpDialog`)

## Dispatch: command interface (issue #719)

The listener is a thin shell: it filters KeyUp / editable-text focus, then runs **one** `dispatchHotkey` call against the ordered `hotkeyCommands` registry (`lib/features/hotkeys/application/hotkey_commands.dart`). Registration order **is** dispatch priority, and matches the old if-chain exactly:

1. `modal.close` — `ModalCloseHotkeyCommand` (priority logic in `escape_dismissal.dart`; the command gathers state into the context and applies the chosen arm).
2. `global.*` — `global.help` / `global.settings` / `global.craft` / `global.search` (`global_hotkey_commands.dart`; `global.craft` is gated off webview-owned routes `/player/*` and `/youtube/*` — see [craft.md](craft.md)).
3. Craft workbench keys — `craft.togglePlay` / `craft.toggleRecording` / `craft.playRecording` / `craft.toggleAssessment` (`features/craft/application/craft_hotkey_commands.dart`; gated on the `/craft` route, a focused entry, and no top popup route — see the Craft bullet above).
4. `library.search` — `LibrarySearchHotkeyCommand` (`features/library/application/library_search_hotkey_command.dart`).
5. Shadow-reading bus pulses — `player.toggleRecording` / `player.playRecording` / `player.togglePitchContour` / `player.toggleAssessment` (`features/shadow_reading/application/shadow_reading_hotkey_commands.dart`).
6. Session-gated player keys — `player.togglePlay`, `player.toggleExpand`, `player.toggleFullscreen`, line / echo / playback rate (the rate reducer is `decidePlaybackRateStep` / D10 in `features/player/domain/transport_decisions.dart`) (`features/player/application/hotkeys/player_hotkey_commands.dart`).

**Key matching** (`hotkey_chord.dart`). Bindings name the unshifted key (`shift+slash`, `shift+comma`, `{` = Shift+`[`), but Linux and macOS deliver shifted punctuation as its own logical key (`?`, `<`, `>`, `{`, `}`). `hotkeyBaseKey` folds those back to the base key before matching and before capture serializes a rebinding, and falls back to the physical key's US position when a layout or IME reports punctuation the bindings don't know. On macOS a `ctrl+…` binding also accepts ⌘ (and keycaps render `⌘`); elsewhere ⌘/Win never satisfies Ctrl. `test/features/hotkeys/domain/hotkey_platform_events_test.dart` replays the event each platform sends for every default binding.

**`global.search`** (`Ctrl+K` / `⌘K`) focuses library search — the same field `/` focuses; from the player it returns to Library first.

A matched binding whose `canExecute` gate fails does **not** consume the key — dispatch keeps scanning, matching the if-chain's fall-through. Two rebound bindings therefore can never flip behavior nondeterministically: the first command (in this order) whose `actionId` matches and whose gate passes wins.

Each command owns its `canExecute` gate and its `execute` side effects, living next to the logic it calls. **Adding a new hotkey action is one `HotkeyDefinition` plus one `HotkeyCommand`** in the owning feature — no listener edit, no new if-branch in the chain.
