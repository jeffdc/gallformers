# Architecture

Gallformers' structure: what the system is made of and how its parts connect. It changes when the structure does, not with each feature. The rules the code must follow are below, under [Rules](#rules); the decisions behind the structure are in [decisions.md](decisions.md). The look is the [design system](../../DESIGN.md)'s, coding style is [CODING_STANDARDS.md](../../CODING_STANDARDS.md)'s and Credo's, and how to work in the repo is [AGENTS.md](../../AGENTS.md)'s.

This describes the new back-end on the `taxogall` branch. Production runs `main` until cutover, with the old species-centric model; the old tables stay in the database only because the catalog migration reads them.

## System context

```mermaid
flowchart LR
  reader["Readers"] -->|HTTPS| cf
  curator["Curators and admins"] -->|HTTPS, Auth0 login| cf
  apiusers["Public API users"] -->|"/api/v2"| cf
  cf["CloudFront<br/>gallformers.org"] --> site
  site["Gallformers<br/>Phoenix app on Fly.io"]
  site --> db[("Fly Postgres<br/>gallformers-db")]
  site -->|observations, taxa| inat["iNaturalist API"]
  site -->|put, presign| s3["AWS S3"]
  reader -->|photos| cdn["CloudFront images CDN"]
  cdn --> s3
  site -->|login| auth0["Auth0"]
  producer["Import producer<br/>(curator's machine)"] -.->|"package files"| site
```

