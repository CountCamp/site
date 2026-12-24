#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""filmpjes_openbaar.py — kan een bezoeker elk filmpje op videos/index.qmd zien?

    python3 _tools/filmpjes_openbaar.py [--bladzij videos/index.qmd]

Draai dit vóór `naar_buiten.sh --productie` zodra er op de videobladzij iets
veranderd is. Het draait NIET vanzelf mee: het moet het internet op, en een bouw
(hier, of in de Action) hoort niet te zakken omdat YouTube even niet antwoordt.

WAAROM (23-12-2026, spoor videopagina). De bouw ziet alleen of er een ID van 11
tekens staat (_tools/filmpje.lua, _tools/invulwacht.py). Of dat filmpje ook
openbaar is, ziet hij niet: een privéfilmpje geeft gewoon een speler, met daarin
"Private video" voor elke bezoeker. Behalve voor de eigenaar: wie als Ben bij
YouTube is ingelogd, ziet het filmpje gewoon spelen, ook op de proefdruk. Zo zag
het eruit op 23-12 om 17:52: film 1 (nSD9gW-BG0M) was privé, de twee andere
openbaar.

WAT HET DOET. Voor elk {{< filmpje <ID> titel="..." >}} op de bladzij vraagt het
YouTube's oEmbed (https://www.youtube.com/oembed?url=...&format=json, de
openbare vraag "mag ik dit filmpje insluiten?"):
  200   openbaar of niet-vermeld, en insluiten mag. Het noemt de titel die
        YouTube geeft naast de kop op de bladzij, zodat je ziet dat het goede
        filmpje onder de goede kop staat. Zegt de ene "voor wiskundenerdjes" en
        de andere niet, dan zakt het: dan staan er waarschijnlijk twee verwisseld.
  anders  niet te zien. Dan leest het de watch-pagina voor de reden die YouTube
        zelf geeft ("Private video", "Video unavailable", ...).
