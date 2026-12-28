#!/usr/bin/env bash
# Legt das Planungs-Board als öffentliches GitHub Project an: 2 Sprints, User Stories, Tasks.
# Voraussetzung: gh ist angemeldet und darf Projekte verwalten (gh auth refresh -s project).
# Aufruf im Repository: bash planung/board_anlegen.sh
set -euo pipefail
export MSYS_NO_PATHCONV=1
TITEL="Betriebslogbuch ATL1"
REPO=$(gh repo view --json nameWithOwner --jq .nameWithOwner)

# Ein leeres Projekt aus einem abgebrochenen Lauf wird weiterverwendet, ein gefülltes nie.
NR=$(gh project list --owner "@me" --format json --jq "[.projects[] | select(.title == \"$TITEL\")][0].number // empty")
if [ -n "$NR" ] && [ "$(gh project item-list "$NR" --owner "@me" --format json --jq .totalCount)" != 0 ]; then
  echo "Das Projekt «$TITEL» gibt es schon. Abbruch, damit nichts doppelt entsteht."; exit 1
fi

gh label create "User Story" --color 0B3B3C --force >/dev/null
gh label create "Task" --color 7FB5A8 --force >/dev/null
meilenstein() { # nur anlegen, wenn es ihn noch nicht gibt
  gh api "repos/$REPO/milestones?state=all" --jq '.[].title' | grep -qxF "$1" || gh api "repos/$REPO/milestones" -f title="$1" "${@:2}"
}
meilenstein 'Sprint 1' -f due_on="2027-01-03T12:00:00Z" -f description='28.12.2026 bis 03.01.2027: Basis steht: automatisch gebaut, lokal lauffähig, Daten sicher, Zustand erkennbar' >/dev/null
meilenstein 'Sprint 2' -f due_on="2027-01-10T12:00:00Z" -f description='04.01.2027 bis 10.01.2027: Öffentlich, automatisch aktualisiert, nachgewiesen und abgegeben' >/dev/null

[ -n "$NR" ] || NR=$(gh project create --owner "@me" --title "$TITEL" --format json --jq .number)
PID=$(gh project list --owner "@me" --format json --jq ".projects[] | select(.number == $NR) | .id")
gh project link "$NR" --owner "${REPO%%/*}" --repo "$REPO" >/dev/null
gh project field-create "$NR" --owner "@me" --name "Sprint" --data-type SINGLE_SELECT --single-select-options "Sprint 1,Sprint 2" >/dev/null
gh project field-create "$NR" --owner "@me" --name "Endtermin" --data-type DATE >/dev/null
gh project field-create "$NR" --owner "@me" --name "Aufwand (h)" --data-type NUMBER >/dev/null
feld() { gh project field-list "$NR" --owner "@me" --format json --jq "$1"; }
F_SPRINT=$(feld '.fields[] | select(.name == "Sprint") | .id')
F_TERMIN=$(feld '.fields[] | select(.name == "Endtermin") | .id')
F_AUFWAND=$(feld '.fields[] | select(.name == "Aufwand (h)") | .id')
S1=$(feld '.fields[] | select(.name == "Sprint") | .options[] | select(.name == "Sprint 1") | .id')
S2=$(feld '.fields[] | select(.name == "Sprint") | .options[] | select(.name == "Sprint 2") | .id')

# karte Label Sprint Titel Endtermin Aufwand Text  ->  setzt ISSUE auf die Nummer
karte() {
  local url item option="$S1"
  [ "$2" = "Sprint 2" ] && option="$S2"
  url=$(gh issue create --label "$1" --milestone "$2" --title "$3" --body "$6")
  ISSUE="${url##*/}"
  item=$(gh project item-add "$NR" --owner "@me" --url "$url" --format json --jq .id)
  gh project item-edit --id "$item" --project-id "$PID" --field-id "$F_SPRINT" --single-select-option-id "$option" >/dev/null
  gh project item-edit --id "$item" --project-id "$PID" --field-id "$F_TERMIN" --date "$4" >/dev/null
  gh project item-edit --id "$item" --project-id "$PID" --field-id "$F_AUFWAND" --number "$5" >/dev/null
  echo "  $3"
}
story() { karte "User Story" "$@"; STORY="$ISSUE"; }
task() { # zusätzlich als Unteraufgabe an die Story hängen
  karte "Task" "$@"
  gh api "repos/$REPO/issues/$STORY/sub_issues" -F "sub_issue_id=$(gh api "repos/$REPO/issues/$ISSUE" --jq .id)" >/dev/null
}

