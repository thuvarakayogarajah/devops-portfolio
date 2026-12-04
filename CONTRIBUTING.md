# Mitwirken

Dieses Dokument beschreibt, wie in diesem Repository gearbeitet wird. Es gilt
auch für mich selbst: Jede Änderung läuft über denselben Ablauf.

## Grundregeln

- `main` ist geschützt. Direkte Pushes sind nicht möglich, jede Änderung kommt
  über einen Pull Request.
- Ein PR wird erst gemergt, wenn die CI grün ist (Lint, Test inkl.
  Coverage-Gate ≥ 80 %, Build).
- Ein Branch = ein Thema. Branches leben kurz (Stunden bis wenige Tage) und
  werden nach dem Merge gelöscht.

## Ablauf

1. **Issue anlegen** – beschreibt, was erreicht werden soll.
2. **Branch erstellen** – aus dem Issue heraus („Create a branch“) oder lokal:

   ```bash
   git switch main
   git pull
   git switch -c <issue-nr>-<kurze-beschreibung>
   ```

3. **Arbeiten und committen** – kleine, thematisch geschlossene Commits
   (siehe [Commit-Nachrichten](#commit-nachrichten)).
4. **Lokal prüfen** – vor jedem Push (siehe [Lokale Checks](#lokale-checks)).
5. **Pushen und PR öffnen** – die PR-Vorlage ausfüllen: *was* wurde geändert,
   *warum*, und die Selbstprüfung abhaken.
6. **CI abwarten** – rot? Fehler beheben, erneut pushen.
7. **Mergen** – „Squash and merge“ oder „Create a merge commit“, danach den
   Branch löschen.

## Branch-Namen

Format: `<issue-nr>-<kurze-beschreibung>` in Kleinbuchstaben mit Bindestrichen.

| Beispiel | Zweck |
|---|---|
| `15-monitoring-prometheus-grafana` | Feature zu Issue #15 |
| `docs/adr-render-hosting` | Nur Dokumentation, ohne Issue |
| `fix/health-endpoint-timeout` | Fehlerbehebung |

## Commit-Nachrichten

Es gilt [Conventional Commits](https://www.conventionalcommits.org/de/v1.0.0/):

```
<typ>(<bereich>): <kurze Beschreibung im Imperativ>
```

| Typ | Wann |
|---|---|
| `feat` | Neue Funktion |
| `fix` | Fehlerbehebung |
| `docs` | Nur Dokumentation |
| `test` | Tests hinzufügen oder ändern |
| `ci` | Pipeline (`.github/workflows/`) |
| `build` | Dockerfile, Compose, Abhängigkeiten |
| `refactor` | Umbau ohne Verhaltensänderung |
| `chore` | Aufräumen, Konfiguration |

Bereiche: `app`, `docker`, `ci`, `k8s`, `terraform`, `monitoring`, `docs`.

Beispiele:

```
feat(monitoring): add prometheus scrape config
ci: add trivy image scan with severity gate
docs(adr): record decision for render as hosting
```

## Lokale Checks

Im Ordner `ausgabenverwaltung/`:

```bash
make install   # einmalig: Abhängigkeiten inkl. Dev-Tools
make lint      # ruff check + ruff format --check
make cov       # Tests mit Abdeckungsbericht (Gate: 80 %)
make build     # Container-Image bauen
```

Lint-Fehler automatisch beheben: `make fmt`.

## Secrets

Keine Passwörter, Tokens oder `.env`-Dateien committen. Geheime Werte werden
lokal als Umgebungsvariable gesetzt und auf Render unter
*Environment → Environment Variables* hinterlegt.
