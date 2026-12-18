# Decisions

The decisions that shape the system, each one a newcomer might plausibly undo without knowing why. An entry says what was decided, why, and what it rules out. A decision that no longer holds is deleted; git keeps it. The domain's decisions are in the [domain model](../domain/domain-model.md).

## Platform

**A Phoenix LiveView monolith.** One language, one build and one mental model (server state), with real-time UI built in. Rules out a separate JavaScript front end over an API.

**PostgreSQL, moved from SQLite.** SQLite's single writer caused repeated production outages that couldn't be worked around. Rules out going back to SQLite.

**Durable background work runs on Oban, in the main database.** A GenServer doing the analytics rollup failed silently in production: work with no persistence has no retries and no visibility. Rules out a plain GenServer or Task for work that must finish (D3).

**The app makes no LLM calls; the import producer's LLM stages run on curators' own machines and subscriptions.** API billing would price Gallformers out. Rules out LLM API calls from the app or its servers.

**Sources come in through one private bucket shared by preview and production, with documents converted on a Fly Sprite.** Curators can collect and convert documents on the production site now, while the reading runs against preview; the app machines can't hold a conversion. The bucket is laid out by Source, versioned, with no per-environment prefix, and producers write to it only through short-lived signed URLs for exact keys. Rules out AWS keys on curators' machines and conversion on the app's own machines.

## Structure

**Two systems, taxonomy and galls, behind Boundary.** Taxonomic Facts need Source attribution just as gall Facts do, and curating taxonomy in Gallformers keeps it under the project's control rather than iNaturalist's. The contract between them is stable taxon IDs; nothing else crosses (S4). Rules out gall code reading taxonomy's tables, and taxonomy knowing about Galls.

**Cross-system change events are synchronous, with the dependency inverted.** A taxonomy change the gall side can't accept should fail at once, in the same transaction; at Gallformers' scale even bulk changes are fast. Taxonomy calls listeners registered in config, so its code never names the gall system. Rules out an asynchronous event bus and its ordering and staleness bugs; only expensive derived work runs on Oban.

**One write path.** Two ways to write the same data drift apart, and replay must re-apply every write mechanically. Any data has two ways in, its editing screen and the import, and both call the same code (S5). Rules out an admin form that writes tables directly.

**The new back-end is built in place on `taxogall`, with no facade and no dual-write.** The model changes so much that it is a rewrite, and old and new meet only at one rehearsed cutover, so a facade over the old tables would never pay off. Until cutover the old tables stay, read only by the catalog migration (S10). Rules out building alongside the old system: a separate schema, duplicate pages behind a route flip, or new tables shipped dark.

**Only `main` deploys to production; a production fix goes through `main` first.** Until cutover `taxogall` holds the new back-end, and a deploy from it would put that on production. A fix gets its own small branch off `main` and reaches `taxogall` with the next merge of `main`. Rules out deploying from any other branch, by hand or by a manual Deploy run, and fixing production on `taxogall`.

**Real data is built on preview and replayed onto production at cutover.** Real data is never built on a developer's machine, and the live site must stay editable while Sources are processed. At cutover production is migrated fresh and preview's work replayed from the replay log, rehearsed until boring; Sources made on preview are numbered from a reserved range, so a Source ID means the same Source everywhere. Rules out curating on a local copy and a one-shot data copy at cutover.

**The public API is kept, released on the new back-end as `/api/v3`, with `/api/v2` answering 410.** The old API has real users. Rules out dropping the public API, and serving the old shape from the new model.

**The architecture is enforced by Boundary and custom Credo checks.** Agents write code that compiles and passes tests while breaking the architecture's intent; only deterministic checks hold against that (S2, S3, S7). Rules out relying on docs and review alone.

**The guardrail code shared with Oak Compendium lives in heartwood.** Copies in each project drifted. A guardrail is fixed in heartwood and taken by tag, never edited in `deps/`.

## Data

**Audit is a database layer, through Carbonite.** A Repo-level audit misses bulk writes, raw SQL and cascades; triggers record every row change and commit or roll back with it, and code only has to name who is acting (S6). Attribution (whose authority) stays separate from audit (who changed it). Rules out application-level audit logging.

## UI

**One design system for the public site and the admin, held by a conformance test.** The site and the admin had drifted into many local styles, and curation needs a dense, consistent UI. Rules out a separate admin look and off-system styling (U1, U2).
