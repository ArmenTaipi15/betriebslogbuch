"""Betriebslogbuch: kurze Einträge speichern und anzeigen.

Die App ist bewusst klein. Sie zeigt aber alles an, was für den Nachweis des
Deployments nötig ist: laufender Commit, Startzeit, Container und Einträge.
"""

import os
import socket
from contextlib import contextmanager
from datetime import datetime
from pathlib import Path
from zoneinfo import ZoneInfo

import psycopg
from flask import Flask, jsonify, redirect, render_template, request

ZONE = ZoneInfo("Europe/Zurich")
MAX_ZEICHEN = 200  # pro Eintrag
MAX_PRO_MINUTE = 20  # über alle Besuchenden zusammen
MAX_EINTRAEGE = 5000  # danach nimmt die App nichts mehr an

COMMIT = os.environ.get("APP_COMMIT", "lokal")
GEBAUT = os.environ.get("APP_GEBAUT", "unbekannt")
GESTARTET = datetime.now(ZONE)
ANSAGE = (Path(__file__).parent / "ansage.txt").read_text(encoding="utf-8").strip()

app = Flask(__name__)
app.config["MAX_CONTENT_LENGTH"] = 16 * 1024

_schema_bereit = False


def _passwort():
    """Liest das Passwort aus einer Datei, nie aus dem Code oder dem Image."""
    datei = os.environ.get("DB_PASSWORT_DATEI", "/run/geheimnis/db_passwort")
    return Path(datei).read_text(encoding="utf-8").strip()


@contextmanager
def datenbank():
    """Öffnet eine Verbindung und legt beim ersten Mal die Tabelle an."""
    global _schema_bereit
    with psycopg.connect(
        host=os.environ.get("DB_HOST", "db"),
        dbname=os.environ.get("DB_NAME", "logbuch"),
        user=os.environ.get("DB_BENUTZER", "logbuch"),
        password=_passwort(),
        connect_timeout=3,
    ) as verbindung:
        if not _schema_bereit:
            # Die Sperre verhindert, dass zwei Prozesse gleichzeitig anlegen.
            verbindung.execute("SELECT pg_advisory_xact_lock(1)")
            verbindung.execute(
                """CREATE TABLE IF NOT EXISTS eintrag (
                       id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
                       text varchar(200) NOT NULL,
                       erstellt timestamptz NOT NULL DEFAULT now()
                   )"""
            )
            verbindung.commit()
            _schema_bereit = True
        yield verbindung


def lade_eintraege():
    with datenbank() as db:
        total = db.execute("SELECT count(*) FROM eintrag").fetchone()[0]
        zeilen = db.execute(
            "SELECT id, text, erstellt FROM eintrag ORDER BY id DESC LIMIT 50"
        ).fetchall()
    return total, zeilen


def speichere(text):
    """Speichert einen Eintrag. Gibt False zurück, wenn ein Limit erreicht ist."""
    with datenbank() as db:
        total, letzte_minute = db.execute(
            """SELECT count(*),
                      count(*) FILTER (WHERE erstellt > now() - interval '1 minute')
               FROM eintrag"""
        ).fetchone()
        if total >= MAX_EINTRAEGE or letzte_minute >= MAX_PRO_MINUTE:
            return False
        db.execute("INSERT INTO eintrag (text) VALUES (%s)", (text,))
        return True


def seite(status=200, meldung=None):
    try:
        total, zeilen = lade_eintraege()
    except (psycopg.Error, OSError):
        app.logger.exception("Datenbank nicht erreichbar")
        total, zeilen, status = None, [], 503
        meldung = "Die Datenbank ist zurzeit nicht erreichbar."
    return (
        render_template(
            "index.html",
            ansage=ANSAGE,
            meldung=meldung,
            total=total,
            eintraege=[(i, t, z.astimezone(ZONE)) for i, t, z in zeilen],
            commit=COMMIT[:7],
            gebaut=GEBAUT,
            gestartet=GESTARTET,
            container=socket.gethostname(),
            max_zeichen=MAX_ZEICHEN,
        ),
        status,
    )


@app.get("/")
def startseite():
    return seite()


@app.post("/eintrag")
def neuer_eintrag():
    text = " ".join(request.form.get("text", "").split())
    if not text or len(text) > MAX_ZEICHEN:
        return seite(400, f"Bitte 1 bis {MAX_ZEICHEN} Zeichen eingeben.")
    try:
        gespeichert = speichere(text)
    except (psycopg.Error, OSError):
        app.logger.exception("Eintrag konnte nicht gespeichert werden")
        return seite(503)
    if not gespeichert:
        return seite(429, "Zu viele Einträge. Bitte später nochmals versuchen.")
    return redirect("/", code=303)


@app.get("/health")
def health():
    """Gesund ist die App nur, wenn sie auch wirklich Daten lesen kann."""
    try:
        with datenbank() as db:
            db.execute("SELECT 1 FROM gibt_es_nicht LIMIT 1")
    except (psycopg.Error, OSError):
        app.logger.exception("Healthcheck fehlgeschlagen")
        return jsonify(
            status="fehler", datenbank="nicht erreichbar", commit=COMMIT
        ), 503
    return jsonify(status="ok", datenbank="erreichbar", commit=COMMIT)


@app.after_request
def sicherheits_header(antwort):
    antwort.headers["Content-Security-Policy"] = (
        "default-src 'none'; style-src 'self'; form-action 'self'; "
        "base-uri 'none'; frame-ancestors 'none'"
    )
    antwort.headers["X-Content-Type-Options"] = "nosniff"
    antwort.headers["Referrer-Policy"] = "no-referrer"
    antwort.headers["X-Robots-Tag"] = "noindex"
    if request.endpoint != "static":
        antwort.headers["Cache-Control"] = "no-store"
    return antwort
