**CRITICAL**:
- Don't write a function, component or module before searching for one that does the job: writing what already exists is the most common agent failure.
- Don't implement a feature or bug fix before its test fails for the expected reason.
- Don't commit until `mix precommit` passes clean (it doesn't run Dialyzer; `make done-checks` does). No exceptions for failures that look pre-existing or unrelated to your change: fix them. A test that fails only sometimes has a cause (timing, data, async race); find it rather than re-running until green. A change only to the prose paths (`HEARTWOOD_PROSE` in `dev/guardrails/config.sh`) needs neither check.
- Don't run plain `mix compile`: compile with `--warnings-as-errors` (or run `mix precommit`). CI enforces it.

This file holds the rules for every agent working on Gallformers; CLAUDE.md imports it. A rule added here says why, in the rule or its commit message: a rule nobody can explain can't safely be deleted, so the file only grows. "The maintainer" below means the project's maintainer. Notes that hold only on one machine go in `AGENTS.local.md` (gitignored) at the root of the main checkout; from a worktree it is at `"$(dirname "$(git rev-parse --path-format=absolute --git-common-dir)")/AGENTS.local.md"`. Only Claude Code loads it (CLAUDE.md imports it); omp reads this file alone, so what every agent needs goes here.

## Building

- When something does the job, call or extend it. Call the functions your task names; if one doesn't fit, stop and say why. Shared capabilities have one owner (`SingleEntryPoint` in `.credo.exs`).
- When grep is ambiguous (a common name like `run/1`, or a function reached through `import`), use your language-server tool (Expert) for definitions, references and callers. In a new checkout it needs `deps/` and a minute or two to index: if a call errors, wait and retry.
- Read [CODING_STANDARDS.md](CODING_STANDARDS.md) before writing Elixir, LiveView or JavaScript: its conventions go beyond what `mix format` and Credo enforce.
- When a doc and the code disagree, follow the code, except the old model's (see Domain model), and list each disagreement in your hand-back so the doc gets fixed.
- Replacing means deleting: add the old module to `test/support/retirements.exs` first, delete it in the same change. Never raise a baseline to pass a check.
- Your hand-back (the report you give when you finish), kept short: what changed and how it fits; each new public function, component and module and why nothing existing fit; what you deleted; for UI work, a tour (what to click and what to look for); what is unverified and what needs deciding.

## Before you commit

