#!/usr/bin/env python3
"""meet_404.py — de knop op de foutbladzij, vóór en na (spoor site_knop, tweede ronde).

    python3 _proefdruk_knop/meet_404.py voor [--css-van 92945991]   # vóór de wijziging
    python3 _proefdruk_knop/meet_404.py na                          # na de bouw
    python3 _proefdruk_knop/meet_404.py verslag                     # alleen contrast_404.txt opnieuw

Anders dan bij meet_knop.py verandert hier ook de bladzij zelf (de knop wisselt
van klasse), dus "voor" en "na" zijn twee runs op twee bouwsels: "voor" draai je
op de gebouwde _site/ van vóór de wijziging, met styles.css van --css-van; "na"
draai je na de bouw, met de gebouwde styles.css (die moet gelijk zijn aan die
van de repo). Elke run laat knop_404.mjs de knop uitlezen en afdrukken, en
schrijft daarna contrast_404.txt uit wat er aan metingen ligt.

Het contrast rekent toestand() uit meet_knop.py, met lum() en ratio() uit
_wcag.py: dezelfde rekenregel als voor de steunknop. Daarnaast per toestand:
geeft de browser de 404-knop dezelfde letter, vulling, rand en ring als de knop
op steun.html?

Afloop: 0 gemeten en alles in "na" haalt AA en is gelijk aan de steunknop,
1 gemeten maar iets niet, 3 kon niet meten.
"""
from __future__ import annotations

import argparse
import json
import os
import runpy
import subprocess
import sys
import tempfile
import filecmp

HIER = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(HIER)
toestand = runpy.run_path(os.path.join(HIER, "meet_knop.py"))["toestand"]
EIS = {"tekst": 4.5, "rand": 3.0, "ring": 3.0}
VELDEN = ("kleur", "vulling", "rand", "randdikte", "ringstijl", "ring", "ringdikte", "ringafstand", "hoek", "letter", "gewicht", "binnenruimte")


def meet(stand: str, wortel: str, css_van: str) -> int:
    if not os.path.isfile(os.path.join(wortel, "404.html")):
        print(f"KON NIET METEN: geen 404.html in {wortel}")
        return 3
    if stand == "na":
        if not filecmp.cmp(os.path.join(REPO, "styles.css"), os.path.join(wortel, "styles.css"), shallow=False):
            print("KON NIET METEN: de gebouwde styles.css is niet die van de repo; bouw opnieuw")
            return 3
        css, weg = os.path.join(wortel, "styles.css"), None
    else:
        with tempfile.NamedTemporaryFile("w", suffix=".css", delete=False) as f:
            f.write(subprocess.run(["git", "-C", REPO, "show", f"{css_van}:styles.css"],
                                   capture_output=True, text=True, check=True).stdout)
            css = weg = f.name
    try:
        r = subprocess.run(["node", os.path.join(HIER, "knop_404.mjs"), wortel, css, HIER, stand],
                           capture_output=True, text=True, timeout=600)
    finally:
        if weg:
            os.remove(weg)
    print(r.stdout, end="")
    if r.returncode != 0:
        print(f"KON NIET METEN: knop_404.mjs gaf afloop {r.returncode}\n{r.stderr[-800:]}")
        return 3
    return 0


