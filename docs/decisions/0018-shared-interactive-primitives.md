# ADR-0018: Shared interactive primitives (EnjoyTappable, Haptics, EnjoyButton)

## Status

Accepted

## Context

The player shell mixed raw `InkWell` / `GestureDetector` patterns with bespoke hover cards (e.g. library tiles), so ripples, focus rings, desktop hover, and haptics were inconsistent. Duplicated `FilledButton` call sites also made it easy to skip light haptic feedback on primary actions.

Note: ADR numbering skips **0017** for this topic because **0017** is already used for Azure pronunciation assessment.

## Decision

Introduce a small **interaction kit** under `lib/core/interaction/` and shared buttons/cards under `lib/core/theme/widgets/`:

- **`Haptics`** — centralizes `HapticFeedback` calls, respects `MediaQuery.disableAnimations` and mobile-only guards.
- **`EnjoyTappableSurface` / `EnjoyTappableIcon`** — `Material` + `InkWell` + hover/focus affordances + optional `Haptics.wrapTap`.
- **`EnjoyButton`** — thin typed wrappers (`primary`, `secondary`, `ghost`, `destructive`) over Material 3 buttons with haptics on press.

Presentation code should **prefer these primitives** for new work and migrate legacy surfaces opportunistically (transport, settings rows, library tiles, notices).

## Amendment — 2026-11-05: shared anchored popover route

The player parks its video surface under anchored popovers (ADR-0066). That pattern was hand-rolled as three near-identical `PopupRoute` subclasses — the player's ⋯ More menu, the wide Subtitles & display popover, and the right-edge margin drawer — each repeating the same barrier semantics, anchored placement, and fade (+ optional slide) transition. Only the label, durations, insets, and content differed, and the copies had already drifted apart in transition timings.

**Decision**: add **`AnchoredPopoverRoute<T>`** to `lib/core/theme/widgets/`. It owns the whole skeleton — a transparent dismissible barrier, the `barrierLabel` that makes the barrier reachable by screen readers, the anchored `Align` + insets, and the fade / slide transition — and parameterizes what actually varies: `barrierLabel`, `alignment`, `insets`, the transition durations, the slide offset and curve, and the content builder. The three call sites now push it directly; their content widgets (`PlayerMoreMenuPanel`, `SubtitleTrackPickerSheet`, the margin panel) are unchanged.

A fourth anchored popover is now a one-liner instead of a copy of the skeleton.

## Amendment — 2026-11-28: shared sheet title header

Modal bottom sheets each hand-built their own title block: the padded drag handle followed by a `Padding` wrapping a `titleMedium` / `titleLarge` title. Five feature sheets carried five copies, and the copies had already drifted — the title's bottom inset was `space4`, `space8` or `space12` depending on the sheet, and one sheet hardcoded raw `24` / `8` / `16` literals instead of tokens. Core shipped `PaddedSheetDragHandle` but no title primitive, so every new sheet re-derived the header.

**Decision**: add **`SheetHeader`** to `lib/core/theme/widgets/`. It owns the drag handle and the padded title (plus an optional muted subtitle) and parameterizes what actually varies: the title text, a `SheetHeaderStyle` variant (`medium` = `titleMedium` at weight 600, `large` = `titleLarge`), and the optional subtitle. The five sheets now render a `SheetHeader` instead of assembling the block by hand, so a typography or inset change lands in one place.

## Amendment — 2026-12-01: Duet scroll, selection, dropdown, and refresh primitives

Material's stock overscroll glow/stretch (`StretchingOverscrollIndicator` / `GlowingOverscrollIndicator`), platform-default switches/checkboxes/radios, `DropdownButtonFormField`, `ExpansionTile`, `CircularProgressIndicator`, and Material `RefreshIndicator` exposed raw Android chrome across sheets, forms, lists, and settings screens.

**Decision**: extend `lib/core/interaction/`, `lib/core/presentation/`, and `lib/core/theme/widgets/` with bespoke Duet primitives so no stock Android widget chrome leaks through:

