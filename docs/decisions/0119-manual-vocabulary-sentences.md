# ADR-0119: Optional manual sentences and dictionary-first review

## Status

Accepted. Amends [ADR-0109](0109-manual-vocabulary-entry.md).

## Context

A learner reading outside the player may have a sentence to paste. With only a word, the initial Context tab hid the dictionary even when the lookup had finished. The API requires a UUID source and allows Video, Audio and Ebook. It accepts missing source records. Existing readers decode media and ebook locators.

## Decision

- Preserve the item-only path for absent or blank sentences. Show the dictionary directly on flip when there is no usable sentence. Treat the server's empty explanation object as missing; a dictionary response with an explicit empty senses list offers a user-initiated refresh.
- Treat a pasted sentence as a standalone plain-text reading excerpt. Use `Ebook` with a `text/plain` ebook locator and `href` of `urn:uuid:<sourceId>`. The source ID is UUID v5 in the URL namespace over `manual-sentence:` plus the full trimmed text. This distinguishes sentences sharing the first 100 characters used in the context ID. No library book or media record is created.
- Reuse `addWithContext` for the atomic insert, duplicate check, review progress preservation and sync queue. The native UI identifies this locator as manual and offers contextual translation without play or navigation controls.

## Consequences

The same word and sentence saved on two devices produce the same IDs. The API and database schema stay unchanged. Older clients and the web app may show a book icon or unknown source for these excerpts; there is no source book to open. Introducing a dedicated Manual source would require a coordinated server, web and native rollout.

## References

[Manual entry](../features/vocabulary.md#manual-add-add-word) · [Vocabulary sync](0054-vocabulary-cloud-sync.md)
