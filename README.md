# Betriebslogbuch

Kleine Webapplikation mit Datenbank für die Transferleistung ATL1 im Modul Applications Engineering
(HF Wirtschaftsinformatik, HKV Aarau). Die App speichert kurze Einträge. Im Zentrum steht das Deployment:
vom Push auf `main` bis zur öffentlich erreichbaren neuen Version, ohne Handarbeit.

## Abgegebene Version starten

Voraussetzung: Docker mit Compose (z. B. Docker Desktop). Konfiguration und Zugangsdaten sind nicht nötig.

```bash
git clone https://github.com/armentaipi15/betriebslogbuch.git
cd betriebslogbuch
docker compose up -d
```

Danach <http://localhost:8080> öffnen. Ist der Port belegt, einen anderen wählen:

```bash
APP_PORT=8090 docker compose up -d                 # Linux, macOS, Git Bash
```

```powershell
$env:APP_PORT = "8090"; docker compose up -d       # Windows PowerShell
```

Die App läuft dann unter <http://localhost:8090>.
Aufräumen inklusive Daten: `docker compose down -v`.

## Live-Betrieb auf dem Laptop

```bash
bash scripts/live.sh        # unter Windows in Git Bash. Startet App, Datenbank, Tunnel und Aktualisierer, zeigt die Adresse
```

```mermaid
flowchart LR
  subgraph Internet
    B[Browser]
    CF[Cloudflare]
  end
  subgraph GitHub
    R[Repository main] --> A[Actions: prüfen, bauen, testen] --> G[(ghcr.io)]
  end
  subgraph Laptop
    T[tunnel] --> APP[app] --> DB[db] --> V[(Volume daten)]
    U[aktualisierer]
    D[Docker-Dienst]
  end
  B --> CF
  T -. baut Verbindung auf .-> CF
  CF ==> T
  U -- fragt alle 30 s --> D
  D -- lädt neues Image --> G
  D -- ersetzt --> APP
```

| Datei | Zweck |
|---|---|
| `compose.yaml` | Abgabe: App und Datenbank, feste Version |
| `compose.live.yaml` | Zusatz für den Laptop: Tunnel und Aktualisierer, folgt `main` |
| `scripts/aktualisierer.sh` | Holt neue Versionen, prüft den Healthcheck, rollt bei Fehlern zurück |
| `scripts/nachweis.sh` | Führt die Testfälle aus und schreibt Protokolle nach `nachweise/` |
| `scripts/rueckfall.sh` | Testet mit einer absichtlich defekten Version, ob die alte wiederkommt (TF-09) |
| `scripts/version.sh` | Verhindert, dass ein Neustart nach einem Rückfall die defekte Version startet |
| `scripts/sicherung.sh` | Sichert die Datenbank und prüft die Wiederherstellung |
| `.github/workflows/bauen.yml` | Prüft, baut, testet und veröffentlicht bei jedem Push auf `main` |
| `.github/workflows/freigeben.yml` | Macht aus einem getesteten Image eine feste Version |
| `.github/workflows/abnahme.yml` | Startet die Abgabe auf einer fremden, leeren Maschine |
| `.github/workflows/von_aussen.yml` | Öffnet die öffentliche Adresse von ausserhalb des eigenen Netzes |
| `scripts/video.sh`, `werkzeug/` | Nehmen Nachweisvideo und Bildbelege während der echten Tests auf |
| `docs/architektur.drawio` | Architekturskizze zum Bearbeiten in draw.io |
| `CLAUDE.md`, `.claude/` | Leitplanken, technische Sperren und geführter Ablauf für die KI |

## Grenzen

- Der Quick Tunnel ist zum Testen gedacht. Beim Neustart des Tunnels ändert sich die Adresse.
- Ein Update unterbricht die App kurz, weil der alte Container vor dem neuen stoppt.
- Der Aktualisierer ersetzt nur das App-Image. Änderungen an den Compose-Dateien oder am
  Aktualisierer selbst brauchen auf dem Laptop `git pull` und `bash scripts/live.sh`.
- Die Pipeline testet nur das Image für Intel/AMD. Das ARM-Image bestand den Rauchtest einmalig mit
  emuliertem Prozessor, nicht auf einem echten ARM-Gerät.
- Es gibt keine Anmeldung. Limits begrenzen Missbrauch, verhindern ihn aber nicht.