- **`EnjoyScrollBehavior`** (`lib/core/interaction/enjoy_scroll_behavior.dart`) — suppresses overscroll glow/stretch indicators globally and pairs `BouncingScrollPhysics` on macOS/iOS with `ClampingScrollPhysics` elsewhere.
- **`EnjoySwitch`** (`lib/core/theme/widgets/enjoy_switch.dart`) — tactile capsule switch (`brandInk` active fill, raised knob with lift shadow, reduced-motion safe) replacing raw `Switch` / `Switch.adaptive`.
- **`EnjoyCheckbox` & `EnjoyRadioDot`** (`lib/core/theme/widgets/enjoy_selection_controls.dart`) — superellipse check box and animated inner-dot radio replacing raw `Checkbox` / `Radio`.
- **`EnjoyOptionRow`** (`lib/core/theme/widgets/enjoy_option_row.dart`) — unified `EnjoyPressable` selection row with `EnjoyCheckbox` / `EnjoyRadioDot`, optional subtitle, and hairline highlight replacing `CheckboxListTile` / `RadioListTile` / `SwitchListTile`.
- **`EnjoyDropdownField<T>` & `EnjoyLabeledField`** (`lib/core/theme/widgets/enjoy_dropdown_field.dart`) — quiet labeled field chrome and anchored `MenuAnchor` selector replacing `DropdownButtonFormField`.
- **`EnjoyRefreshIndicator`** (`lib/core/theme/widgets/enjoy_refresh_indicator.dart`) — surface-styled pull-to-refresh indicator (`t.raised`, `t.brandInk`) wrapping feature lists.
- **`LoadingIcon`** (`lib/core/presentation/loading_icon.dart`) — custom-painted 260° arc spinner (determinate and indeterminate, reduced-motion safe) replacing `CircularProgressIndicator` across inline loading slots.

## Amendment — 2026-12-09: shared fade+slide transition and selectable-option chrome

Two more hand-rolled copies had accumulated in the shapes the amendments above already consolidated (issue #1634).

**`enjoyFadeSlideTransition`** (`lib/core/theme/widgets/enjoy_fade_slide_transition.dart`) owns the fade-outside-slide composition that the shell page transition, the email / OTP `AnimatedSwitcher`, the transport meta row, and `AnchoredPopoverRoute.buildTransitions` each assembled by hand. It parameterizes what varies — the slide's `begin` offset (null keeps the slide out), the slide and fade curves, and whether the fade runs — and leaves durations with the caller. The popover's own `slideOffset` / `fade` toggles now delegate to it, so no second composition survives.

**`EnjoySelectableOptionCard`** (`lib/core/theme/widgets/enjoy_selectable_option_card.dart`) owns the selected-option plate: `DecoratedBox` → `ShapeDecoration` → `ClipRSuperellipse` → `EnjoyPressable`. The purchase modal carried three copies (payment path, payment processor, duration chip) whose fills and borders had already drifted apart. The plate renders the Duet board's treatment ([`boards/Subscription.dc.html`](../design/duet/boards/Subscription.dc.html)): a `primaryContainer` fill behind a 2 px `primary` outline while selected, transparent behind a 1 px `outlineVariant` outline otherwise. Radius stays per surface (`radiusMd` for the processor option and the duration chips, `radiusLg` for the payment-path cards, which keep their nested `EnjoyCard`), and `EnjoyPressable` carries the selected semantics for all three.

## Selection and Discover interactions

- `EnjoyCheckbox` and `EnjoySwitch` share `SelectionControlInteraction` for hover, focus, press, keyboard activation, and selection haptics. The checkbox exposes checked semantics and the switch exposes toggled semantics.
- The Discover filter and recommended-avatar strips use `DiscoverHorizontalStrip` for mouse and touch dragging and an interactive horizontal scrollbar. The shared widget owns the scroll controller.

## Consequences

- **Pros**: One visual/tactile language; easier a11y sweeps (focus + cursor + tooltip patterns); fewer ad-hoc `FilledButton` variants; one place for popover motion and barrier semantics.
- **Cons**: Slight indirection vs raw Material widgets; refactors touch many files when tightening consistency.
- **Follow-up**: Keep migrating remaining `InkWell`/`GestureDetector` islands; extend primitives only when a third consumer needs the same behavior.
