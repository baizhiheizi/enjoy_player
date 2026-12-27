# Feature guides

Start with the feature's behavior and code map, then confirm the implementation in [`lib/features/`](../../lib/features/) and its tests in [`test/`](../../test/). See the [docs index](../README.md) for cross-feature architecture and maintenance.

## Player, transcripts, and practice

| Guide | Covers |
| --- | --- |
| [Player](player.md) | Open and resume, engine and surface lifecycle, transport, video layout |
| [YouTube](youtube.md) | WebView playback, login, captions, startup recovery |
| [Transcript](transcript.md) | Track selection and import, cue rendering and editing, auto-translation, word timings and IPA |
| [ASR](asr.md) | Generating transcripts from media, audio extraction, failure handling |
| [Echo](echo-mode.md) | Loop boundaries, pause and rewind, clip export |
| [Shadow reading](shadow-reading.md) | Microphone recording, take previews, pitch contour, pronunciation assessment |
| [Pronunciation checkup](pronunciation-checkup.md) | Focus phoneme checkups, three-drill practice, unseen retest, before/after history |
| [Dictation](dictation.md) | Dictate lens, voice and typed attempts, scoring and history |
| [Dictionary lookup](dictionary-lookup.md) | Transcript selection, source and target catalogs, definitions and contextual translation |
| [Craft](craft.md) | Enjoy Cloud workbench, voice and text input, rewritten audio and practice |
| [Share poster](share-poster.md) | Practice poster capture, quote selection, and export |

## Library and account data

| Guide | Covers |
| --- | --- |
| [Library and Home](library.md) | Media import and relink, thumbnails, recent items, edit and delete |
| [Cloud library](cloud.md) | Browse remote media and opt into adding items locally |
| [Discover](discover.md) | YouTube feeds, channel subscriptions, cache and library membership |
| [Vocabulary](vocabulary.md) | Add and save words, contexts, spaced review, Anki export |
| [Sync](sync.md) | Upload queue, cursor pulls, retries, and conflict policy |
| [Local database recovery](local-database-recovery.md) | Startup detection and reset flow |
| [Community](community.md) | Activity card on signed-in Home |

## Shell, settings, and services

| Guide | Covers |
| --- | --- |
| [App UI](app-ui.md) | Duet tokens and widgets, adaptive layout, shell and navigation |
| [Skeleton loading](skeleton-loading.md) | Shared placeholders, shimmer, and sliver-safe placement |
| [Hotkeys](hotkeys.md) | Keyboard commands, dispatch, scopes, and customization |
| [Settings](settings.md) | Preferences, recording input, developer settings, and navigation |
| [Onboarding](onboarding.md) | In-app tips and completion state |
| [Auth and profile](auth.md) | Sign-in, deep links, profile, and secure storage |
| [AI capabilities](ai.md) | Enjoy Worker, BYOK settings, and failure mapping |
| [Credits usage](credits-usage.md) | Usage audit, filters, and credit packages |
| [Subscription](subscription.md) | Tier status, checkout, and platform differences |

## Platform, distribution, and support

| Guide | Covers |
| --- | --- |
| [Linux platform](linux-platform.md) | AppImage, source build, and runtime availability |
| [Network proxy](network-proxy.md) | System, manual, and direct modes |
| [App updates](update.md) | Distribution channels, update feeds, and update prompts |
| [Landing page](landing.md) | Downloads, release manifests, screenshots, and deployment |
| [Diagnostics](diagnostics.md) | Runtime logs and report export |
| [Analytics](analytics.md) | Event catalog and opt-out |
