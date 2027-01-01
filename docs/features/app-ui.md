# App UI — Duet Design System

**Status**: Implemented ([ADR-0093](../decisions/0093-duet-design-language.md); replaces Aurora [ADR-0089](../decisions/0089-aurora-design-language.md), which was never released).

## Design direction

**Duet — two voices, flat ground.** Material is the widget toolkit, not the look: no ink ripples, continuous (superellipse) corners, flat surfaces with line borders and the lift shadow instead of elevation, one icon family, and one motion language on every platform. **Blue (original)** is the original speaker — playback, the spoken word, reference pitch, Listen; **violet (you)** is the learner — the Echo loop, Record, takes, your pitch. The brand gradient between them is Enjoy itself (logo, Play, primary buttons, goal ring, Pro). Everything else is ink. Modes are lenses: Listen reads like a book; Echo grows the loop in place and fades the rest. Feedback lands on the words (karaoke underline, hide-text shapes, practiced dots), never in chrome.

**Color** (`AppColors` in `lib/core/theme/colors.dart`, role tokens on `EnjoyThemeTokens`; Duet values per [ADR-0093](../decisions/0093-duet-design-language.md), values from [`tokens.json`](../design/duet/tokens.json)):
- **Flat neutrals** — one **ground** for sidebar and pages (light `#F5F6F8`, dark `#0E1014`), `paper` cards, `raised` menus / dialogs, `sunk` control fills, `line` separators; text inks `ink` / `ink2` / `ink3`. No floating content panel, no glass surfaces.
- **Two voices** — **original** blue (`original` / `originalInk` / `originalSoft`) is the original speaker: playback, the spoken word, reference pitch, Listen. **You** violet (`you` / `youInk` / `youSoft` / `youLine` / `onYou`) is the learner: the Echo loop, Record, takes, your pitch, notes. The voices keep a ~1.9:1 lightness gap in both themes and never rely on hue alone (translucent layer vs solid).
- **Brand** — the gradient between the voices: `brand` `#2563EB → #7C3AED` (`t.brand`) for Play, primary buttons, Pro, Upgrade; `logo` `#4797F5 → #A855F7` (`t.logo`) for the mark, goal ring, credits meter, avatar ring, generated covers. `brandInk` / `brandSoft` carry selected rows and tabs.
- **Material `ColorScheme`** (`AppColors.colorScheme`) maps onto Duet: `primary`/`onPrimary` = `brandInk` / white (dark `ground`), `primaryContainer` = `brandSoft`, `secondary` = `original`, `tertiary`/`onTertiary` = `you`/`onYou`, `error` = `danger`, `surface` = `ground`, `surfaceContainer*` = `paper`/`raised`/`sunk`, `onSurface`/`onSurfaceVariant` = `ink`/`ink2`, `outline`/`outlineVariant` = `ink3`/`line`, `scrim` = the `scrim` token. Filled action buttons never take `ColorScheme.primary` — `EnjoyButton` owns its fills.
- **Component accents** — switches, radios, and checkboxes use `brandInk`; input focus borders (`app_theme_inputs.dart`), sliders, text selection, and the sentence ruler use `original`. Dialogs sit on `raised` at radius 24 with the `scrim` token; sheets use radius 26; menus use `raised` + the float shadow; tooltips are ink-on-ground. `AppNotice` stays a dark toast in `ink`.
- **Semantic inks** — `danger` for destructive actions and errors. Scores are **uncolored**: an ink number plus a four-step meter.

## UI design principles & guardrails