story 'Sprint 1' 'US-1 Reproduzierbar starten' 2026-12-30 3.5 'Als Betriebsverantwortlicher möchte ich App und Datenbank mit einem Befehl aus einem automatisch gebauten Image starten, damit der Betrieb nicht von Handgriffen abhängt.

**Bezug:** Grundlage für Ziel, Vorgaben 3 bis 5

**Akzeptanzkriterien**
- [ ] Pipeline auf main ist grün, das Image liegt öffentlich in ghcr.io
- [ ] App und Datenbank laufen lokal in getrennten Containern'
task 'Sprint 1' 'T1.1 Repository anlegen und Leitplanken freigeben' 2026-12-29 1 'CLAUDE.md und Berechtigungen des Agenten lesen, anpassen und freigeben. Repository öffentlich anlegen, ersten Stand einchecken.

**Endtermin:** 29.12.2026  
**Aufwand:** 1 h'
task 'Sprint 1' 'T1.2 Pipeline in Betrieb nehmen' 2026-12-30 1.5 'Ersten Lauf auf main verfolgen, Fehler beheben, Package in ghcr.io auf öffentlich stellen und ohne Anmeldung laden.

**Endtermin:** 30.12.2026  
**Aufwand:** 1.5 h'
task 'Sprint 1' 'T1.3 App und Datenbank lokal starten' 2026-12-30 1 'Live-Stack ohne Tunnel starten, Eintrag speichern, Logs lesen und verstehen.

**Endtermin:** 30.12.2026  
**Aufwand:** 1 h'

story 'Sprint 1' 'US-2 Daten bleiben erhalten' 2027-01-02 1.5 'Als nutzende Person möchte ich meine Einträge nach einem Neustart wiederfinden, damit ich mich auf die App verlassen kann.

**Bezug:** Muss-Punkt 1

**Akzeptanzkriterien**
- [ ] Einträge sind nach Neustart und nach Neuerstellung der Container vorhanden
- [ ] Eine Sicherung lässt sich nachweislich zurückspielen'
task 'Sprint 1' 'T2.1 Volume-Konzept prüfen' 2026-12-31 0.5 'Prüfen, ob das Volume am Datenpfad der eingesetzten Postgres-Version hängt und welche Befehle es löschen.

**Endtermin:** 31.12.2026  
**Aufwand:** 0.5 h'
task 'Sprint 1' 'T2.2 TF-02 durchführen und belegen' 2027-01-02 0.5 'Neustart und Neuerstellung testen, Protokoll und Screenshot ablegen.

**Endtermin:** 02.01.2027  
**Aufwand:** 0.5 h'
task 'Sprint 1' 'T2.3 Sicherung und Wiederherstellung testen (TF-08)' 2027-01-02 0.5 'Sicherung erstellen, in Wegwerf-Datenbank zurückspielen, Inhalt vergleichen.

**Endtermin:** 02.01.2027  
**Aufwand:** 0.5 h'

story 'Sprint 1' 'US-3 Keine Zugangsdaten im Repository' 2027-01-02 1 'Als Betriebsverantwortlicher möchte ich, dass weder Repository noch History Passwörter oder Tokens enthalten, damit niemand mit Lesezugriff an die Daten kommt.

**Bezug:** Muss-Punkt 2

**Akzeptanzkriterien**
- [ ] Gitleaks meldet über die ganze History keinen Fund
- [ ] Die Gegenprobe mit einem Test-Token schlägt an'
task 'Sprint 1' 'T3.1 Umgang mit dem Datenbank-Passwort freigeben' 2026-12-31 0.5 'Erzeugung beim ersten Start nachvollziehen, Alternativen abwägen, Entscheid im Arbeitsprotokoll begründen.

