"""Schnelle Tests ohne Datenbank. Das Zusammenspiel prüft tests/rauchtest.sh."""

from contextlib import contextmanager
from datetime import UTC, datetime

import psycopg
import pytest

from app import main


@pytest.fixture
def client():
    return main.app.test_client()


@contextmanager
def _keine_datenbank():
    raise psycopg.OperationalError("Datenbank weg")
    yield


def test_health_meldet_503_ohne_datenbank(client, monkeypatch):
    monkeypatch.setattr(main, "datenbank", _keine_datenbank)
    antwort = client.get("/health")
    assert antwort.status_code == 503
    assert antwort.json["status"] == "fehler"
    assert "Datenbank weg" not in antwort.text  # keine internen Details nach aussen


def test_startseite_meldet_503_ohne_datenbank(client, monkeypatch):
    monkeypatch.setattr(main, "datenbank", _keine_datenbank)
    antwort = client.get("/")
    assert antwort.status_code == 503
    assert "nicht erreichbar" in antwort.text
    assert "Einträge können derzeit nicht geladen werden." in antwort.text
    assert "Noch keine Einträge" not in antwort.text


def test_leeres_logbuch_meldet_keine_eintraege(client, monkeypatch):
    monkeypatch.setattr(main, "lade_eintraege", lambda: (0, []))
    antwort = client.get("/")
    assert antwort.status_code == 200
    assert "Noch keine Einträge." in antwort.text
    assert "nicht geladen" not in antwort.text


def test_eingaben_werden_als_text_angezeigt(client, monkeypatch):
    zeile = (1, "<script>alert(1)</script>", datetime.now(UTC))
    monkeypatch.setattr(main, "lade_eintraege", lambda: (1, [zeile]))
    seite = client.get("/").text
    assert "<script>" not in seite
    assert "&lt;script&gt;" in seite


@pytest.mark.parametrize("text", ["", "   ", "x" * 201])
def test_ungueltige_eintraege_werden_abgelehnt(client, monkeypatch, text):
    monkeypatch.setattr(main, "lade_eintraege", lambda: (0, []))
    monkeypatch.setattr(
        main, "speichere", lambda _: pytest.fail("darf nicht speichern")
    )
    assert client.post("/eintrag", data={"text": text}).status_code == 400


def test_limit_ergibt_429(client, monkeypatch):
    monkeypatch.setattr(main, "lade_eintraege", lambda: (0, []))
    monkeypatch.setattr(main, "speichere", lambda _: False)
    assert client.post("/eintrag", data={"text": "Test"}).status_code == 429


def test_sicherheits_header(client, monkeypatch):
    monkeypatch.setattr(main, "lade_eintraege", lambda: (0, []))
    kopf = client.get("/").headers
    assert "default-src 'none'" in kopf["Content-Security-Policy"]
    assert kopf["X-Content-Type-Options"] == "nosniff"