Een merk (YT_...) is een filmpje dat nog niet geüpload is: ook niet te zien.
Een zelf gehoste film (een gewone <video> met een mp4 op de site zelf, zoals
#sd-gezellig en #sd-nerd sinds 24-12-2026) staat niet bij YouTube. Die noemt het, en kijkt er
niet naar: of het mp4 er staat, toetst _tools/tests/filmpje_test.sh (zaak H), en
of het live is, zie je met curl -sI op het adres van het mp4.

WAT DIT NIET DEKT. Of het filmpje in de speler ook echt afspeelt (een
leeftijdsgrens, een land waar het geblokkeerd is), en of de titel bij YouTube de
inhoud dekt. Het vergelijkt alleen het label "voor wiskundenerdjes".

Afloopcode: 0 elk filmpje te zien · 1 minstens één niet (of een merk, of een
label dat niet klopt) · 3 kon niet kijken (geen bladzij, geen filmpjes, of geen
antwoord van YouTube). Een 3 is nooit "goed".
"""
from __future__ import annotations

import argparse
import json
import os
import re
import socket
import sys
import urllib.error
import urllib.parse
import urllib.request
from datetime import datetime

sys.dont_write_bytecode = True
HIER = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(HIER)
SHORTCODE = re.compile(r'^\{\{< filmpje (\S+) titel="([^"]*)" >\}\}', re.M)
KOP = re.compile(r"^## (.*?)\s*(?:\{#([\w-]+)\})?\s*$", re.M)
# Een zelf gehoste film: <source src="..."> in een <video>, buiten de commentaarregels.
ZELF = re.compile(r'^(?!#).*<video[\s>].*?<source src="([^"]+)"', re.M)
NERD = "wiskundenerdjes"


def vraag(url: str) -> tuple[int, str]:
    """(HTTP-code, tekst). Code 0: geen antwoord (netwerk)."""
    req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0", "Accept-Language": "en"})
    try:
        with urllib.request.urlopen(req, timeout=20) as r:
            return r.status, r.read().decode("utf-8", "replace")
    except urllib.error.HTTPError as e:
        return e.code, ""
    except (urllib.error.URLError, socket.timeout, OSError) as e:
        return 0, str(e)


def reden(vid: str) -> str:
    code, tekst = vraag("https://www.youtube.com/watch?v=" + vid)
    m = re.search(r'"playabilityStatus":\{"status":"([A-Z_]+)"(?:,"reason":"([^"]*)")?', tekst)
    if not m:
        return f"watch-pagina HTTP {code}, geen playabilityStatus gevonden"
    return m.group(1) + (f' "{m.group(2)}"' if m.group(2) else "")


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    ap.add_argument("--bladzij", default=os.path.join(REPO, "videos", "index.qmd"))
    a = ap.parse_args()

    tijd = datetime.now().astimezone().strftime("%Y-%m-%d %H:%M %z")
    machine = socket.gethostname().split(".")[0]
    try:
        bron = open(a.bladzij, encoding="utf-8").read()
    except OSError as e:
        print(f"filmpjes_openbaar: KON NIET KIJKEN -- {a.bladzij}: {e}")
        return 3
    films = []
    for m in SHORTCODE.finditer(bron):
        koppen = list(KOP.finditer(bron, 0, m.start()))
        kop = koppen[-1] if koppen else None
        films.append((m.group(1), kop.group(1) if kop else "(geen kop)",
                      kop.group(2) if kop and kop.group(2) else "?"))
    zelf = []
    for m in ZELF.finditer(bron):
        koppen = list(KOP.finditer(bron, 0, m.start()))
        kop = koppen[-1] if koppen else None
        zelf.append((m.group(1), kop.group(2) if kop and kop.group(2) else "?"))
    if not films:
        print(f"filmpjes_openbaar: KON NIET KIJKEN -- geen enkel filmpje in {a.bladzij}")
        return 3

    te_zien = niet = blind = 0
    for vid, kop, anker in films:
        print(f"#{anker}  {vid}")
        print(f"  kop op de bladzij : {kop}")
        if vid.startswith("YT_"):
            print("  NIET TE ZIEN      nog niet geüpload (merk in plaats van ID)")
            niet += 1
            continue
        url = ("https://www.youtube.com/oembed?format=json&url="
               + urllib.parse.quote("https://www.youtube.com/watch?v=" + vid, safe=""))
        code, tekst = vraag(url)
        if code == 0:
            print(f"  KON NIET KIJKEN   geen antwoord van YouTube: {tekst}")
            blind += 1
            continue
        if code != 200:
            print(f"  NIET TE ZIEN      oEmbed HTTP {code}; YouTube zegt: {reden(vid)}")
            niet += 1
            continue
        try:
            yt = json.loads(tekst).get("title", "")
        except ValueError:
            print("  KON NIET KIJKEN   oEmbed gaf 200 maar geen leesbare JSON")
            blind += 1
            continue
        print(f"  titel bij YouTube : {yt}")
        if (NERD in kop.lower()) != (NERD in yt.lower()):
            print(f'  LABEL KLOPT NIET  "{NERD}" staat in de ene titel en niet in de andere:'
                  " staat het goede filmpje onder deze kop?")
            niet += 1
            continue
        print("  te zien           openbaar of niet-vermeld, insluiten mag")
        te_zien += 1

    for src, anker in zelf:
        print(f"#{anker}  {src}")
        print("  NIET GEKEKEN      zelf gehost, niet bij YouTube (zie de kop van dit script)")

    print()
    print(f"gekeken: {len(films)} filmpjes op {os.path.relpath(a.bladzij, REPO)}, "
          f"{tijd}, op {machine}"
          + (f"; niet gekeken: {len(zelf)} zelf gehost" if zelf else ""))
    if blind:
        print(f"filmpjes_openbaar: KON NIET KIJKEN bij {blind} van {len(films)} "
              f"({te_zien} te zien, {niet} niet) -- dat is geen schone uitslag")
        return 3
    if niet:
        print(f"filmpjes_openbaar: {niet} van {len(films)} NIET te zien -- "
              "zo nog niet naar --productie")
        return 1
    print(f"filmpjes_openbaar: alle {len(films)} te zien")
    return 0


if __name__ == "__main__":
    sys.exit(main())