**Endtermin:** 31.12.2026  
**Aufwand:** 0.5 h'
task 'Sprint 1' 'T3.2 TF-03 durchführen und belegen' 2027-01-02 0.5 'History-Scan, Gegenprobe und Suche nach dem echten Passwort ausführen, Protokoll ablegen.

**Endtermin:** 02.01.2027  
**Aufwand:** 0.5 h'

story 'Sprint 1' 'US-4 Zustand der App erkennen' 2027-01-03 2 'Als Betriebsverantwortlicher möchte ich sehen, ob die App wirklich funktioniert, damit ich einen Ausfall erkenne, bevor ihn andere melden.

**Bezug:** Muss-Punkt 3

**Akzeptanzkriterien**
- [ ] Ohne Datenbank meldet /health 503 und Docker «unhealthy»
- [ ] Nach der Behebung meldet die App ohne Eingriff wieder «healthy»'
task 'Sprint 1' 'T4.1 Festlegen, was «gesund» heisst' 2026-12-31 0.5 'Entscheiden, ob der Healthcheck die Datenbank einschliesst, und Zeiten für Intervall und Versuche prüfen.

**Endtermin:** 31.12.2026  
**Aufwand:** 0.5 h'
task 'Sprint 1' 'T4.2 TF-04 durchführen und belegen' 2027-01-03 0.5 'Datenbank stoppen und starten, Zustände und HTTP-Codes festhalten.

**Endtermin:** 03.01.2027  
**Aufwand:** 0.5 h'
task 'Sprint 1' 'T4.3 Architekturskizze gegen den laufenden Stand prüfen' 2027-01-03 1 'Container, Netzwerke, Volumes und Ports mit der Skizze vergleichen, Abweichungen korrigieren.

**Endtermin:** 03.01.2027  
**Aufwand:** 1 h'

story 'Sprint 2' 'US-5 Push bringt neue Version live' 2027-01-06 4 'Als Betriebsverantwortlicher möchte ich, dass ein Push auf main ohne Handarbeit live geht, damit Änderungen schnell und immer gleich ausgeliefert werden.

**Bezug:** Muss-Punkt 4

**Akzeptanzkriterien**
- [ ] Nach dem Push erscheint der neue Commit ohne Eingriff auf der öffentlichen Seite
- [ ] Eine defekte Version wird nicht veröffentlicht'
task 'Sprint 2' 'T5.1 Weg auf den Laptop entscheiden' 2027-01-04 1 'Eigenen Runner, Watchtower und eigenen Aktualisierer vergleichen, Entscheid mit Begründung festhalten.

**Endtermin:** 04.01.2027  
**Aufwand:** 1 h'
task 'Sprint 2' 'T5.2 Aktualisierer in Betrieb nehmen' 2027-01-05 1 'Skript Zeile für Zeile durchgehen, starten, Log während eines Updates beobachten.

**Endtermin:** 05.01.2027  
**Aufwand:** 1 h'
task 'Sprint 2' 'T5.3 TF-05 und TF-07 durchführen und belegen' 2027-01-06 1.5 'Sichtbare Änderung und danach eine absichtlich defekte Version pushen, Protokolle und Pipeline-Screenshots ablegen.

**Endtermin:** 06.01.2027  
**Aufwand:** 1.5 h'
task 'Sprint 2' 'T5.4 TF-09 durchführen und belegen' 2027-01-06 0.5 'Rückfall auf dem Laptop mit einer absichtlich defekten Version testen, Protokoll ablegen.

**Endtermin:** 06.01.2027  
**Aufwand:** 0.5 h'

story 'Sprint 2' 'US-6 Öffentlich erreichbar' 2027-01-06 1.5 'Als besuchende Person möchte ich das Betriebslogbuch über eine öffentliche Adresse öffnen, damit ich es ohne Installation nutzen kann.

**Bezug:** Ziel

