# Container und Persistenz

Die Anwendung läuft als Container-Image (`Dockerfile`) und lokal zusammen mit
PostgreSQL über Docker Compose (`docker-compose.yml`).

## Starten und Stoppen

Im Ordner `ausgabenverwaltung/`:

| Befehl | Wirkung |
|---|---|
| `docker compose up -d --build` | Baut das Image und startet `web` und `db` im Hintergrund |
| `docker compose ps` | Zeigt den Status; beide Services sollten `healthy` sein |
| `docker compose down` | Stoppt und entfernt die Container, **die Daten bleiben erhalten** |
| `docker compose down -v` | Entfernt zusätzlich das Volume, **alle Daten sind gelöscht** |

Die Anwendung ist danach unter <http://localhost:8000> erreichbar,
`/health` und `/ready` liefern den Status.

## Persistenz

PostgreSQL speichert seine Daten im **benannten Volume `db-data`**, das im
`db`-Service unter `/var/lib/postgresql/data` eingehängt ist:

```yaml
  db:
    volumes:
      - db-data:/var/lib/postgresql/data

volumes:
  db-data:
```

Ein benanntes Volume wird von Docker unabhängig vom Container verwaltet. Wird
der Container entfernt, bleibt das Volume bestehen und wird beim nächsten
`up` wieder eingehängt. Ohne das Volume würde Postgres in die beschreibbare
Schicht des Containers schreiben, und `docker compose down` würde alle Daten
löschen.

### Nachweis

Das vollständige Protokoll liegt in [`evidence/persistenz.txt`](evidence/persistenz.txt).

| Test | Ablauf | Ergebnis |
|---|---|---|
| Persistenz | Ausgabe anlegen → `down` → `up` → Liste abrufen | Eintrag ist noch vorhanden |
| Gegenprobe | `down -v` → `up` → Liste abrufen | Liste ist leer |

Die Gegenprobe zeigt, dass die Daten tatsächlich im Volume liegen: Wird es
gelöscht, sind auch die Daten weg.

### Hinweis zum ersten Start

Beim ersten Start mit leerem Volume initialisiert Postgres die Datenbank und
startet dabei einmal intern neu. In diesen Sekunden kann `web` kurz als
`unhealthy` erscheinen; nach dem nächsten Healthcheck ist der Status wieder
`healthy`. `depends_on: condition: service_healthy` sorgt dafür, dass `web`
erst startet, wenn `db` Verbindungen annimmt.

## Image-Grösse

Das Image `ausgabenverwaltung-web` ist **236 MB** gross
(Protokoll: [`evidence/image-size.txt`](evidence/image-size.txt)).
Das vollständige `python:3.12`-Image allein ist rund 1 GB.

Gründe für die geringe Grösse:

- **Schlanke Basis:** `python:3.12-slim` statt `python:3.12`.
- **Multi-Stage-Build:** Abhängigkeiten werden in einer `builder`-Stage
  installiert; ins Laufzeit-Image kommen nur die fertigen Pakete, ohne
  pip-Cache und Build-Werkzeuge.
- **`.dockerignore`:** `.git`, `.venv`, Tests, Caches, Dokumentation und `.env`
  gelangen nicht in den Build-Kontext.

## Sicherheit

- Der Container läuft als **non-root**-Benutzer `appuser` (UID 10001).
- Ein `HEALTHCHECK` im Image prüft `/health`; der `db`-Service hat einen
  eigenen Healthcheck mit `pg_isready`.
- Das Passwort `changeme` ist nur ein **Standardwert für die lokale
  Entwicklung**. Es lässt sich über die Umgebungsvariable `POSTGRES_PASSWORD`
  überschreiben und wird in keiner anderen Umgebung verwendet.
