#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""nakijken.py — klopt images/deelplaatje/ nog met de thuispagina en de data?

    python3 _tools/deelplaatje/nakijken.py

Een deelplaatje is een afdruk: het draagt de tekst van de thuispagina en figuren
uit de data zoals ze waren toen maak.py draaide. Verandert de ondertitel, of de
data van de diamantjes, dan liegt het plaatje stil -- niemand ziet een png aan
dat hij oud is. Dit script vergelijkt MANIFEST.tsv met nu:

  * elk plaatje van elk ontwerp, in elke taal, staat er, is een png, is zo groot,
    zo breed en zo hoog als het manifest zegt, en blijft onder de grens;
  * de regels die het plaatje toont (kolom op_het_plaatje, zoals deelplaatjeregel
    ze per ontwerp noemt) zijn de tekst van index.qmd en en/index.qmd van nu;
  * de tellingen (kolom getallen) en de vingerafdruk van de data zijn die van nu;
  * de alt-tekst laat zich voor elk plaatje samenstellen (deelplaatjeregel.alt);
  * het gekozen ontwerp (deelplaatjeregel.KEUZE) bestaat.
Zakt er iets: python3 _tools/deelplaatje/maak.py, en kijk de plaatjes na.

Afloop: 0 in orde, 1 iets klopt niet, 3 kon niet kijken (geen manifest).
"""
from __future__ import annotations

import os
import sys

HIER = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HIER)
import maak as M  # noqa: E402

D = M.D


def main() -> int:
    rijen = D.manifest(M.REPO)
    print("deelplaatje nakijken -- %s" % os.path.join(M.REPO, D.MANIFEST))
    if not rijen:
        print("KON NIET KIJKEN: geen (leeg) manifest. Draai python3 _tools/deelplaatje/maak.py")
        return 3
    fout: list[str] = []
    if D.KEUZE not in D.ONTWERPEN:
        fout.append("deelplaatjeregel.KEUZE = %r staat niet in ONTWERPEN" % D.KEUZE)
    g, p = M.diamantjes(), M.pinguins()
    vinger = {"diamantjes_sha": M.sha(M.DIAMANTJES), "pinguins_sha": M.sha(M.PINGUINS)}
    teksten = {taal: M.teksten(taal) for taal in D.TALEN}
    bekeken = 0
    for ontwerp in D.ONTWERPEN:
        for taal in D.TALEN:
            rel = D.pad(taal, ontwerp)
            rij = rijen.get(rel)
            if rij is None:
                fout.append("%s staat niet in het manifest" % rel)
                continue
            bekeken += 1
            pad = os.path.join(M.REPO, rel)
            try:
                b, h = D.png_maat(pad)
                grootte = os.path.getsize(pad)
            except (OSError, ValueError) as e:
                fout.append("%s: %s" % (rel, e))
                continue
            gemeten = {"bytes": str(grootte), "breed": str(b), "hoog": str(h)}
            for k, v in gemeten.items():
                if rij.get(k) != v:
                    fout.append("%s: %s is %s, het manifest zegt %s (met de hand vervangen?)"
                                % (rel, k, v, rij.get(k)))
            if grootte > D.GRENS_BYTES:
                fout.append("%s is %d bytes, boven de grens van %d" % (rel, grootte, D.GRENS_BYTES))
            getoond = tuple(filter(None, rij.get("op_het_plaatje", "").split(",")))
            if getoond != D.ONTWERPEN[ontwerp]["tekst"]:
                fout.append("%s toont %s, het ontwerp zegt nu %s"
                            % (rel, ",".join(getoond) or "(niets)", ",".join(D.ONTWERPEN[ontwerp]["tekst"])))
            for veld in getoond:
                nu = teksten[taal].get(veld)
                if rij.get(veld) != nu:
                    fout.append("%s draagt %s %r, de thuispagina zegt nu %r"
                                % (rel, veld, rij.get(veld), nu))
            if rij.get("getallen") != M.getallen(ontwerp, g, p):
                fout.append("%s telt %s, de data zegt nu %s"
                            % (rel, rij.get("getallen"), M.getallen(ontwerp, g, p)))
            for k, v in vinger.items():
                if rij.get(k) != v:
                    fout.append("%s is gemaakt uit andere data (%s %s, nu %s)" % (rel, k, rij.get(k), v))
            try:
                D.alt(taal, M.REPO, ontwerp)
            except (KeyError, ValueError) as e:
                fout.append("%s: geen alt-tekst (%s)" % (rel, e))
    print("%d plaatjes bekeken (%d ontwerpen × %d talen), gekozen: %s"
          % (bekeken, len(D.ONTWERPEN), len(D.TALEN), D.KEUZE))
    print("bv. %s: %s" % (D.pad("nl"), D.alt("nl", M.REPO) if D.pad("nl") in rijen else "-"))
    if fout:
        print("\nKLOPT NIET -- %d bevinding(en):" % len(fout))
        for f_ in fout:
            print("  " + f_)
        print("\nHerstellen: python3 _tools/deelplaatje/maak.py (en kijk de plaatjes na)")
        return 1
    print("\nIn orde: elk plaatje draagt de tekst en de data van nu.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