**Akzeptanzkriterien**
- [ ] Die Seite öffnet auf einem Gerät ausserhalb des eigenen WLAN
- [ ] Ein dort erfasster Eintrag landet in der Datenbank auf dem Laptop'
task 'Sprint 2' 'T6.1 Cloudflare Quick Tunnel starten' 2027-01-05 1 'Tunnel starten, Adresse auslesen, Verhalten bei Neustart des Tunnels prüfen.

**Endtermin:** 05.01.2027  
**Aufwand:** 1 h'
task 'Sprint 2' 'T6.2 TF-01 durchführen und belegen' 2027-01-06 0.5 'Zugriff von einer GitHub-Maschine ausserhalb des eigenen Netzes testen, Screenshot und Protokoll ablegen.

**Endtermin:** 06.01.2027  
**Aufwand:** 0.5 h'

story 'Sprint 2' 'US-7 Nachvollziehbar abgeben' 2027-01-09 8.5 'Als Dozent möchte ich die abgegebene Version selbst starten und jeden Entscheid nachvollziehen, damit ich die Arbeit fair beurteilen kann.

**Bezug:** Lieferobjekte 1 bis 5

**Akzeptanzkriterien**
- [ ] Version 1.0.0 startet auf einer fremden Maschine ohne Anpassung
- [ ] Bericht, Video und Links sind vollständig und geprüft'
task 'Sprint 2' 'T7.1 Version 1.0.0 freigeben und TF-06 durchführen' 2027-01-07 1 'Tag setzen, Digest im Bericht festhalten, Abnahme als Drittperson starten.

**Endtermin:** 07.01.2027  
**Aufwand:** 1 h'
task 'Sprint 2' 'T7.2 Betriebs-Checkliste gegen die Umsetzung prüfen' 2027-01-07 1.5 'Jeden Status mit dem laufenden System vergleichen und Begründungen schärfen.

**Endtermin:** 07.01.2027  
**Aufwand:** 1.5 h'
task 'Sprint 2' 'T7.3 Nachweisvideo aufnehmen' 2027-01-08 1.5 'Vier Muss-Punkte im laufenden Betrieb zeigen, höchstens 3 Minuten.

**Endtermin:** 08.01.2027  
**Aufwand:** 1.5 h'
task 'Sprint 2' 'T7.4 Arbeitsprotokoll und Reflexion abschliessen' 2027-01-08 2 'Entscheide begründen, eigene Funde ergänzen, Reflexion überarbeiten.

**Endtermin:** 08.01.2027  
**Aufwand:** 2 h'
task 'Sprint 2' 'T7.5 Bericht prüfen, als PDF ablegen und abgeben' 2027-01-09 2.5 'Links ohne Anmeldung testen, Belege einfügen, abgeben. Der 10.01. bleibt als Reserve.

**Endtermin:** 09.01.2027  
**Aufwand:** 2.5 h'

# Board-Ansicht mit einer Spalte pro Sprint. Gelingt das nicht, bleibt die Tabellenansicht.
NUTZER="${REPO%%/*}"
felder() { gh api "users/$NUTZER/projectsV2/$NR/fields" --jq "[.[] | select($1) | .id] | join(\",\")"; }
if SPALTE=$(felder '.name == "Sprint"') && SICHTBAR=$(felder '.name == "Title" or .name == "Status" or .name == "Endtermin" or .name == "Aufwand (h)"') &&
  printf '{"name":"Sprint-Board","layout":"board","vertical_group_by":[%s],"visible_fields":[%s]}' "$SPALTE" "$SICHTBAR" |
  gh api -X POST "users/$NUTZER/projectsV2/$NR/views" --input - --jq '"Ansicht: \(.html_url // .value.html_url)"'; then :; else
  echo "Die Board-Ansicht liess sich nicht automatisch anlegen. Im Projekt: New view, Board, Column by Sprint."
fi
gh project edit "$NR" --owner "@me" --visibility PUBLIC >/dev/null
echo "Fertig: $(gh project view "$NR" --owner "@me" --format json --jq .url)"