def verslag(css_van: str) -> int:
    regels, zakt, anders_totaal = [], 0, 0
    data = {}
    for stand in ("voor", "na"):
        p = os.path.join(HIER, f"metingen_404_{stand}.json")
        if os.path.isfile(p):
            data[stand] = json.load(open(p, encoding="utf-8"))
    if not data:
        print("KON NIET METEN: nog geen metingen_404_*.json")
        return 3
    regels.append("Gemeten met knop_404.mjs (Chrome, DevTools-protocol). voor = de gebouwde 404.html van vóór de "
                  f"wijziging met styles.css van {css_van}; na = de nieuwe bouw.")
    regels.append("AA-eis: tekst 4,5:1, rand en focusring 3:1. Rand = de omtrek die de knop als knop laat zien.")
    regels.append("")
    regels.append(f"{'bladzij':11s} {'px':>5s} {'stand':5s} {'toestand':10s} {'tekst':>8s} {'rand':>8s} {'ring':>8s}  maat (b x h)     klasse")
    for stand, d in data.items():
        for m in d["metingen"]:
            if "fout" in m:
                regels.append(f"{m['bladzij']:11s} {m['breed']:5d} {stand:5s} FOUT: {m['fout']}")
                zakt += 1
                continue
            for naam in ("rust", "aanwijzen", "focus"):
                t = m[naam]
                c = toestand(t)
                cel = []
                for soort in ("tekst", "rand", "ring"):
                    if soort in c:
                        w = c[soort][0]
                        teken = "" if w >= EIS[soort] else " !"
                        if teken and stand == "na":
                            zakt += 1
                        cel.append(f"{w:6.2f}{teken:2s}")
                    else:
                        cel.append(f"{'-':>8s}")
                regels.append(f"{m['bladzij']:11s} {m['breed']:5d} {stand:5s} {naam:10s} {cel[0]:>8s} {cel[1]:>8s} {cel[2]:>8s}  "
                              f"{t['breed']:6.2f} x {t['hoog']:5.2f}  {t['klasse']}")
    regels.append("")
    regels.append("De 404-knop per toestand, zoals de browser hem gaf (1300 px):")
    for stand, d in data.items():
        for m in d["metingen"]:
            if m.get("bladzij") == "404.html" and m["breed"] == 1300 and "fout" not in m:
                for naam in ("rust", "aanwijzen", "focus"):
                    c = toestand(m[naam])
                    regels.append(f"  {stand:4s} {naam:9s} " + "; ".join(f"{k}: {v[1]} = {v[0]:.2f}:1" for k, v in c.items()))
    regels.append("")
    regels.append("Zelfde vorm als de knop op steun.html (zelfde run, zelfde breedte)? Per toestand: "
                  + ", ".join(VELDEN) + ".")
    for stand, d in data.items():
        steun = {m["breed"]: m for m in d["metingen"] if m.get("bladzij") == "steun.html" and "fout" not in m}
        for m in d["metingen"]:
            if m.get("bladzij") != "404.html" or "fout" in m or m["breed"] not in steun:
                continue
            s = steun[m["breed"]]
            anders = [f"{n}.{v}: {m[n][v]} tegen {s[n][v]}" for n in ("rust", "aanwijzen", "focus") for v in VELDEN
                      if m[n][v] != s[n][v] and not (n == "rust" and v.startswith("ring"))]
            if stand == "na":
                anders_totaal += len(anders)
            regels.append(f"  {stand:5s} {m['breed']:5d} " + ("gelijk" if not anders else f"{len(anders)} anders, bv. {anders[0]}"))
    regels.append("")
    regels.append("Voettekst rechts (.nav-footer-right), zoals de browser hem toont:")
    for stand, d in data.items():
        for m in d["metingen"]:
            if m.get("bladzij") == "404.html" and m["breed"] == 1300 and "fout" not in m:
                regels.append(f"  {stand:4s} {m['rust']['voet']!r}")
    regels.append("")
    if "na" not in data:
        regels.append("Nog geen meting 'na'.")
    elif zakt or anders_totaal:
        regels.append(f"In 'na': {zakt} toestand(en) halen AA niet, {anders_totaal} verschil(len) met de steunknop.")
    else:
        regels.append("In 'na' haalt elke toestand AA, en de 404-knop is in elke toestand gelijk aan de steunknop.")
    tekst = "\n".join(regels)
    print(tekst)
    with open(os.path.join(HIER, "contrast_404.txt"), "w", encoding="utf-8") as f:
        f.write(tekst + "\n")
    if "na" not in data:
        return 0
    return 1 if (zakt or anders_totaal) else 0


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("stand", choices=("voor", "na", "verslag"))
    ap.add_argument("--css-van", default="92945991", help="commit waarop styles.css van 'voor' staat")
    ap.add_argument("--wortel", default=os.path.join(REPO, "_site"))
    a = ap.parse_args()
    if a.stand != "verslag":
        r = meet(a.stand, a.wortel, a.css_van)
        if r:
            return r
    return verslag(a.css_van)


if __name__ == "__main__":
    sys.exit(main())
