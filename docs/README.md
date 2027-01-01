# Enjoy Player documentation

## Find the right guide

| If you need to… | Start here |
| --- | --- |
| Build or contribute | [Build from source](../README.md#build-from-source), [repository rules](../AGENTS.md), [conventions](conventions.md) |
| Find a screen, flow, or behavior | [Feature index](features/README.md) |
| Trace a change across layers | [Architecture](architecture.md), [tech stack](tech-stack.md) |
| Add an API call or work on sign-in | [REST service pattern](api/rest-services.md), [native auth API contract](api/native-auth-v2.openapi.yaml) |
| Design or verify UI | [UI design principles & guardrails](features/app-ui.md#ui-design-principles--guardrails), [Duet widgets and layout](features/app-ui.md), [boards and tokens](design/duet/README.md), [gallery commands](testing.md#gallery-opt-in-screenshots) |
| Debug or verify a change | [Testing and local gates](testing.md), [diagnostic logs](features/diagnostics.md), [performance measurement](perf-measurement.md) |
| Find out why a constraint exists | [Architecture decision records (ADRs)](decisions/README.md) |
| Build, sign, or publish a release | [Packaging runbook](packaging.md), [release notes](releases/), [changelog](../CHANGELOG.md) |
| Diagnose GitHub Actions | [Runner setup and CI workflows](ci-self-hosted-runners.md), release CI for [Android](android-release-ci.md), [Apple](apple-release-ci.md), or [Windows](windows-release-ci.md) |

Use source, tests, and workflow files to check what the checkout does. Feature guides explain the supported behavior and edge cases. ADRs record decisions and their rationale; check for later decisions or amendments before applying an older one. Duet boards are visual references. The [Duet plan and tracker](design/duet/README.md) and [refactor plans](superpowers/README.md) record work and verification, and may describe behavior from an earlier version.

## Maintaining the docs

| Change | Where to record it |
| --- | --- |
| User-visible behavior, data flow, or a feature-specific constraint | Update its guide under [`features/`](features/README.md) in the same PR. Add a new guide to the feature index when needed. |
| Shared code boundary or contributor convention | Update [architecture.md](architecture.md) or [conventions.md](conventions.md). Put repo-wide agent instructions in [AGENTS.md](../AGENTS.md). |
| New architectural decision or a change to an existing one | Use the [ADR template](decisions/README.md#template), take the next four-digit number (`NNNN-short-title.md`), and add it to the index. Link the decision it supersedes; preserve the earlier record. |
| Shared UI pattern or design change | Update [app-ui.md](features/app-ui.md). For canvas changes, refresh the [boards, tokens, and renders](design/duet/README.md#re-rendering) together. Update [STATUS.md](design/duet/STATUS.md) when a tracked task moves. |
| Test command, CI gate, or release step | Update [testing.md](testing.md), the relevant [CI runbook](ci-self-hosted-runners.md), or the [packaging runbook](packaging.md). Verify the command against the script or workflow. |

Keep instructions in one place and link to them from other guides. Link to the source of changing details such as dependency versions and schema steps. In feature guides, lead with current behavior; label legacy behavior and proposed work where they are useful. Check relative links and heading anchors when moving or renaming sections.