The pre-commit hook (heartwood_guardrails', run by `dev/githooks/`, installed by `make hooks`; it needs `mix deps.get`) blocks a commit without a passing review. A commit touching only the prose paths in `dev/guardrails/config.sh` (`HEARTWOOD_PROSE`) needs none.

1. Stage files by name, then run `deps/heartwood_guardrails/guardrails/bin/review-packet`.
2. A reviewer with fresh context, not yours, follows the packet (heartwood's instructions and `dev/guardrails/checklist.md`) and records its verdict with the command the packet gives.
3. On block: fix, restage, review again. Never re-run the review for a different answer; disputes go to the maintainer.
4. Commit once it passes.

**Branches and pull requests:** push work branches and open pull requests without asking, and say so each time (the branch, or the PR's link). The maintainer merges on GitHub, with a merge commit; never merge a PR yourself. Never force-push, never amend a pushed commit, and never push main or master; the pre-push hook blocks force pushes and main.

## Running mix and the databases

- `mix test` and `mix precommit` choose the test environment themselves; don't prefix them with `MIX_ENV`. Other mix commands default to `dev` and its database: know which database a writing command targets; use `MIX_ENV=test` for throwaway scripts.
- The dev shell (`flake.nix`) points `PGHOST`/`PGPORT` at the project's Postgres 17 on `127.0.0.1:54317`, not a system Postgres on 5432 with the same database names. If a query returns data you didn't expect, check the port with `psql -At -c "select current_setting('port')"`.
- Tests use their own database per checkout (`config/test_db_names.exs`), rebuilt by `make test` (`make test-db` by hand): `priv/repo/test_seeds.sql` converted by the catalog migration. Add a test case as old-style seed rows, curated decisions in `test/support/fixtures/catalog_migration/`. Look higher taxa up with `Gallformers.Taxa.get_by_legacy_id/2`: their IDs aren't stable.
- **Hard checks:** `make done-checks` is everything CI and the Security Audit require (all but the pull-request-only API version check); its steps are in the Makefile. Its prod compile with warnings as errors is the only check that sees a warning from code that differs in prod, such as a `~p` to a `/dev` route. Don't call work finished until it passes.
- **Dev servers: start them as background tasks and stop them with your stop tool, never with `kill` or any other way.** Run `PORT=<port> mix phx.server` in the dev shell, on a free port, through your shell tool's background option; stopping it with your tool (TaskStop in Claude Code) needs no approval. Never touch the maintainer's server on 4000 (`make dev`). For a server left running, `deps/heartwood_guardrails/guardrails/bin/stop-dev-server <port>`, from the repository root, is the one pre-approved fallback: it stops only a BEAM started from this repository, and refuses 4000.
- **Heartwood** (the code shared with Oak Compendium, in its own repository): its code is fixed in heartwood, never in `deps/`. `HEARTWOOD_PATH=<path to a heartwood checkout>` uses a local checkout; never commit `mix.lock` with it set.

## Design system

**CRITICAL**: All UI follows the design system in [DESIGN.md](DESIGN.md); read it first. Check its components ([catalog](docs/design-system/components.md): every component by name, with one file of detail per group) and existing pages; never build custom inline versions. If one almost fits, extend it and its entry; if none fits, ASK, with a proposed catalog entry. Never raise the conformance baseline. Styling rules: [CODING_STANDARDS.md](CODING_STANDARDS.md#styling-and-icons).

## Domain model

- On `taxogall` the code runs on the new back-end, described in [docs/architecture/](docs/architecture/README.md); the plan: `docs/taxogall/` (when your task is part of it, start at its README's Child plans). The old tables stay until cutover, read only by the catalog migration.
- [domain-model.md](docs/domain/domain-model.md) is the shared language: the domain's words, what they mean and the rules that follow from them; it says nothing about software. Read it before naming or modelling a domain concept. [docs/architecture/](docs/architecture/README.md) describes what's built and its guardrails ([rules](docs/architecture/README.md#rules)); the design system counts as architecture. The old model, still live on `main`, is described only by the catalog migration's code (`lib/gallformers/catalog_migration/`); don't design new work from it.

## Docs

The docs are a few stable references, a backlog and plans that end.

- **Stable references:** `README.md`, `PRODUCT.md`, `DESIGN.md` with `.impeccable/design-full.md` and `docs/design-system/`, `CODING_STANDARDS.md`, `docs/architecture/`, `docs/domain/domain-model.md`, `runbooks/` and `infra/README.md`. A stable doc says what is true now. It changes only when what it describes changes, and then in the same commit.
- **The backlog:** [docs/backlog.md](docs/backlog.md) holds the bugs and ideas no plan holds, one short entry each, kept current. Add them as you find them, and don't act on them unless asked to. Feedback handed over for later is recorded the same way and never dropped. To add one, grep the backlog for a key word to rule out a duplicate, then append the entry under its heading (Production bugs, Security and operations, New back-end bugs, Checks, tests and tooling, Dependencies, Ideas), without reading the whole file. Read it whole only when writing a plan with the maintainer, for entries the plan should take in.
- **Plans:** one doc per piece of planned work, written with the maintainer just in time. A plan holds the scope and the decisions, not build specs, status, history or quotes, and it is deleted when the work ships; a decision that still holds moves to `docs/architecture/decisions.md`. `docs/taxogall/` and `docs/fly-iad-migration/` are older, folder-shaped plans: leave their shape alone until they are reworked.
- **History** (what was built, how, and why it changed) goes in commit messages and PR bodies, not docs.
- **Code comments** explain the why themselves. They never cite a plan or a doc section, nor IDs from retired trackers (four-hex tags like "matter 1a2b"); where you meet one, it points to nothing you can read.
- **Plans live in `docs/plans/`**, committed, so a plan in progress travels with the branch and every checkout sees the same one. A plan's research and markup sit beside it and are deleted with it.
- **Branches:** short descriptive names.
