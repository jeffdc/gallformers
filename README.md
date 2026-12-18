# Gallformers

[![Uptime](https://img.shields.io/endpoint?url=https%3A%2F%2Fraw.githubusercontent.com%2Fjeffdc%2Fgallformers-status%2Fmaster%2Fapi%2Fgallformers-production%2Fuptime.json)](https://jeffdc.github.io/gallformers-status/)
[![Response Time](https://img.shields.io/endpoint?url=https%3A%2F%2Fraw.githubusercontent.com%2Fjeffdc%2Fgallformers-status%2Fmaster%2Fapi%2Fgallformers-production%2Fresponse-time.json)](https://jeffdc.github.io/gallformers-status/)

The gallformers.org website - a comprehensive database and reference guide for galls.

## Quick Start

The whole toolchain (Elixir, Erlang/OTP, Node, Postgres, libvips, Typst, Tailwind, Python/uv) comes from a Nix flake, pinned in `flake.lock` and shared with CI and the Dockerfiles.

```bash
direnv allow            # once per checkout: loads the dev shell from flake.nix
make db-start           # start the dev Postgres 17 (127.0.0.1:54317)
make download-db        # restore the latest production backup into gallformers_dev (needs AWS credentials)
make wcvp-restore       # restore the WCVP plant-name database
make dev                # start the dev server
```

Visit [localhost:4000](http://localhost:4000) in your browser.

Development needs no secrets and loads no `.env`: admin pages use the dev auth bypass (`config/dev.exs`), private storage is on local disk and the database is the dev shell's Postgres. Never keep production credentials in a file or your shell profile.

## Prerequisites

- **[Nix](https://github.com/NixOS/nix-installer)** with flakes enabled. The NixOS community installer: `curl -sSfL https://artifacts.nixos.org/nix-installer | sh -s -- install --enable-flakes`
- **[direnv](https://direnv.net/)** hooked into your shell (`eval "$(direnv hook zsh)"`), plus **[nix-direnv](https://github.com/nix-community/nix-direnv)** for caching (`nix profile install nixpkgs#nix-direnv`, then `source $HOME/.nix-profile/share/nix-direnv/direnvrc` in `~/.config/direnv/direnvrc`)
- **AWS credentials** for `make download-db` (private backups bucket)
- **Playwright browsers** for E2E tests only: `make e2e-setup`

Without direnv, `nix develop` opens the same shell.

**Claude Code:** its Bash tool doesn't run direnv's prompt hook. Add `SessionStart` and `CwdChanged` hooks that run `direnv export bash > "$CLAUDE_ENV_FILE"` (see the direnv section of the [hooks guide](https://code.claude.com/docs/en/hooks-guide)) so commands and subagents get the dev shell.

## Database

The dev shell runs its own Postgres 17, separate from any other Postgres on the machine:

```bash
make db-start           # start (initializes the cluster on first run)
make db-status          # running? which port, data dir, version
make db-stop            # stop
```

- Listens on TCP only at `127.0.0.1:54317`, never 5432, so it can run next to Postgres.app or a Homebrew Postgres.
- Data lives in `~/.local/share/gallformers/postgres-17`, shared by all worktrees.
- Override the port, host or data directory in a gitignored `.envrc.local`, then `direnv reload`:

  ```bash
  export GALLFORMERS_PG_PORT=55432
  export GALLFORMERS_PG_DATA=/some/other/dir
  ```

To create an empty database instead of restoring production data, run `mix ecto.setup`.

## Development

```bash
make dev                # start the dev server (deps, assets, git hooks first)
make test               # rebuild the test database, then run the JS and Elixir tests
mix test                # run the Elixir tests without rebuilding
mix precommit           # the checks a commit must pass
make done-checks        # the checks finished work must pass
make ci                 # most of CI: precommit, the asset build, Dialyzer
```

When each check is required: [AGENTS.md](AGENTS.md). Coding conventions and testing: [CODING_STANDARDS.md](CODING_STANDARDS.md).

### Test Database

Each checkout has its own test databases (`gallformers_test` and `wcvp_test`, suffixed `_<worktree>` in a git worktree), rebuilt by `make test` or by hand with `make test-db`. The build runs the Ecto migrations, loads the seed rows in `priv/repo/test_seeds.sql` (in the old tables) and the WCVP sample in `priv/repo/wcvp_test_setup.sql`, then runs the catalog migration with the seeds' curated decisions (`test/support/fixtures/catalog_migration/`) to fill the new back-end's tables.

`make test-prod-data` checks the new back-end's invariants against a converted copy of production data (`test/prod_data/`); like the E2E tests, it is excluded from `mix test`.

## E2E Tests

Browser tests use [phoenix_test_playwright](https://hex.pm/packages/phoenix_test_playwright) with Firefox, and live in `test/e2e/`. They are excluded from `mix test` and CI. Each target loads a converted production copy into the test database (`load-prod-data-test` in the Makefile: it restores the latest backup, which needs AWS credentials, or clones a converted copy named by `PROD_DATA_DB=<db>`) and rebuilds the test database afterwards. Install the browsers once, and after Playwright upgrades, with `make e2e-setup`.

```bash
make e2e                # all E2E tests
make e2e-changed        # only tests affected by files changed since main (REF=<ref> for another)
make e2e-public         # one area: e2e-public, e2e-search, e2e-browse, e2e-admin, e2e-auth
make e2e-headed         # with a visible browser (or E2E_HEADED=1 with any target)
make e2e-slow           # visible browser, with --trace
```

| Directory | Covers |
|---|---|
| `public/` | Home, about, articles, explore, filter guide, glossary |
| `search/` | Global search, the ID tool |
| `browse/` | Gall and Host pages, and moving between them |
| `admin/` | Only that `/admin` turns away a visitor who isn't signed in |
| `auth/` | Sign-in links, protected routes |

A test module uses `GallformersWeb.E2ECase` and is tagged `@moduletag :e2e` plus its area's tag (`:e2e_public`, `:e2e_search`, `:e2e_browse`, `:e2e_admin`, `:e2e_auth`). `test/support/e2e_case.ex` documents the rest.

## Project Structure

```
gallformers/
├── lib/                 # Elixir application code
├── assets/              # Front end (JS, CSS, Tailwind)
├── priv/                # Static files, migrations, seeds
├── test/                # Tests
├── config/              # Phoenix configuration
├── dev/                 # Dev-only code, Credo checks, git hook shims, guardrail settings
├── scripts/             # Dev scripts (dev-db, e2e-changed)
├── infra/               # AWS infrastructure (OpenTofu)
├── runbooks/            # Operational procedures
├── docs/                # Architecture, domain and design-system docs, plans
└── services/            # Auxiliary services (boundaries, import-producer)
```

## Boundary Tiles (Range Maps)

Range maps use PMTiles vector tiles built from Natural Earth shapefiles. Production serves them from S3 through CloudFront; dev serves `priv/static/data/boundaries.pmtiles`.

```bash
# Build the tiles locally (about 2 minutes; needs gdal, tippecanoe and jq)
cd services/boundaries
./build_boundaries.sh ../../priv/static/data/boundaries.pmtiles

# Or use the production tiles instead
make dev-cloudfront
```

Details: [services/boundaries/README.md](services/boundaries/README.md) and [runbooks/map-tiles.md](runbooks/map-tiles.md).

## Operations

Production runs on Fly.io and deploys only from `main`, through CI. How it is built and run (hosting, backups, monitoring, logs, authentication, the private data left out of public snapshots) is in [docs/architecture/](docs/architecture/README.md); procedures are in [runbooks/](runbooks/README.md).

- **Releases:** after a deploy, create a GitHub Release (`gh release create`) whose notes say in plain language what changed since the last one. Tags are CalVer, such as `v2026.2.6`, with `.2`, `.3` for further releases the same day.
- **Monitoring:** the [status page](https://jeffdc.github.io/gallformers-status/) (Upptime); Fly's [metrics dashboard](https://fly-metrics.net/d/fly-app/fly-app?orgId=932898) (view only, no alerting); an AWS Lambda that requests the site every 5 minutes and emails on failure (`infra/lambda.tf`); and Fly's automatic emails on out-of-memory events.

## Contributing

Rules for anyone working on the code, person or agent: [AGENTS.md](AGENTS.md).
