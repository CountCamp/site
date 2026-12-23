#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""filmplaatjes.py — haal het voorplaatje van elk filmpje op de videobladzij één
keer op bij YouTube, en zet het in de repo (videos/plaatjes/<ID>.jpg).

    python3 _tools/filmplaatjes.py            # alleen wat nog ontbreekt
    python3 _tools/filmplaatjes.py --opnieuw  # alles opnieuw (nieuw voorplaatje bij YouTube)

WAAROM (23-12-2026, spoor videopagina, opdracht goatcounter). Op de bladzij
staat per filmpje een afspeelkaart (_tools/filmpje.lua): het voorplaatje met
een knop, en pas na een klik de speler van youtube-nocookie.com. Komt dat
plaatje van i.ytimg.com, dan vraagt de browser van elke bezoeker al bij het
openen iets aan Google, ook wie niets afspeelt. Uit de repo komt het van
countcamp.org zelf. De prijs: verandert het voorplaatje bij YouTube, of komt er
een filmpje bij, dan draai je dit opnieuw (filmpje_test.sh zaak H zakt zolang
er een plaatje ontbreekt).

HOE. De ID's komen uit videos/index.qmd ({{< filmpje <ID> ... >}}, alleen echte
ID's van 11 tekens, geen YT_-merken). Per ID: maxresdefault.jpg (1280x720),
en als YouTube die niet heeft sddefault.jpg. Daarna met sips (macOS) naar
768 px breed: de kaart is op een gewoon scherm hooguit 384 px breed, dus
768 is scherp op een retinascherm. Zonder sips blijft het origineel staan,
en dat zegt het script.

Afloop: 0 alles staat er, 1 minstens één plaatje kon niet gehaald worden.
"""
from __future__ import annotations

import argparse
import os
import re
import shutil
import subprocess
import sys
import urllib.error
import urllib.request

REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BLADZIJ = os.path.join(REPO, "videos", "index.qmd")
MAP = os.path.join(REPO, "videos", "plaatjes")
BREED = 768


def ids() -> list[str]:
    s = open(BLADZIJ, encoding="utf-8").read()
    return [m for m in re.findall(r"\{\{<\s*filmpje\s+(\S+)", s) if re.fullmatch(r"[A-Za-z0-9_-]{11}", m)]


def haal(i: str) -> tuple[bytes, str] | None:
    for soort in ("maxresdefault.jpg", "sddefault.jpg"):
        try:
            with urllib.request.urlopen(f"https://i.ytimg.com/vi/{i}/{soort}", timeout=30) as r:
                return r.read(), soort
        except urllib.error.HTTPError as e:
            if e.code != 404:
                raise
    return None


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--opnieuw", action="store_true")
    a = ap.parse_args()
    os.makedirs(MAP, exist_ok=True)
    lijst = ids()
    if not lijst:
        print(f"filmplaatjes: geen enkel ID gevonden in {BLADZIJ} -- niets gedaan, en dat is verdacht")
        return 1
    fout = 0
    sips = shutil.which("sips")
    for i in lijst:
        doel = os.path.join(MAP, f"{i}.jpg")
        if os.path.isfile(doel) and not a.opnieuw:
            print(f"  staat er al  {i}.jpg")
            continue
        try:
            r = haal(i)
        except Exception as e:  # noqa: BLE001 -- netwerk: zeg het, ga door met de rest
            print(f"  MISLUKT      {i}: {e}")
            fout += 1
            continue
        if r is None:
            print(f"  MISLUKT      {i}: YouTube heeft geen maxresdefault en geen sddefault")
            fout += 1
            continue
        data, soort = r
        with open(doel, "wb") as fh:
            fh.write(data)
        if sips:
            subprocess.run([sips, "--resampleWidth", str(BREED), doel], capture_output=True, check=True)
            print(f"  gehaald      {i}.jpg ({soort}, naar {BREED} px breed, {os.path.getsize(doel)} bytes)")
        else:
            print(f"  gehaald      {i}.jpg ({soort}, NIET verkleind: geen sips op deze machine)")
    print(f"filmplaatjes: {len(lijst)} filmpje(s) in videos/index.qmd, {fout} mislukt")
    return 1 if fout else 0


if __name__ == "__main__":
    sys.exit(main())
