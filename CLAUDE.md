**CRITICAL**:
- Investigation Before Action
- Search Before You Write
- The most common agent failure is writing new code for something that already exists.
- Do not commit until `mix precommit` passes clean (it doesn't run Dialyzer; `make done-checks` does). No exceptions for failures that look pre-existing or unrelated to your change: fix them. A test that fails only sometimes has a cause (timing, data, async race); find it rather than re-running until green.
- Features and bug fixes: write the failing test first and watch it fail for the expected reason, then implement.
- Always compile with `--warnings-as-errors`, never plain `mix compile` (or run `mix precommit`). CI enforces it.

This file (AGENTS.md is the same file) holds the rules for every agent working on Gallformers, and how agents work with the people they work for. "The maintainer" below means the project's maintainer. Agents keep no memory of their own: anything worth keeping goes here, in a doc, or in a commit message.

## Building

- Before adding a function, component or module, search for one that does the job, and call or extend it. Call the functions your task names; if one doesn't fit, stop and say why. Shared capabilities have one owner (`SingleEntryPoint` in `.credo.exs`).
- Replacing means deleting: add the old module to `test/support/retirements.exs` first, delete it in the same change. Never raise a baseline to pass a check.
- Add, change and delete code files (`lib/`, `test/`, migrations) without asking, and say so in the hand-back. Ask before deleting or moving anything else: data, dumps, docs, databases, files outside the repo.
- Your hand-back (the report you give when you finish) lists each new public function, component and module and why nothing existing fit, what you deleted, and what is unverified.

## Working together

- Once a plan is agreed, go from task to task without asking to proceed. Stop only for a question that needs a person: a design question the plan doesn't answer, a new component, a change of scope.
- When a task meant to be quick turns long or different, stop at the first sign and say what changed, roughly how long it will take and what the quick path is. Then give short updates while it runs.
- When a reply could answer more than one open question, ask which one it answers before acting. Act on an approval for anything outward (production, data, another agent's brief) only when it named that thing.
- A brief to another agent stands on its own: sessions get cleared, so it carries everything the agent needs. Give parallel agents separate files; two tasks that share a file go to one agent or run in turn. A subagent's report is a claim: compile and run the tests before treating its work as done.
- Never start an import-producer run, or anything else that spends model or API money, without a go for that run. Run one at a time unless asked for parallel.
- Write UI copy and prose plainly, the way a gall person would say it out loud: full sentences, ordinary verbs, the thing named and what happens to it. Keep the terms in [content.md](docs/design-system/content.md).

## Before you commit

Each commit is one self-contained step that passes `mix precommit`, with a present-tense, imperative message. Before a branch is pushed, fold review fixes into the commit they belong to; after, add a new commit.

The pre-commit hook (heartwood_guardrails', run by `dev/githooks/`, installed by `make hooks`; it needs `mix deps.get`) blocks a commit without a passing review. A commit touching only the prose paths in `dev/guardrails/config.sh` (`HEARTWOOD_PROSE`) needs none.

1. Stage files by name, then run `deps/heartwood_guardrails/guardrails/bin/review-packet`.
2. A reviewer with fresh context, not yours, follows the packet (heartwood's instructions and `dev/guardrails/checklist.md`) and records its verdict with the command the packet gives.
3. On block: fix, restage, review again. Never re-run the review for a different answer; disputes go to the maintainer.
4. Commit once it passes.

**Branches and pull requests:** push work branches and open pull requests without asking, and say so each time (the branch, or the PR's link). The maintainer merges on GitHub, with a merge commit; never merge a PR yourself. Never force-push, never amend a pushed commit, and never push main or master; the pre-push hook blocks force pushes and main.

## Production and secrets

- Read-only commands against production are fine: `fly logs`, `fly releases`, `fly machine list` and `status`, `fly incidents hosts list`, `fly ssh sftp get`. Anything that changes production state (a deploy, a restart, a console or eval, a query, a file change) is the maintainer's: give the command instead of running it. Read [runbooks/fly-operations.md](runbooks/fly-operations.md) before any work on production.
- Production deploys only from `main`, through CI. Never run `fly deploy`.
- Never read `.env` files or other files that hold secrets, and never expand, test or list environment variables that hold them (no `echo`, length or existence checks, no `env | grep`). If you need to know whether a key is set, ask.

## Running mix and the databases

- `mix test` and `mix precommit` choose the test environment themselves; don't prefix them with `MIX_ENV`. Other mix commands default to `dev` and its database: know which database a writing command targets; use `MIX_ENV=test` for throwaway scripts.
- The dev shell (`flake.nix`) points `PGHOST`/`PGPORT` at the project's Postgres 17 on `127.0.0.1:54317`, not a system Postgres on 5432 with the same database names. Check with `psql -At -c "select current_setting('port')"`.
- Tests use their own database per checkout (`config/test_db_names.exs`), rebuilt by `make test` (`make test-db` by hand): `priv/repo/test_seeds.sql` converted by the catalog migration ([README.md](README.md)). Add a test case as old-style seed rows, curated decisions in `test/support/fixtures/catalog_migration/`. Look higher taxa up with `Gallformers.Taxa.get_by_legacy_id/2`: their IDs aren't stable.
- **Hard checks:** `make done-checks` rebuilds the checkout's test database, then runs heartwood_guardrails' `check-toolchain`, `mix precommit`, `mix dialyzer` and `mix heartwood.status` (for information). Don't call work finished until it passes. Capture a check's exit code in a variable; never report one through a pipe. Run `mix format` on new files before the checks.
- **Heartwood** (the code shared with Oak Compendium, in its own repository): its code is fixed in heartwood, never in `deps/`. `HEARTWOOD_PATH=<path to a heartwood checkout>` uses a local checkout; never commit `mix.lock` with it set.

Use `Oban` for durable, retryable or scheduled work (dashboard `/admin/jobs`); plain `GenServer` or `Process.send_after/3` only where persistence and retries don't matter.

## Design system

**CRITICAL**: All UI follows [docs/design-system/](docs/design-system/README.md); read its README first. Check its components ([catalog](docs/design-system/components.md)) and existing pages; never build custom inline versions. If one almost fits, extend it and its entry; if none fits, ASK, with a proposed catalog entry. Never raise the conformance baseline. Details: [CODING_STANDARDS.md](./CODING_STANDARDS.md).

## Domain model

- On `taxogall` the code runs on the new back-end, described in [docs/architecture/](docs/architecture/README.md); the plan: `docs/taxogall/`. The old tables stay until cutover, read only by the catalog migration.
- [domain-model.md](docs/domain/domain-model.md) is the shared language: the domain's words, how gall researchers and curators actually talk, what the words mean and the rules that follow from them. It says nothing about software; mapping it onto the system is a separate, later step. [docs/architecture/](docs/architecture/README.md) describes what's built and its guardrails ([rules.md](docs/architecture/rules.md)); the design system counts as architecture. [general.md](docs/domain/general.md) and [admin-domain-reference.md](docs/domain/admin-domain-reference.md) describe the old model on `main`; don't design new work from them.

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

Incidents: `docs/incidents/`. AWS (OpenTofu): `infra/`. Setup: [README.md](README.md).
