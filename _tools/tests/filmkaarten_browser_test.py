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
maar hun omhulling heeft wel zijn maat). De bladzij staat in een iframe van
precies de te meten breedte (Chrome zonder scherm wordt niet smaller dan
±500 px; zie de kop van kiek.py), en alle breedtes staan in één omhulsel onder
elkaar: één keer Chrome starten in plaats van vijf. In elke iframe meet een
scriptje per kaart (de <section> in .cc-films) waar de kaart, de kop en de film
en de tekst staan. Daarna zet het een VIERDE kaart in de bladzij (een kopie van
de derde) en meet opnieuw: die moet zonder één regel CSS erbij in het lege vak
vallen.

WAT HET EIST (spoor videopagina, ronde 5, 23-12-2026; waarom: het blok
VIDEOPAGINA: DE FILMKAARTEN in styles.css). Ben, bij de proefdruk van ronde 4:
"Alle filmpjes even klein."
  1280, 1024, 900 px   twee kolommen, alle kaarten even breed: het gewone
                       filmpje en het gemiddelde naast elkaar, de SD voor
                       wiskundenerdjes alleen eronder, links, met rechts het
                       lege vak (niet uitgerekt, niet gecentreerd), en tussen
                       de rijen hetzelfde wit als tussen de kolommen; in een
                       rij beginnen de koppen, de films en de tekst op één
                       hoogte (het subgrid); een vierde kaart valt rechts
                       naast de derde, even breed, met zijn film op de hoogte
                       van die van de derde
  899, 375 px          één kolom: alle kaarten even breed onder elkaar, in
                       volgorde, met overal hetzelfde wit ertussen; een vierde
                       kaart onder de derde
  overal               alle films even groot; de kop staat boven de film en de
                       tekst eronder, en de tekst valt binnen de kaart; de film
                       loopt van rand tot rand door de kaart en is 16:9; elke
                       kaart heeft evenveel wit boven zijn kop; de omhulling
                       eindigt bij de onderste kaart (geen vreemd gat eronder)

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
VIERDE = "vierde-proefkaart"
SPEL = 2   # px: afronding en de rand van 1 px om de kaart


class Stil(http.server.SimpleHTTPRequestHandler):
    def log_message(self, *a):
        pass


def omhulsel(breedtes: list[int]) -> str:
    vensters = "\n".join(
        f'<iframe class="v" data-breed="{b}" src="/videos/index.html" '
        f'style="border:0;display:block;width:{b}px;height:900px"></iframe>' for b in breedtes)
    return f"""<!doctype html><html><head><meta charset="utf-8"></head><body style="margin:0">
{vensters}
<script>
var r = function (e) {{ if (!e) return null; var b = e.getBoundingClientRect();
  return {{l: b.left, b: b.top, w: b.width, h: b.height}}; }};
var kaarten = function (d) {{
  var uit = [];
  d.querySelectorAll('.cc-films > section').forEach(function (s) {{
    uit.push({{id: s.id, kaart: r(s), kop: r(s.querySelector(':scope > h2')),
              film: r(s.querySelector(':scope > .quarto-video')),
              tekst: r(s.querySelector(':scope > .cc-film-tekst')),
              delen: Array.prototype.map.call(s.children, function (c) {{
                return {{wat: c.tagName.toLowerCase() + (c.className ? '.' + c.className.split(' ')[0] : ''),
                         r: r(c)}}; }})}});
  }});
  return uit;
}};
var open = document.querySelectorAll('iframe.v').length, uit = [];
document.querySelectorAll('iframe.v').forEach(function (f) {{
  f.addEventListener('load', function () {{
    setTimeout(function () {{
      var d = f.contentDocument, o = d.querySelector('.cc-films');
      var m = {{breed: +f.dataset.breed, venster: d.documentElement.clientWidth,
               omhulling: r(o), kaarten: kaarten(d), met_vierde: null}};
      // De vierde kaart: een kopie van de laatste, met een eigen id, achteraan in
      // de omhulling. Geen CSS erbij: hij moet vanzelf in het lege vak vallen.
      var secties = o ? o.querySelectorAll(':scope > section') : [];
      if (secties.length) {{
        var k = secties[secties.length - 1].cloneNode(true);
        k.id = '{VIERDE}';
        o.appendChild(k);
        m.met_vierde = kaarten(d);
        o.removeChild(k);
      }}
      uit.push(m);
      if (--open === 0) {{
        var p = document.createElement('pre'); p.id = 'MEET'; p.textContent = JSON.stringify(uit);
        document.body.appendChild(p);
      }}
    }}, 800);
  }});
}});
</script></body></html>"""


