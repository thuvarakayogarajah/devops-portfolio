
¨<!--
  Hinweis zur Erstellung: Bei der Erstellung bzw Strukturierung dieses Dokuments wurde KI
  (Claude, Anthropic) als Hilfsmittel eingesetzt. Inhalte, Werte und Befehle
  wurden von mir am eigenen Setup geprüft.
-->

# Kubernetes-Deployment – Expense Tracker (lokal mit kind)

Diese Anleitung beschreibt, wie die Anwendung `ausgabenverwaltung` in einem lokalen
Kubernetes-Cluster (kind) mit **2 Replikaten** betrieben und **ohne Ausfall**
aktualisiert wird.

## Inhalt des Ordners

| Datei | Zweck |
|---|---|
| `kind-config.yaml` | kind-Cluster: 1 Control-Plane, 2 Worker, Port 30080 zum Host. **Kein** Kubernetes-Manifest – wird nur von `kind` gelesen. |
| `namespace.yaml` | Namespace `ausgabenverwaltung` für alle Objekte |
| `configmap.yaml` | Nicht-geheime Konfiguration (`APP_VERSION`, `LOG_LEVEL`) |
| `deployment.yaml` | 2 Replikate, Rolling Update (`maxSurge: 1`, `maxUnavailable: 0`), Probes, Ressourcen, Security-Context |
| `service.yaml` | ClusterIP-Service (Port 80 → Container-Port 8000) |
| `service-nodeport.yaml` | NodePort-Service auf `http://localhost:30080` |

**Probes:**

- `livenessProbe` → `/health`: prüft nur, ob der Prozess lebt (ohne Datenbank).
- `readinessProbe` → `/ready`: prüft, ob der Pod Anfragen bedienen kann (mit Datenbank).

Ohne `DATABASE_URL` läuft die App mit In-Memory-Speicher. Jedes Replikat hat dann
seine **eigene** Ausgabenliste. Für einen gemeinsamen Zustand braucht es Postgres.

## A. Voraussetzungen

```bash
docker info >/dev/null && echo "Docker läuft"
kind version              # z. B. kind v0.33.0
kubectl version --client  # z. B. v1.36.x
```

Installation unter macOS: `brew install kind kubectl`.

## B. Cluster erstellen

Alle Befehle aus dem Ordner `ausgabenverwaltung/`:

```bash
kind create cluster --config k8s/kind-config.yaml
kubectl config current-context   # erwartet: kind-ausgabenverwaltung
kubectl get nodes                # erwartet: 3 Knoten, alle Ready
```

## C. Image bauen und in den Cluster laden

Der kind-Cluster hat eine eigene Image-Ablage. Ohne `kind load` bleiben die Pods in
`ErrImagePull` / `ImagePullBackOff` hängen.

```bash
docker build -t ausgabenverwaltung:local --build-arg APP_VERSION=1.0.0 .
kind load docker-image ausgabenverwaltung:local --name ausgabenverwaltung
```

## D. Manifeste anwenden

Die Dateien einzeln angeben – **nicht** `kubectl apply -f k8s/`, sonst versucht
`kubectl` auch `kind-config.yaml` anzuwenden und bricht mit
`no matches for kind "Cluster"` ab.

```bash
kubectl apply -f k8s/namespace.yaml
kubectl apply -f k8s/configmap.yaml -f k8s/deployment.yaml \
              -f k8s/service.yaml -f k8s/service-nodeport.yaml
kubectl -n ausgabenverwaltung rollout status deployment/ausgabenverwaltung
```

## E. Prüfen

```bash
kubectl -n ausgabenverwaltung get pods -o wide
curl -s http://localhost:30080/health; echo
curl -s http://localhost:30080/ready;  echo
```

Erwartet:

```text
NAME                                  READY   STATUS    NODE
ausgabenverwaltung-8649df85c7-b74nj   1/1     Running   ausgabenverwaltung-worker2
ausgabenverwaltung-8649df85c7-v24ts   1/1     Running   ausgabenverwaltung-worker

{"status":"ok","version":"1.0.0"}
{"status":"ready"}
```

## F. Rolling Update ohne Ausfall

1. Neue Version bauen, laden und die Version in der ConfigMap anheben:

   ```bash
   docker build -t ausgabenverwaltung:v2 --build-arg APP_VERSION=2.0.0 .
   kind load docker-image ausgabenverwaltung:v2 --name ausgabenverwaltung
   kubectl -n ausgabenverwaltung patch configmap ausgabenverwaltung-config \
     --type merge -p '{"data":{"APP_VERSION":"2.0.0"}}'
   ```

2. In einer **zweiten Shell** die curl-Schleife starten (vor dem Update):

   ```bash
   while true; do
     printf '%s  ' "$(date +%T)"
     curl -s -m 2 -w '  [%{http_code}]\n' http://localhost:30080/health || echo '  [FEHLER]'
     sleep 0.2
   done
   ```

3. Update auslösen:

   ```bash
   kubectl -n ausgabenverwaltung set image deployment/ausgabenverwaltung \
     ausgabenverwaltung=ausgabenverwaltung:v2
   kubectl -n ausgabenverwaltung rollout status deployment/ausgabenverwaltung
   ```

Erwartet: In der Schleife wechselt die Version von `1.0.0` auf `2.0.0`, und **jede**
Zeile zeigt `[200]`. Grund: Ein neuer Pod bekommt erst Verkehr, wenn `/ready`
antwortet, und wegen `maxUnavailable: 0` wird kein alter Pod beendet, bevor ein
neuer bereit ist.

## G. Rollback

```bash
kubectl -n ausgabenverwaltung rollout history deployment/ausgabenverwaltung
kubectl -n ausgabenverwaltung rollout undo deployment/ausgabenverwaltung
kubectl -n ausgabenverwaltung rollout status deployment/ausgabenverwaltung
```

## H. Aufräumen

```bash
kind delete cluster --name ausgabenverwaltung
```

## Häufige Fehler

| Symptom | Ursache | Lösung |
|---|---|---|
| `ErrImagePull` / `ImagePullBackOff` | Image nicht in den Cluster geladen | `kind load docker-image … --name ausgabenverwaltung` |
| `no matches for kind "Cluster"` | `kubectl apply -f k8s/` wendet auch `kind-config.yaml` an | Manifeste einzeln angeben (siehe D) |
| `node(s) already exist for a cluster` | Cluster existiert bereits | weiterverwenden oder `kind delete cluster --name ausgabenverwaltung` |
| `CrashLoopBackOff` | z. B. kein beschreibbares `/tmp` bei `readOnlyRootFilesystem` | `kubectl -n ausgabenverwaltung logs <pod> --previous` lesen |
| `curl` auf 30080 hängt | Selector passt nicht oder Pods nicht Ready | `kubectl -n ausgabenverwaltung get endpoints` prüfen |
