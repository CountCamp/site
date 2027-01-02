#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""afdruk.py — een html-bestand als png, precies zo groot als gevraagd.

    python3 _tools/deelplaatje/afdruk.py <in.html> <uit.png> [--breed 1200] [--hoog 630]

Chrome zonder scherm, schaal 1, zonder internet (--host-resolver-rules, zoals
_tools/kiek.py): alles wat op het plaatje staat, moet in de html zelf zitten.
De letters zijn die van de site (Georgia, Helvetica Neue); die staan op elke Mac,
en Chrome zonder internet kan er geen andere ophalen.

HET VENSTER IS LAGER DAN GEVRAAGD (gemeten). Vraag je
Chrome zonder scherm een afdruk van 1200 × 630, dan krijg je een png van
1200 × 630, maar de onderste 30 rijen zijn niet de onderkant van de bladzij: het
zijn de BOVENSTE 30 rijen nog een keer. Gemeten met gekleurde strepen op y = 0,
10, 600, 610 en 620: in de afdruk stonden op 600 en 610 de strepen van 0 en 10.
Bij een plaatje dat bovenin alleen papier heeft zie je dat niet, en dan ontbreekt
stil de onderrand van de figuur. Daarom drukt dit script af in een venster dat
RAND px hoger is, en knipt het de png daarna op de gevraagde hoogte af (zonder
pakket: een png-regel verwijst alleen naar de regel erboven, dus de bovenste
regels blijven geldig zoals ze zijn).

Afloop: 0 gemaakt, 1 Chrome maakte geen afdruk of de maat klopt niet, 3 kon
niet kijken (geen Chrome, geen invoer).
"""
from __future__ import annotations

import argparse
import os
import struct
import subprocess
import sys
import tempfile
import zlib

CHROME = os.environ.get("CHROME", "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome")
RAND = 120                       # zoveel px hoger venster; gemeten tekort: 30
_KANALEN = {0: 1, 2: 3, 3: 1, 4: 2, 6: 4}   # kleurtype -> bytes per pixel (bij 8 bits)


def _brokken(data: bytes):
    i = 8
    while i < len(data):
        n, soort = struct.unpack(">I4s", data[i:i + 8])
        yield soort, data[i + 8:i + 8 + n]
        i += 12 + n


def _brok(soort: bytes, inhoud: bytes) -> bytes:
    return (struct.pack(">I", len(inhoud)) + soort + inhoud
            + struct.pack(">I", zlib.crc32(soort + inhoud) & 0xffffffff))


def knip_png(pad: str, hoog: int) -> None:
    """Houd de bovenste `hoog` rijen van een png (8 bits, niet geïnterlinieerd)."""
    with open(pad, "rb") as f:
        data = f.read()
    if data[:8] != b"\x89PNG\r\n\x1a\n":
        raise ValueError(f"{pad} is geen png")
    brokken = list(_brokken(data))
    breed, oud_hoog, diepte, kleur, _c, _f, interlinie = struct.unpack(">IIBBBBB", brokken[0][1])
    if diepte != 8 or interlinie != 0 or kleur not in _KANALEN:
        raise ValueError(f"{pad}: onverwachte png (diepte {diepte}, kleurtype {kleur}, interlinie {interlinie})")
    if hoog > oud_hoog:
        raise ValueError(f"{pad} is {oud_hoog} hoog, kan niet naar {hoog} knippen")
    rij = 1 + breed * _KANALEN[kleur]              # filterbyte + pixels
    ruw = zlib.decompress(b"".join(inh for s, inh in brokken if s == b"IDAT"))
    ihdr = struct.pack(">IIBBBBB", breed, hoog, diepte, kleur, _c, _f, interlinie)
    uit = [b"\x89PNG\r\n\x1a\n", _brok(b"IHDR", ihdr)]
    for soort, inhoud in brokken[1:]:
        if soort == b"IDAT":
            if uit[-1] is not None:
                uit.append(_brok(b"IDAT", zlib.compress(ruw[:hoog * rij], 9)))
                uit.append(None)               # één IDAT is genoeg
        elif soort != b"IEND":
            uit.append(_brok(soort, inhoud))
    uit = [u for u in uit if u is not None] + [_brok(b"IEND", b"")]
    with open(pad, "wb") as f:
        f.write(b"".join(uit))


def png_maat(pad: str) -> tuple[int, int]:
    with open(pad, "rb") as f:
        kop = f.read(24)
    if kop[:8] != b"\x89PNG\r\n\x1a\n":
        raise ValueError(f"{pad} is geen png")
    return struct.unpack(">II", kop[16:24])


def main() -> int:
    ap = argparse.ArgumentParser(description="html -> png via Chrome zonder scherm")
    ap.add_argument("invoer")
    ap.add_argument("uit")
    ap.add_argument("--breed", type=int, default=1200)
    ap.add_argument("--hoog", type=int, default=630)
    a = ap.parse_args()
    if not os.path.isfile(CHROME):
        print(f"KON NIET KIJKEN: Chrome staat niet op {CHROME} (zet CHROME=<pad>)")
        return 3
    invoer = os.path.abspath(a.invoer)
    if not os.path.isfile(invoer):
        print(f"KON NIET KIJKEN: {a.invoer} bestaat niet")
        return 3
    uit = os.path.abspath(a.uit)
    if os.path.exists(uit):
        os.remove(uit)       # een oude afdruk telt anders als gelukt
    with tempfile.TemporaryDirectory(prefix="deelplaatje_") as profiel:
        r = subprocess.run(
            [CHROME, "--headless=new", "--disable-gpu", "--no-sandbox", "--no-first-run",
             f"--user-data-dir={profiel}", "--hide-scrollbars", "--force-device-scale-factor=1",
             "--host-resolver-rules=MAP * ~NOTFOUND", "--virtual-time-budget=2000",
             f"--window-size={a.breed},{a.hoog + RAND}", f"--screenshot={uit}", "file://" + invoer],
            capture_output=True, text=True, timeout=120)
    if not os.path.isfile(uit):
        print(f"GEEN AFDRUK: {(r.stderr or '')[-400:]}")
        return 1
    knip_png(uit, a.hoog)
    maat = png_maat(uit)
    if maat != (a.breed, a.hoog):
        print(f"VERKEERDE MAAT: {maat[0]}×{maat[1]}, gevraagd {a.breed}×{a.hoog}")
        return 1
    print(f"afdruk: {os.path.relpath(uit)} {maat[0]}×{maat[1]} px, {os.path.getsize(uit)} bytes")
    return 0


if __name__ == "__main__":
    sys.exit(main())
