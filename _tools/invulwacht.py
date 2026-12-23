#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""invulwacht.py — staat er op de gebouwde site nog iets dat gekozen moet worden?

Draait vanzelf. `_quarto.yml` noemt dit script onder `project: post-render`, dus
het loopt mee met elke `quarto render`. Los draaien kan ook:

    python3 _tools/invulwacht.py --echt  [--site _site]
    python3 _tools/invulwacht.py --spook [--site _site]

WAAROM (5-12-2026, spoor stoom_agenda). De agenda met online stoomcursussen
(agenda/index.qmd) moest er staan vóór Ben de prijs, het minimum aantal
deelnemers, het aanmeldformulier, de betaalroute, de route voor "houd me op de
hoogte" en de januaridatums had gekozen. Die waarden staan er daarom als een
merk dat iedereen ziet: PRIJS_NOG_KIEZEN, MINIMUM_NOG_KIEZEN, ... (in
agenda/lessen.yml, en bovenin agenda/index.qmd voor de hele bladzij). Zonder wachter kon de
bladzij met zo'n merk live gaan -- of erger: met een waarde die iemand alvast
had ingevuld om de proefdruk netjes te laten ogen.
Sinds 23-12-2026 (spoor videopagina) ook de filmpjes op videos/index.qmd: zolang
er een merk staat in plaats van een YouTube-ID, zet _tools/filmpje.lua er
YT_<FILM>_NOG_KIEZEN neer.

WAT HIJ DOET. Hij leest elk .html-, .json- en .xml-bestand in de uitvoermap (dus
ook search.json, waar Quarto de tekst van elke bladzij in zet, en de JSON-LD in
een <script>) en zoekt elk woord in hoofdletters dat eindigt op _NOG_KIEZEN.
Hij kijkt naar wat er GEBOUWD is en niet naar de bronnen: alleen daar is te zien
wat er echt de deur uit zou gaan. Een les met lesdatum "volgt" toont zijn tijden,
minimum en aanmeldadres niet (en zijn prijs alleen als die al een getal is), en
dan hoeven die ook nog niet gekozen te zijn.

  echt   Staat er een merk, dan zakt hij (afloop 1), en daarmee de hele bouw:
         een post-render-script dat niet met 0 eindigt, laat `quarto render`
         zakken (gemeten op Quarto 1.9.38, 5-12-2026, met een proefproject).
         Zo stopt `naar_buiten.sh --productie` vóór de push (set -e), en zet de
         Action publish.yml niets neer.
  spook  Een proefdruk moet juist kunnen laten zien wat er open staat. Hij
         noemt elk merk, met de bladzij erbij, en laat de bouw door (afloop 0).
  geen van beide (QUARTO_PROFILE zegt niets): streng, als bij echt. Wie niet weet
         of dit de echte site is, moet hem niet doorlaten.

Geen enkel woord WARN of ERROR in zijn uitvoer: en_bouw.py leest die in de
uitvoer van Quarto als een fout (zie de kop van schone_bouw.py), en de Engelse
bouw loopt ook langs dit script.

WAT DIT NIET DEKT. Een merk dat anders heet (TODO, XXX, "nog invullen") ziet hij
niet: alleen de vorm <HOOFDLETTERS>_NOG_KIEZEN. Een waarde die wel is ingevuld
maar fout (een verkeerde prijs, een dood aanmeldadres) ziet hij ook niet; het
sjabloon agenda/agenda.ejs maakt alleen van een onleesbare vorm een merk
(PRIJS_ONLEESBAAR_NOG_KIEZEN). En bijlagen die niet als .html/.json/.xml
binnenkomen (een PDF) leest hij niet.

