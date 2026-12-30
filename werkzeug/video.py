"""Nimmt das Nachweisvideo auf. Wird von scripts/video.sh aufgerufen.

    aufnahme  zeichnet eine Szene auf: links die echte Konsole, rechts die echte App
    schnitt   fügt die Szenen zusammen und hält 3 Minuten ein

Nichts wird nachgestellt. Lange Wartezeiten laufen im Zeitraffer, das ist im Bild
angeschrieben, und die Uhr läuft sichtbar mit.
"""

import argparse
import base64
import html
import json
import subprocess
import tempfile
import time
from pathlib import Path

from playwright.sync_api import Error, sync_playwright

B, H = 1280, 720
RAHMEN = """<!doctype html><meta charset=utf-8><style>
*{box-sizing:border-box} body{margin:0;width:1280px;height:720px;background:#f1f6f5;color:#1c2526;
font:18px/1.35 "Liberation Sans",Arial,sans-serif;overflow:hidden}
header{height:92px;background:#0b3b3c;color:#fff;padding:14px 24px;display:flex;justify-content:space-between}
h1{margin:0;font-size:26px} header p{margin:3px 0 0;font-size:18px;color:#cfe0dd}
#uhr{font:700 28px "DejaVu Sans Mono",monospace;padding-top:8px}
.feld{position:absolute;top:104px;height:604px;border:1px solid #a9bab8;background:#fff;overflow:hidden}
.feld b{display:block;height:30px;padding:4px 10px;background:#dce8e6;color:#0b3b3c;font-size:15px;white-space:nowrap}
#k{left:12px;width:640px} #a{left:664px;width:604px}
pre{margin:0;height:573px;padding:10px 12px;background:#12211f;color:#e8f1ef;white-space:pre-wrap;overflow-wrap:anywhere;
font:14.5px/1.42 "DejaVu Sans Mono",monospace;display:flex;flex-direction:column;justify-content:flex-end}
img{width:100%;display:block}
</style><header><div><h1>TITEL</h1><p>TEXT</p></div><div id=uhr></div></header>
<div class=feld id=k><b>Konsole auf dem Laptop</b><pre><span id=t></span></pre></div>
<div class=feld id=a><b>ADRESSE</b><img id=i></div>
<script>setInterval(()=>uhr.textContent=new Date().toLocaleTimeString('de-CH'),200)</script>"""


def aufnahme(a):
    ordner = Path(a.ordner)
    konsole, stopp, bereit = ordner / "konsole.txt", ordner / "stopp", ordner / "bereit"
    with sync_playwright() as pw, tempfile.TemporaryDirectory() as roh:
        browser = pw.chromium.launch()
        zeitzone = {"timezone_id": "Europe/Zurich", "locale": "de-CH"}
        app = browser.new_context(
            viewport={"width": 860, "height": 816}, **zeitzone
        ).new_page()

        def oeffne():
            try:
                app.goto(a.adresse, timeout=6000)
            except Error:  # Ein Ausfall soll im Video zu sehen sein
                for _ in range(5):
                    try:
                        app.set_content(
                            "<p style='font:24px Arial;padding:60px'>Keine Antwort von der App</p>"
                        )
                        return
                    except Error:  # der abgebrochene Seitenaufruf läuft noch nach
                        time.sleep(0.2)

        def foto():
            try:
                return base64.b64encode(
                    app.screenshot(type="jpeg", quality=88)
                ).decode()
            except Error:
                return None

        oeffne()
        kontext = browser.new_context(
            viewport={"width": B, "height": H},
            record_video_dir=roh,
            record_video_size={"width": B, "height": H},
            **zeitzone,
        )
        buehne = kontext.new_page()
        rahmen = RAHMEN
        for name, wert in (
            ("TITEL", a.titel),
            ("TEXT", a.text),
            ("ADRESSE", a.adresse),
        ):
            rahmen = rahmen.replace(name, html.escape(wert))
        buehne.set_content(rahmen)

        def zeige():
            zeilen = konsole.read_text(encoding="utf-8", errors="replace").splitlines()[
                -34:
            ]
            buehne.evaluate("x => t.textContent = x", "\n".join(zeilen))
            if bild := foto():
                buehne.evaluate("x => i.src = 'data:image/jpeg;base64,' + x", bild)

        zeige()
        if a.eintrag:  # Eintrag sichtbar im Browser erfassen
            buehne.wait_for_timeout(1500)
            app.locator("#text").press_sequentially(a.eintrag, delay=45)
            zeige()
            buehne.wait_for_timeout(1200)
            app.get_by_role("button", name="Speichern").click()
            app.wait_for_load_state()
            zeige()
            buehne.wait_for_timeout(1200)
        bereit.touch()
        ende = None
        while ende is None or time.monotonic() < ende:
            oeffne()
            zeige()
            buehne.wait_for_timeout(700)
            if ende is None and stopp.exists():
                ende = time.monotonic() + a.nachlauf
        kontext.close()
        browser.close()
        subprocess.run(
            ["ffmpeg", "-y", "-v", "error", "-i", next(Path(roh).glob("*.webm")), "-r", "25", "-an",
             "-c:v", "libx264", "-crf", "20", "-pix_fmt", "yuv420p", ordner / f"szene{a.nr}.mp4"],
            check=True,
        )  # fmt: skip
    print(f"Szene {a.nr} aufgenommen")