def meet(basis: str, wortel: str, breedtes: list[int]) -> dict[int, dict] | None:
    with open(os.path.join(wortel, OMHULSEL), "w", encoding="utf-8") as f:
        f.write(omhulsel(breedtes))
    with tempfile.TemporaryDirectory(prefix="filmkaarten_") as profiel:
        r = subprocess.run(
            [CHROME, "--headless=new", "--disable-gpu", "--no-sandbox", "--no-first-run",
             f"--user-data-dir={profiel}",
             "--host-resolver-rules=MAP * ~NOTFOUND , EXCLUDE 127.0.0.1",
             "--hide-scrollbars", "--force-device-scale-factor=1",
             "--virtual-time-budget=6000", f"--window-size={max(breedtes + [800])},900",
             "--dump-dom", f"{basis}/{OMHULSEL}"],
            capture_output=True, text=True, timeout=180)
    m = re.search(r'<pre id="MEET">(.*?)</pre>', r.stdout, re.S)
    if not m:
        print(f"  GEEN MAAT: {(r.stderr or '')[-300:]}")
        return None
    return {d["breed"]: d for d in json.loads(m.group(1).replace("&quot;", '"'))}


def onder(x: dict) -> float:
    return x["b"] + x["h"]


def rechts(x: dict) -> float:
    return x["l"] + x["w"]


