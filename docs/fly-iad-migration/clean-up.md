# Phase 4: Clean up

Part of [the EWR to IAD move](README.md). Detailed when it's next; what's known now:

- **Retire the old database** after a week on the new one, with a backup from the new server restore-tested: with Jeff's OK, destroy the `gallformers-db` app, which takes its EWR machine `85379da4457e68`, its volume `vol_vxmz86pm5mm52on4` and the stray IAD volume `vol_vz56250m1w58mozv`. Optionally keep one last `pg_dump` of it in S3 first.
- **Remove the EWR app volume** `vol_42lpw56y5wlp5z1r` (Jeff's OK), after fetching any of its logs worth keeping (`/data/logs`).
- **Docs on `taxogall`** that name EWR, `gallformers-db` or postgres-flex: `fly.toml`; `.github/workflows/db-snapshot.yml`; `runbooks/fly-operations.md`, `diagnose-deployment-issue.md`, `incident-response.md`, `postgres-maintenance.md`, `restore-database.md` and `wcvp.md`; `infra/README.md` (Region Strategy); `docs/architecture/README.md` (the diagram); `docs/backlog.md` (the reverse-proxy entry); `docs/taxogall/preview.md`. On `main`: `.env.sample`, `runbooks/postgres-maintenance.md` and `wcvp.md`. Correct the March incident doc's cleanup list, which marks `vol_vz56250m1w58mozv` deleted. `runbooks/fly-operations.md` gains the new database: how it's deployed, version bumps, and that its `fly.toml` is `fly.db.toml`.
- **Rotate the credentials exposed on 2026-10-28** (Jeff, 2026-12-22: done as part of this move), never closed out since: the Auth0 client secret, and every copy of the old database password (the `PG_PASSWORD` GitHub secret, old shell exports, the old `.env`). The old password itself and the probably unused `gallformers_preview` role and database go with `gallformers-db`.
- **Record the move** briefly (dates, new machine and volume IDs, how long read-only lasted) in this plan's README, and mark the plan done.

## Status

Not started.
