# Phase 3: Move

Part of [the EWR to IAD move](README.md). The window: about an hour read-only, no full outage. The site keeps serving throughout: the app runs on two machines while it changes database, and Fly restarts them one at a time. Jeff runs each command and checks its result before the next; if anything is unexpected, stop.

**Going back.** Until step 9, going back loses nothing, because the old database is untouched and the site is read-only: set `DATABASE_URL` back to the value saved in phase 1 (`fly secrets set DATABASE_URL=<old> -a gallformers`, which restarts the machines one at a time) and turn read-only off.

**Lost writes.** Read-only blocks only admin routes. Page views and logins written to the old database between the dump (step 2) and the switch (step 5) aren't in the new one; step 6 copies the page views across if wanted. Logins just sync again next time.

## Steps

1. **Read-only on, with the banner**, on `/admin/ops`. Check that an admin edit page shows "Site Maintenance".

2. **Dump and restore the main database** into the new server (as rehearsed in phase 2). Note the time first, for step 6. On the new machine (`fly ssh console -a gallformers-pg`):

   ```bash
   date -u
   pg_dump -h <old host> -U <old user> -Fc <main database> \
     | pg_restore -h localhost -U gallformers -d <main database> --no-owner --no-acl --exit-on-error
   ```

   Check the row counts and `schema_migrations` against the old database, as in the rehearsal. `site_settings` has `read_only` true, so the new database starts read-only.

3. **Add an app machine in IAD**, still on the old database:

   ```bash
   fly scale count 1 --region iad -a gallformers
   ```

   This keeps the EWR machine (flyctl 0.5.6 and later sets the count per region listed). The plan it prints creates a new, empty `gallformers_data` volume for the logs; the old logs stay on the EWR volume until phase 4. Check: `fly machine list -a gallformers` shows two machines started, one in each region, health checks passing.

4. **Merge the `main` PR**: `fly.toml`'s `primary_region` to `"iad"`, and `db-snapshot.yml`'s proxy to the new server, `fly proxy 15432:5432 gallformers-pg.internal -o personal` (the backup's token can't look up apps, so the command names the host; the same token reaches the new server). First set the `production` environment's secrets `PG_USERNAME` (`gallformers`), `PG_PASSWORD` and `PG_DBNAME` to the new server's, with `gh secret set <name> -R jeffdc/gallformers -e production`: a repository secret of the same name would be ignored, since the environment's wins. If CI doesn't start a deploy (before cutover, `main`'s CI doesn't run for `fly.toml`), start it by hand: `gh workflow run deploy.yml --ref main`. It deploys across both machines, one at a time. (Merged before step 5, so the deploy doesn't restart a lone machine later.) Wait for the deploy and its smoke test to pass.

5. **Point the app at the new database:**

   ```bash
   fly secrets set DATABASE_URL=ecto://gallformers:<pw>@gallformers-pg.internal:5432/<main database> -a gallformers
   ```

   Fly restarts the two machines one at a time. Check: `fly status -a gallformers` both healthy; `curl -s https://gallformers.fly.dev/health`; a gall page, a host page (WCVP data), search, and `/admin/ops` still showing read-only on. On the new server, `SELECT count(*) FROM pg_stat_activity WHERE usename = 'gallformers';` shows the app's connections; on the old one they're gone.

6. **Copy the page views written since the dump** (optional): from the new machine, rows in the old database's `page_views` with `inserted_at` after step 2's time, appended to the new one (`\copy` out and in, through `psql`).

7. **Remove the EWR app machine.** This destroys a machine, which `runbooks/fly-operations.md` forbids as a rule because a deploy with no machine can create an empty volume; here the IAD machine is running with its own volume, so that can't happen. Jeff's explicit OK first:

   ```bash
   fly scale count 0 --region ewr -a gallformers
   ```

   Its volume stays until phase 4.

8. **Check the live site** at `https://gallformers.org`: pages, search, maps, images, login.

9. **Read-only off, banner off.** From here, going back means losing writes.

10. **Check the backup:** run `gh workflow run db-snapshot.yml` and watch it pass against the new server.

11. **Watch for a day:** `fly logs`, Grafana CPU steal on the app and database machines (IAD was short of capacity in March), and the next nightly backup.

## Status

Not started.
