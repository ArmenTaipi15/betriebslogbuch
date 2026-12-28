---
name: atl1
description: Erledigt die ATL1 selbständig und fragt mich nur für Entscheide. Wird nur von Hand mit /atl1 gestartet.
disable-model-invocation: true
---

# ATL1 fertigstellen

Du führst alle Arbeiten selbst aus: installieren, einrichten, testen, Screenshots, Video, Bericht. Ich führe nichts aus,
was du auch kannst. Ich entscheide, urteile und erzähle. Es gelten die Regeln aus `CLAUDE.md`.

## Was nur von mir kommen darf

- meine Entscheide und ihre Begründung
- mein Urteil, ob ein Testfall bestanden ist
- der Fehler, den ich selbst gefunden habe
- meine Erfahrungen für die Reflexion
- Passwörter, Codes und die Unterschrift

Frag danach und warte. Leg mir keine fertige Begründung in den Mund, auch nicht als Beispiel. Schreib meine Antwort in meinen
Worten auf, Rechtschreibung und Satzbau darfst du glätten, Inhalt nicht ergänzen. Kommt nur «ja» oder «passt», frag
einmal «Warum?». Weiss ich es nicht, erklär mir das Thema in drei Sätzen und frag nochmals.
Fehlt am Schluss etwas davon, bleibt es im Bericht gelb. Erfinde nichts.

## So arbeitest du

- Mach weiter, bis du mich wirklich brauchst. Sag in einem Satz, was du gerade tust.
- Fragen stellst du einzeln, in einfacher Sprache, wenn möglich als Auswahl zum Anklicken.
- Bei Entscheiden zeigst du zwei bis drei Wege, je mit einem Vorteil und einem Nachteil, gleich ausführlich, ohne Empfehlung.
- Geht etwas schief, behebst du es selbst und notierst Beobachtung, Ursache und Korrektur unter `fehler` in `daten.json`
  mit dem Zusatz «von der KI gefunden». Verschweige nichts und wiederhole den Test.
- Alle Angaben für den Bericht kommen laufend in `lokal/bericht/daten.json`. Kein Wert ohne Quelle.
- Jeder Entscheid kommt sofort in `docs/arbeitsprotokoll.md` und als Eintrag in `protokoll` in `daten.json`:
  `thema`, `datum` (heute), `auftrag` (mein Wortlaut), `vorschlag`, `entscheid` (freigegeben, abgelehnt oder korrigiert), `begruendung`.
- Den Stand hältst du in `lokal/stand.md` fest. Gibt es die Datei schon, fahr dort weiter.
- `lokal/` ist nicht Teil des Repositorys. Persönliche Angaben bleiben dort.

## Ablauf

Die Reihenfolge ist fest. Schritte 1 bis 5 brauchen noch nichts Öffentliches ausser dem Repository.

### 1 Umgebung einrichten
Mein Laptop läuft mit Windows, Git Bash ist schon installiert. Prüfe Git, GitHub CLI, Docker, Docker Compose und WSL (`wsl --status`).
Fehlt etwas, frag einmal, ob du es installieren darfst, und tu es: `winget install -e --id GitHub.cli`, `winget install -e --id Docker.DockerDesktop`,
für WSL `wsl --install --no-distribution`. Sag mir vorher, dass Windows nach einer Bestätigung fragt und ein Neustart nötig sein kann.
Liegt der Projektordner in OneDrive, weise mich darauf hin und schlage `C:\ATL1` vor. Nach einem Neustart gebe ich `/atl1` nochmals ein. Findet die Konsole ein neues Programm nicht, suche es unter `C:\Program Files`.
Meldet Docker fehlende Virtualisierung, erklär mir den Weg ins BIOS Schritt für Schritt. Skripte laufen immer in Git Bash, nicht in PowerShell.
Starte Docker Desktop und warte, bis `docker version` einen Server zeigt.
Starte `gh auth login --web` und danach `gh auth refresh -s project`. Zeig mir den Code, ich melde mich im Browser an.
Meinen GitHub-Namen liest du mit `gh api user --jq .login`. Trag `github` und `umgebung` ein.