- **Readers** use the public site; every public page is readable without login.
- **Curators and admins** log in with Auth0 and edit on the public pages (Edit mode and the change tray) and in `/admin`. There is no sign-up; roles are set in Auth0.
- **The public JSON API** (`/api/v2`) is read-only, unauthenticated and rate limited, with an OpenAPI spec at `/api/docs`.
- **The import producer** (`services/import-producer/`, Python) turns a Source's document into an import package, running headless Claude Code on the curator's own subscription. A package reaches the app as files through `mix gallformers.import.submit`. The app makes no LLM calls.
- **WCVP** (Kew's plant checklist) is a separate database on the same Postgres cluster, restored from a dump.

## Runtime

- **One machine, one database cluster.** One release on one Fly machine in `ewr`; self-managed Fly Postgres (`gallformers-db`) over Fly's private network. The volume holds only log files. The in-memory rate limiter and the `SiteSettings` cache assume one machine (O9).
- **Boot** (`docker-entrypoint.sh`): run `Gallformers.Release.migrate/0`, with retries, then the server. Migrations run here, not as a Fly release command; the catalog migration never runs at boot.
- **Supervision** (`Gallformers.Application`, one-for-one): telemetry, `Repo`, Oban, `Repo.WCVP`, PubSub, `HealthWatchdog` (stops the node when the database stops answering, so Fly restarts it), `SiteSettings` (cached in `:persistent_term`), then the endpoint.
- **Background work.** Oban, on the main Repo, runs the durable work: the daily analytics rollup, moving an import package a step on, and refreshing a Gall's ID-tool row, enqueued inside the change's transaction. `Gallformers.Async.run/1`, an unsupervised `Task.start`, runs image variants, page-view writes, the iNat photo import and key PDFs.
- **Events inside a transaction.** `Taxa.Events`, `Facts.Events` and `Import.Events` call their listeners synchronously inside the writer's transaction, so a listener can refuse the change. Listeners are registered in `config/config.exs`, so the emitting context never references them.
- **PubSub** carries live updates: audited changes, record deletions, the change tray, the glossary and site settings.

## Code structure

A Phoenix monolith: business logic in `lib/gallformers/` as contexts, the web layer in `lib/gallformers_web/`, mix tasks in `lib/mix/tasks/`, development-only code (Credo checks, the style guide, mockups) in `dev/`. Every context declares its dependencies and exports with [Boundary](https://hexdocs.pm/boundary) (S2).

### Contexts

The new back-end is two systems, taxonomy (`Taxa`) and galls (`Catalog`), sharing Sources, Facts, audit and import (S4).

| Context | Responsibility | Owns |
|---|---|---|
| `Taxa` | Taxa at every rank, their names, placement tree and ancestry, taxonomic acts as Facts. Knows nothing about Galls. | `taxa`, the `taxon_*` tables except `taxon_wcvp`, the taxonomic Fact kinds' tables |
| `Catalog` | Galls, the gall Fact kinds, trait vocabularies, generation groups, and the read models the public pages read | `galls`, the gall Fact kinds' tables, the vocabulary tables, `gall_index` |
| `Facts` | Facts, their attributions to Sources, standings and contests | `facts`, `attributions`, the `attribution_*` tables |
| `Sources` | Sources, their stored documents and locating quotes in them | `source`, `source_documents`, `document_items` |
| `Audit` | The audit layer (Carbonite) and the change log | the `carbonite_default` schema |
| `Import` | Takes an import package in (the contract in `priv/import/`): validate, resolve, review, apply, replay, undo | the `import_*`, queue and replay tables |
| `Curation` | A curator's change set (the tray), applied through the import | `change_sets`, `change_set_items` |
| `CatalogMigration` | Fills the new tables from the old ones | none |
| `Ranges` | Host ranges of plant taxa, WCVP links and authorship | `host_range`, `taxon_wcvp` |
| `Places` | Places and their hierarchy | `place`, `place_hierarchy` |
| `Images` | Images of Galls and taxa, and their variants | `image` |
| `Accounts` | Users, synced from Auth0 at login | `users` |
| `Articles`, `Keys`, `Glossaries`, `ContentImages` | Articles, dichotomous keys (PDFs through Typst), the glossary, and their images | their tables |
| `Analytics` | Page views and daily rollups | `page_views`, the `daily_*` tables |
| `SiteSettings` | Read-only mode and the site banner | `site_settings` |
| `Search`, `Wcvp`, `INaturalist`, `Storage`, `Release` | Global search; WCVP data through `Repo.WCVP`; the iNaturalist client; S3 behind one wrapper; release tasks | none here |

`Gallformers.Galls` is old-model code with no boundary of its own: the old ID filter (for `mix gallformers.catalog.id_parity`) and a text helper the Gall page calls. The old tables have no Ecto schemas (S10). The other top-level modules (`Repo`, `ChangesetHelpers`, `SchemaFields`, `TextMatch`, `TaxonName`, `Async` and the like) are shared utilities.

### Dependencies

In outline (`mix xref graph` has the detail):

- **Facts, Sources and Audit** are the base. **Taxa** depends on Facts and Audit, never on Catalog. **Catalog** depends on Taxa, Facts, Sources, Places, Images, Ranges and Audit.
- **Import and Curation** sit above both systems; **CatalogMigration** and **Release** above everything.
- **The event listeners** run the other way at runtime (Taxa to Catalog and Import, Facts to Catalog and Taxa, Import to Curation), unseen by xref and Boundary.
- **Business logic never depends on the web layer** (S11). The web layer's `dirty_xrefs` in `lib/gallformers_web.ex` are its declared exceptions.

## Data

- **PostgreSQL 17**, schemas `public` and `carbonite_default`. The schema is defined only by migrations, applied at boot in production; there is no `structure.sql`.
- **One ID sequence** (`entity_id_seq`) for Galls and all taxa, continuing the old species IDs, so a Gall or plant keeps its URL and image paths. The catalog migration crosswalks old higher-taxon IDs so their URLs still resolve.
- **A Fact's identity.** A Fact has a kind, its typed details in a table Catalog or Taxa owns, and two keys fixed when it is made: its `slot` groups the Facts that compete for one value (a Gall's detachable, a taxon's placement), and its `contest` groups Facts that claim one thing for different holders (a name as one taxon's accepted name or another's synonym). `Facts.Standing` settles both.
- **The taxon tree** (`taxa`' placement and `taxon_ancestry`) is what pages read. `Taxa.Sync` rewrites it from the accepted taxonomic Facts in the same transaction and refuses an acceptance that would break it; `mix gallformers.taxa.check_sync` lists rows that differ from the Facts, and a test asserts there are none.
- **Audit.** Carbonite triggers record every row change on a tracked table against an audit transaction, which `Audit.transaction/3` or `Audit.run_multi/3` opens with its actor (`Audit.Actor`) and operation; the database refuses a write that names no actor (S6). Tables are tracked one by one in migrations (`Audit.Migration.track_table/2`).
- **Concurrency.** Fact writes, vocabulary writes and taxonomic acts serialise on one transaction-level advisory lock.
- **Read models.** Public pages read `Catalog.ReadModels.*` and `Taxa.ReadModels.*`, computed on read from current Facts, except `gall_index` (the ID tool's, refreshed by Oban after each change) and `taxon_ancestry`.

### Ranges and places

- **Places**: continents, countries and their subdivisions (ISO 3166-2 codes). Leaf places are what ranges are made of. A place's `code` joins it to the map tiles, built by `services/boundaries/` and served from S3.
- **Host ranges**: `host_range` rows on a plant taxon, each a place with its precision (`exact`, or `country`) and distribution (`native` or `introduced`), written only through `Ranges.update_taxon_places/3`. They are rows, not Facts.
- **WCVP sync**: WCVP's TDWG regions map to places many-to-many (`priv/repo/data/tdwg_to_places.json`); where a plant comes out both native and introduced, native wins. Curators sync ranges in bulk at `/admin/host-range` or per taxon in the range editor.
- **A Gall's potential range** (`Catalog.ReadModels.PotentialRange`) is computed, never stored: the union of its current Hosts' ranges, narrowed by its range Facts (`only` or `exclude` a place). A Gall with no range data is `:everywhere`. **Recorded occurrences** (`occurrence_facts`) are separate from the range.

## Web layer

- **Pipelines**: `:browser` (session, CSRF, the CSP, current user, analytics), `:api` (JSON, CORS, caching, the OpenAPI spec), the nonce pipelines for third-party pages, and the role pipelines `:admin`, `:superadmin` and `:operator`. The client IP comes from `fly-client-ip`. HTTPS is forced by Fly and CloudFront.
- **Authentication**: Auth0 through Ueberauth; the app holds no passwords. Roles come from an Auth0 claim into the session at login. In dev, `dev_auth_bypass` signs in an all-roles admin.
- **Authorization**: live sessions with on_mount guards (`:public`, `:admin`, `:superadmin`, `:operator`) (X7). The `:public` guard resolves a curator as an `Audit.Actor`, and pages enter Edit mode only with one. The content admins and the Oban and LiveDashboard mounts are gated by the role plugs.
- **Read-only mode** (`SiteSettings`, set at `/admin/ops`): `EnforceReadOnly` answers 503 on the admin pipelines (X6). CloudFront can serve a maintenance page for the whole site, and an outage page when the origin fails.
- **CSP**: a literal in the router passed to `put_secure_browser_headers` (X3, X4). Scripts load only from the site, plus the theme-init script, allowed by its sha256 hash; violations are reported to `/csp-reports` and logged. LiveDashboard, Oban Web and Swagger UI get a per-request nonce (`Plugs.ContentSecurityPolicy`). Inline `on*=` handlers are blocked, so hooks do that work.
- **Every page** carries the command palette (`PaletteLive`) and the change tray (`TrayLive`), rendered from the root layout. Dev-only routes exist only with `dev_routes`.
- **Public API** (`/api/v2`): GET only, OpenApiSpex specs, JSON from the read models, rate limited per IP in memory (X5). CI fails a PR that changes an API controller without bumping `API_VERSION`.
- **Uploads** go from the browser straight to the images bucket through presigned URLs; the app then makes the variants.

## Front end and design system

- **Rendering**: server-rendered LiveView, with one esbuild bundle (`assets/js/app.js`) and its hooks in `assets/js/hooks/`, each with a Vitest test. The only npm dependencies are MapLibre GL and PMTiles, for the range maps. Fonts are self-hosted; site pages load no external scripts.
- **CSS**: Tailwind v4. `assets/css/system/` is the design system: tokens (light and dark, two densities), fonts, base styles and components.
- **Component library**: `lib/gallformers_web/components/`, catalogued in [components.md](../design-system/components.md) and shown at `/dev/design-system` (U1).
- **Conformance**: `GallformersWeb.DesignSystem.Conformance` scans templates and CSS for off-system styling, held at its baseline in `test/support/design_system_baseline.json` (U2).

## Delivery

- **Toolchain**: one Nix flake for dev and CI, loaded by direnv; the project's Postgres runs on `127.0.0.1:54317` (`scripts/dev-db`). The Dockerfiles must match the flake, which heartwood_guardrails' `check-toolchain` checks.
- **Checks**: what `mix precommit` and `make done-checks` run is in `mix.exs`'s `precommit` alias and the Makefile's `done-checks` target, and when each is required is in AGENTS.md; which check holds which rule is under [Rules](#rules). The guardrails (commit gate, push guard, ratchets, retirements, `check-toolchain`, the architecture review) come from heartwood_guardrails, pinned by tag and configured in `dev/guardrails/config.sh`.
- **Release**: PRs to `main`, merged by the maintainer. A green CI run on `main` deploys the commit it tested to Fly, then runs `mix smoke_test` against the site. A manual Deploy run is refused unless started from `main`, and a deploy run restores CI's cache without saving it.
- **Preview**: a second Fly app (`fly.preview.toml`), deployed by hand with `make preview`. It writes images under a `preview/` prefix and shares the private bucket with production.
- **Infrastructure**: AWS (S3, CloudFront, IAM, Route53, the downdetector Lambda) is in OpenTofu under `infra/` ([infra/README.md](../../infra/README.md)); the Fly apps, Postgres and secrets, Auth0 and the registrar are outside it.
- **Environments**: dev with private storage on local disk and the auth bypass; tests on a database per checkout, rebuilt from `priv/repo/test_seeds.sql` through the catalog migration, with S3 off, iNaturalist through `Req.Test` and Oban inline.

## Observability and data safety

- **Logs**: JSON to stdout, collected by Fly, and in production a rotating file on the volume.
- **Metrics**: Telemetry metrics shown in LiveDashboard; nothing reports them elsewhere. **Errors**: no error tracking service.
- **Health**: `GET /health` runs `SELECT 1` for Fly's check; the downdetector Lambda requests the home page on a schedule and emails on failure.
- **Backups**: a daily GitHub workflow dumps production to a private bucket, uploading with an AWS role it assumes through GitHub's OIDC (upload only, no stored key), then builds a public snapshot without the audit schema and the private tables (`priv/snapshot/tables.txt`, failing closed on an unknown table). The images bucket is versioned.

## Rules

The rules the code must follow. A check fails when its rule is broken, or, for a ratchet, when the count of known violations grows past its baseline in `test/support/`; "advisory" means a Credo check that reports but never fails. "Review" means no check holds the rule: the commit gate's reviewer and the periodic architecture review (`mix heartwood.architecture`, with Gallformers' questions in [`dev/guardrails/architecture.md`](../../dev/guardrails/architecture.md)) hold it. Known violations are in the [backlog](../backlog.md). IDs are stable and never reused. Rules AGENTS.md states and a check enforces (retirements, the duplicate-code ratchet, warnings as errors, the commit gate, the push guard, `make done-checks`, the conformance baseline) are not repeated here.

### Structure

| ID | Rule | Check |
|---|---|---|
| S1 | A context owns its tables. No other module reads or writes them; others call its public functions. Accepted exceptions: Catalog, Taxa, Import and Curation reading `facts` and `attributions`; `Audit.ChangeLog`'s joins over the tables it reports on; CatalogMigration's writes. | Boundary sees calls into other contexts' modules, not queries on their schemas or tables: review |
| S2 | Every context declares its dependencies and exports in Boundary; a new cross-context call is declared first. | Boundary, through `mix compile --warnings-as-errors` |
| S3 | The web layer reaches data only through contexts: no `Repo`, `Ecto.Query` or `Repo.transaction` in `lib/gallformers_web` (the health check is exempt). Contexts own transactions. | `NoRepoInWeb`, `NoTransactionOutsideContext`, `NoEctoQueryInLiveView` (advisory) |
| S4 | Two systems: taxonomy knows nothing about Galls; the gall system knows taxa only by ID and through the taxonomy API. Nothing else crosses. | Boundary (Taxa can't depend on Catalog); Catalog's side: review |
| S5 | One write path: for any data, exactly two ways in (its editing screen and the import), and both call the same code to validate, write and read it. | review |
| S6 | Every write to a tracked table names its actor, and the database refuses one that doesn't. | Carbonite's trigger and the `transactions_meta_attribution` CHECK; which tables are tracked: review |
| S7 | A shared capability has one owner; everything else calls it. | `SingleEntryPoint` (`.credo.exs`) |
| S10 | The old tables are read only by the catalog migration. Reading `abundance`, and `species` in the Host range write, is accepted until the old tables go. | review |
| S11 | Business logic never depends on the web layer; `Gallformers.Application` starting the endpoint and telemetry is the one exception. | Boundary: no context declares `GallformersWeb` |

### Web layer

| ID | Rule | Check |
|---|---|---|
| W1 | LiveViews are routers, not orchestrators: they turn events into context calls and results into assigns. | review |
| W2 | State with its own lifecycle is a LiveComponent. | review |
| W3 | Duplication across LiveViews means a missing abstraction below them: a LiveComponent, a handler module or a context function. | The duplicate-code ratchet catches copies; near-copies: review |
| W4 | One function sets defaults; callers override only what differs. | review |

### Domain and data

| ID | Rule | Check |
|---|---|---|
| D1 | Domain concepts are types, not strings: a format parsed in more than one place is an unmodelled type. Taxon names are parsed only by `Gallformers.TaxonName`. | review |
| D2 | Queries use Ecto, not raw SQL; input is never interpolated into SQL. | review |
| D3 | Durable, retryable or scheduled work runs on Oban; a plain GenServer, `Task.start` or `Process.send_after/3` only where persistence and retries don't matter. | review |
| D4 | Every S3 request goes through `Gallformers.Storage.S3`, which makes none in tests. | `s3_enabled: false` in tests; the wrapper: review |

### Security

| ID | Rule | Check |
|---|---|---|
| X1 | Input never becomes an atom. | Sobelow in the Security Audit, in part; review |
| X2 | `raw/1` only on trusted HTML. | Sobelow in the Security Audit, in part; review |
| X3 | No inline scripts; no external scripts or stylesheets. Accepted: the theme-init script in the root layout, which must run before first paint and is allowed by its hash; Swagger UI from cdnjs. | The CSP, in the browser; `content_security_policy_test.exs` fails on an inline `on*=` handler |
| X4 | The Content-Security-Policy is enforced, with a report endpoint. | `content_security_policy_test.exs`; Sobelow's `Config.CSP` |
| X5 | Rate limits key on the trusted client IP. | review |
| X6 | Read-only mode stops every write. | review |
| X7 | Every screen that writes sits behind an on_mount role guard. | `role_live_session_test.exs` and `admin_actor_test.exs`, for the routes they list; the rest: review |
| X8 | Dev never writes to production storage. | review |

### UI and design system

| ID | Rule | Check |
|---|---|---|
| U1 | All UI is built from the design system's components, never a custom inline version. One that almost fits is extended with its catalog entry; when none fits, the maintainer is asked, with a proposed entry. | review |
| U2 | Colour, type, spacing, radius and shadow come from the tokens. | The conformance ratchet |
| U3 | A domain formatting rule has one function and one component (scientific names through `<.taxon_name>` and `<.gall_name>`), with semantic markup rather than visual classes. | review |

### Tests

| ID | Rule | Check |
|---|---|---|
| T3 | Tests create the data they assert on. Seed rows are fixtures a test may use, but never by a hard-coded ID: look the row up (for example `Taxa.get_by_legacy_id/2`). | `NoHardcodedIds` and `TestsOwnTheirData` (advisory); the rest: review |
| T4 | No mocking libraries; stub through behaviours. | `NoMockingLibraries` (advisory) |
| T5 | No `Process.sleep` in tests. | review |
| T6 | LiveView tests verify database state, not only the flash. | review (`FlashOnlyAssertions` exists but isn't registered) |

### Operations

| ID | Rule | Check |
|---|---|---|
| O5 | Environment variables are read only in `config/runtime.exs`. | review |
| O6 | Production fails loudly on a missing secret. | review |
| O8 | Only `main` deploys to production. | `deploy.yml`'s guard on manual runs; the rest: review |
| O9 | Production runs one machine, and code may assume it. | review |