def dauer(datei):
    r = subprocess.run(
        ["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", datei],
        capture_output=True, text=True, check=True,
    )  # fmt: skip
    return float(r.stdout)


def schnitt(a):
    ordner = Path(a.ordner)
    # Höchstdauer je Szene, dazu echte Sekunden am Anfang und am Ende
    plan = {
        1: (28, 14, 8),
        2: (32, 10, 14),
        3: (24, 8, 12),
        4: (36, 12, 14),
        5: (48, 14, 16),
    }
    fehlt = [n for n in plan if not (ordner / f"szene{n}.mp4").exists()]
    if fehlt:
        raise SystemExit(f"FEHLER: Es fehlen die Szenen {fehlt}")
    with sync_playwright() as pw:
        browser = pw.chromium.launch()
        tab = browser.new_page(viewport={"width": B, "height": H})
        tab.set_content(
            "<style>body{margin:0;background:#0b3b3c;color:#fff;font:26px/1.5 'Liberation Sans',Arial;"
            "padding:150px 110px}h1{font-size:52px;margin:0 0 12px}</style><h1>Betriebslogbuch</h1>"
            f"Nachweis der Muss-Punkte im laufenden Betrieb<br><br>{html.escape(a.angaben).replace(chr(10), '<br>')}"
        )
        tab.screenshot(path=ordner / "titel.png")
        tab.set_content(
            "<style>body{margin:0;background:transparent}div{position:absolute;right:24px;top:58px;"
            "background:#c2570c;color:#fff;padding:3px 12px;font:700 18px 'Liberation Sans',Arial}</style>"
            "<div>Zeitraffer</div>"
        )
        tab.screenshot(path=ordner / "raffer.png", omit_background=True)
        browser.close()

    # -framerate vor dem Bild, damit alle Teile dieselbe Zeitbasis haben
    eingaben = ["-loop", "1", "-framerate", "25", "-t", "4", "-i", ordner / "titel.png",
                "-loop", "1", "-framerate", "25", "-i", ordner / "raffer.png"]  # fmt: skip
    filter_, teile = ["[0:v]format=yuv420p,setsar=1[v0]"], ["[v0]"]
    laeuft, zeiten = 4.0, {}
    for n, (hoechstens, vorne, hinten) in plan.items():
        datei, index = ordner / f"szene{n}.mp4", n + 1
        eingaben += ["-i", datei]
        laenge = dauer(datei)
        zeiten[n] = round(laeuft)
        if laenge <= hoechstens:
            filter_.append(f"[{index}:v]setpts=PTS-STARTPTS,setsar=1[v{n}]")
            laeuft += laenge
        else:
            mitte = hoechstens - vorne - hinten
            tempo = (laenge - vorne - hinten) / mitte
            filter_ += [
                f"[{index}:v]split=3[a{n}][b{n}][c{n}]",
                f"[a{n}]trim=0:{vorne},setpts=PTS-STARTPTS,setsar=1[a{n}x]",
                f"[b{n}]trim={vorne}:{laenge - hinten},setpts=(PTS-STARTPTS)/{tempo:.4f},fps=25[b{n}y]",
                f"[b{n}y][1:v]overlay=shortest=1,format=yuv420p,setsar=1[b{n}x]",
                f"[c{n}]trim=start={laenge - hinten},setpts=PTS-STARTPTS,setsar=1[c{n}x]",
                f"[a{n}x][b{n}x][c{n}x]concat=n=3:v=1:a=0[v{n}]",
            ]
            laeuft += hoechstens
        teile.append(f"[v{n}]")
    filter_.append(f"{''.join(teile)}concat=n={len(teile)}:v=1:a=0[v]")
    ziel = ordner / "nachweisvideo.mp4"
    subprocess.run(
        ["ffmpeg", "-y", "-v", "error", *eingaben, "-filter_complex", ";".join(filter_), "-map", "[v]",
         "-r", "25", "-c:v", "libx264", "-crf", "22", "-pix_fmt", "yuv420p", "-movflags", "+faststart", ziel],
        check=True,
    )  # fmt: skip
    laenge = dauer(ziel)
    marken = {str(n): f"{s // 60}:{s % 60:02d}" for n, s in zeiten.items()}
    angaben = {"dauer": f"{int(laenge) // 60}:{int(laenge) % 60:02d}", "szenen": marken}
    (ordner / "zeiten.json").write_text(json.dumps(angaben), encoding="utf-8")
    print(f"Video: {ziel}, Dauer {angaben['dauer']}, Szenen {marken}")
    if laenge > 180:
        raise SystemExit("FEHLER: länger als 3 Minuten")


def main():
    p = argparse.ArgumentParser()
    u = p.add_subparsers(dest="was", required=True)
    x = u.add_parser("aufnahme")
    for name in ("--ordner", "--titel", "--text", "--adresse"):
        x.add_argument(name, required=True)
    x.add_argument("--nr", type=int, required=True)
    x.add_argument("--eintrag", default="")
    x.add_argument("--nachlauf", type=float, default=5)
    x = u.add_parser("schnitt")
    x.add_argument("--ordner", required=True)
    x.add_argument("--angaben", default="")
    a = p.parse_args()
    {"aufnahme": aufnahme, "schnitt": schnitt}[a.was](a)


if __name__ == "__main__":
    main()