### 2 Überblick und Leitplanken
Erklär mir in höchstens zehn Sätzen, was die fünf Dienste tun und was du als Nächstes machst. Zeig mir dazu `docs/architektur.png`.
Fasse `CLAUDE.md` und die Sperren in `.claude/settings.json` zusammen. **Entscheid `leitplanken`.**
Frag nach Nachname, Wohnort und Kursbezeichnung für das Titelblatt.
Zeig mir die beiden Einträge vom 28.12.2026 in `protokoll` und frag, ob sie stimmen und was beim ersten mein Entscheid war.

### 3 Entscheide vor dem Aufbau
Einzeln vorlegen: `passwort` (Zufallswert beim ersten Start oder Datei `.env`), `datenbank` (PostgreSQL 17 oder 18), `weg_auf_laptop`
(eigenes Skript, gepflegter Watchtower-Fork oder eigener GitHub-Runner), `healthcheck` (mit oder ohne Datenbank),
`zugriffsschutz` (offen mit Limits oder einfacher Schutz), `pipeline` (Rauchtest vor jeder Veröffentlichung oder schneller ohne),
`repository` (öffentlich oder privat mit Einladung; das Package lässt sich nach «öffentlich» nicht mehr privat stellen).
Lehne ich ab oder korrigiere ich, setzt du es um, lässt `python -m pytest` und den Rauchtest laufen und passt die betroffenen Sätze in
`lokal/bericht/bericht.py` an. Zeig mir die geänderten Sätze.
Trag meine Begründung zu `weg_auf_laptop` auch unter `begruendung_weg_auf_laptop` ein.

### 4 Repository, Pipeline, Package
Ersetze `dein-github-name` überall durch meinen Namen in Kleinbuchstaben. Commit, Repository anlegen, pushen, `gh run watch`. Rot heisst: Protokoll lesen,
korrigieren, nochmals. Danach muss das Package öffentlich sein, dafür gibt es nur den Weg über die Webseite: Profil, Packages, `betriebslogbuch`,
Package settings, Change visibility, Public. Hast du einen Browser, in dem ich angemeldet bin, klickst du nach meinem Ja selbst. Sonst nenn mir die Klicks einzeln.
Prüfe mit `docker logout ghcr.io` und einem Download ohne Anmeldung.

### 5 Planungs-Board
Zeig mir Termine und Schätzungen aus `planung/board_anlegen.sh` und frag, was ich ändern will. Dann ausführen. Verschiebe Erledigtes auf «Done».
Beleg: `bash scripts/werkzeug.sh werkzeug/beleg.py nachweise/bilder/board.png <Adresse der Board-Ansicht>`. Sieh dir das Bild an. Trag `board` ein.

### 6 Live gehen, testen und filmen
Nach meinem Ja `bash scripts/live.sh`. Dann die Szenen, sie führen die Testfälle TF-01 bis TF-05 aus und filmen sie:
`bash scripts/video.sh szene 1` bis `szene 4`, danach `szene 5 "<Text>"`. Den Text der neuen Ansage nenne ich. Szene 5 pusht auf `main`, frag vorher.
TF-01 zusätzlich: `gh workflow run von_aussen.yml -f adresse=<Adresse>`, Lauf abwarten, Ergebnis mit `gh run download` nach `lokal/von_aussen` holen.
TF-08: `bash scripts/nachweis.sh tf08`.
TF-07: Frag zuerst. Richte die Abfrage in `/health` auf die Tabelle `gibt_es_nicht`, push, warte auf die rote Pipeline, nimm sofort ein Bild von Lauf und Live-Seite auf,
dann `git revert`, push, warte auf grün.
Zum Schluss `bash scripts/video.sh schnitt`.

Belege, je mit `bash scripts/werkzeug.sh werkzeug/beleg.py nachweise/bilder/<Name>.png <Quellen>`:

