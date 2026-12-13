# Feature: Skeleton loading

Loading placeholders live in one module family:
[`lib/core/theme/widgets/skeleton.dart`](../../lib/core/theme/widgets/skeleton.dart)
(shimmer primitive + shared ticker) re-exports the pre-built placeholders in
[`skeleton_presets.dart`](../../lib/core/theme/widgets/skeleton_presets.dart) and
[`skeleton_scrollable_presets.dart`](../../lib/core/theme/widgets/skeleton_scrollable_presets.dart),
so `skeleton.dart` stays the single import path. This page is the canonical
reference for new placeholders and for fixing layout crashes in sliver parents.

## The `Skeleton` widget

```dart
const Skeleton({
  required double width,
  required double height,
  BorderRadius? borderRadius,
});

Skeleton.box({required double width, required double height, BorderRadius? borderRadius})
Skeleton.line({required double width, double height = 14, BorderRadius? borderRadius})
Skeleton.circle({required double diameter})
```

- `.box` is a square-ish fillable rectangle (defaults to a zero radius).
- `.line` is a short row of text-like fill (defaults to `radius 6`, height `14`).
- `.circle` derives both dimensions from `diameter` and rounds to a half-radius.
- The main constructor (no factory) falls back to a pill if the shape is square
  (`width == height`) and to `radius 8` otherwise when `borderRadius` is omitted.

### Reduced motion

In `build`, `Skeleton` reads `MediaQuery.disableAnimationsOf(context)`. With
reduced motion on it paints a flat base-colored shape and bypasses the shimmer
painter; `SkeletonTickerHost` likewise never starts its controller. Don't
re-implement motion handling around `Skeleton` — the widget already does it.

### Colors

`Skeleton` reads from `EnjoyThemeTokens`: base → `sunk`, highlight → a light
lerp of the base toward white. Both are theme-derived, so Duet palette changes
([ADR-0093](../decisions/0093-duet-design-language.md), pinned by
`test/core/theme/duet_tokens_test.dart`) flow through automatically. New
placeholders should not introduce their own colors.

## Pre-built placeholders

Each placeholder is a `StatelessWidget` that composes `Skeleton.line` / `.box` /
`.circle` with `EnjoyThemeTokens` spacing. Reuse these first; only build a new
placeholder when a feature has a layout that none of these cover.

| Widget | Use when | Underlying structure |
|--------|----------|----------------------|
| `SkeletonAppBootstrap` | Full-viewport app bootstrap (no router yet). | `Center` + `Column` (circle + two lines). |
| `SkeletonMediaList` | Library / Home tab body while Drift streams are pending. | `LayoutBuilder`: `ListView.separated` when height is bounded, else `Padding` + `Column` of `itemCount` (default `8`) audio-row placeholders. |
| `SkeletonMediaGrid` | Library / Home grid tab body while Drift streams are pending. | `GridView.builder` with `shrinkWrap: true`, `NeverScrollableScrollPhysics()`, `crossAxisCount: 2`, `childAspectRatio: 0.72`. |
| `SkeletonSettingsList` | Settings hub loading state. | `Padding` + `Column` of `rowCount` (default `10`) settings-row placeholders. |
| `SkeletonTranscript` | Transcript panel loading state (typically wrapped in its own scroll view). | `ListView.separated` with `AlwaysScrollableScrollPhysics` (default) — pass a `ScrollController` to share the parent's scroll. |
| `SkeletonProfile` | Profile screen loading state. | `SingleChildScrollView` + `Column` (circle avatar + name + handle + 3 stat tiles). |

