# ADR-0113: Retire the agentic workflows

## Status

Accepted — 2026-12-09. Supersedes [ADR-0028](0028-agentic-engine-choice.md).

## Context

The repo ran eight GitHub Agentic Workflows (`gh-aw`) — `grumpy-reviewer`,
`repo-assist`, `repo-status`, `weekly-repo-map`, `weekly-research`,
`perf-improver`, `duplicate-code-detector`, and `large-file-simplifier` —
compiled from upstream `githubnext/agentics` sources into `.lock.yml` files,
dispatched by the generated `agentic_commands.yml`, and maintained by the
generated `agentics-maintenance.yml`. Their inference egressed full issue/PR
context and source tree to a third-party Anthropic-compatible proxy
(ADR-0028: MiniMax, then GLM), gated by `agentic_egress_check.yml` +
`verify_agentic_egress.sh`.

The scheduled and slash-command agents are no longer wanted. The deterministic
workflows (CI, platform builds, releases, OpenSpec drift) are unaffected: no
normal workflow referenced the agentic sources, the shared engine blocks, or
the egress gate.

## Decision

Remove every agentic workflow and its supporting files:

- The eight workflow sources and their compiled `.md` / `.lock.yml` pairs.
- The generated front ends `agentic_commands.yml` and
  `agentics-maintenance.yml`.
- The egress gate `agentic_egress_check.yml` and
  `.github/scripts/verify_agentic_egress.sh` — with no compiled locks left,
  there is nothing for the gate to assert.
- `.github/workflows/shared/` (the per-engine and helper blocks only the
  agentic sources imported).
- `copilot-setup-steps.yml` — its only step installed the `gh-aw` CLI for the
  Copilot coding agent; with no agentic workflows left it sets up nothing.
- The remaining gh-aw-only support files: `.github/aw/actions-lock.json`,
  `.github/mcp.json` (the `gh aw mcp-server` registration),
  `.github/agentic-wiki/PAGES.md` (template for the already-removed
  `agentic-wiki-writer`), and the `.github/skills/agentic-workflows` authoring
  skill.
- `docs/features/agentic-workflows.md` and its index row; live docs that
  described the agentic system as current ([ci-self-hosted-runners.md](../ci-self-hosted-runners.md),
  apple-release-ci, the bug issue template) no longer do.

Deliberately kept:

- The deterministic workflows byte-for-byte, including `ci.yml`,
  `specs_drift.yml`, the platform build/release workflows, and
  `.github/actions/setup-flutter`.
- `.github/scripts/ensure_linux_tooling.sh` — the normal Linux CI/build jobs
  run it; only its header comment stopped calling the pool "agentic".
- The pre-commit hook's generic digest masking and its regression cases
  (ADR-0104): the masks are value-scoped (`*hash` JSON keys, `sha256:`,
  `checksum=`/`digest=`) and still protect unrelated digests, so removing
  agentic workflows does not weaken the scanner.
- Historical records: past CHANGELOG entries and ADR-0097/0099/0104 keep their
  mentions of the agentic system as written; ADR-0028 is superseded, not
  rewritten (its links to deleted files became plain text so the docs-link
  test stays green).

## Consequences

- Positive: no scheduled or slash-command agent runs, no inference egress to a
  third-party proxy, and ~30 files (~25k lines of generated lock YAML) leave
  the tree. The self-hosted Linux pool loses its gh-aw compile/update load;
  the deterministic jobs that share it are unchanged.
- Negative / open: the `/grumpy`, `/perf-assist`, and `/repo-assist` slash
  commands and the `agentics-maintenance` scheduled cleanup stop working;
  issues/PRs the agents used to open (perf, duplicate-code, large-file,
  status reports) are no longer produced. Reinstating agentic workflows means
  restoring these files from git history and re-signing the engine choice —
  ADR-0028 would need a fresh amendment or a new ADR, not a silent revive.
- The repo-local secrets the workflows consumed (`ZHIPU_API_KEY`,
  `GH_AW_*`, `COPILOT_GITHUB_TOKEN`, `ZAI_API_KEY`) are no longer referenced
  anywhere in the tree and can be deleted from repo settings; that is a
  settings-side cleanup outside this commit.
