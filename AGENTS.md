**CRITICAL**:
- Investigation Before Action
- Search Before You Write
- The most common agent failure is writing new code for something that already exists.
- Do not commit until `mix precommit` passes clean (it doesn't run Dialyzer; `make done-checks` does). No exceptions for failures that look pre-existing or unrelated to your change: fix them. A test that fails only sometimes has a cause (timing, data, async race); find it rather than re-running until green.
- Features and bug fixes: write the failing test first and watch it fail for the expected reason, then implement.
- Always compile with `--warnings-as-errors`, never plain `mix compile` (or run `mix precommit`). CI enforces it.

This file holds the rules for every agent working on Gallformers; CLAUDE.md imports it. "The maintainer" below means the project's maintainer. Notes that hold only on one machine go in `AGENTS.local.md` (gitignored) at the root of the main checkout; from a worktree it is at `"$(dirname "$(git rev-parse --path-format=absolute --git-common-dir)")/AGENTS.local.md"`.

## Building

- Before adding a function, component or module, search for one that does the job, and call or extend it. Call the functions your task names; if one doesn't fit, stop and say why. Shared capabilities have one owner (`SingleEntryPoint` in `.credo.exs`).
- Replacing means deleting: add the old module to `test/support/retirements.exs` first, delete it in the same change. Never raise a baseline to pass a check.
- Your hand-back (the report you give when you finish) lists each new public function, component and module and why nothing existing fit, what you deleted, and what is unverified.

## Before you commit

The pre-commit hook (heartwood_guardrails', run by `dev/githooks/`, installed by `make hooks`; it needs `mix deps.get`) blocks a commit without a passing review. A commit touching only the prose paths in `dev/guardrails/config.sh` (`HEARTWOOD_PROSE`) needs none.

1. Stage files by name, then run `deps/heartwood_guardrails/guardrails/bin/review-packet`.
2. A reviewer with fresh context, not yours, follows the packet (heartwood's instructions and `dev/guardrails/checklist.md`) and records its verdict with the command the packet gives.
3. On block: fix, restage, review again. Never re-run the review for a different answer; disputes go to the maintainer.
4. Commit once it passes.

**Branches and pull requests:** push work branches and open pull requests without asking, and say so each time (the branch, or the PR's link). The maintainer merges on GitHub, with a merge commit; never merge a PR yourself. Never force-push, never amend a pushed commit, and never push main or master; the pre-push hook blocks force pushes and main.

## Running mix and the databases

- `mix test` and `mix precommit` choose the test environment themselves; don't prefix them with `MIX_ENV`. Other mix commands default to `dev` and its database: know which database a writing command targets; use `MIX_ENV=test` for throwaway scripts.
- The dev shell (`flake.nix`) points `PGHOST`/`PGPORT` at the project's Postgres 17 on `127.0.0.1:54317`, not a system Postgres on 5432 with the same database names. Check with `psql -At -c "select current_setting('port')"`.
- Tests use their own database per checkout (`config/test_db_names.exs`), rebuilt by `make test` (`make test-db` by hand): `priv/repo/test_seeds.sql` converted by the catalog migration ([README.md](README.md)). Add a test case as old-style seed rows, curated decisions in `test/support/fixtures/catalog_migration/`. Look higher taxa up with `Gallformers.Taxa.get_by_legacy_id/2`: their IDs aren't stable.
- **Hard checks:** `make done-checks` is everything CI and the Security Audit require (all but the pull-request-only API version check). It rebuilds the checkout's test database, then runs heartwood_guardrails' `check-toolchain`, `mix precommit`, `mix assets.deploy`, a prod compile with warnings as errors (only it sees a warning from code that differs in prod, such as a `~p` to a `/dev` route), `mix dialyzer`, the security audits (`mix hex.audit`, `mix deps.audit`, `mix sobelow --exit high --private`) and `mix heartwood.status` (for information). Don't call work finished until it passes.
- **Dev servers: start them as background tasks and stop them with your stop tool, never with `kill` or any other way.** Run `PORT=<port> mix phx.server` (inside the Nix shell), on a port no one else is using, through your shell tool's background option, and stop it with the tool that stops background tasks (TaskStop in Claude Code), so stopping needs no approval. For a server left running, `deps/heartwood_guardrails/guardrails/bin/stop-dev-server <port>`, run from the repository's root, is the one pre-approved fallback: it stops only a BEAM (the Erlang VM a Phoenix server runs in) started from this repository. Never touch the maintainer's server on 4000 (`make dev`); the script refuses it (`HEARTWOOD_PROTECTED_PORTS` in `dev/guardrails/config.sh`).
- **Heartwood** (the code shared with Oak Compendium, in its own repository): its code is fixed in heartwood, never in `deps/`. `HEARTWOOD_PATH=<path to a heartwood checkout>` uses a local checkout; never commit `mix.lock` with it set.

Use `Oban` for durable, retryable or scheduled work (dashboard `/admin/jobs`); plain `GenServer` or `Process.send_after/3` only where persistence and retries don't matter.

## Design system

**CRITICAL**: All UI follows the design system in [DESIGN.md](DESIGN.md); read it first. Check its components ([catalog](docs/design-system/components.md)) and existing pages; never build custom inline versions. If one almost fits, extend it and its entry; if none fits, ASK, with a proposed catalog entry. Never raise the conformance baseline. Details: [CODING_STANDARDS.md](./CODING_STANDARDS.md).

## Domain model

- On `taxogall` the code runs on the new back-end, described in [docs/architecture/](docs/architecture/README.md); the plan: `docs/taxogall/`. The old tables stay until cutover, read only by the catalog migration.
- [domain-model.md](docs/domain/domain-model.md) is the shared language: the domain's words, what they mean and the rules that follow from them; it says nothing about software. [docs/architecture/](docs/architecture/README.md) describes what's built and its guardrails ([rules](docs/architecture/README.md#rules)); the design system counts as architecture. The old model, still live on `main`, is described only by the catalog migration's code (`lib/gallformers/catalog_migration/`); don't design new work from it.

## Docs

The docs are a few stable references, a backlog and plans that end.

- **Stable references:** `README.md`, `PRODUCT.md`, `DESIGN.md` with `docs/design-system/`, `CODING_STANDARDS.md`, `docs/architecture/`, `docs/domain/domain-model.md`, `runbooks/` and `infra/README.md`. A stable doc says what is true now. It changes only when what it describes changes, and then in the same commit.
- **The backlog:** [docs/backlog.md](docs/backlog.md) holds the bugs and ideas no plan holds, one short entry each, kept current. Add them as you find them, and don't act on them unless asked to. Feedback handed over for later is recorded the same way and never dropped. Planning a piece of work starts by reading the backlog for entries it should take in.
- **Plans:** one doc per piece of planned work, written with the maintainer just in time. A plan holds the scope and the decisions, not build specs, status, history or quotes, and it is deleted when the work ships; a decision that still holds moves to `docs/architecture/decisions.md`. `docs/taxogall/` and `docs/fly-iad-migration/` are older, folder-shaped plans: leave their shape alone until they are reworked.
- **History** (what was built, how, and why it changed) goes in commit messages and PR bodies, not docs.
- **Code comments** explain the why themselves. They never cite a plan or a doc section, nor IDs from retired trackers (four-hex tags like "matter 1a2b"); where you meet one, it points to nothing you can read.
- **`docs/plans/` is gitignored scratch.** No tracked doc or code points into it.
- **Hand-over:** what changed and how it fits, a tour for UI work (what to click and what to look for), and what needs deciding. Keep it short.
- **Branches:** short descriptive names.

Production deploys only from `main`, through CI. Incidents: `docs/incidents/`. Procedures: `runbooks/`. AWS (OpenTofu): `infra/`. Setup: [README.md](README.md).