The presets in `skeleton_presets.dart` are sliver-safe; `SkeletonTranscript`
and `SkeletonProfile` (`skeleton_scrollable_presets.dart`) are scrollable and
need a bounded parent. See [Placement rules](#placement-rules).

The subtitle track picker's narrow sheet can use `SkeletonTranscript`, but its
wide dialog (already inside a `SingleChildScrollView`) uses
[`buildDialogSkeletonLoading`](../../lib/features/transcript/presentation/subtitle_track_picker_sheet_body.dart),
a bounded `Column` of four track-row placeholders. Do not swap in the scrollable
transcript placeholder — that would reintroduce an unbounded nested viewport.

## Shared shimmer clock

A `Skeleton` with no `SkeletonTickerHost` above it hosts its **own**
`AnimationController`, so a surface with N boxes drives N tickers. Wrap the
loading surface in a single `SkeletonTickerHost` and every box below it shares
one clock (issue #810 G):

```dart
SkeletonTickerHost(
  child: CustomScrollView(
    slivers: [ /* … */ ],
  ),
);
```

`SkeletonTickerHost` is an `InheritedWidget` provider, so the scope **crosses
sliver boundaries** — a host placed *above* a `CustomScrollView` serves boxes
inside `SliverGrid` / `SliverList` children. This is the fix for the Home
recents grid, which would otherwise run 24 tickers (8 tiles × 3 shapes) in its
initial-load window. See
[`home_screen_test.dart`](../../test/features/library/home_screen_test.dart)
(`loading recents shimmer on one shared ticker`).

## Placement rules

A placeholder renders inside whatever parent it is given. Two parent shapes are
common in this codebase:

1. **The parent is a bounded scroll view** (own `Scrollable`, fixed viewport size).
   The placeholder can be as tall as it likes, and a `ListView` / `SingleChildScrollView`
   is acceptable here (this is what `SkeletonTranscript` and `SkeletonProfile` rely on).
2. **The parent is unbounded** — `CustomScrollView` slivers, `Column.children`,
   `Row.children`, `Flexible` / `Expanded` inside a `Column`, or anything that
   wants the child to lay out against a `BoxConstraints` with `maxHeight = ∞`.
   A scrollable placeholder inside such a parent throws an assertion along the
   lines of *"RenderFlex children have non-zero flex but incoming height constraints are unbounded"* during layout.

For case (2), use one of the **Column-based** placeholders above
(`SkeletonMediaList`, `SkeletonSettingsList`) or compose a
new one the same way — a `Column(mainAxisSize: MainAxisSize.min)` of `Skeleton.*`
shapes, with `SizedBox` gaps sourced from `EnjoyThemeTokens` spacing. For
visually grid-like placeholders that still need to share scroll with their
parent, use a `GridView.builder` configured exactly as `SkeletonMediaGrid`:

```dart
GridView.builder(
  shrinkWrap: true,                          // take only the height its children need
  physics: const NeverScrollableScrollPhysics(), // scroll is delegated to the parent
  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
    crossAxisCount: 2,
    mainAxisSpacing: 12,
    crossAxisSpacing: 12,
    childAspectRatio: 0.72,
  ),
  itemCount: …,
  itemBuilder: …,
);
```

Do **not** use a vanilla `ListView` or `SingleChildScrollView` as the top-level
placeholder inside a sliver or unbounded `Column` — that path was the root cause
of the "skeleton list layout crash in nested scroll views" fix; see the
[`[0.4.0]`](../../CHANGELOG.md) entry.

## When to add a new placeholder

Beyond the reuse-first rule under [Pre-built placeholders](#pre-built-placeholders),
add a new placeholder only when:

- The layout is visually distinct enough that no existing variant reads as a
  reasonable proxy (e.g. an entirely new card shape).
- The placeholder needs a different scroll contract — i.e. it sits inside a
  bounded parent that needs its own `Scrollable`.

New placeholders should:

1. Be a `StatelessWidget` named `Skeleton*` in
   [`skeleton_presets.dart`](../../lib/core/theme/widgets/skeleton_presets.dart)
   (sliver-safe) or
   [`skeleton_scrollable_presets.dart`](../../lib/core/theme/widgets/skeleton_scrollable_presets.dart)
   (scrollable / detail surfaces).
2. Compose only `Skeleton` / `Skeleton.line` / `Skeleton.box` / `Skeleton.circle`
   — never `Container`-based tinted rectangles, so the shimmer and reduced-motion
   behavior stays uniform.
3. Source spacing and radii from `EnjoyThemeTokens` (`.space8`, `.space12`,
   `.radiusMd`, `.radiusXl`, …) — see [app-ui.md](app-ui.md#design-token-reference-enjoythemetokens).
4. Behave correctly inside a sliver parent — see [Placement rules](#placement-rules).

## Code map

| Area | Path |
|------|------|
| Shimmer core + shared ticker (public entry point) | [`lib/core/theme/widgets/skeleton.dart`](../../lib/core/theme/widgets/skeleton.dart) |
| Sliver-safe presets | [`lib/core/theme/widgets/skeleton_presets.dart`](../../lib/core/theme/widgets/skeleton_presets.dart) |
| Scrollable / detail presets | [`lib/core/theme/widgets/skeleton_scrollable_presets.dart`](../../lib/core/theme/widgets/skeleton_scrollable_presets.dart) |
| Home recents tile placeholder | `_HomeRecentGridSkeletonTile` in [`home_screen_loading.dart`](../../lib/features/library/presentation/home_screen_loading.dart) |
| Tests | [`test/core/theme/skeleton_layout_test.dart`](../../test/core/theme/skeleton_layout_test.dart), [`test/features/settings/presentation/sections/settings_loading_states_test.dart`](../../test/features/settings/presentation/sections/settings_loading_states_test.dart) |

## Related

- [app-ui.md](app-ui.md) — design tokens, motion, and reduced-motion conventions.
- [features/library.md](library.md) — first-paint loading order on the Library screen.
- [features/settings.md](settings.md#account-section) — single-column / two-pane account hero loading state.
- [ADR-0093](../decisions/0093-duet-design-language.md) — Duet palette that drives `Skeleton` colors (supersedes Aurora [ADR-0089](../decisions/0089-aurora-design-language.md) and the palette / chrome / type clauses of [ADR-0083](../decisions/0083-paper-graphite-light-dark.md); ADR-0083 §3 still defines the System / Light / Dark appearance mode).
