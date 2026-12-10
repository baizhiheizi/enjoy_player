# ADR-0114: Arabic as a native language without pronounce

## Status

Accepted — 2026-12-10. Amends [ADR-0090](0090-one-language-descriptor-row.md)
(`pronounce == lookup` becomes `pronounce ⊆ lookup` with a documented pending
set) and resolves the Arabic follow-up named in
[ADR-0042](0042-multi-language-lookup-catalog.md).

## Context

Issue #1639 asks for Arabic as a native language for English learners: the
native language is the lookup / dictionary / Craft translation *target*, so an
Arabic speaker learning English currently gets Chinese as the only alternative
and cannot select Arabic anywhere.

The backend already accepts Arabic: the Rails API's translation allowlist
includes `ar` (region-stripped), and the dictionary / chat endpoints are LLM
calls that take language codes in their prompts. The only server gap is the
`/v1/ai/pronounce` voice allowlist (15 locales, no `ar-*`), which gates the
client's `pronounce` descriptor flag ([ADR-0087](0087-norwegian-bokmal-language-catalog.md)
sequencing: the client flag may only flip after the server ships).

## Decision

1. **Promote both `ar-EG` and `ar-SA`** to `native: true` + lookup rows
   (`lookupLabel` endonyms), placed after `zh-CN` so the load-bearing table
   order keeps `en-US` / `zh-CN` first (`allowedNativeTags` and the default
   native for existing users are unchanged). Two variants follow the
   `es-ES` / `es-MX` precedent and match Azure's per-region Arabic voice
   split (`ar-EG` Salma/Shakir, `ar-SA` Zariyah/Hamed) for the later
   pronounce wave.
2. **`pronounce` stays `false` on both rows**, deliberately diverging from
   the ADR-0090 parity policy. The pin test becomes subset + pending-set:
   lookup rows without pronounce membership are exactly `{ar-EG, ar-SA}` and
   the pending set may only shrink after the Rails `/pronounce` allowlist
   ships `ar-EG` / `ar-SA` voices. `resolvePronounceLocale` returns `null`
   for them (greyed pronounce button, no request — the resolve-first client
   never reaches the server).
3. **Primary-subtag fallback for natives.** `canonicalLookupTag` and
   `coerceNativeIfEqualsLearning` gain a native-primary fallback (`ar`,
   `ar-DZ` → `ar-EG`) mirroring `canonicalFocusLanguageTag`, so a synced
   profile carrying a bare or foreign-region Arabic tag survives instead of
   silently coercing to `zh-CN`. `ara` joins `kLanguageTagAliases` (ISO 639-2).
4. **Arabic stays out of focus / media / assessment-scope changes**: `focus`
   stays `false` (no forced-alignment eSpeak vendoring; Azure pronunciation
   assessment also reports empty phoneme/syllable fields for Arabic), and the
   Arabic UI display locale is a separate, later effort.

## Consequences

- Arabic-speaking learners pick العربية as their native language; lookup,
  dictionary, and Craft explanations target Arabic (Craft's explanation
  language needs a matching one-line server-side addition — zh → Chinese,
  everything else currently falls back to English).
- Pronounce buttons render disabled for Arabic text with the standard
  "unavailable language" tooltip until the server allowlist lands; flipping
  the flag later is one descriptor edit plus shrinking the pending set.
- Every future lookup row without server pronounce support must be added to
  the pin's pending set with a reason — the subset pin keeps the invariant
  direction (`pronounce` never outruns lookup) that ADR-0090 protected.
- First RTL lookup target: Flutter's bidi default handles paragraph-level
  Arabic in the lookup sheet / flashcards; mixed-content rows still need a
  manual visual pass, and an Arabic UI display locale (RTL chrome, fonts,
  ARB translation) remains a separate project.

## Alternatives considered

- *Single canonical `ar-EG`* — rejected; the es-ES/es-MX precedent and Azure's
  regional voice split favor offering both MSA-leaning variants up front, and
  the exact-match native coercion would have needed the primary fallback
  anyway.
- *Wait for the Rails pronounce allowlist and ship all flags at once* —
  rejected; it delays the actual user value (Arabic translations) behind an
  unrelated deployment, and the pin change keeps the sequencing explicit.
- *Relax `native ⊆ lookup` instead* — rejected; the native picker is useless
  without the native language appearing as a lookup target, so lookup
  membership is the load-bearing half of the invariant.

## Artifacts

- [#1639](https://github.com/baizhiheizi/enjoy_player/issues/1639) — feature request
- [ADR-0087](0087-norwegian-bokmal-language-catalog.md) — server-before-client pronounce sequencing precedent
- [ADR-0090](0090-one-language-descriptor-row.md) — descriptor table and the parity pin this amends
