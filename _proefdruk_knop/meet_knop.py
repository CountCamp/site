#!/usr/bin/env python3
"""meet_knop.py — contrast en maat van de steunknop, vóór en na spoor site_knop.

    python3 _proefdruk_knop/meet_knop.py [--voor 7a808671] [--wortel _site]

Laat knop.mjs (hiernaast) de knop in Chrome uitlezen op steun.html,
en/support.html, manuscript/index.html en en/book/index.html, en als maatstaf
de knop onder hoofdstuk 4 (manuscript/h4.html), op 390 en 1300
px, in rust, onder de muis en met toetsenbordfocus; in de stand "voor" met
styles.css zoals hij op <voor> stond, in de stand "na" met de gebouwde. Rekent
daarna het contrast uit met lum() en ratio() uit _wcag.py, met de kleuren die
de browser teruggaf: een rand met alfa wordt eerst over de achtergrond gelegd,
zoals hij op het scherm komt.

Wat WCAG AA vraagt: tekst 4,5:1 (1.4.3); de rand van een bedieningselement en
een focusring 3:1 tegen wat ernaast ligt (1.4.11).

Afloop: 0 gemeten en alles haalt AA, 1 gemeten maar iets haalt AA niet,
3 kon niet meten (_site ontbreekt, gebouwde styles.css wijkt af, Chrome of
node faalde).
"""
from __future__ import annotations

import argparse
import contextlib
import filecmp
import io
import json
import os
import re
import runpy
import subprocess
import sys
import tempfile

HIER = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(HIER)

# _wcag.py rekent bij het laden ook zijn eigen callout-metingen uit en drukt die af;
# die horen hier niet, dus de uitvoer van het laden gaat weg en alleen lum/ratio blijven.
with contextlib.redirect_stdout(io.StringIO()):
    _w = runpy.run_path(os.path.join(REPO, "_wcag.py"))
ratio = _w["ratio"]


def kleur(s: str) -> tuple[float, float, float, float]:
    m = re.fullmatch(r"rgba?\(([^)]*)\)", s.strip())
    if not m:
        raise ValueError(f"onbekende kleur: {s}")
    d = [float(x) for x in re.split(r"[,\s/]+", m.group(1).strip()) if x]
    return (d[0], d[1], d[2], d[3] if len(d) > 3 else 1.0)


def over(voor: str, achter: str) -> tuple[float, float, float]:
    """`voor` over `achter` gelegd, zoals het scherm hem toont (alfa mengen)."""
    r, g, b, a = kleur(voor)
    R, G, B, _ = kleur(achter)
    return (a * r + (1 - a) * R, a * g + (1 - a) * G, a * b + (1 - a) * B)


def hexa(c) -> str:
    return "#" + "".join(f"{round(v):02x}" for v in c[:3])


def toestand(t: dict) -> dict:
    """Contrast van één toestand van de knop. De rand: is er een zichtbare rand,
    dan die tegen het papier; anders is de rand van het vlak de vulling zelf."""
    papier = kleur(t["achter"])[:3]
    vlak = over(t["vulling"], t["achter"])
    uit = {"tekst": (ratio(over(t["kleur"], hexa_rgb(vlak)), vlak), f"{hexa(over(t['kleur'], hexa_rgb(vlak)))} op {hexa(vlak)}")}
    if float(t["randdikte"].rstrip("px")) > 0 and kleur(t["rand"])[3] > 0:
        r = over(t["rand"], t["achter"])
        uit["rand"] = (ratio(r, papier), f"rand {hexa(r)} ({t['rand']}) op {hexa(papier)}")
    else:
        uit["rand"] = (ratio(vlak, papier), f"geen rand: vlak {hexa(vlak)} op {hexa(papier)}")
    if t["ringstijl"] not in ("none", "") and float(t["ringdikte"].rstrip("px")) > 0:
        ring = over(t["ring"], t["achter"])
        uit["ring"] = (ratio(ring, papier), f"ring {t['ringdikte']} {t['ringstijl']} {hexa(ring)} op {hexa(papier)}")
    return uit


