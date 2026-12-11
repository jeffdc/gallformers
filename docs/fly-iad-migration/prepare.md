# Phase 1: Prepare

Part of [the EWR to IAD move](README.md). None of this touches the running site. Jeff runs each Fly command, one at a time, and checks its result before the next.

## Steps

1. **Read the current database settings.** This prints only what follows the `@` (host, port, database name), not the user or password:

   ```bash
   fly ssh console -a gallformers -C "printenv DATABASE_URL" | sed -E 's#^.*@##'
   ```

   The database name is kept on the new server. Save the whole current `DATABASE_URL` in the password manager: it is how the move goes back. Also note the old server's settings, as a starting point for the new one's:

   ```bash
   fly postgres config show -a gallformers-db
   ```

2. **Remove the stray IAD app volume**, so `fly scale count` can't attach it in the move. Look, then destroy, with Jeff's OK:

   ```bash
   fly volumes show vol_42k51j2mz0qe3g94 -a gallformers
   fly volumes destroy vol_42k51j2mz0qe3g94 -a gallformers
   ```

   It must show no attached machine. (The stray `pg_data` volume on `gallformers-db` goes with that app in phase 4.)

3. **The new database's config on `main`**: a PR adding `fly.db.toml` beside `fly.toml` and `fly.preview.toml`. Merging it changes nothing that runs (CI deploys only `fly.toml`). Draft, with the server settings settled against step 1's output:

   ```toml
   # Gallformers production database: the official Postgres image, one machine
   # and a volume, reachable only on Fly's private network
   # (gallformers-pg.internal:5432). Deploy with: fly deploy -c fly.db.toml

   app = "gallformers-pg"
   primary_region = "iad"

   [build]
     image = "postgres:17.12"

   [env]
     # A subdirectory: the volume's root holds lost+found, which initdb refuses
     PGDATA = "/data/pgdata"

   [processes]
     app = "postgres -c shared_buffers=256MB -c effective_cache_size=768MB -c maintenance_work_mem=64MB"

   [mounts]
     source = "pg_data"
     destination = "/data"

   [checks.postgres]
     type = "tcp"
     port = 5432
     interval = "15s"
     timeout = "5s"
     grace_period = "30s"

   [[vm]]
     memory = "1024mb"
     cpu_kind = "shared"
     cpus = 1
   ```

   No `[http_service]` or `[[services]]`: the app gets no public address, and Fly's proxy never stops the machine. The image listens on all addresses (IPv6 included) and asks for a password from any host (scram-sha-256). Pin the exact version; bumping it is a `fly deploy -c fly.db.toml`, a few seconds' restart.

4. **Check the maintenance banner** on `/admin/ops` (the banner and the read-only switch), and decide its wording: the site will be read-only for about an hour.

5. **Pick the window**: a quiet time, not across 07:00 UTC (the analytics rollup). About 90 minutes set aside for about an hour read-only. Before 2027-02-01.

## Status

Not started.
