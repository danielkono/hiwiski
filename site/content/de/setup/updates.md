---
title: Updates
url: /de/einrichtung/updates/
weight: 40
---

## Aktualisieren

1. In der `.env` die neue Version eintragen: `HIWISKI_VERSION=<neue Version>`.
2. Das Image holen und starten:

```sh
docker compose pull app
docker compose up -d
```

**Der Server sichert von selbst**, wenn er mit einer anderen Version startet als zuletzt — bevor er die Datenbank anfasst. Bis diese Sicherung geschrieben ist, ist die App noch nicht erreichbar; im Protokoll steht *„Backing up before the update to …“*. Schlägt die Sicherung fehl (meist eine volle Platte), migriert der Server nichts und startet nicht; die alte Version startet weiter wie vorher.

Was eine Version mitbringt und ob beim Update etwas zu beachten ist, steht unter [Neuigkeiten]({{< relref "whats-new" >}}) im Abschnitt *Upgrade notes*. Die nächste Version lässt sich vorab testen, als Vorabversion mit eigenem Image – wie, steht unter [Vorschau]({{< relref "/whats-new/preview" >}}).

## Zurück zur alten Version

Genauso, mit der alten Version in der `.env`. Schema-Änderungen sind so umgesetzt, dass der alte Server auch mit dem neuen Schema startet. Die Sicherung vor dem Update — *„Vor dem Update auf …“* in der Liste — lässt sich auf der alten Version wiederherstellen und auf jeder neueren.

## Eine eigene Rolle für den Server (optional)

Ein mit den aktuellen Dateien eingerichteter Server meldet sich mit einer eigenen Rolle bei Postgres an, die kein Superuser ist: Ließe ein Fehler je SQL durch, käme es nicht weiter als bis zur Datenbank. Ein früher eingerichteter Server behält seine eine Rolle und läuft unverändert weiter. Umstellen geht so:

1. Erst sichern (*Jetzt sichern*). Die aktuelle `docker-compose.yml` aus dem Release holen, dann `docker compose up -d postgres` und `docker compose stop app`. Hast du `HIWISKI_DB_ADMIN_USER` und `HIWISKI_DB_ADMIN_PASSWORD` aus der neuen `.env.example` schon ohne Umzug in deine `.env` übernommen, nimm diese beiden Zeilen zuerst wieder heraus.
2. Eine Datenbank-Shell öffnen: `docker compose exec postgres sh -c 'psql -U "$HIWISKI_DB_USER" -d "$POSTGRES_DB"'` (bis Schritt 3 ist das deine alte Rolle, der Superuser), und das hier einfügen, mit einem neuen langen Passwort (`openssl rand -hex 24`) und, falls deiner anders heißt, deinem `HIWISKI_DB_NAME` statt `hiwiski` in der letzten Zeile:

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

3. In der `.env`: `HIWISKI_DB_USER` und `HIWISKI_DB_PASSWORD` in `HIWISKI_DB_ADMIN_USER` und `HIWISKI_DB_ADMIN_PASSWORD` umbenennen, die Werte bleiben; dazu `HIWISKI_DB_USER=hiwiski_app` und `HIWISKI_DB_PASSWORD=` mit dem neuen Passwort.
4. `docker compose up -d`.

## Postgres 19 (optional)

Seit 2026.1.16 nennt die Compose-Datei Postgres 19. Ein früher eingerichteter Server bleibt bei Postgres 18 und läuft unverändert weiter: Ein Update ändert nur `HIWISKI_VERSION`. Holst du eine neuere `docker-compose.yml` aus einem Release, behalte darin die Zeile `image: postgres:18-alpine` — oder zieh die Datenbank um.

Eine neue Hauptversion von Postgres übernimmt die Daten der vorigen nicht: Postgres 19 startet nicht, solange im Volume noch die Datenbank von 18 liegt, und sein Log sagt *„there appears to be PostgreSQL data in: /var/lib/postgresql/18/docker"*. Der Umzug ist ein Dump und ein Restore, für eine Familie ein paar Minuten; die App ist so lange nicht erreichbar. Im Verzeichnis der Instanz:

1. Erst sichern (*Jetzt sichern*), dann `docker compose stop app`.
2. Die Datenbank auslesen, noch mit Postgres 18:

   ```sh
   docker compose exec -T postgres sh -c 'pg_dump -U "$POSTGRES_USER" -d "$POSTGRES_DB" -Fc' > hiwiski-18.dump
   ```

   Die Datei enthält alle Daten der Familie. Sie bleibt hier bis Schritt 6.
3. Postgres anhalten und die Daten von 18 in seinem Volume beiseitelegen, wo sie für den Weg zurück bleiben:

   ```sh
   docker compose stop postgres
   docker compose run --rm --no-deps --entrypoint mv postgres /var/lib/postgresql/18/docker /var/lib/postgresql/18/before-19
   ```

4. Die aktuelle `docker-compose.yml` aus dem Release holen oder in deiner `image: postgres:19-alpine` eintragen, dann `docker compose up -d postgres`: ein leeres Postgres 19 mit den Rollen aus deiner `.env`.
5. Den Dump zurückspielen und den Server starten:

   ```sh
   docker compose exec -T postgres sh -c 'pg_restore -U "$POSTGRES_USER" -d "$POSTGRES_DB" --exit-on-error' < hiwiski-18.dump
   docker compose up -d
   ```

6. Wenn Hiwiski wieder läuft wie vorher, Dump und alte Daten löschen:

   ```sh
   rm hiwiski-18.dump
   docker compose run --rm --no-deps --entrypoint rm postgres -rf /var/lib/postgresql/18
   ```

**Zurück zu Postgres 18**, vor Schritt 6: `docker compose stop app postgres`, dann

```sh
docker compose run --rm --no-deps --entrypoint rm postgres -rf /var/lib/postgresql/19
docker compose run --rm --no-deps --entrypoint mv postgres /var/lib/postgresql/18/before-19 /var/lib/postgresql/18/docker
```

wieder `image: postgres:18-alpine` in die `docker-compose.yml` und `docker compose up -d`. Was nach dem Umzug geschrieben wurde, ist dann nicht da.

## Die Apps

Apps und Server dürfen unterschiedliche Versionen haben. Nicht jedes Gerät muss gleichzeitig aktualisiert werden.