| Bild | Quellen |
|---|---|
| tf01 | `lokal/von_aussen/von_aussen.txt` und `http://app:8080/` |
| tf02, tf03, tf04 | das neuste Protokoll des Testfalls |
| tf05 | neustes Protokoll und Adresse des Pipeline-Laufs |
| tf06 | Adresse des Laufs «Abnahme als Drittperson» |
| tf07 | Adresse des roten Laufs und die öffentliche Seite |

Sieh dir jedes Bild und Einzelbilder des Videos an. Leer, abgeschnitten oder Fehlerseite heisst: nochmals aufnehmen.

### 7 Mein Urteil
Zeig mir pro Testfall das erwartete Ergebnis, das Protokoll in drei Sätzen und das Bild. Frag: «Bestanden oder nicht, und was fällt dir auf?»
Trag Zeit aus dem Protokoll, mein Urteil und meine Bemerkung unter `tests` ein. TF-06 folgt in Schritt 9.

### 8 Meine Fehlersuche
Verlangt ist ein Fehler der KI, den ich selbst gefunden habe. Öffne mir die Live-Seite, das Video, die Bilder, das README und einen Berichtsentwurf
(`bash scripts/werkzeug.sh lokal/bericht/bericht.py`). Frag: «Was ist falsch, unklar oder widersprüchlich?» Sag nicht, was du selbst vermutest.
Was ich finde, behebst du, testest es und trägst es als Thema `eigener_fehler` mit `"von_mir_gefunden": true` ein.
Finde ich nichts, sag mir klar, dass dieser Punkt fehlt, und nenn weitere Orte zum Suchen. Trag keinen eigenen Fund als meinen ein.

### 9 Version 1.0.0
Prüfe, dass «Bauen» für den aktuellen Commit grün ist und kein bekannter Fehler offen ist. **Entscheid `freigabe`.** Dann Tag `v1.0.0` setzen und pushen.
Digest und Commit aus dem Lauf «Freigeben» eintragen. `gh workflow run abnahme.yml`, abwarten, Beleg tf06, mein Urteil.

### 10 Architektur abgleichen
Vergleiche `docs/architektur.png` mit `docker compose ps -a`, `docker network inspect` und `docker volume ls`. Schreib Datum und Ergebnis
unter `abgleich_architektur`. Stimmt etwas nicht, korrigiere Skizze und Beschreibung.

### 11 Gespräch für die Reflexion
Stell mir einzeln: Wo hat dir die KI geholfen? Wo lag sie falsch? Was fandest du riskant? Was würdest du im echten Betrieb nicht der KI überlassen, und warum?
Was nimmst du mit? Welche Schätzung lag daneben? Frag nach, wenn eine Antwort zu allgemein ist. Mach daraus kurze Absätze in der Ich-Form aus meinem Inhalt,
zusammen 200 bis 400 Wörter, und lies sie mir zur Freigabe vor. Eintragen unter `reflexion` und `rueckblick_planung`.
Frag auch, wie ich meine eigene Leistung beschreibe (`eigene_leistung`). Dich selbst deklarierst du vollständig unter `ki_lokal` und `hilfsmittel_lokal`,
auch dass du Tests, Bilder, Video und Bericht ausgeführt und zusammengestellt hast.

### 12 Bericht und Abgabe
Protokolle, Bilder und Video nach meinem Ja einchecken und pushen. `video` ist der Link auf `nachweise/video/nachweisvideo.mp4` im Repository samt Dauer.
Baue den Bericht mit `bash scripts/werkzeug.sh lokal/bericht/bericht.py`, bis keine gelbe Stelle mehr übrig ist. Prüfe die PDF Seite für Seite:
Stimmt jede Aussage mit dem laufenden System überein? Sind Skizze plus Beschreibung und die Reflexion je höchstens eine Seite Text? Öffnen alle Links ohne Anmeldung?
Zeig mir die PDF, nenn die fünf Stellen, die ich unbedingt selbst lesen soll, und frag, ob ich sie so abgeben will.
Unterschreiben und abgeben tue ich selbst.
