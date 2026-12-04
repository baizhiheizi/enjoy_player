# ADR-0109: Manual vocabulary entry (context-less items)

## Status

Accepted

## Context

Every vocabulary item so far came from a transcript selection: the lookup
sheet's add control writes the word **and** the media context (sentence +
locator) in one `addWithContext` transaction, and `vocabulary_contexts` is
the only place a sentence can live. Learners asked for the web app's manual
entry on the phone too — a word met while reading in another app should join
the same review queue ([everyone-can-use-english#1430](https://github.com/ZuodaoTech/everyone-can-use-english/issues/1430)).

Two shapes were possible for a word with no sentence:

1. a **synthetic context** — a `vocabulary_contexts` row with a new
   `sourceType` and a sentinel locator, so every item keeps at least one
   context;
2. a **context-less item** — the `vocabulary_items` row alone, with
   `contextsCount: 0`.

The web app (`enjoy.bot`) already implements shape 2: its `addWord`
repository function inserts the item with `contextsCount: 0`, queues the item
`create`, and returns `{ created: false }` for an existing word; its dialog
copy reads *Add a word to review it later — no context needed.*

## Decision

1. Manual entry creates a **context-less item**: `VocabularyRepository.addWord`
   inserts one `vocabulary_items` row (`contextsCount: 0`) and queues only the
   item `create`. No `vocabulary_contexts` row and no new `sourceType` /
   locator type are introduced.
2. Both write paths (`addWithContext`, `addWord`) build a new item through one
   `_insertNewItem` helper, so the new-item defaults and the UUID v5 identity
   stay single-sourced.
3. `addWord` is idempotent by identity: an existing row for
   `(normalizedWord, language, targetLanguage)` is returned untouched with
   `created: false` and writes nothing (no sync row either).
4. Input must carry a letter or a digit (`hasWordContent`) before
   `normalizeWord` runs. `normalizeWord` keeps its web-parity order (trim, then
   strip), which lets punctuation between spaces survive as a blank; the guard
   lives at the write edge rather than changing identity normalization.
5. Sync is unchanged: the item upsert/down-sync in [ADR-0054](0054-vocabulary-cloud-sync.md)
   already treats contexts as separate rows, so an item with zero contexts is
   ordinary wire data on both sides.

## Consequences

- A word added on the phone reaches the web word book, and a word added on
  the web reaches the phone, with no schema or API change.
- Every reader of contexts must keep treating "no contexts" as a state, not an
  error: the word list's second line, the flashcard front and Context tab
  (*No context available*), the Anki front and the export bundle already do.
- The Anki front of a manual word is the word alone; a rich back still depends
  on the cached dictionary explanation.
- A synthetic context would have needed a non-empty `text` (the server
  validates its presence) and a new `sourceType` / locator type that every
  decoder — `decodeLocatorFromDb` here, the web's locator reader — would have
  to learn, for no user value; rejected for that cross-device risk.
- The server needs no change: `vocabulary_items.contexts_count` already
  defaults to `0`, the model requires no context, and `POST
  /mine/vocabulary_items` upserts by id.
- Dictionary and contextual translation are not fetched at add time (the web
  does not either): the card loads the dictionary on its first flip, and a
  context-less card has no contextual translation to fetch.

## References

- Feature: [docs/features/vocabulary.md](../features/vocabulary.md)
- Schema: [ADR-0052](0052-vocabulary-local-first-schema.md)
- Sync: [ADR-0054](0054-vocabulary-cloud-sync.md)