These living rules apply to every new or edited screen and reflect the Duet polish passes (PRs #1757–#1765). When an older canvas board differs from a newer shipped surface, follow these rules and the matching feature guide.

### Simplicity, de-boxing & visual calm

- **Flat hierarchy, no nested borders:** Build surfaces from `ground` / `paper` / `sunk` separated by 1px `t.line` hairlines. Avoid card-inside-card borders (e.g. a bordered outer list wrapping bordered inner tiles — use a single grouped surface with hairline dividers instead, as in `DictationList`).
- **One calm callout, not stacked banners:** Consolidate related informational notices into one quiet container instead of stacking multiple full-width tinted banners (as in `AiProvidersScreen`).
- **Quiet default/secondary controls:** Demote resting defaults and helper actions (default `1.0×` speed, Paste, dismiss icons) to light ghost/outlined styling so primary actions and learning content stay dominant.
- **No duplicate dismissal actions:** Keep one clear close affordance per modal column (e.g. a top-right close button or header Cancel) — never pair a top-right close icon with a redundant bottom full-width Close button.

### Progressive disclosure over persistent rule copy

- Do not clutter empty or default states with multi-line internal routing explanations, rule summaries, or resting `0` counters. Surface contextual notices and character counts only when the learner approaches or crosses a real threshold (as in `CraftTextComposerSheet`).

### One primary brand CTA & strict two-voice color discipline

- **At most one `EnjoyButton.brand` per screen or active tab.** Do not render a page-level brand button alongside a tab-level brand button (e.g. the mobile Vocabulary due-review CTA renders on the Words tab only).
- **Respect voice roles:** Use `original` blue (`t.originalSoft` / `t.originalInk`) for playback and pronunciation controls (`PronounceIconButton`, `LookupPronouncePill`, `TodayFivePlayOriginalPill`), and `you` violet (`t.youSoft` / `t.youInk` / `t.you`) for learner recording/echo controls — never Material `TextButton` with `ColorScheme.primary` (`t.brandInk`).
- **Consistent superellipse chrome:** Use `ShapeDecoration` + `RoundedSuperellipseBorder` everywhere; do not introduce raw `BoxDecoration` cards with circular `Border.all`.

### Symmetric modals, aligned rows & form ergonomics

- **Symmetric composer/editor headers:** Use a directional `Cancel | Title | Primary Action` header (`NavigationToolbar` / `AlignmentDirectional`) so the bottom toolbar remains light and single-row.
- **Match peer control heights:** Controls sharing a `Row` or `Wrap` must share one height (`t.controlHeightSm` = `32`, `t.controlHeight` = `40`, or `t.iconButtonSizePhone` = `44` for phone touch targets) — never mix mismatched heights on the same row.
- **Keep validation errors out of button alignment:** Render inline error messages *below* an input + submit-button `Row` rather than inside `InputDecoration.errorText` beside a bottom-aligned button (which shifts the button downward when an error appears, as fixed in `SpeechDnaRetestSection` and `LlmByokForm`).
- **Disable invalid confirms:** Disable primary confirm actions when required inputs are empty rather than silently ignoring taps (as in `ImportSubtitlePreviewDialog`).

### Flutter layout & theme pitfalls

- **Frameless `TextField` full override:** `lib/core/theme/app_theme_inputs.dart` globally sets `filled: true`, `contentPadding`, and all six borders (`border`, `enabledBorder`, `focusedBorder`, `disabledBorder`, `errorBorder`, `focusedErrorBorder`). Any frameless `TextField` inside a card, composer canvas, or OTP overlay **must** explicitly set `filled: false`, `contentPadding: EdgeInsets.zero` (or explicit tight padding), and `InputBorder.none` on **all six** border properties. Setting only `border: InputBorder.none` leaks the `original` focus border, disabled outline, fill, and double padding.
- **Never put an un-width-bounded `Container(alignment: ...)` inside a `Wrap`:** `Wrap` passes a bounded `maxWidth`, so `Container(alignment: Alignment.center)` stretches across the entire row and forces a line break (the Craft `1.0×` speed-pill bug). Use `Center(widthFactor: 1, heightFactor: 1)` or `Row(mainAxisSize: MainAxisSize.min)` instead.
- **Breakpoint on inner width, not raw viewport width:** Derive card/form breakpoints from actual inner content width (subtracting `EnjoyPageMetrics` gutters and card padding), without mounting nested `LayoutBuilder`s inside `EnjoyPage` bodies (see [Page bodies must not host their own `LayoutBuilder` sizing](#page-bodies-must-not-host-their-own-layoutbuilder-sizing)).

### Narrow-phone, large-text, short-window & RTL resilience

- Verify changed UI at `360–375px` phone width, `1.6×` text scale, short desktop windows (`1280×400`), light & dark themes, and RTL (`ar-EG`).
- Wrap ellipsizing `Text` inside `Row` pills/footers with `Flexible` / `Expanded` or switch to `Wrap`. **Never ellipsize monetary totals or key numbers** — let them wrap with full digits visible (`RenderParagraph.didExceedMaxLines == false`, as in `PrepaidPanel`).
- Keep compact phone header capsules concise (e.g. `CraftVoiceSpec.compactLabel` such as `Ava · US`) while preserving full names in tooltips and semantics.
- Cap dialog content widths within `AlertDialog` inset + content padding on `360px` phones (`<= width - 96`, as in `AsrLongMediaDialog`), and wrap tall desktop modal loaders in `Flexible` so short windows never overflow (as in `PracticePosterPreviewSheet`).
- Keep copy honest and concise: never hardcode button colors or layout details into shared placeholders; use concise action labels (`Paste`, not `Paste from clipboard`); use directional APIs (`EdgeInsetsDirectional`, `AlignmentDirectional`, `NavigationToolbar`); and translate every ARB change across all 5 shipped locales.

### Typography

- UI (body, labels, buttons, nav): **Geist** 400 / 500 / 600.
- Display (page titles, hero figures, empty-state titles): **Literata** 500. `enjoyDisplayStyle(size:)` for one-off display moments (defaults to weight 500).
- Mono (timestamps, durations, scores, keycaps): **Geist Mono** 500 / 600 with tabular figures — `enjoyMonoStyle()`.
- Transcript body: **Literata** 400 / 500 (default on, toggleable) + Noto Serif CJK; secondary track and IPA: Noto Sans 400.
- CJK UI falls back to installed platform faces (`kCjkSansFallbacks` / `kCjkSerifFallbacks`, SC first then JP/KR platform names) — no extra downloads. Arabic UI falls back to the bundled **Noto Sans Arabic** (`kArabicSansFallbacks`) and serif/display slots to **Noto Naskh Arabic** (`kArabicSerifFallbacks`), because Geist/Literata carry no Arabic glyphs (ADR-0115).
- Scale (tokens.json → typography.scale): body 14.5 / 1.55, button 14 / 600, nav 14 / 500, caption 12.5, overline 11 / 600 caps 0.09em, time 12.5 mono / 500, score 13 mono / 600, keycap 10.5 mono / 500.

**Declared families** ([ADR-0095](../decisions/0095-declared-font-families-and-linux-cjk-fallback.md)): the bundled Geist / Geist Mono / Literata / Noto Sans files are also declared in `pubspec.yaml` as the multi-weight families `kGeistFamily`, `kGeistMonoFamily`, `kLiterataFamily` and `kNotoSansFamily`, and `typography.dart` addresses them by name. Use `style.copyWith(fontWeight: …)` freely; it selects the matching face. A `google_fonts` style is pinned to the one variant it was created with, so don't build theme styles through `GoogleFonts.*` again. On Linux, system-family names in `fontFamilyFallback` are not applied by the engine, so CJK glyphs come from fontconfig's per-character fallback. The runner points `FONTCONFIG_FILE` at `data/fontconfig/fonts.conf`, which keeps that fallback on CJK sans faces at every weight. Without it, weight 600 resolved to Noto Serif CJK SemiBold.

**Font delivery** (issue #810, #818): every variant the app requests — Geist 400/500/600, Geist Mono 500/600, Literata 400/500/600, Noto Sans 400, Noto Sans Arabic 400/500/600, Noto Naskh Arabic 400/500/600 — ships in `assets/fonts/google_fonts/` in the google_fonts asset layout (filenames use the package's camelCase family ids, e.g. `GeistMono-Medium.ttf`), so the first theme build loads them from the bundle instead of fetching fonts.gstatic.com: no first-run FOUT / full-app relayout, correct fonts offline. `OFL-*.txt` files carry each family's license.

`GoogleFonts.config.allowRuntimeFetching = false` is set in `lib/main.dart`, so no font can ever trigger a runtime download. This is possible because **CJK is addressed by name, never through `google_fonts`**: the ~40 MB Noto SC/Kr/Jp variants are neither bundled nor loaded, and instead appear in `fontFamilyFallback` as the plain family ids `kCjkNotoSansFallbacks` / `kCjkNotoSerifFallbacks` (`NotoSansKR`, `NotoSansSC`, `NotoSansJP`, `NotoSerifKR`, `NotoSerifSC`, `NotoSerifJP`) plus the assembled `_kTranscriptSansFallbacks` / `_kTranscriptSerifFallbacks` (CJK then Arabic). A `fontFamilyFallback` entry is resolved by the platform font matcher, so an absent family is skipped at no cost and the installed-platform lists `kCjkSansFallbacks` / `kCjkSerifFallbacks` take over. Do **not** reintroduce `GoogleFonts.notoSerifSc().fontFamily`-style lookups to "get" a family name — building the `TextStyle` to read `.fontFamily` is what forced the multi-megabyte fetch and a font registration on the text build path, once per transcript line. **Every** entry in those two lists must be a literal, including `'Geist'`, for the same reason. When adding a weight or family to `typography.dart`, bundle the matching file, declare it under `fonts:` in `pubspec.yaml`, add it to `_bundledVariants` in [`test/core/theme/bundled_google_fonts_test.dart`](../../test/core/theme/bundled_google_fonts_test.dart), and, for a new family, extend [`test/core/theme/bundled_font_families_test.dart`](../../test/core/theme/bundled_font_families_test.dart).

### Icons

One stroke family — **Phosphor** (MIT) vendored as `PhosphorRegular` / `PhosphorFill` / `PhosphorBold` fonts in `assets/fonts/phosphor/`, exposed as semantic `const IconData` on **`EnjoyIcons`** (`lib/core/theme/enjoy_icons.dart`). Outline at rest, `…Fill` for selected / active. Do not use Material `Icons` in `lib/`. `EnjoyChromeIcon(glyph, filled:)` renders the same family for shell / transport glyphs.

### Shape, depth, interaction, motion

- Radii `6 / 8 / 12 / 16 / 22 / 30 / pill` (`radiusXs … radius2xl`), always via `RoundedSuperellipseBorder` / `ClipRSuperellipse` (`enjoyShape()` in `app_theme.dart`).
- Depth: `t.shadowLift` (resting cards), `t.shadowFloat` (floating chrome), `t.shadowPopover`; dark surfaces get a lit hairline instead of heavy shadow. Multi-layer optical shadows (`elevation.dart`) omit white spread halos in dark mode.
- Interaction: `EnjoyPressable` (press-scale, quiet hover / press wash, focus ring, keyboard activation, haptics). `NoSplash` globally. `EnjoyScrollBehavior` disables Android overscroll stretch/glow and keeps bouncy physics on Apple platforms vs clamping elsewhere.
- Motion: `EnjoyThemeTokens.ease` (soft landing) and `.emphasized` (selection travel); `motionFast 160 / Medium 220 / Standard 280 ms`. Page transition = `EnjoyGlidePageTransitionsBuilder` everywhere except iOS (`CupertinoPageTransitionsBuilder`). `MediaQuery.disableAnimations` respected.

**Enforcement (issue #793).** The shape / depth / interaction / type / icon rules above are pinned by `test/core/theme/duet_design_language_test.dart`, which walks `lib/` and fails on a re-introduced `InkWell(` (a Material ink ripple), a Material `Icons.` reference, a Material `SegmentedButton` anywhere in `lib/` (no exemptions — use `EnjoySegmentedControl` or `EnjoyDropdownField`), a raw `fontFamily: 'monospace'` (bypasses Geist Mono — use `enjoyMonoStyle()`), a literal `Color(0x…)` outside `lib/core/theme/` (`app_notice.dart` remains exempt under its historical ADR-0089 §9 dark-toast rationale), `print(`, `BackdropFilter` / `ImageFilter.blur` in player/transcript/shadow reading, or deleted Aurora symbols.

## Theme mode

Duet light + dark `ThemeData` (`buildAppTheme(Brightness)`, ADR-0093); `duet_tokens_test.dart` pins each theme's values to `tokens.json`. `MaterialApp.themeMode` follows persisted `prefs.theme_mode` (`system` | `light` | `dark`, default **system**). Settings → Appearance exposes the three options. See [ADR-0083](../decisions/0083-paper-graphite-light-dark.md) (supersedes [ADR-0011](../decisions/0011-dark-mode-only.md)).

## Localization formatters

Number and date formatting goes through two shared, process-level memo caches — [`lib/core/format/cached_number_format.dart`](../../lib/core/format/cached_number_format.dart) (`cachedDecimalPattern`, `cachedNumberFormat`) and [`lib/core/format/cached_date_format.dart`](../../lib/core/format/cached_date_format.dart) (`cachedDateFormat`). Both key on the **canonicalized** locale, so `zh-CN` and `zh_CN` share one entry instead of two.

`cachedDateFormat` takes a space-separated list of CLDR skeletons (`'yMMMd jm'`), and every part resolves through the locale's preferred pattern — the output is byte-identical to `DateFormat.yMMMd(locale).add_jm()`.

**Call sites key on the app's display locale**, not intl's process default: widget code passes `Localizations.localeOf(context)` (or `AppLocalizations.localeName` where no `BuildContext` is available). The app's display locale is the user's pick (default `zh_CN`), while `Intl.getCurrentLocale()` returns intl's built-in **`en_US`** — nothing in the app calls `findSystemLocale()` or sets `Intl.defaultLocale`, so that value never follows the user's pick. A surface keyed on it renders hardcoded English whatever language the UI is in, and must not key a formatter.

**Regression checks:** [`test/core/format/cached_date_format_test.dart`](../../test/core/format/cached_date_format_test.dart) pins the shared date cache (instance identity, locale canonicalization, byte-identical output against every constructor shape it replaces) and [`test/core/presentation/date_format_caches_shapes_test.dart`](../../test/core/presentation/date_format_caches_shapes_test.dart) pins each dated surface against fresh per-row construction. The display-locale rule is pinned by widget tests that set the app locale to `zh_CN` while intl's default stays `en_US` — [`test/features/credits/presentation/credits_usage_screen_test.dart`](../../test/features/credits/presentation/credits_usage_screen_test.dart) — because `en` and `en_US` share identical CLDR skeletons, so only a locale that differs from `en_US` can tell the two apart.

## Display locales and RTL (ADR-0115)

The UI ships in five display locales — `en-US`, `zh-CN`, `ar-EG`, `ja-JP`, `ko-KR` — derived from the `display` flag on the one descriptor table ([`language_descriptor.dart`](../../lib/domain/language_descriptor.dart)); `kAppDisplayLocales` is derived, never restated. Each non-English locale ships a single base ARB (`app_zh.arb` / `app_ja.arb` / `app_ko.arb` / `app_ar.arb`) translating every template key, and Flutter resolves regional display locales (`zh_CN`, `ja_JP`, `ko_KR`, `ar_EG`) to those base localizations via language fallback (Japanese machine-drafted, Korean and Arabic hand-translated, ICU plurals hand-authored per locale — Arabic carries all six CLDR categories; native-speaker review is ongoing copy debt). [`display_locale_coverage_test.dart`](../../test/l10n/display_locale_coverage_test.dart) pins key-set, placeholder parity, and fallback resolution for all four base ARBs, so a new English string fails CI until translated everywhere.

First run (no stored/profile locale) resolves the device language via `resolveDisplayLocaleForDeviceLocales` — exact, then by language (`ar-SA` → `ar-EG`), then the `zh-CN` default — and both `MaterialApp` branches pass `resolveSupportedDisplayLocale` as `localeResolutionCallback`. Stored/profile values always win over the device.

Arabic mirrors chrome to RTL. Layout code uses directional APIs (`EdgeInsetsDirectional`, `AlignmentDirectional`, `PositionedDirectional`, `BorderDirectional`, `TextAlign.start/end`); directional glyphs (back/disclosure/forward chevrons and arrows) use the `…Directional` `EnjoyIcons` variants (`IconData.matchTextDirection`). Media physics stays physical by design: timelines/scrubbers/sentence ruler/pitch contours keep their LTR time axis, play/skip glyphs never mirror, the video surface host keeps measured coordinates, and anchor-rect menu insets stay physical. `test/core/theme/rtl_directionality_test.dart` pins the switch thumb, back chevron, disclosure chevron, and end-anchored popover under `ar_EG`.

## Startup preferences

`AppPreferencesCtrl` ([`lib/core/application/app_preferences_provider.dart`](../../lib/core/application/app_preferences_provider.dart)) resolves the four shell preferences — `prefs.locale`, `prefs.learning_language`, `prefs.native_language`, `prefs.theme_mode` — before the app renders its router, so its reads sit on the **signed-in cold-start critical path**.

The controller reads all four with **one** `settings` query — `SettingsDao.readSettings` issues a single `WHERE key IN (…)` — instead of four per-key round trips. Each key still resolves through its own codec and falls back to its declared default when its row is missing, exactly like a single `readSetting`.

The canonicalization writes (persisting a non-canonical language tag or locale back to the DB) stay **awaited** inside the build: they only fire when a stored value is not canonical, and awaiting them keeps the persisted value consistent with the state the app just rendered.

**Regression checks:** [`test/core/application/app_preferences_provider_test.dart`](../../test/core/application/app_preferences_provider_test.dart) counts the `settings` SELECTs through a Drift `QueryInterceptor` and pins the count at **one**; [`test/data/db/daos/settings_dao_test.dart`](../../test/data/db/daos/settings_dao_test.dart) pins the bulk read's defaults and per-key codec decoding.

## Navigation

- **Mobile**: `EnjoyBottomNav` — a solid full-width paper bar (`64pt` content height, matching `bottomNavHeight`, plus the real bottom safe inset) with a top `line`. The selected tab gets a 52×30 `brandSoft` pill, a filled glyph in `brandInk`, and a 600 label. **Four** destinations: Home, Library, Craft, **Profile** (Settings is reached from the top-right gear icon on Profile, carrying the update dot when an update is available); the update badge stays on Profile. Profile stays selected across the screens it opens — `/settings`, `/subscription`, `/credits`, and `/vocabulary`; Library stays selected on `/library`, `/cloud`, and `/discover`. Bottom-nav `/craft` keeps the bar visible, while contextual player-launched Craft (`/player/:mediaId/craft` or `/craft?from=player`) hides it. `RootShell` mounts it as `Scaffold.bottomNavigationBar` with `extendBody`; the routed body reserves `rootShellBottomNavClearance`.
- **Library source switch**: inside `LibraryScreen`, a compact **Local / Cloud** capsule (`LibrarySourceToggle`) sits beside a **Discover** source action that opens `/discover`. Cloud mode uses `/library?source=cloud`; legacy `/cloud` redirects.
- **Desktop (≥ 900 px)**: `AppSidebar` sits on the flat **ground** with a right `line`; routed pages sit directly on the ground beside it — no floating panel. Sidebar (244px): brand row (logo + "Enjoy Player"), search field (paper, 38px, radius 11, `/` keycap), nav rows (`NavItemPill`, 38px, radius 11; the selected row is a paper plate with the lift shadow and a brandInk glyph): Home, Discover, Library, **Vocabulary** (a you-soft due-count pill from `vocabularyStatsProvider`), **Craft** (`C` keycap); footer: sync line (check + "Up to date" / counts → `/settings/sync`), **Settings** row, and `SidebarAccountChip` (34px logo-ring avatar, name, plan subtitle; Free users get a brand **Upgrade** pill). Route highlighting: `/vocabulary*`, `/craft*`, `/settings*`, `/profile` (the chip). The player and review routes still hide the sidebar.
- Page transitions: one glide everywhere, Cupertino on iOS.

## Page layout

Adaptive page families ([ADR-0055](../decisions/0055-adaptive-page-layout-system.md)):

| Kind | Width | Chrome | Examples |
|------|-------|--------|----------|
| `browse` | Centered `pageMaxBrowse` (1180) + `gutter` (40 / 16 phone) | `EditorialHeader` (gutter-aligned) | Home, Discover, Library, channel feed |
| `hub` | Centered `pageMaxHub` (840) | Editorial or `EnjoySubpageAppBar` | Profile, Settings, Subscription, Credits, Hotkeys, AI providers, Vocabulary |
| `form` | Centered `pageMaxForm` (680) | `EnjoySubpageAppBar` | Preferences, Edit Profile |
| `craft` | Centered `pageMaxCraft` (1080) | Craft header | Craft (adopted by the Craft rebuild, D4.6) |
| `auth` | Centered `modalMaxWidth` (400) | Auth scaffold | Sign-in |
| `playerChrome` | Player-owned | Player chrome | Expanded player (an ADR-0055 layout family, not an `EnjoyPageKind` value) |

`EnjoySubpageAppBar` is 64px (`subpageHeaderHeight`): a quiet back chevron and a Geist 600 title. Not-found renders the logo mark rotated 180° at 0.55 opacity over a centered 440px column with a Literata 40 title and one brand button.

Use `EnjoyPage` + `EnjoyPageMetrics` (or `pageGutterOf`) — never invent per-screen max widths or stretch form Save buttons to the full desktop pane.

### Page bodies must not host their own `LayoutBuilder` sizing

`EnjoyPage` and `Scaffold` already build their bodies inside a framework `LayoutBuilder`: the layout callback runs with render-tree mutations enabled, and a subtree that inflates there after its ancestors were laid out loses its relayout propagation (`markParentNeedsLayout` defers to the parent that is mid-callback) — the region then never lays out again, renders blank, and every pointer pass logs "Cannot hit test a render box that has never been laid out". Screens therefore take widths from the `EnjoyPageMetrics` handed to `body:` (Home's hero band does: `paneWidth - horizontalInset * 2`) instead of wrapping provider-driven cards in their own `LayoutBuilder`.

The same class of failure arrives through intrinsics: `RenderImage.computeMaxIntrinsicHeight` returns the widget's `height` verbatim, so an image given `width`/`height: double.infinity` makes any ancestor `IntrinsicHeight` query abort `flushLayout` mid-pass, which strands every render object already queued for layout that frame. `MediaCardThumbnail` consequently never passes infinite sizes to its images, and the Continue-practicing cover keeps its thumbnail under `Positioned.fill` so the image's natural size never enters intrinsic math (the cover reports its designed 230px minimum).

## System chrome

- **Mobile**: `MaterialApp.router` builder wraps content in `AnnotatedRegion<SystemUiOverlayStyle>` — transparent status bar with brightness-matched icons; system navigation bar follows porcelain / midnight.
- **Desktop**: native title bars (an integrated macOS title bar is a future option — see ADR-0089 consequences). `window_manager.setMinimumSize(880×560)`.

## Screen registry

Screens are built to their Duet boards: `renders/<Board>.webp` is the visual target, `boards/<Board>.dc.html` carries the exact values, and `boards/canvas.json` indexes every board. `tool/duet_compare.sh` pairs a running screen with its board render.

| Screen | Board(s) |
|--------|----------|
| `SignInScreen` | `SignIn`, `SignInCode` |
| `HomeScreen` | `Home` (variants `HomeDark`, `HomeFirstRun`, `HomeImport`); empty Home exposes 3 starter entry paths (`sample`, `craft`, `own_media`), and signed-in Home shows the `TodayFiveCard` primary CTA (2 yesterday + 1 lowest-score + 2 new, falling back to `assets/sample/manifest.json`) |
| `LibraryScreen` | `Library` (variants `LibraryAudio`, `LibraryCloud`, `LibraryDelete`, `LibraryImporting`) |
| `DiscoverScreen` | `Discover`, `DiscoverChannel`, `DiscoverManage` |
| `ExpandedPlayerScreen` | `Main` desktop · `Phone` mobile, with the `D*` / `P*` state boards (`DEcho`, `DScored`, `PEcho`, …) |
| `ProfileScreen` | `Profile`, `ProfileEdit`, `ProfilePrefs` |
| `SettingsScreen` | `Settings` (variants `SettingsDark`, `SettingsAbout`) |
| `VocabularyScreen` | `Vocabulary`, `VocabularyReview` |
| `NotFoundScreen` | `NotFound` |

The remaining boards map to their own surfaces by name: Craft (+ advanced / audio / history / rewrite), AI providers, Credits, Keyboard (+ cheatsheet), Review (+ back / done), Subscription (+ plans), Sync, System, TabBar, Sidebar, and the share Poster.

## Design token reference (`EnjoyThemeTokens`)

Duet tokens ([ADR-0093](../decisions/0093-duet-design-language.md)) come from [`docs/design/duet/tokens.json`](../design/duet/tokens.json); `test/core/theme/duet_tokens_test.dart` pins every color, radius, size, breakpoint, motion, opacity, and stroke value to that file in light and dark. Earlier Aurora surface aliases (`canvas`, `card`, `popover`, `hairline`, `textFaint`) have been removed; only `fill` (aliasing `sunk`) and legacy accent helpers (`echoActive`, `scoreGood` / `scoreWarn` / `scoreBad` + containers, `ccBadge`) remain — prefer the Duet names everywhere.

```
Surfaces:   ground / paper / raised / sunk / line         (sidebar+pages / cards / menus / control fill / separators)
Inks:       ink / ink2 / ink3 · primary + onPrimary (ink fill) · danger · shape · tick · scrim · video
Voices:     original · originalInk · originalSoft          (blue — playback, spoken word, reference pitch, Listen)
            you · youInk · youSoft · youLine · onYou       (violet — Echo loop, Record, takes, your pitch)
            brandInk · brandSoft                           (readable brand-gradient end)
Gradients:  brand #2563EB → #7C3AED (buttons, Pro) · logo #4797F5 → #A855F7 (mark, rings, covers) — `t.brand` / `t.logo`
Vocabulary: vocabNew / vocabLearning / vocabReviewing / vocabMastered
Spacing:    4 / 8 / 12 / 16 / 20 / 24 / 32 / 40 / 48
Radii:      keycap 5 · badge 7 · segment thumb 9 · control / segment track / input 12 · tile 14
            card 20 · cardLarge / dialog 24 · sheet 26 · pill (legacy radiusXs 6 … radius2xl 30)
Controls:   32 / 40 / 50                        (controlHeightSm / controlHeight / controlHeightLg)
Sizes:      touch 44 · icon button 40 (44 phone) · segment 38 · chip 34
            play 60 (44 phone) · record 62 (44 phone) · Echo play/pause pill 150 × 52 (38 circle phone)
Shell:      sidebar 244 · brand row 52 · tab bar 64 + safe inset · player top bar 52 (44 phone) · subpage header 64
Player:     ruler hit 22 · margin 360 · Listen column 700 · Echo column 760 · video transcript column clamp(300 px, 28 %, 380 px)
Pages:      browse 1180 · craft 1080 · hub 840 · form 680 · gutter 40 (16 phone)
Breakpoints: compact 600 · rail 900 · margin drawer 1100 · transcript side-by-side 720
Motion:     160 fast / 220 margin / 280 lens · echo lens opacity 1 / .65 / .35 / .2 · reference pitch band .35
Strokes:    reference pitch 9 · your pitch 3 · loop bracket 2 · ruler track 3 · focus ring 2
Shadows:    lift (cards) · float (chrome, popovers) · brandButton · recordButton
Remaining legacy alias: `fill` = `sunk` (use `sunk`)
```

## Widgets reference

| Widget | File | Purpose |
|--------|------|---------|
| `EnjoyIcons` | `core/theme/enjoy_icons.dart` | Semantic Phosphor glyphs (`const IconData`) |
| `EnjoyChromeIcon` | `core/theme/widgets/enjoy_chrome_icon.dart` | Shell / transport glyph enum → `EnjoyIcons` (`filled:` for active) |
| `EnjoyPressable` | `core/interaction/enjoy_pressable.dart` | Press-scale + hover wash + focus ring + keyboard activation + haptics (no ripple); wash/ring default to a superellipse from `borderRadius`, `shape` overrides it (e.g. `CircleBorder` for circular chrome) |
| `EnjoyTappableSurface` / `EnjoyTappableIcon` | `core/interaction/enjoy_tappable.dart` | Legacy API over `EnjoyPressable` / `IconButton` |
| `EnjoyButton` (`brand` / `primary` / `secondary` / `ghost` / `destructive`, `small` / `medium` / `large`, `expand`) | `core/theme/widgets/enjoy_button.dart` | Action buttons at 32 / 40 / 50, radius 12, Geist 600 14: `brand` is the gradient with a white label and the brand-button shadow (one per screen), `primary` is the ink fill, `secondary` paper + line (legacy `tonal` aliases it), `ghost` ink2 text, `destructive` solid danger with a white label |
| `EnjoyIconButton` | `core/theme/widgets/enjoy_icon_button.dart` | Square icon-only action in the same variants; 40 on desktop, 44 on phone |
| `EnjoyCard` / `enjoyCardDecoration` | `core/theme/widgets/enjoy_card.dart` | Paper card with a line outline and the lift shadow, radius 20 |
| `EnjoyAvatar` / `EnjoyTierBadge` / `EnjoyKeycap` | `core/theme/widgets/enjoy_avatar.dart` | Gradient-initial avatar with an optional logo-gradient ring, brand-gradient tier pill (`leading` icon, `padding` scale, `shape`, solid `color` override — also the sidebar Upgrade pill and the tier-catalog badges), paper keycap with a line border and 1px drop |
| `EnjoyPillBadge` | `core/theme/widgets/enjoy_pill_badge.dart` | 24px stadium status pill (ADR-0018): `emphasized` is the ink fill with a 600 paper label, the default is the quiet twin — sunk fill with an ink2 label (credits usage allowed/denied, subscription status chip). The pill fits its label unless `fillWidth` is set, which stretches it to the width its parent offers |
| `EnjoyFilterPill` / `EnjoyFilterMenu` | `core/theme/widgets/enjoy_filter_pill.dart` | Toolbar filter pill (ADR-0018): a paper plate with a line border at radius 11 and a 13.5px label. `EnjoyFilterPill` is the tappable one (label in ink3 plus an optional mono value — the credits start / end date pills); `EnjoyFilterMenu` opens a `MenuAnchor` list (label + current value in ink2, 14px chevron — the credits service type and the vocabulary status / language menus). Height defaults to the Duet `.e-field` 38px; the vocabulary board's `.e-chip` passes its 36px toolbar height |
| `EnjoyProgressRingPainter` | `core/theme/widgets/enjoy_progress_ring.dart` | Track circle + progress arc (solid color or a sweep gradient — the `logo` stops for the Today's Goal ring) — Today's Goal ring, record FAB countdown |
| `EnjoyIconTile` / `EnjoyIconTileTone` | `core/theme/widgets/enjoy_icon_tile.dart` | Icon tile for grouped lists in three tones: `neutral` (sunk / ink2), `brand` (brandSoft / brandInk), `original` (originalSoft / originalInk) |
| `EnjoySegmentedControl` / `EnjoySegment` | `core/theme/widgets/enjoy_segmented_control.dart` | Borderless sliding-thumb segmented control — tonal `sunk` track (radius 12) with a flat `raised` thumb (radius 9, no outer/inner border) (+ shared track/thumb helpers for segmented `TabBar`s) |
| `AppBackground` | `core/theme/widgets/app_background.dart` | Flat ground fill (the glow is fully deleted in Duet) |
| `EnjoyPage` / `EnjoyPageKind` | `core/theme/widgets/enjoy_page.dart`, `core/layout/enjoy_page_kind.dart` | Adaptive page scaffold + width metrics |
| `EnjoySubpageAppBar` / `EnjoyBackButton` | `core/theme/widgets/enjoy_subpage_app_bar.dart` | Push-route chrome |
| `EditorialHeader` / `EnjoyOverline` / `EnjoySectionHeader` | `core/theme/widgets/editorial_header.dart` | Literata 42 / 32 page title (+ `overline`, `subtitle`), Geist 600 11 caps eyebrow in ink3, Literata 24 section heading |
| `EmptyState` / `EnjoyIconOrb` / `EnjoyLogoMark` | `core/theme/widgets/empty_state.dart`, `core/theme/widgets/enjoy_logo.dart` | The logo's three planes at low opacity + serif title + actions (`EnjoyIconOrb` survives only for surfaces not yet rebuilt) |
| `ErrorState` | `core/theme/widgets/error_state.dart` | The centered async `error:` presentation: error glyph at 48, the message, and an optional tonal retry — the counterpart to `EmptyState`; new screens render it instead of hand-rolling the column |
| `EnjoyBottomNav` | `core/theme/widgets/enjoy_bottom_nav.dart` | Full-width paper tab bar with a top line; the selected tab gets a `brandSoft` pill, a filled `brandInk` glyph, and a 600 label |
| `NavItemPill` | `core/theme/widgets/nav_item_pill.dart` | Sidebar / settings-rail row (ADR-0018) |
| `showEnjoySheet` / `showEnjoyAdaptiveSheet` / `showEnjoyAlertDialog` / `showEnjoyDialog` | `core/theme/widgets/enjoy_modal.dart` | Popover-surface sheets / dialogs, shared scrim + `enjoyDialogAnimationStyle`; dialog titles are Literata 22 (theme `dialogTheme.titleTextStyle`) |
| `showEnjoyConfirmDialog` | `core/theme/widgets/enjoy_modal.dart` | Every yes / no confirmation: secondary Cancel + `EnjoyButton.destructive` (delete, remove, discard, sign out, reset) or `EnjoyButton.brand` confirm; resolves `true` only on confirm. `deemphasizeConfirm: true` (implies `destructive`) renders the guardrail layout for high-stakes destructive confirmations — low-emphasis error confirm leading a primary safe action — used by the subscription cancel |
| `SheetDragHandle` / `PaddedSheetDragHandle` | `core/theme/widgets/sheet_drag_handle.dart` | 36×4 `ink3` grabber |
| `SheetHeader` / `SheetHeaderStyle` | `core/theme/widgets/sheet_header.dart` | Sheet title block — drag handle + padded title (`medium` = titleMedium 600, `large` = titleLarge) + optional muted subtitle |
| `MediaCardTile` / `MediaCardRow` | `core/theme/widgets/media_card.dart` (→ `media_card/`) | Poster tile (artwork is the card) with optional discover affordances (adding scrim, in-library chip, custom `meta` slot) / list row |
| `SettingsRow` / `SettingsRowDivider` / `SettingsValuePill` | `core/theme/widgets/settings_row.dart` | Grouped-list row with icon tile, plain trailing value text (optional `mono` / `foregroundColor` / semantic `backgroundColor` pill), chevron |
| `AppNotice` | `core/notices/app_notice.dart` | Dark toast with semantic glyph |
| `Skeleton` (+ helpers) | `core/theme/widgets/skeleton.dart` (+ `skeleton_presets.dart`, `skeleton_scrollable_presets.dart`) | Shimmer placeholders; see [skeleton-loading.md](skeleton-loading.md) |
| `LoadingIcon` / `SectionLabel` | `core/presentation/` | Custom-painted 260° arc spinner (determinate + indeterminate, reduced-motion safe); in-card section label |
| `EnjoyScrollBehavior` | `core/interaction/enjoy_scroll_behavior.dart` | Suppresses Android overscroll stretch/glow globally; platform scroll physics (ADR-0018) |
| `EnjoySwitch` | `core/theme/widgets/enjoy_switch.dart` | Bespoke capsule toggle (`brandInk` fill, raised thumb, lift shadow) (ADR-0018) |
| `EnjoyCheckbox` / `EnjoyRadioDot` | `core/theme/widgets/enjoy_selection_controls.dart` | Superellipse checkbox and animated inner-dot radio (ADR-0018) |
| `EnjoyOptionRow` | `core/theme/widgets/enjoy_option_row.dart` | Single/multi-choice `EnjoyPressable` selection row with subtitle and active border (ADR-0018) |
| `EnjoySelectableOptionCard` | `core/theme/widgets/enjoy_selectable_option_card.dart` | Selectable option plate (ADR-0018): `primaryContainer` fill behind a 2px `primary` outline while selected, transparent behind a 1px `outlineVariant` outline otherwise, clipped to a superellipse and pressed through `EnjoyPressable` (`borderRadius` defaults to `radiusMd`, `semanticsLabel` optional) — the purchase modal's payment paths, processors, and duration chips |
| `enjoyFadeSlideTransition` | `core/theme/widgets/enjoy_fade_slide_transition.dart` | Shared fade + slide composition for routes, popovers, and switchers (ADR-0018): fade outside a slide from `begin` (null skips the slide, `fade: false` skips the fade), per-effect curves, durations at the call site |
| `EnjoyDropdownField` / `EnjoyLabeledField` | `core/theme/widgets/enjoy_dropdown_field.dart` | Quiet labeled form wrapper and `MenuAnchor` dropdown selector (ADR-0018) |
| `EnjoyRefreshIndicator` | `core/theme/widgets/enjoy_refresh_indicator.dart` | Duet surface-styled pull-to-refresh wrapper (`t.raised`, `t.brandInk`) (ADR-0018) |
| `AppSidebar` / `SidebarAccountChip` | `features/player/presentation/widgets/app_sidebar.dart`, `features/auth/presentation/widgets/sidebar_account_chip.dart` | Desktop navigation on the canvas |

## ADRs

- [ADR-0093](../decisions/0093-duet-design-language.md) — Duet design language (current look)
- [ADR-0089](../decisions/0089-aurora-design-language.md) — Aurora design language (superseded in part by 0093; §4 icons, §6 interaction, §7 motion stand)

- [ADR-0007](../decisions/0007-dynamic-color-from-artwork.md) — Dynamic color from artwork (superseded by 0093; the module was removed)
- [ADR-0008](../decisions/0008-light-mode-parity.md) — Light mode parity (superseded by 0011)
- [ADR-0009](../decisions/0009-platform-adaptive-shell.md) — Platform-adaptive shell
- [ADR-0011](../decisions/0011-dark-mode-only.md) — Dark mode only (superseded by 0083)
- [ADR-0083](../decisions/0083-paper-graphite-light-dark.md) — Paper / graphite light+dark + System/Light/Dark appearance
- [ADR-0055](../decisions/0055-adaptive-page-layout-system.md) — Adaptive page layout system
