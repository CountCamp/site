#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""ondertitel_breuk_test.py — breekt de nadruk in de ondertitel van de held, en past hij nog?

    python3 _tools/tests/ondertitel_breuk_test.py                 toets op _site_spook/
    python3 _tools/tests/ondertitel_breuk_test.py --wortel _site  toets op een andere bouw
    python3 _tools/tests/ondertitel_breuk_test.py --regels        en druk per breedte de regels af

WAAROM (spoor site_1412, 14-12-2026). Op de Engelse voorpagina brak de ondertitel op
een gewoon scherm (1280 px) zo:
    The Regressive Backbone — statistics, made
    clear.
met "clear." alleen boven Bens naam. Ben koos `.cc-tagline em { white-space: nowrap; }`:
de nadruk (*made clear*, *helder en inzichtelijk*, *weggerekend*) breekt niet meer, en
gaat dan als geheel naar de volgende regel. De punt erachter breekt toch al niet los.

WAT HIJ EIST, per bladzij en per breedte (van 320 tot 1440 px, in een iframe van precies
die breedte, zodat de @media-regels van een telefoon gelden):
  A. DE NADRUK STAAT OP ÉÉN REGEL, vanaf DREMPEL (368 px, de 23rem van de @media-regel in
     styles.css). Elke <em> in .cc-tagline heeft één regelvak (getClientRects). Twee is de
     breuk die Ben zag. Onder de drempel mag hij breken, zoals vóór 14-12.
  B. HIJ PAST, op elke breedte. Geen woord van de ondertitel steekt rechts buiten zijn
     kader. Dat is de prijs van nowrap, en de reden voor de drempel: zonder drempel stak
     "helder en inzichtelijk." op 320, 340 en 360 px uit (gemeten 14-12-2026).
  C. HIJ KEEK. Op elke breedte vond hij de ondertitel, en minstens één nadruk. Vindt hij
     niets, dan is dat afloop 3 en geen groen: een toets die niets vond, bewijst niets.

Met --regels drukt hij per breedte af welke woorden op welke regel staan. Zo is "de
telefoon blijft zoals hij was" geen bewering maar een vergelijking: draai het vóór en ná
een verandering in styles.css, en leg de twee uitdraaien naast elkaar.

DE BIJTPROEF. PROEF_CSS="<css>" plakt vóór het meten een eigen <style> in elke bladzij.
Drie mutanten, en elk moet zakken:
  .cc-tagline em { white-space: normal !important; }  (de regel weg)      -> A, EN op 1280 px
  .cc-tagline em { white-space: nowrap !important; }  (de drempel weg)    -> B, NL op 320 px
  .cc-tagline { max-width: 6ch; }                     (een te smal kader) -> B
Zie ondertitel_breuk_mutatieproef.sh.

Chrome draait zonder scherm en zonder internet, zoals in kiek.py.
Afloop: 0 alles goed · 1 minstens één fout · 3 kon niet kijken.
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

HIER = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(HIER))
CHROME = os.environ.get("CHROME", "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome")
BLADZIJDEN = ["en/index.html", "index.html", "404.html"]
BREEDTES = [320, 340, 360, 368, 375, 390, 414, 430, 480, 520, 560, 600, 680, 768, 820, 900,
            992, 1100, 1200, 1280, 1440]
DREMPEL = 368   # 23rem: vanaf hier geldt .cc-tagline em { white-space: nowrap } (styles.css)
OMHULSEL = "__ondertitel_breuk__.html"


class Stil(http.server.SimpleHTTPRequestHandler):
    def log_message(self, *a):
        pass


# Wat er in elke iframe gemeten wordt. De regels van de ondertitel komen uit de
# woorden zelf: elk woord een Range, en woorden met dezelfde bovenkant staan op
# één regel. Zo ziet de uitdraai eruit zoals de lezer de held ziet.
MEET_JS = r"""
function meet(doc, proefCss) {
  if (proefCss) { var s = doc.createElement('style'); s.textContent = proefCss; doc.head.appendChild(s); }
  var t = doc.querySelector('.cc-tagline');
  if (!t) return {gevonden: false};
  var p = t.querySelector('p') || t;
  var kader = p.getBoundingClientRect();
  var woorden = [];
  var w = doc.createTreeWalker(p, NodeFilter.SHOW_TEXT);
  var n;
  while ((n = w.nextNode())) {
    var re = /\S+/g, m;
    while ((m = re.exec(n.data))) {
      var r = doc.createRange(); r.setStart(n, m.index); r.setEnd(n, m.index + m[0].length);
      var b = r.getBoundingClientRect();
      woorden.push({w: m[0], top: Math.round(b.top), right: b.right});
    }
  }
  var regels = [], vorige = null;
  woorden.forEach(function (x) {
    if (vorige === null || Math.abs(x.top - vorige) > 4) { regels.push([]); vorige = x.top; }
    regels[regels.length - 1].push(x.w);
  });
  var uitsteek = woorden.filter(function (x) { return x.right > kader.right + 1; })
                        .map(function (x) { return x.w; });
  var ems = Array.prototype.map.call(t.querySelectorAll('em'), function (e) {
    return {tekst: e.textContent, vakken: e.getClientRects().length};
  });
  return {gevonden: true, regels: regels.map(function (r) { return r.join(' '); }),
          uitsteek: uitsteek, ems: ems, kaderBreed: Math.round(kader.width),
          docBreed: doc.documentElement.clientWidth};
}
"""


