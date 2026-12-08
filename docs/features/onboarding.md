# Feature onboarding (product tips)

Post-sign-in spotlight tips that teach Craft/Import, empty-transcript obtain flows, and the echo → record → assess practice loop.

## Behavior

- Tips use short coach-mark overlays on real controls (learn-by-doing: tap the highlight to act).
- After a practice tip completes or is skipped, the next eligible tip may auto-show in the same player visit — one overlay at a time, never a queue of stacked coach marks.
- If echo mode is already active when the player opens, the `player.echo` tip is marked completed without showing (soft-complete; no tip for a feature already in use).
- Progress is stored with the **signed-in user** on device (global tip JSON + per-`mediaId` empty-transcript keys).
- Empty-transcript tips resolve **per media item**; Home and practice tips are global.
- Settings → About → **Reset product tips** clears all tip progress after confirmation.
- Overlay package choice and host wiring live under `lib/features/onboarding/`; see ADR-0069.

## v1 tip catalog

| Tip id | Surface |
|--------|---------|
| `home.import` / `home.craft` | Home header |
| `player.empty_transcript.local` | Extract (else Add subtitle) |
| `player.empty_transcript.youtube` | Fetch transcript CTA |
| `player.echo` / `player.record` / `player.assess` | Transport + shadow toolbar |

## Related

- ADR: [0069-feature-onboarding-showcaseview.md](../decisions/0069-feature-onboarding-showcaseview.md)
