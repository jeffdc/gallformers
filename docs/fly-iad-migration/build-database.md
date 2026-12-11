# Phase 2: Build the database

Part of [the EWR to IAD move](README.md). The new database is built and rehearsed alongside production, which doesn't notice. Jeff runs each Fly command and sets every secret; agents never read or guess secrets.

## Steps

1. **Create the app, its volume and the superuser password** (from `main` with `fly.db.toml` merged):

   ```bash
   fly apps create gallformers-pg
   fly volumes create pg_data --region iad --size 10 -a gallformers-pg
   fly secrets set POSTGRES_PASSWORD=<new, from the password manager> --stage -a gallformers-pg
   fly deploy -c fly.db.toml
   ```

   10 GB holds today's data with room for taxogall's (about 4 GB) and WAL, about $1.50 a month; volumes grow but don't shrink. Check: `fly machine list -a gallformers-pg` shows one machine started in IAD with the volume attached, and `fly checks list -a gallformers-pg` passing. `fly ips list -a gallformers-pg` shows no public address.

2. **The app's role and the two databases.** On the new machine (`fly ssh console -a gallformers-pg`, then `psql -U postgres`):

   ```sql
   CREATE ROLE gallformers LOGIN PASSWORD '<new, from the password manager>';
   CREATE DATABASE <main database name> OWNER gallformers;
   CREATE DATABASE wcvp OWNER gallformers;
   ```

   The app role is not a superuser: it owns its databases, which covers Ecto's migrations (only `plpgsql` is used).

3. **Load `wcvp`.** It's reference data that doesn't change, so it loads now, not in the window. From the new machine, straight from the old database over Fly's private network:

   ```bash
   pg_dump -h <old host from phase 1> -U <old user> -Fc wcvp \
     | pg_restore -h localhost -U gallformers -d wcvp --no-owner --no-acl --exit-on-error
   ```

   Check: `SELECT count(*) FROM wcvp_names;` matches the old database.

4. **Rehearse the main database**, timed, the same way:

   ```bash
   time sh -c 'pg_dump -h <old host> -U <old user> -Fc <main database> \
     | pg_restore -h localhost -U gallformers -d <main database> --no-owner --no-acl --exit-on-error'
   ```

   Check row counts of the main tables against the old database (`species`, `source`, `image`, `users`, `page_views`, `site_settings`, `oban_jobs`), and `schema_migrations` has the same latest version. Record the time here: it sets the read-only window.

5. **Try the app against it** (optional, recommended): on Jeff's laptop, `fly proxy 15433:5432 -a gallformers-pg`, then run `main`'s app locally with `DATABASE_URL=ecto://gallformers:<pw>@localhost:15433/<main database>` and click through a gall, a host, search and the admin. This puts a production copy on the laptop as `make download-db` already does.

6. **Empty the rehearsal copy** so the move restores into a clean database. On the new server only, never `gallformers-db`, with Jeff's OK:

   ```sql
   DROP DATABASE <main database>;
   CREATE DATABASE <main database> OWNER gallformers;
   ```

## Rehearsal results

Not yet run.

## Status

Not started.
