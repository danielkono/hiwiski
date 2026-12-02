---
title: Updates
description: Updating a self-hosted Hiwiski server with Docker Compose — with a backup first.
weight: 40
---

## Updating

1. Put the new version into `.env`: `HIWISKI_VERSION=<new version>`.
2. Pull the image and start:

```sh
docker compose pull app
docker compose up -d
```

**The server backs up by itself** when it starts with another version than it last ran — before it touches the database. Until that backup is written the app is not reachable yet; the log says *"Backing up before the update to …"*. If the backup fails (a full disk, mostly), the server migrates nothing and does not start; the old version still starts as it was.

What a version brings and whether there is anything to watch when updating is under [What's new]({{< relref "whats-new" >}}), in the *Upgrade notes*. The next version can be tested ahead of time, as a pre-release with an image of its own; how is under [Preview]({{< relref "/whats-new/preview" >}}).

## Back to the old version

The same, with the old version in `.env`. Schema changes are made so that the old server still starts on the new schema. The backup made before the update — *"Before the update to …"* in the list — restores on the old version and on every newer one.

## The database's own role (optional)

A server set up with the current files signs in to Postgres with a role of its own that is no superuser: if a flaw ever let SQL through, it could not reach further than the database. One set up before keeps its single role and keeps working unchanged. To move it over:

1. Back up first (*Back up now*). Download the current `docker-compose.yml` from the release, then `docker compose up -d postgres` and `docker compose stop app`. If you already copied `HIWISKI_DB_ADMIN_USER` and `HIWISKI_DB_ADMIN_PASSWORD` from the new `.env.example` into your `.env` without moving, remove those two lines first.
2. Open a database shell: `docker compose exec postgres sh -c 'psql -U "$HIWISKI_DB_USER" -d "$POSTGRES_DB"'` (until step 3 that is your old role, the superuser), and paste this, with a new long password (`openssl rand -hex 24`) and, if yours is another, your `HIWISKI_DB_NAME` in place of `hiwiski` in the last line:

```sql
create role hiwiski_app login password 'NEW-PASSWORD'
  nosuperuser nocreatedb nocreaterole noreplication nobypassrls;
do $$
declare t record;
begin
  for t in select tablename from pg_tables where schemaname = 'public' loop
    execute format('alter table public.%I owner to hiwiski_app', t.tablename);
  end loop;
end $$;
alter database hiwiski owner to hiwiski_app;
```

3. In `.env`: rename `HIWISKI_DB_USER` and `HIWISKI_DB_PASSWORD` to `HIWISKI_DB_ADMIN_USER` and `HIWISKI_DB_ADMIN_PASSWORD`, keeping their values, and add `HIWISKI_DB_USER=hiwiski_app` and `HIWISKI_DB_PASSWORD=` with the new password.
4. `docker compose up -d`.

## Postgres 19 (optional)

Since 2026.1.16 the compose file names Postgres 19. A server set up before stays on Postgres 18 and keeps working unchanged: an update changes only `HIWISKI_VERSION`. If you take a newer `docker-compose.yml` from a release, keep its line `image: postgres:18-alpine` — or move the database over.

A new major version of Postgres does not take over the data of the one before: Postgres 19 does not start while the volume still holds the database of 18, and its log says *"there appears to be PostgreSQL data in: /var/lib/postgresql/18/docker"*. Moving takes a dump and a restore, a few minutes for a family; the app is not reachable meanwhile. In the instance's directory:

1. Back up first (*Back up now*), then `docker compose stop app`.
2. Dump the database, still with Postgres 18:

   ```sh
   docker compose exec -T postgres sh -c 'pg_dump -U "$POSTGRES_USER" -d "$POSTGRES_DB" -Fc' > hiwiski-18.dump
   ```

   The file holds all of the family's data. It stays here until step 6.
3. Stop Postgres and set the data of 18 aside in its volume, where it stays for the way back:

   ```sh
   docker compose stop postgres
   docker compose run --rm --no-deps --entrypoint mv postgres /var/lib/postgresql/18/docker /var/lib/postgresql/18/before-19
   ```

4. Download the current `docker-compose.yml` from the release, or put `image: postgres:19-alpine` in yours, then `docker compose up -d postgres`: an empty Postgres 19 with the roles from your `.env`.
5. Restore the dump and start the server:

   ```sh
   docker compose exec -T postgres sh -c 'pg_restore -U "$POSTGRES_USER" -d "$POSTGRES_DB" --exit-on-error' < hiwiski-18.dump
   docker compose up -d
   ```

6. Once Hiwiski works as before, delete the dump and the old data:

   ```sh
   rm hiwiski-18.dump
   docker compose run --rm --no-deps --entrypoint rm postgres -rf /var/lib/postgresql/18
   ```

**Back to Postgres 18**, before step 6: `docker compose stop app postgres`, then

```sh
docker compose run --rm --no-deps --entrypoint rm postgres -rf /var/lib/postgresql/19
docker compose run --rm --no-deps --entrypoint mv postgres /var/lib/postgresql/18/before-19 /var/lib/postgresql/18/docker
```

`image: postgres:18-alpine` in `docker-compose.yml` again, and `docker compose up -d`. What was written after the move is not there.

## The apps

Apps and server may be of different versions. Not every device has to update at once.
