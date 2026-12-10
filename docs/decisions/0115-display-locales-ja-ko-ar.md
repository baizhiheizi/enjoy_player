# ADR-0115: Japanese, Korean, and Arabic display locales (Arabic ships RTL)

## Status

Accepted — 2026-12-10. Amends [ADR-0090](0090-one-language-descriptor-row.md)
(one new derivation, the `display` flag) and resolves the Arabic-UI follow-up
deferred by [ADR-0114](0114-arabic-native-language.md).

## Context

Issue #1642: the app UI shipped in en-US / zh-CN only, so a Japanese, Korean,
or Arabic speaker learning English got a mismatched interface. Three gaps
blocked parity: (1) no display-locale membership for ja/ko/ar at all — the
Settings picker derives from `kAppDisplayLocales`, which held two literals;
(2) first run fell through to `zh-CN` for every device language, because the
default locale was hard-wired and Flutter's resolution used the
`preferred-supported-locales` head; (3) Arabic additionally needs an RTL
layout pass (hardcoded `left`/`right` idioms), fonts Geist/Literata do not
carry (no Arabic glyphs), and complete ARB translations (~1500 strings per
locale).

## Decision

1. **Display membership is a descriptor flag.** `LanguageDescriptorRow`
   gains `display: bool` (default `false`); `kAppDisplayLocales` derives
   from the `display: true` rows in table order — `en-US`, `zh-CN`, `ar-EG`,
   `ja-JP`, `ko-KR` — following ADR-0090's one-table rule instead of a
   second literal list. Canonical regions align with the existing descriptor
   rows (`ja-JP`/`ko-KR` focus rows; `ar-EG`, the first Arabic row per
   ADR-0114), so picker labels, `@@locale`s, and intl formatting all key off
   the same tag. Native/focus membership is unchanged: ja/ko do not become
   native rows here (that follow-up is deliberately separate), and display
   membership implies nothing about learning catalogs.
2. **First run resolves the device language.** A stored or profile locale
   always wins. With none, `AppPreferencesCtrl` resolves through
   `resolveDisplayLocaleForDeviceLocales` over `PlatformDispatcher.locales`
   (exact language+region, then language — an `ar-SA` device gets the
   `ar-EG` UI — then the `zh-CN` product default, unchanged). Both
   `MaterialApp` branches pass `resolveSupportedDisplayLocale` as
   `localeResolutionCallback`, canonicalizing any requested locale onto
   `kAppDisplayLocales ∩ supportedLocales`, so the loading branch (no stored
   locale yet) also opens in the device language.
3. **Each locale ships a complete ARB.** `app_ja_JP.arb`, `app_ko_KR.arb`,
   and `app_ar_EG.arb` translate every English template key. Japanese was
   machine-drafted with placeholders and brand terms masked; Korean and
   Arabic were hand-translated; all three are placeholder-parity verified
   (see `test/l10n/display_locale_coverage_test.dart`, which fails
   CI on a missing key, a dropped placeholder, or a leaked mask token —
   the guardrail the untranslated-messages report never enforced). ICU
   plurals are hand-authored per locale: ja/ko take `other` (with explicit
   `=0` where English has one); Arabic carries all six CLDR categories.
   Native-speaker review of the drafts is ongoing debt, tracked as
   copy fixes, not as missing keys.
4. **Arabic fonts are bundled; JP/KR fonts stay platform-resolved.**
   Noto Sans Arabic (UI sans fallback) and Noto Naskh Arabic (serif/display
   fallback, where Literata has no glyphs) ship as declared multi-weight
   families (400/500/600, OFL) — platform Arabic coverage is too uneven
   (notably Linux) for typographic consistency. Japanese/Korean keep the
   long-standing name-only pattern: `fontFamilyFallback` entries for
   Hiragino/Yu Gothic/Meiryo (JP), Malgun Gothic/Apple SD Gothic Neo (KR),
   and the Noto CJK JP/KR families join the SC lists, and the Linux
   fontconfig strong matches gain the JP/KR/Arabic families. Bundling
   JP/KR would cost ~40 MB for coverage every platform already provides.
5. **RTL mirrors layout, never media physics.** Hardcoded LTR idioms migrate
   to directional APIs (`EdgeInsetsDirectional`, `AlignmentDirectional`,
   `PositionedDirectional`, `BorderDirectional`, `TextAlign.start/end`);
   `Row`/`Column` mirroring then does the rest, including the player side
   margin, the transcript splitter (drag sign flips so the panel follows
   the pointer), and end-anchored popovers (`AnchoredPopoverRoute` accepts
   `AlignmentGeometry` and mirrors its slide offset). Deliberate physical
   exceptions: media timelines, scrubbers, the sentence ruler, and pitch
   contours keep their LTR time axis; play/skip glyphs never mirror; the
   video surface host keeps measured-rect coordinates; the import menu's
   anchor-rect insets stay physical. Glyphs whose meaning is directional
   (back, disclosure and forward chevrons/arrows) mirror via
   `IconData.matchTextDirection` variants on `EnjoyIcons`.

## Consequences

- Japanese, Korean, and Arabic speakers get a fully localized UI; Arabic
  users additionally get mirrored chrome. Mixed-content surfaces (English
  transcript text inside RTL chrome) rely on Flutter's bidi paragraph
  handling, which is correct by default — the migration risk was layout,
  addressed above.
- The display pickers (Settings and Profile preferences) gain three entries
  with no UI code change, because both derive from `kAppDisplayLocales`.
- A new English string now fails CI until it is translated into ja/ko/ar
  (conventions already required it; the coverage test enforces it). The
  pre-existing zh translation debt stays tracked by
  `tool/untranslated_messages.json` and is not pinned by the test, because
  `app_zh_CN.arb` is an override subset of `app_zh.arb` by design.
- Binary size grows by the six bundled Arabic font files (~1.2 MB).
- iOS/macOS declare the new localizations (`CFBundleLocalizations`,
  `knownRegions`) so the system language pickers list them.
- Follow-ups deliberately out of scope: ja-JP/ko-KR as *native* languages
  (small flag flip + tests, per #1642), and native-speaker copy review.

## Alternatives considered

- *Bare `ja`/`ko`/`ar` display locales* — rejected: canonical regions align
  with the descriptor rows, picker labels, and intl locale names, and the
  language fallback in the resolvers already maps bare/foreign-region
  requests (`ar-SA`, `zh-Hans`) onto them.
- *Phased PRs per locale* — the issue sequences ja/ko before Arabic RTL, but
  the plumbing (derivation, resolution, guardrail, fonts) is shared, so one
  PR lands it once; the phases remain separable in git history by file.
- *Platform fonts only for Arabic* — rejected for the Linux/Windows
  coverage variance above.
- *Bundle Noto Sans JP/KR subsets* — rejected (~40 MB); every platform
  ships CJK faces, Android included.
- *Mirror the media timeline in RTL* — rejected: players (including
  Arabic-localized platform players) keep the scrubber LTR; only chrome
  mirrors.

## Artifacts

- [#1642](https://github.com/baizhiheizi/enjoy_player/issues/1642) — feature request
- [ADR-0090](0090-one-language-descriptor-row.md) — descriptor derivation this extends
- [ADR-0114](0114-arabic-native-language.md) — Arabic native rows; UI deferred there
- [ADR-0095](0095-declared-font-families-and-linux-cjk-fallback.md) — declared font families
