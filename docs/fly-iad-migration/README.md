# Fly region move: EWR to IAD

Fly is closing its Secaucus region (EWR) and moving what runs there to Ashburn (IAD) ([announcement](https://fly.io/changelog/2027-region-consolidation.md), [FAQ](https://fly.io/region-consolidation)). Production (`gallformers`) and its database (`gallformers-db`) run in EWR; `gallformers-preview` and `oaks` are already in IAD. We move ourselves, before Fly does, onto a new database in IAD.

## Goals

- Production and its database run in IAD, with no data lost.
- No full outage: the site stays up, read-only for about an hour, while the data moves.
- The database no longer depends on Fly's unmanaged Postgres tooling.
- Nothing is left in EWR, and the docs say what's built.

Done when the app runs only in IAD against the new database, the nightly backup runs against it, `gallformers-db` and the EWR volumes are gone, and the docs that name the region or the database are current.

## Settled decisions

- **We move ourselves, not Fly** (Jeff, 2026-12-10). Fly moves apps itself from 2027-02-01 (done by 2027-03-31), at a time of its choosing, and doesn't say how it handles unmanaged Postgres.
- **A new database, not a copy of the old one's disk** (Jeff, 2026-12-10). Copying the volume means the database is down while it's copied (10 to 15 minutes, more if IAD is short of capacity), more outage than any earlier move. Instead a new database in IAD is loaded with `pg_dump` and `pg_restore` (the tools `db-snapshot.yml` runs nightly) while the site is read-only, then the app is pointed at it. The old database keeps running untouched, so until the end of the move going back is a secret change, with nothing lost.
- **The official `postgres` image, configured in this repo** (Jeff, 2026-12-10), not postgres-flex or Fly's Managed Postgres. Fly has archived its unmanaged Postgres ("no longer maintained, and Fly.io Support is not able to provide support or guidance for it", [docs](https://docs.fly.io/unmanaged-postgres)); staff said in April 2025 that the `fly postgres` commands "will be going away, or being repurposed". No shutdown date is given, but postgres-flex depends on `fly postgres` tooling and a Consul service Fly hosts. Managed Postgres was ruled out: about five times the cost (Basic, $38 a month against about $7), for problems Gallformers hasn't had; its incidents were Fly's infrastructure, not Postgres. The new database is one machine and a volume, deployed by `fly deploy` from a `fly.toml` here, with no Fly-specific parts.
- **Postgres 17.12**, the latest 17 (Jeff, 2026-12-10). Production is on 17.2, ten minor releases behind. Not 18 or 19 now: CI, `db-snapshot.yml` and the dev shell all pin 17, and `pg_dump` refuses a newer server, so the nightly backup would break. 18 is an item in taxogall's [after release](../taxogall/after-release.md). Fly offers `gallformers-db` an image update to postgres-flex 17.7 (v0.2.1); it is skipped on purpose (Jeff, 2026-12-22): it restarts a database the move replaces, to reach an older version than the move installs.
- **Jeff runs or approves every Fly command, one at a time,** per `runbooks/fly-operations.md`. Destroying volumes, machines and apps waits for his explicit OK each time.

## Facts the plan rests on (checked 2026-12-10; regions and volumes rechecked 2026-12-18; deploys, backups and flyctl rechecked 2026-12-22)

| What | Value |
|---|---|
| App machine | `4d893e0dc36218` (damp-dust-4976), EWR, shared-cpu-1x 1 GB, volume `vol_42lpw56y5wlp5z1r` (`gallformers_data`, 5 GB, logs only) at `/data` |
| Old database | app `gallformers-db`, machine `85379da4457e68` (black-river-3516), EWR, `flyio/postgres-flex:17.2`, one node, volume `vol_vxmz86pm5mm52on4` (`pg_data`, 5 GB). The app's primary region is still `iad`, left from before the March move, so Fly's dashboard lists `gallformers-db` as IAD; `fly machine list` shows where it runs |
| Databases | the main one (name in `DATABASE_URL`) and `wcvp`; `runtime.exs` derives the `wcvp` URL by swapping the database name, so both must be on one server; extensions: `plpgsql` only |
| Data size | about 166 MB main (the 2026-11-13 snapshot, restored locally), 749 MB `wcvp`; `taxogall` locally is about 4 GB |
| Stray IAD volumes | `vol_42k51j2mz0qe3g94` (`gallformers_data`, 5 GB, unattached, origin unknown) and `vol_vz56250m1w58mozv` (`pg_data` on `gallformers-db`, 2 GB, unattached, the pre-March database; the March incident doc wrongly marks it deleted). `fly scale count 1 --region iad` attaches an unattached volume of the right name, so the first must go before the app moves |
| Writes during read-only | read-only (`EnforceReadOnly`) blocks admin routes only. Still written: page views (`Analytics.track_page_view`, every public request), users at login (`Accounts.sync_user_from_auth0`), and Oban's one cron job, `Analytics.RollupWorker` at 07:00 UTC. Written to the old database after the dump, these are lost unless copied (the move's optional step) |
| Region-specific code | none: no `FLY_REGION`, no `<region>.<app>.internal` |
| Deploys | `.github/workflows/deploy.yml` deploys `gallformers` after CI passes on a push to `main`, or when started by hand from `main` (`gh workflow run deploy.yml --ref main`). `main`'s CI doesn't run for a change to `fly.toml` alone (taxogall's does), so before cutover such a change is deployed by hand. Its Fly token, `FLY_API_TOKEN` in the `production` GitHub environment, can deploy only `gallformers`, so Jeff deploys `gallformers-pg` with his own login. CloudFront reaches the app at `gallformers.fly.dev`, so no DNS or OpenTofu change |
| Backups | `db-snapshot.yml` (on `main` and `taxogall`) runs `fly proxy 15432:5432 gallformers-db.internal -o personal` with `FLY_DB_BACKUP` from the `production` environment, then `pg_dump` with `PG_USERNAME`, `PG_PASSWORD` and `PG_DBNAME`, also from `production`. That token can open a proxy but can't look up apps, so the command names the host, not `-a`; it works for `gallformers-pg` too |
| flyctl | v0.5.39 (Fly's FAQ needs v0.5.6 or later) |

## Phases

| # | Phase | Needs | Status |
|---|---|---|---|
| 1 | [Prepare](prepare.md): confirm the database settings, remove the stray app volume, the new database's `fly.toml` on `main`, pick the window | Jeff's OK to destroy the stray volume | Next; not started (2026-12-22) |
| 2 | [Build the database](build-database.md): the new app in IAD, `wcvp` loaded, a timed rehearsal of the main database | 1 | Not started |
| 3 | [Move](move.md): read-only, dump and restore, the app to IAD on the new database | 2; a window | Not started |
| 4 | [Clean up](clean-up.md): retire `gallformers-db` and EWR, bring the docs current | 3, and a week running | Not started |