def hexa_rgb(c) -> str:
    return f"rgb({c[0]}, {c[1]}, {c[2]})"


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--voor", default="7a808671", help="commit waarop de oude styles.css staat")
    ap.add_argument("--wortel", default=os.path.join(REPO, "_site"))
    a = ap.parse_args()

    if not os.path.isfile(os.path.join(a.wortel, "steun.html")):
        print(f"KON NIET METEN: geen gebouwde site in {a.wortel} (eerst _tools/publiceer_en.sh)")
        return 3
    if not filecmp.cmp(os.path.join(REPO, "styles.css"), os.path.join(a.wortel, "styles.css"), shallow=False):
        print("KON NIET METEN: de gebouwde styles.css is niet die van de repo; bouw opnieuw")
        return 3
    with tempfile.NamedTemporaryFile("w", suffix=".css", delete=False) as f:
        f.write(subprocess.run(["git", "-C", REPO, "show", f"{a.voor}:styles.css"],
                               capture_output=True, text=True, check=True).stdout)
        oud = f.name
    try:
        r = subprocess.run(["node", os.path.join(HIER, "knop.mjs"), a.wortel, oud, HIER],
                           capture_output=True, text=True, timeout=600)
    finally:
        os.remove(oud)
    print(r.stdout, end="")
    if r.returncode != 0:
        print(f"KON NIET METEN: knop.mjs gaf afloop {r.returncode}\n{r.stderr[-800:]}")
        return 3

    data = json.load(open(os.path.join(HIER, "metingen.json"), encoding="utf-8"))
    eis = {"tekst": 4.5, "rand": 3.0, "ring": 3.0}
    regels, zakt = [], 0
    regels.append(f"Gemeten met knop.mjs (Chrome, DevTools-protocol) op {a.wortel}; voor = styles.css op {a.voor}, na = de gebouwde.")
    regels.append("AA-eis: tekst 4,5:1, rand en focusring 3:1. Rand = de omtrek die de knop als knop laat zien.")
    regels.append("")
    regels.append(f"{'bladzij':24s} {'px':>5s} {'stand':5s} {'toestand':10s} {'tekst':>8s} {'rand':>8s} {'ring':>8s}  maat (b x h)  binnenruimte    achtergrond van")
    for m in data["metingen"]:
        if "fout" in m:
            regels.append(f"{m['bladzij']:24s} {m['breed']:5d} {m['stand']:5s} FOUT: {m['fout']}")
            zakt += 1
            continue
        for naam in ("rust", "aanwijzen", "focus"):
            t = m[naam]
            c = toestand(t)
            cel = []
            for soort in ("tekst", "rand", "ring"):
                if soort in c:
                    waarde = c[soort][0]
                    teken = "" if waarde >= eis[soort] else " !"
                    if teken and m["stand"] == "na":
                        zakt += 1
                    cel.append(f"{waarde:6.2f}{teken:2s}")
                else:
                    cel.append(f"{'-':>8s}")
            regels.append(f"{m['bladzij']:24s} {m['breed']:5d} {m['stand']:5s} {naam:10s} {cel[0]:>8s} {cel[1]:>8s} {cel[2]:>8s}  "
                          f"{t['breed']:6.2f} x {t['hoog']:5.2f}  {t['binnenruimte']:15s} {t['achter_van']}")
    regels.append("")
    regels.append("Kleuren per toestand op steun.html, 1300 px (zoals de browser ze gaf):")
    for m in data["metingen"]:
        if m.get("bladzij") == "steun.html" and m["breed"] == 1300:
            for naam in ("rust", "aanwijzen", "focus"):
                c = toestand(m[naam])
                regels.append(f"  {m['stand']:4s} {naam:9s} " + "; ".join(f"{k}: {v[1]} = {v[0]:.2f}:1" for k, v in c.items()))
    regels.append("")
    regels.append("Maat van de knop, voor tegen na (zelfde bladzij en breedte):")
    paren = {}
    for m in data["metingen"]:
        if "fout" not in m:
            paren.setdefault((m["bladzij"], m["breed"]), {})[m["stand"]] = m["rust"]
    for (bl, br), p in paren.items():
        if "voor" in p and "na" in p:
            v, n = p["voor"], p["na"]
            noot = ""
            if v.get("noot") and n.get("noot"):
                naast_v = abs(v["noot"]["y"] - v["y"]) < v["hoog"]
                naast_n = abs(n["noot"]["y"] - n["y"]) < n["hoog"]
                noot = f"; noot {'naast' if naast_v else 'onder'} -> {'naast' if naast_n else 'onder'} de knop"
            regels.append(f"  {bl:24s} {br:5d}: {v['breed']:.2f} x {v['hoog']:.2f} -> {n['breed']:.2f} x {n['hoog']:.2f}{noot}")
    regels.append("")
    regels.append("Zelfde kleuren als de knop onder hoofdstuk 4 (manuscript/h4.html)? Per toestand: letter, vulling, rand, ring.")
    velden = ("kleur", "vulling", "rand", "ringstijl", "ring", "ringdikte", "ringafstand")
    maat = {(m["breed"], m["stand"]): m for m in data["metingen"] if m.get("bladzij") == "manuscript/h4.html" and "fout" not in m}
    for m in data["metingen"]:
        if "fout" in m or m["bladzij"] == "manuscript/h4.html" or (m["breed"], m["stand"]) not in maat:
            continue
        h4 = maat[(m["breed"], m["stand"])]
        anders = [f"{n}.{v}: {m[n][v]} tegen {h4[n][v]}" for n in ("rust", "aanwijzen", "focus") for v in velden
                  if m[n][v] != h4[n][v] and not (n == "rust" and v.startswith("ring"))]
        regels.append(f"  {m['bladzij']:24s} {m['breed']:5d} {m['stand']:5s} "
                      + ("gelijk" if not anders else f"{len(anders)} anders, bv. {anders[0]}"))
    regels.append("")
    regels.append(f"{zakt} toestand(en) in de stand 'na' halen AA niet." if zakt else "Alle toestanden in de stand 'na' halen AA.")
    tekst = "\n".join(regels)
    print(tekst)
    with open(os.path.join(HIER, "contrast.txt"), "w", encoding="utf-8") as f:
        f.write(tekst + "\n")
    return 1 if zakt else 0


if __name__ == "__main__":
    sys.exit(main())
