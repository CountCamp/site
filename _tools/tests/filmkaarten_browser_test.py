#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""filmkaarten_browser_test.py — staan de filmkaarten op videos/ er in een echte
browser uit zoals bedoeld? Gemeten, niet uit de CSS afgeleid.

    python3 _tools/tests/filmkaarten_browser_test.py [--site _site]
    Of hij bijt: bash _tools/tests/filmkaarten_browser_mutatieproef.sh

Vooraf nodig: een gebouwde videos/index.html onder --site (bv. na
`bash _tools/naar_buiten.sh --lokaal`, of `quarto render videos/index.qmd
--profile spook`), en Google Chrome. Zonder een van beide kan deze toets niet
kijken en zegt hij dat (afloop 3): niet gemeten is niet groen.

HOE. Zoals _tools/kiek.py: de site via een eigen http-servertje op 127.0.0.1,
Chrome zonder scherm en ZONDER internet (de YouTube-spelers laden dus niet,
maar hun omhulling heeft wel zijn maat), en een bladzij smaller dan 600 px in
een iframe van precies die breedte (Chrome zonder scherm wordt niet smaller
dan ±500 px; zie de kop van kiek.py). In de bladzij meet een scriptje per
kaart (de <section> in .cc-films) waar de kaart, de kop en de film staan.

WAT HET EIST (spoor videopagina, ronde 4, 23-12-2026; waarom: het blok
VIDEOPAGINA: DE FILMKAARTEN in styles.css)
  1280, 1024, 900 px   twee kolommen: de eerste kaart (het gewone filmpje)
                       over de hele breedte; de twee nerdkaarten naast elkaar
                       eronder, even breed, met hun films op één hoogte
  899, 375 px          één kolom: drie kaarten even breed onder elkaar
  overal               de kop staat boven de film; de film loopt van rand tot
                       rand door de kaart en is 16:9; elke kaart heeft evenveel
                       wit boven zijn kop

Afloop: 0 groen, 1 gezakt, 3 kon niet kijken.
"""
from __future__ import annotations

import argparse
import functools
import http.server
import json
import os
import re
import subprocess
import sys
import tempfile
import threading

CHROME = os.environ.get("CHROME", "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome")
REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OMHULSEL = "__filmkaarten_meet__.html"
TWEE_KOLOMMEN = [1280, 1024, 900]
EEN_KOLOM = [899, 375]
ANKERS = ["sd-gezellig", "gemiddelde-nerd", "sd-nerd"]
SPEL = 2   # px: afronding en de rand van 1 px om de kaart


class Stil(http.server.SimpleHTTPRequestHandler):
    def log_message(self, *a):
        pass


def omhulsel(breed: int) -> str:
    return f"""<!doctype html><html><head><meta charset="utf-8"></head><body style="margin:0">