def toets(breed: int, d: dict) -> list[str]:
    fout = []
    k = d["kaarten"]
    ids = [x["id"] for x in k]
    if ids != ANKERS:
        return [f"de kaarten zijn {ids}, niet {ANKERS}"]
    if abs(d["venster"] - breed) > 20:
        fout.append(f"opgemaakt op {d['venster']} px in plaats van {breed}")
    for x in k:
        if not x["film"] or not x["kop"] or not x["tekst"]:
            fout.append(f"#{x['id']}: geen kop, film of .cc-film-tekst direct in de kaart")
            continue
        if not onder(x["kop"]) <= x["film"]["b"] + SPEL:
            fout.append(f"#{x['id']}: de kop staat niet boven de film")
        if not x["tekst"]["b"] >= onder(x["film"]) - SPEL:
            fout.append(f"#{x['id']}: de tekst begint niet onder de film")
        if onder(x["tekst"]) > onder(x["kaart"]) + SPEL:
            fout.append(f"#{x['id']}: de tekst loopt {onder(x['tekst']) - onder(x['kaart']):.0f} px "
                        f"onder de kaart uit")
        if x["film"]["w"] < x["kaart"]["w"] - SPEL:
            fout.append(f"#{x['id']}: de film is {x['film']['w']:.0f} px breed in een kaart van "
                        f"{x['kaart']['w']:.0f} px (niet van rand tot rand)")
        if abs(x["film"]["h"] - x["film"]["w"] * 9 / 16) > SPEL:
            fout.append(f"#{x['id']}: de film is {x['film']['w']:.0f}x{x['film']['h']:.0f}, geen 16:9")
        # Niets in de kaart over iets anders heen. Elke kaart is een subgrid met
        # drie rijen; een vierde deel (een losse alinea naast .cc-film-tekst)
        # krijgt geen eigen rij en wordt over de laatste heen gelegd.
        delen = x.get("delen") or []
        for voor, na in zip(delen, delen[1:]):
            if na["r"]["b"] < onder(voor["r"]) - SPEL:
                fout.append(f"#{x['id']}: {na['wat']} ligt {onder(voor['r']) - na['r']['b']:.0f} px "
                            f"over {voor['wat']} heen")
    if any(not x["film"] or not x["kop"] or not x["tekst"] for x in k):
        return fout

    # "Alle filmpjes even klein": even brede kaarten, even grote films.
    for wat, meervoud in (("kaart", "kaarten"), ("film", "films")):
        b = [x[wat]["w"] for x in k]
        if max(b) - min(b) > SPEL:
            fout.append(f"niet alle {meervoud} even breed: "
                        + ", ".join(f"#{x['id']} {x[wat]['w']:.0f} px" for x in k))
    # Evenveel wit boven de kop. Gevonden 23-12-2026 (ronde 4): Quarto zet op
    # een smal scherm margin-top 1rem op de eerste h2 van de eerste sectie
    # (#quarto-content section:first-of-type h2:first-of-type), en dat won van
    # de kaartregel; alleen de eerste kaart had 17 px wit extra.
    wit = [x["kop"]["b"] - x["kaart"]["b"] for x in k]
    if max(wit) - min(wit) > SPEL:
        fout.append("niet elke kaart heeft evenveel wit boven de kop: "
                    + ", ".join(f"#{x['id']} {w:.0f} px" for x, w in zip(k, wit)))
    o = d["omhulling"]
    if o and abs(onder(o) - max(onder(x["kaart"]) for x in k)) > SPEL:
        fout.append(f"de omhulling loopt {onder(o) - max(onder(x['kaart']) for x in k):.0f} px "
                    f"door onder de laatste kaart (een gat)")

    g, m, s = k
    if breed in TWEE_KOLOMMEN:
        if abs(g["kaart"]["b"] - m["kaart"]["b"]) > SPEL or not m["kaart"]["l"] > rechts(g["kaart"]) - SPEL:
            fout.append("het gewone filmpje en het gemiddelde staan niet naast elkaar")
        for wat, naam in (("kop", "koppen"), ("film", "films"), ("tekst", "teksten")):
            if abs(g[wat]["b"] - m[wat]["b"]) > SPEL:
                fout.append(f"de {naam} in de eerste rij beginnen niet op één hoogte "
                            f"({g[wat]['b']:.0f} en {m[wat]['b']:.0f})")
        if not s["kaart"]["b"] >= max(onder(g["kaart"]), onder(m["kaart"])) - SPEL:
            fout.append("#sd-nerd staat niet onder de eerste rij")
        if abs(s["kaart"]["l"] - g["kaart"]["l"]) > SPEL or abs(rechts(s["kaart"]) - rechts(g["kaart"])) > SPEL:
            fout.append(f"#sd-nerd staat niet links in zijn eigen vak (l{s['kaart']['l']:.0f}, "
                        f"{s['kaart']['w']:.0f} px breed): uitgerekt of verschoven, het lege vak klopt niet")
        tussen_kolom = m["kaart"]["l"] - rechts(g["kaart"])
        tussen_rij = s["kaart"]["b"] - max(onder(g["kaart"]), onder(m["kaart"]))
        if abs(tussen_kolom - tussen_rij) > SPEL:
            fout.append(f"tussen de rijen {tussen_rij:.0f} px wit, tussen de kolommen {tussen_kolom:.0f}")
    else:
        if len({round(x["kaart"]["l"]) for x in k}) != 1:
            fout.append("niet één kolom: de kaarten staan niet recht onder elkaar: "
                        + ", ".join(f"#{x['id']} l{x['kaart']['l']:.0f}" for x in k))
        if not (g["kaart"]["b"] < m["kaart"]["b"] < s["kaart"]["b"]):
            fout.append("de kaarten staan niet in volgorde onder elkaar")
        else:
            gaten = [m["kaart"]["b"] - onder(g["kaart"]), s["kaart"]["b"] - onder(m["kaart"])]
            if abs(gaten[0] - gaten[1]) > SPEL:
                fout.append(f"ongelijk wit tussen de kaarten: {gaten[0]:.0f} en {gaten[1]:.0f} px")

    # De vierde kaart, die er nu nog niet is: valt hij vanzelf goed?
    v4 = d.get("met_vierde") or []
    if [x["id"] for x in v4] != ANKERS + [VIERDE]:
        fout.append(f"de vierde proefkaart kwam niet in de bladzij ({[x['id'] for x in v4]})")
        return fout
    s4, v = v4[2], v4[3]
    if abs(v["kaart"]["w"] - s4["kaart"]["w"]) > SPEL:
        fout.append(f"een vierde kaart wordt {v['kaart']['w']:.0f} px breed, de andere "
                    f"{s4['kaart']['w']:.0f}")
    if breed in TWEE_KOLOMMEN:
        if abs(v["kaart"]["b"] - s4["kaart"]["b"]) > SPEL or abs(v["kaart"]["l"] - m["kaart"]["l"]) > SPEL:
            fout.append(f"een vierde kaart valt niet in het lege vak rechts naast #sd-nerd "
                        f"(hij staat op l{v['kaart']['l']:.0f} b{v['kaart']['b']:.0f}, "
                        f"het vak op l{m['kaart']['l']:.0f} b{s4['kaart']['b']:.0f})")
        elif v["film"] and s4["film"] and abs(v["film"]["b"] - s4["film"]["b"]) > SPEL:
            fout.append(f"de film van een vierde kaart staat niet op de hoogte van die ernaast "
                        f"({v['film']['b']:.0f} en {s4['film']['b']:.0f})")
    else:
        if abs(v["kaart"]["l"] - s4["kaart"]["l"]) > SPEL or not v["kaart"]["b"] > onder(s4["kaart"]) - SPEL:
            fout.append("een vierde kaart komt niet onder de derde")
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
    breedtes = TWEE_KOLOMMEN + EEN_KOLOM
    gezakt = 0
    try:
        alles = meet(basis, wortel, breedtes)
    finally:
        p = os.path.join(wortel, OMHULSEL)
        if os.path.exists(p):
            os.remove(p)
        srv.shutdown()
    if alles is None:
        print(f"\nKON NIET KIJKEN: geen enkele breedte gemeten (van de {len(breedtes)})")
        return 3
    blind = [b for b in breedtes if b not in alles]
    for breed in breedtes:
        if breed not in alles:
            print(f"  GEEN MAAT op {breed} px")
            continue
        d = alles[breed]
        fout = toets(breed, d)
        vorm = "twee kolommen" if breed in TWEE_KOLOMMEN else "één kolom"
        maat = " · ".join(f"#{x['id']} film {x['film']['w']:.0f}x{x['film']['h']:.0f}"
                          for x in d["kaarten"] if x.get("film"))
        if fout:
            gezakt += 1
            print(f"  ZAKT  {breed} px ({vorm}): " + "; ".join(fout))
        else:
            print(f"  ok    {breed} px ({vorm}): {maat}; een vierde kaart valt goed")
    gemeten = len(breedtes) - len(blind)
    print(f"\n{gemeten} van de {len(breedtes)} breedtes gemeten, {gezakt} gezakt"
          + (f" — niet gemeten: {', '.join(map(str, blind))} px" if blind else ""))
    if gezakt:
        return 1
    return 3 if blind else 0


if __name__ == "__main__":
    sys.exit(main())