def omhulsel(bladzij: str, breedtes: list[int], proef_css: str) -> str:
    frames = "\n".join(
        f'<iframe data-breed="{b}" src="/{bladzij}" '
        f'style="border:0;display:block;width:{b}px;height:500px"></iframe>' for b in breedtes)
    return f"""<!doctype html><html><head><meta charset="utf-8"></head>
<body style="margin:0">
{frames}
<script>
{MEET_JS}
var PROEF = {json.dumps(proef_css)};
var frames = document.querySelectorAll('iframe'), klaar = 0, uit = {{}};
function af() {{
  klaar += 1;
  if (klaar < frames.length) return;
  setTimeout(function () {{
    frames.forEach(function (f) {{
      try {{ uit[f.dataset.breed] = meet(f.contentDocument, PROEF); }}
      catch (e) {{ uit[f.dataset.breed] = {{gevonden: false, fout: String(e)}}; }}
    }});
    var p = document.createElement('pre'); p.id = 'MEET';
    p.textContent = JSON.stringify(uit);
    document.body.appendChild(p);
  }}, 800);
}}
frames.forEach(function (f) {{ f.addEventListener('load', af); }});
</script></body></html>"""


def chrome(profiel: str, url: str) -> subprocess.CompletedProcess:
    return subprocess.run(
        [CHROME, "--headless=new", "--disable-gpu", "--no-sandbox", "--no-first-run",
         f"--user-data-dir={profiel}", "--lang=en-GB",
         "--host-resolver-rules=MAP * ~NOTFOUND , EXCLUDE 127.0.0.1",
         "--hide-scrollbars", "--force-device-scale-factor=1",
         "--window-size=1500,900", "--virtual-time-budget=15000", "--dump-dom", url],
        capture_output=True, text=True, timeout=180)


def main() -> int:
    ap = argparse.ArgumentParser(description="breekt de nadruk in de ondertitel van de held?")
    ap.add_argument("--wortel", default=os.path.join(REPO, "_site_spook"))
    ap.add_argument("--regels", action="store_true", help="druk per breedte de regels af")
    a = ap.parse_args()
    proef_css = os.environ.get("PROEF_CSS", "")

    if not os.path.isfile(CHROME):
        print(f"KON NIET KIJKEN: Chrome staat niet op {CHROME} (zet CHROME=<pad>)")
        return 3
    wortel = os.path.abspath(a.wortel)
    for b in BLADZIJDEN:
        if not os.path.isfile(os.path.join(wortel, b)):
            print(f"KON NIET KIJKEN: {b} bestaat niet onder {wortel}")
            return 3

    srv = http.server.ThreadingHTTPServer(("127.0.0.1", 0), functools.partial(Stil, directory=wortel))
    threading.Thread(target=srv.serve_forever, daemon=True).start()
    basis = f"http://127.0.0.1:{srv.server_address[1]}"
    hulsel = os.path.join(wortel, OMHULSEL)
    fouten, gemeten, blind = [], 0, []
    if proef_css:
        print(f"BIJTPROEF: elke bladzij krijgt erbij: {proef_css}")
    try:
        with tempfile.TemporaryDirectory(prefix="ondertitel_") as werk:
            for i, bladzij in enumerate(BLADZIJDEN):
                with open(hulsel, "w", encoding="utf-8") as f:
                    f.write(omhulsel(bladzij, BREEDTES, proef_css))
                r = chrome(os.path.join(werk, f"p{i}"), f"{basis}/{OMHULSEL}")
                m = re.search(r'<pre id="MEET">(.*?)</pre>', r.stdout, re.S)
                if not m:
                    blind.append(f"{bladzij}: geen meting ({(r.stderr or '')[-200:].strip()})")
                    continue
                uit = json.loads(m.group(1).replace("&quot;", '"').replace("&amp;", "&")
                                 .replace("&lt;", "<").replace("&gt;", ">"))
                for breed in BREEDTES:
                    x = uit.get(str(breed), {})
                    if not x.get("gevonden") or not x.get("ems"):
                        blind.append(f"{bladzij} op {breed} px: geen ondertitel of geen nadruk gevonden")
                        continue
                    gemeten += 1
                    for e in x["ems"]:
                        if breed >= DREMPEL and e["vakken"] != 1:
                            fouten.append(f"A {bladzij} op {breed} px: '{e['tekst']}' breekt over "
                                          f"{e['vakken']} regels: {' / '.join(x['regels'])}")
                    if x["uitsteek"]:
                        fouten.append(f"B {bladzij} op {breed} px: steekt buiten het kader "
                                      f"({x['kaderBreed']} px): {' '.join(x['uitsteek'])}")
                    if a.regels:
                        print(f"{bladzij:14} {breed:5} px | " + " / ".join(x["regels"]))
    finally:
        if os.path.exists(hulsel):
            os.remove(hulsel)
        srv.shutdown()

    for f in fouten:
        print(f"FOUT {f}")
    for b in blind:
        print(f"BLIND {b}")
    print(f"ondertitel_breuk: {len(BLADZIJDEN)} bladzijden × {len(BREEDTES)} breedtes; "
          f"{gemeten} gemeten, {len(fouten)} fout, {len(blind)} niet gemeten")
    if blind:
        return 3
    return 1 if fouten else 0


if __name__ == "__main__":
    sys.exit(main())