<iframe id="v" src="/videos/index.html" style="border:0;display:block;width:{breed}px;height:900px"></iframe>
<script>
document.getElementById('v').addEventListener('load', function () {{
  var d = this.contentDocument;
  setTimeout(function () {{
    var r = function (e) {{ if (!e) return null; var b = e.getBoundingClientRect();
      return {{l: b.left, b: b.top, w: b.width, h: b.height}}; }};
    var uit = {{breed: d.documentElement.clientWidth, kaarten: []}};
    d.querySelectorAll('.cc-films > section').forEach(function (s) {{
      uit.kaarten.push({{id: s.id, kaart: r(s), kop: r(s.querySelector(':scope > h2')),
                         film: r(s.querySelector(':scope > .quarto-video'))}});
    }});
    var p = document.createElement('pre'); p.id = 'MEET'; p.textContent = JSON.stringify(uit);
    document.body.appendChild(p);
  }}, 800);
}});
</script></body></html>"""


def meet(basis: str, wortel: str, breed: int) -> dict | None:
    with open(os.path.join(wortel, OMHULSEL), "w", encoding="utf-8") as f:
        f.write(omhulsel(breed))
    with tempfile.TemporaryDirectory(prefix="filmkaarten_") as profiel:
        r = subprocess.run(
            [CHROME, "--headless=new", "--disable-gpu", "--no-sandbox", "--no-first-run",
             f"--user-data-dir={profiel}",
             "--host-resolver-rules=MAP * ~NOTFOUND , EXCLUDE 127.0.0.1",
             "--hide-scrollbars", "--force-device-scale-factor=1",
             "--virtual-time-budget=4000", f"--window-size={max(breed, 800)},900",
             "--dump-dom", f"{basis}/{OMHULSEL}"],
            capture_output=True, text=True, timeout=120)
    m = re.search(r'<pre id="MEET">(.*?)</pre>', r.stdout, re.S)
    if not m:
        print(f"  GEEN MAAT op {breed} px: {(r.stderr or '')[-300:]}")
        return None
    return json.loads(m.group(1).replace("&quot;", '"'))


def toets(breed: int, d: dict) -> list[str]:
    fout = []
    k = d["kaarten"]
    ids = [x["id"] for x in k]
    if ids != ANKERS:
        return [f"de kaarten zijn {ids}, niet {ANKERS}"]
    if abs(d["breed"] - breed) > 20:
        fout.append(f"opgemaakt op {d['breed']} px in plaats van {breed}")
    for x in k:
        if not x["film"] or not x["kop"]:
            fout.append(f"#{x['id']}: geen kop of geen film direct in de kaart")
            continue
        if x["kop"]["b"] >= x["film"]["b"]:
            fout.append(f"#{x['id']}: de kop staat niet boven de film")
        if x["film"]["w"] < x["kaart"]["w"] - SPEL:
            fout.append(f"#{x['id']}: de film is {x['film']['w']:.0f} px breed in een kaart van "
                        f"{x['kaart']['w']:.0f} px (niet van rand tot rand)")
        if abs(x["film"]["h"] - x["film"]["w"] * 9 / 16) > SPEL:
            fout.append(f"#{x['id']}: de film is {x['film']['w']:.0f}x{x['film']['h']:.0f}, geen 16:9")
    if any(not x["film"] or not x["kop"] for x in k):
        return fout
    # Elke kaart even veel wit boven zijn kop. Gevonden 23-12-2026: Quarto zet op
    # een smal scherm margin-top 1rem op de eerste h2 van de eerste sectie
    # (#quarto-content section:first-of-type h2:first-of-type), en dat won van
    # de kaartregel; alleen de eerste kaart had 17 px wit extra.
    wit = [x["kop"]["b"] - x["kaart"]["b"] for x in k]
    if max(wit) - min(wit) > SPEL:
        fout.append("niet elke kaart heeft evenveel wit boven de kop: "
                    + ", ".join(f"#{x['id']} {w:.0f} px" for x, w in zip(k, wit)))
    g, m, s = k
    if breed in TWEE_KOLOMMEN:
        if abs(m["kaart"]["b"] - s["kaart"]["b"]) > SPEL:
            fout.append(f"de twee nerdkaarten staan niet naast elkaar (boven: {m['kaart']['b']:.0f} "
                        f"en {s['kaart']['b']:.0f})")
        if not s["kaart"]["l"] > m["kaart"]["l"] + m["kaart"]["w"] - SPEL:
            fout.append("#sd-nerd staat niet rechts naast #gemiddelde-nerd")
        if abs(m["kaart"]["w"] - s["kaart"]["w"]) > SPEL:
            fout.append(f"de nerdkaarten zijn niet even breed ({m['kaart']['w']:.0f} en {s['kaart']['w']:.0f})")
        if abs(m["film"]["b"] - s["film"]["b"]) > SPEL:
            fout.append(f"de nerdfilms staan niet op één hoogte ({m['film']['b']:.0f} en {s['film']['b']:.0f})")
        rechts = s["kaart"]["l"] + s["kaart"]["w"]
        if abs(g["kaart"]["l"] - m["kaart"]["l"]) > SPEL or abs(g["kaart"]["l"] + g["kaart"]["w"] - rechts) > SPEL:
            fout.append(f"de kaart van het gewone filmpje is niet zo breed als de twee eronder samen "
                        f"({g['kaart']['w']:.0f} px)")
        if not m["kaart"]["b"] >= g["kaart"]["b"] + g["kaart"]["h"] - SPEL:
            fout.append("de nerdkaarten staan niet onder de kaart van het gewone filmpje")
    else:
        if len({round(x["kaart"]["l"]) for x in k}) != 1 or max(x["kaart"]["w"] for x in k) - min(x["kaart"]["w"] for x in k) > SPEL:
            fout.append("niet één kolom: de kaarten staan niet recht onder elkaar, even breed: "
                        + ", ".join(f"#{x['id']} l{x['kaart']['l']:.0f} {x['kaart']['w']:.0f} px" for x in k))
        if not (g["kaart"]["b"] < m["kaart"]["b"] < s["kaart"]["b"]):
            fout.append("de kaarten staan niet in volgorde onder elkaar")
    return fout


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--site", default=os.path.join(REPO, "_site"))
    a = ap.parse_args()
    wortel = os.path.abspath(a.site)
    if not os.path.isfile(CHROME):
        print(f"KON NIET KIJKEN: Chrome staat niet op {CHROME} (zet CHROME=<pad>)")
        return 3
    if not os.path.isfile(os.path.join(wortel, "videos", "index.html")):
        print(f"KON NIET KIJKEN: {wortel}/videos/index.html is niet gebouwd")
        return 3
    srv = http.server.ThreadingHTTPServer(("127.0.0.1", 0), functools.partial(Stil, directory=wortel))
    threading.Thread(target=srv.serve_forever, daemon=True).start()
    basis = f"http://127.0.0.1:{srv.server_address[1]}"
    gezakt = getoetst = 0
    blind = False
    try:
        for breed in TWEE_KOLOMMEN + EEN_KOLOM:
            d = meet(basis, wortel, breed)
            getoetst += 1
            if d is None:
                blind = True
                continue
            fout = toets(breed, d)
            vorm = "twee kolommen" if breed in TWEE_KOLOMMEN else "één kolom"
            maat = " · ".join(f"#{x['id']} film {x['film']['w']:.0f}x{x['film']['h']:.0f}"
                              for x in d["kaarten"] if x.get("film"))
            if fout:
                gezakt += 1
                print(f"  ZAKT  {breed} px ({vorm}): " + "; ".join(fout))
            else:
                print(f"  ok    {breed} px ({vorm}): {maat}")
    finally:
        p = os.path.join(wortel, OMHULSEL)
        if os.path.exists(p):
            os.remove(p)
        srv.shutdown()
    print(f"\n{getoetst} breedtes gemeten, {gezakt} gezakt" + (" — en minstens één kon niet gemeten worden" if blind else ""))
    if blind:
        return 3
    return 1 if gezakt else 0


if __name__ == "__main__":
    sys.exit(main())
