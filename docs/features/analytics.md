# Feature: Product analytics (PostHog)

## Summary

Enjoy Player ships opt-out-able product analytics via [PostHog](https://posthog.com) ([ADR-0086](../decisions/0086-posthog-product-analytics.md)). Capture is **on by default** with a visible switch in Settings → About → *Usage analytics*. All vendor access is confined to `lib/core/analytics/`; feature code uses the `Analytics` facade only and never imports `package:posthog_flutter`.

## Platform & build behavior

| Platform | Behavior |
|---|---|
| Android, iOS, macOS | Full capture (sessions, screens, journey events, flags) |
| Windows, Linux | Completely inert — the vendor has no native SDK there; the provider resolves a no-op before any vendor call exists |

The PostHog project key and host are compile-time values:

```bash
flutter run \
  --dart-define=POSTHOG_API_KEY=<ph_project_token> \
  --dart-define=POSTHOG_HOST=https://eu.i.posthog.com
```

No defines ⇒ no capture at all — `flutter test`, plain `flutter run`, and CI builds are inert by construction and can never pollute production data. Debug builds only capture when someone deliberately passes a (test-project) token.

Release builds get the defines automatically: the `release_*.yml` workflows inject the `POSTHOG_API_KEY` / `POSTHOG_HOST` secrets into the release scripts' env, and the scripts forward any set values as `--dart-define` (see `release_append_posthog_defines` in `.github/scripts/release_lib.sh`). Locally, export both in the shell or in `publish_env.local.sh` (see `publish_env.example.sh`) before running `release.sh`. Both values are required — a half-set config warns and ships inert.

Init is manual (`AUTO_INIT=false` in each platform manifest + `Posthog().setup()` from Dart, fired off the startup critical path in `EnjoyApp`), which is also what unlocks `onFeatureFlags` and the `beforeSend` guard.

## Identity

- Events attribute to the signed-in account's **`UserProfile.id`** (never the email — the email rides as a person property).
- Sign-out calls `reset()` so a shared device's next user is never attributed to the previous account.
- Common context registered once: `display_locale`, `learning_language`, `distribution_channel` (plus the vendor's own app-version/OS/session properties).

## Opt-out

Settings → About → **Usage analytics** (`Switch.adaptive`). Persisted as the device-global Drift key `analytics.capture_enabled` (missing ≡ on). Toggling off stops all capture immediately and survives restart; toggling on resumes in-session. The preference lives in `lib/core/analytics/analytics_capture_pref.dart`; the analytics provider applies it to the vendor, so the preference is the single source of truth.

## Event catalog

This section is the source of truth for analytics event names and properties; code constants live in `lib/core/analytics/analytics_events.dart` and a unit test keeps the two in sync. Naming follows the vendor recommendation: `[object]_[verb]`, snake_case. Every journey event fires **at most once** per occurrence.

### Common context (registered once as super properties)

| Property | Type | Notes |
|---|---|---|
| `display_locale` | String (`en`, `zh`) | Current app display language |
| `learning_language` | String (BCP-47) | Current learning language |
| `distribution_channel` | String (`store`, `direct`) | From `distribution_channel.dart` |

Vendor-added system properties (app version, OS, device, session id) are not duplicated app-side.

### Journey events

#### Practice (shadow reading / word-level practice)

| Event | Properties | Fires when |
|---|---|---|
| `practice_session_started` | `surface` (`shadow_reading` \| `word_practice` \| `flashcard`), `item_count` | A practice session begins |
| `practice_session_completed` | `surface`, `duration_seconds`, `items_completed` | The session reaches its natural end (not app kill) |

#### Transcripts

| Event | Properties | Fires when |
|---|---|---|
| `transcript_generation_requested` | `source` (`asr` \| `youtube` \| `local_file` \| `subtitle_import` \| `cloud_fetch`), `media_kind`, `task_id` | A transcript job is submitted; `task_id` is an opaque UUID v4 generated per attempt |
| `transcript_generation_completed` | `source`, `duration_seconds`, `duration_ms`, `first_cue_ready_ms`, `task_id` | Job succeeds; `first_cue_ready_ms` measures elapsed time from request to playable cues when tracks exist |
| `transcript_generation_failed` | `source`, `reason` (closed enum), `task_id`, `duration_ms` | Job fails, times out, or is cancelled; `reason` ∈ `network`, `credits`, `auth`, `server`, `local`, `cancelled`, `timeout`, `unknown` — never a payload or server message |

#### Lookup & translation

| Event | Properties | Fires when |
|---|---|---|
| `dictionary_lookup_performed` | `source` (`selection` \| `manual`), `cache_hit` (bool) | A lookup completes (result shown) |
| `translation_requested` | `kind` (`standard` \| `contextual`), `cache_hit` (bool) | A translation request is submitted |

#### Craft

| Event | Properties | Fires when |
|---|---|---|
| `craft_project_created` | `mode` (`from_text` \| `capture` \| `import`) | A craft project is created (`craft-translate`/`craft-direct` → `from_text`, `craft-express` → `capture`; `import` reserved) |
| `craft_practice_completed` | `duration_seconds` | A practice take on a crafted media item is graded (mode is not retained on the crafted media row, so it is not claimed here) |

#### Vocabulary

| Event | Properties | Fires when |
|---|---|---|
| `vocabulary_review_completed` | `reviewed_count`, `correct_count` | A review session ends (due-review flow) |

#### Subscription & credits

| Event | Properties | Fires when |
|---|---|---|
| `subscription_purchase_started` | `tier` | Checkout entered |
| `subscription_purchase_completed` | `tier` | Confirmed entitlement lands |
| `credits_package_purchased` | `package_id` | Confirmed package purchase |

#### Onboarding & daily practice

| Event | Properties | Fires when |
|---|---|---|
| `onboarding_entry_selected` | `entry_path` (`sample` \| `craft` \| `own_media`) | User picks a first-run entry path |
| `today_five_min_exposed` | `item_count` | Daily short-session prompt is displayed |
| `today_five_min_started` | `item_count`, `mode` (`speaking` \| `listen_only`) | Daily short-session flow starts |
| `today_five_min_completed` | `duration_seconds`, `items_completed`, `mode` (`speaking` \| `listen_only`) | Daily short-session flow finishes |
| `today_five_min_blind_recall_hint_used` | `source_kind` (`craft_entry` \| `vocabulary_context`) | Blind-recall hint is shown before revealing the target sentence |
| `today_five_min_blind_recall_revealed` | `source_kind`, `method` (`record` \| `peek`), `used_hint` (bool) | Blind-recall target sentence is revealed for an attempt |
| `today_five_min_blind_recall_completed` | `source_kind`, `outcome` (`remembered` \| `retry`), `used_hint` (bool), `recorded` (bool) | Blind-recall outcome is chosen after revealing the target sentence |

House rules (enforced by facade + `beforeSend` guard):

1. **Closed vocabulary** — property keys and enum values above are exhaustive; new events/keys extend this section **and** `analytics_events.dart` in the same change (a test enforces the pairing).
2. **No user-generated content** — no media names, transcript/subtitle text, notes, prompts, lookups, emails, or raw server payloads as property values, ever. Durations and counts are integers; all other values are short tags/enums. The `beforeSend` guard drops any event outside the catalog or with a non-allowlisted property.
3. **Coarse failures only** — the `reason` enum above is the only sanctioned failure vocabulary; mapping from `AppFailure` types to it lives in one place next to the capture call.
4. **Vendor autocapture names are reserved** — `Application Opened`, `Application Backgrounded`, `Application Installed`, `Application Updated`, `$screen`, `$exception` come from the SDK/observer and are never captured manually.
5. **`$screen` values are route names** — added to `GoRoute(name: …)` entries in `lib/core/routing/app_router.dart` via `AnalyticsScreenObserver` (root + shell navigators); they are route identifiers, not titles containing content.

## Feature flags

`Analytics.flag(key: ..., fallback: ...)` evaluates remote flags with a **required** built-in fallback (returned whenever analytics is unavailable, opted out, errored, or slow). No shipped behavior is gated behind a flag yet — this is capability-only groundwork.

## Verification

Unit coverage lives in `test/core/analytics/` (gating, guard, identity, opt-out, flags, failure mapping) and `test/features/settings/presentation/widgets/analytics_capture_toggle_row_test.dart` (the toggle). End-to-end: launch a debug build with a test-project token, exercise each journey above, and confirm the events (with allowlisted properties only) arrive in the test project.