Afloopcode: 0 schoon of proefdruk · 1 er staat nog iets open op een echte bouw ·
3 niets gezien (geen uitvoermap, of nul bestanden om te lezen).
Getoetst door _tools/tests/invulwacht_test.sh.
"""
from __future__ import annotations

import argparse
import os
import re
import sys

sys.dont_write_bytecode = True
HIER = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(HIER)

MERK = re.compile(r"\b[A-Z][A-Z0-9]*(?:_[A-Z0-9]+)*_NOG_KIEZEN\b")
SOORTEN = (".html", ".json", ".xml")
TOON = 12
# Merken waarbij "kies de waarde" niet zegt wat er moet (ronde 5, 7-12-2026). Het
# sjabloon agenda/agenda.ejs zet ze; zie de kop daarvan.
UITLEG = {
    "DOORGAAT_NOG_KIEZEN": "de dag van doorgaan_bekend is voorbij, en de les of cursus zegt nog "
                           "niet of hij doorgaat. Zet in agenda/lessen.yml bij dat blok "
                           "doorgaat: ja of doorgaat: nee.",
    "BOUWDAG_NAGEBOOTST_NOG_KIEZEN": "deze bouw rekende met AGENDA_BOUWDAG in plaats van de echte "
                                     "dag (een proefdruk \"alsof het ... is\"). Bouw opnieuw zonder "
                                     "die variabele.",
    "BOUWDAG_ONLEESBAAR_NOG_KIEZEN": "AGENDA_BOUWDAG staat in de omgeving, maar is geen JJJJ-MM-DD. "
                                     "Haal hem weg.",
    # De filmpjes op videos/index.qmd (23-12-2026, spoor videopagina); het
    # sjabloon _tools/filmpje.lua zet ze. Een nog niet geüpload filmpje (YT_...)
    # krijgt zijn uitleg in main(), want die naam verschilt per film.
    "FILMPJE_ONLEESBAAR_NOG_KIEZEN": "op videos/index.qmd staat bij een filmpje iets dat geen "
                                     "YouTube-ID is (bijvoorbeeld een hele link). Zet alleen de 11 "
                                     "tekens na youtu.be/ of watch?v= neer; de waarschuwing van "
                                     "filmpje in de uitvoer van Quarto noemt wat er nu staat.",
    "FILMPJE_TITEL_NOG_KIEZEN": "op videos/index.qmd staat een filmpje zonder titel=\"...\".",
}


def profiel_uit_omgeving() -> str | None:
    """`echt` of `spook` uit QUARTO_PROFILE (zelfde regel als teller_zetten.py:
    staan ze er allebei in, dan wint spook)."""
    profielen = [p.strip() for p in os.environ.get("QUARTO_PROFILE", "").split(",") if p.strip()]
    if "spook" in profielen:
        return "spook"
    if "echt" in profielen:
        return "echt"
    return None


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    g = ap.add_mutually_exclusive_group()
    g.add_argument("--echt", dest="profiel", action="store_const", const="echt")
    g.add_argument("--spook", dest="profiel", action="store_const", const="spook")
    ap.add_argument("--site", default=os.environ.get("QUARTO_PROJECT_OUTPUT_DIR")
                    or os.path.join(REPO, "_site"))
    a = ap.parse_args()

    site = os.path.abspath(a.site)
    profiel = a.profiel or profiel_uit_omgeving()
    streng = profiel != "spook"
    soort = profiel or "onbekend profiel, dus streng"
    if not os.path.isdir(site):
        print(f"invulwacht: KON NIET KIJKEN -- {site} bestaat niet")
        return 3

    gelezen = 0
    vondsten: dict[str, dict[str, int]] = {}
    for dp, dn, fn in os.walk(site):
        dn.sort()
        for f in sorted(fn):
            if not f.endswith(SOORTEN):
                continue
            pad = os.path.join(dp, f)
            with open(pad, encoding="utf-8", errors="replace") as h:
                tekst = h.read()
            gelezen += 1
            for m in MERK.findall(tekst):
                rel = os.path.relpath(pad, site)
                vondsten.setdefault(rel, {})
                vondsten[rel][m] = vondsten[rel].get(m, 0) + 1

    if gelezen == 0:
        print(f"invulwacht: KON NIET KIJKEN -- nul .html/.json/.xml in {site}")
        return 3

    merken = sorted({m for v in vondsten.values() for m in v})
    if not merken:
        print(f"invulwacht ({soort}): niets meer te kiezen -- {gelezen} bestanden gelezen, "
              f"geen enkel woord op _NOG_KIEZEN")
        return 0

    print(f"invulwacht ({soort}): {len(merken)} waarde(n) nog te kiezen, in {len(vondsten)} "
          f"van de {gelezen} gelezen bestanden: {', '.join(merken)}")
    for rel in sorted(vondsten)[:TOON]:
        v = vondsten[rel]
        print("    " + rel + ": " + ", ".join(f"{m} ({n}x)" if n > 1 else m for m, n in sorted(v.items())))
    if len(vondsten) > TOON:
        print(f"    ... en nog {len(vondsten) - TOON} bestand(en)")
    for m in merken:
        if m in UITLEG:
            print(f"  {m}: {UITLEG[m]}")
        elif m.startswith("YT_"):
            # Een filmpje dat nog niet online staat (23-12-2026, spoor videopagina):
            # het merk zet _tools/filmpje.lua, zie de kop daarvan.
            print(f"  {m}: dit filmpje staat nog niet online. Zet na het uploaden zijn "
                  f"YouTube-ID in plaats van {m[:-len('_NOG_KIEZEN')]} in videos/index.qmd.")
    if not streng:
        print("  Een proefdruk mag dit laten zien; een echte bouw zakt hierop.")
        return 0
    print("  Dit gaat zo niet naar de echte site. Kies de waarde en zet hem in de bron:")
    print("  agenda/lessen.yml (per les) of bovenin agenda/index.qmd (voor de hele bladzij).")
    print("  Een les waarvan de datum nog niet vaststaat: lesdatum \"volgt\".")
    return 1


if __name__ == "__main__":
    sys.exit(main())
