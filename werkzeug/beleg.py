"""Macht aus Webseiten, Protokollen und Bildern einen Beleg als PNG.

    python werkzeug/beleg.py ziel.png quelle [quelle ...]

Eine Quelle ist eine Adresse (https://…), eine Textdatei oder ein Bild. Mehrere
Quellen stehen untereinander. Über jeder steht, woher sie stammt und wann sie
aufgenommen wurde. Der Inhalt selbst wird nicht verändert.
"""

import argparse
import base64
import html
import sys
from datetime import datetime
from pathlib import Path

from playwright.sync_api import Error, sync_playwright

STIL = """
*{box-sizing:border-box} body{margin:0;background:#fff;font:15px/1.45 "Liberation Sans",Arial,sans-serif;color:#1c2526}
main{width:%dpx;padding:2px} section{border:1px solid #a9bab8;margin-bottom:14px}
section:last-child{margin-bottom:0}
header{background:#dce8e6;color:#0b3b3c;padding:6px 12px;font-weight:700;overflow-wrap:anywhere}
header span{font-weight:400;color:#41585a} img{display:block;width:100%%}
pre{margin:0;padding:12px 14px;background:#12211f;color:#e8f1ef;white-space:pre-wrap;overflow-wrap:anywhere;
font:15px/1.45 "DejaVu Sans Mono",Consolas,monospace}
"""


def zeit(sekunden=None):
    t = datetime.fromtimestamp(sekunden) if sekunden else datetime.now()
    return t.strftime("%d.%m.%Y %H:%M:%S")


def als_bild(daten):
    return f'<img src="data:image/png;base64,{base64.b64encode(daten).decode()}">'


def seite(browser, adresse, breite, hoehe):
    kontext = browser.new_context(
        viewport={"width": breite, "height": hoehe},
        locale="de-CH",
        timezone_id="Europe/Zurich",
        device_scale_factor=2,
    )
    try:
        tab = kontext.new_page()
        tab.goto(adresse, wait_until="load", timeout=45_000)
        tab.wait_for_timeout(2500)  # Seiten wie GitHub laden Inhalte nach
        return tab.screenshot()
    finally:
        kontext.close()


def main():
    p = argparse.ArgumentParser()
    p.add_argument("ziel")
    p.add_argument("quelle", nargs="+")
    p.add_argument("--breite", type=int, default=1100)
    p.add_argument("--hoehe", type=int, default=760, help="sichtbare Höhe je Webseite")
    a = p.parse_args()

    with sync_playwright() as pw:
        browser = pw.chromium.launch()
        teile = []
        for q in a.quelle:
            if q.startswith(("http://", "https://")):
                try:
                    inhalt = als_bild(seite(browser, q, a.breite, a.hoehe))
                except Error as fehler:
                    sys.exit(
                        f"FEHLER: {q} nicht aufgenommen: {fehler.message.splitlines()[0]}"
                    )
                kopf, wann = q, zeit()
            else:
                datei = Path(q)
                if not datei.is_file():
                    sys.exit(f"FEHLER: {q} gibt es nicht")
                kopf, wann = datei.name, zeit(datei.stat().st_mtime)
                if datei.suffix.lower() == ".png":
                    inhalt = als_bild(datei.read_bytes())
                else:
                    inhalt = f"<pre>{html.escape(datei.read_text(encoding='utf-8').strip())}</pre>"
            teile.append(
                f"<section><header>{html.escape(kopf)} <span>({wann})</span></header>{inhalt}</section>"
            )
        tab = browser.new_page(
            viewport={"width": a.breite + 40, "height": 800}, device_scale_factor=2
        )
        tab.set_content(
            f"<style>{STIL % a.breite}</style><main>{''.join(teile)}</main>"
        )
        Path(a.ziel).parent.mkdir(parents=True, exist_ok=True)
        tab.locator("main").screenshot(path=a.ziel)
        browser.close()
    print(f"Beleg: {a.ziel}")


if __name__ == "__main__":
    main()
