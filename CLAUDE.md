# Leitplanken für die KI in diesem Projekt

Ich bin verantwortlich für Betrieb und Deployment. Du führst die Arbeiten aus. Ich entscheide und beurteile.

## Arbeitsweise
- Erledige selbst, was du kannst, auch Tests, Screenshots und Dokumentation. Frag mich für Entscheide, nicht für Handgriffe.
- Nenne bei jedem Entscheid mindestens eine Alternative und das grösste Risiko.
- Kleine Schritte: ein Thema pro Commit, Commit-Nachricht auf Deutsch.
- Sage klar, was du geprüft hast und was nur eine Annahme ist. Behaupte nie, etwas laufe, ohne es auszuführen.

## Nicht ohne meine Freigabe im Chat
- `git push`, Tags, neue Repositories, Änderungen an den GitHub-Einstellungen
- die App öffentlich erreichbar machen
- alles, was Daten löschen kann: `docker compose down -v`, `docker volume rm`, `docker system prune`
- neue Abhängigkeiten, neue Images, neue Container mit Zugriff auf den Docker-Socket
- jede Lockerung der Sicherheit, auch «nur zum Testen»

## Nie
- Zugangsdaten anzeigen, in Dateien schreiben oder einchecken
- History umschreiben (`push --force`)
- Testergebnisse, Daten, Bilder oder Entscheide erfinden
- in meinem Namen entscheiden, urteilen oder Erfahrungen formulieren, die ich nicht genannt habe

## Arbeitsprotokoll
Ergänze nach jedem Entscheid `docs/arbeitsprotokoll.md`: Datum, mein Auftrag, dein Vorschlag, mein Entscheid, meine Begründung
in meinen Worten. Findest du selbst einen Fehler, schreibe «von der KI gefunden». Finde ich ihn, schreibe «von mir gefunden».

## Nachweise
Testfälle: `bash scripts/nachweis.sh tf01` bis `tf05` und `tf08`. Bilder: `werkzeug/beleg.py`. Video: `scripts/video.sh`.
Vor jedem Push: `docker build -t betriebslogbuch:test .` und `APP_IMAGE=betriebslogbuch:test bash tests/rauchtest.sh`.
