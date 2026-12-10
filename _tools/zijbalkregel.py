#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""zijbalkregel.py — welke hoofdstukken de zijbalk van een oefenboek noemt.

Twee lezingen van dezelfde zijbalk, en wie ze gebruikt legt ze naast elkaar:

  1. `hoofdstukken_yml(pad, kop)` — de bron: de regels `section: "<kop><n> · …"` in
     een _quarto.yml, als tekst gelezen. `kop` is "Chapter " voor een Engels
     oefenboek en "H" voor een Nederlands. De titel mag tussen dubbele
     aanhalingstekens staan, tussen enkele, of zonder: YAML kent alle drie, en een
     titel met " erin staat tussen ' '.
  2. `hoofdstukken_gebouwd(site, boek, taal)` — wat Quarto van die YAML maakte: de
     zijbalk van de gebouwde voorpagina, gelezen zoals de wegwijzers hem lezen
     (oefenwijzer_proef.hoofdstukkaart). Quarto ontleedt de YAML echt; deze
     lezing hangt dus niet aan aanhalingstekens of inspringing.

Gebruikt door `pers_en_oefenboek.sh` (de plank, stap 7: het getal in "so far for
chapters 0 to <n>"). Zijn toets gebruikt dit bestand bewust NIET: die leest het getal
dat het lab zelf op de Engelse voorpagina zette, zodat een blinde vlek hier niet ook
een blinde vlek daar is. Getoetst in `tests/zijbalkregel_test.py`; dat die toets bijt,
in `tests/zijbalkregel_mutatieproef.sh`.

Waarom dit bestaat (10-12-2026, spoor plank_quotes)
---------------------------------------------------
Tot die dag las de pers de zijbalk met `section:\\s*"Chapter (\\d+) ·` -- alleen
dubbele aanhalingstekens. Het Engelse JASP-hoofdstuk 7 heet
'Chapter 7 · Ten Times "Not at All"', tussen enkele, en was daarmee onzichtbaar.
Bij en_jasp_h7 (9-12-2026) las de pers 0 tot en met 6, aaneen, dus groen, en de
plank zei "so far for chapters 0 to 6" terwijl H7 online stond en de voorpagina
van het boek zelf "covers chapters 0 to 7" zei. Pas bij en_jasp_h8 (0–6 en 8)
werd de pers rood. Zijn toets rekende met dezelfde regex na en was het met hem
eens. Het lab had dit al opgelost: daar laat boek/_tools/zijbalk_kaart.lua de
YAML door Pandoc ontleden.

Waarom hier geen YAML-ontleder: de python3 van broodje heeft geen PyYAML (gemeten
10-12-2026: ModuleNotFoundError), en de pers mag niet stilvallen op een pakket dat
ontbreekt. De echte ontleding doet Quarto al bij de render; vandaar lezing 2.

WAT DIT NIET DEKT. Lezing 1 ziet een titel niet die over meer regels loopt (`>-`)
of in flow-YAML staat (`{section: …}`); de pers ziet dat dan aan het verschil met
lezing 2. Een hoofdstukkop in een andere vorm ("Chapter 7 —", zonder " · ") zien
ze ALLEBEI niet, en dan zijn ze het eens over een hoofdstuk te weinig. Lezing 2
telt alleen een hoofdstuk met minstens één eigen bladzij eronder.
"""
from __future__ import annotations
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import oefenwijzer_proef as P  # noqa: E402


def _patroon(kop: str) -> re.Pattern:
    # Een regel `section: <titel>`, als lijstitem (`- section:`) of als sleutel
    # eronder. Een regel die met # begint past er niet op, dus commentaar telt niet.
    return re.compile(r"^\s*(?:-\s+)?section:\s*[\"']?" + re.escape(kop) + r"(\d+) ·")


def hoofdstukken_yml(pad: str, kop: str) -> list[int]:
    """De hoofdstuknummers in de zijbalk van _quarto.yml, oplopend, elk één keer."""
    rx = _patroon(kop)
    with open(pad, encoding="utf-8") as f:
        return sorted({int(m.group(1)) for r in f.read().splitlines() for m in [rx.match(r)] if m})


def voorpagina(boek: str, taal: str) -> str:
    return f"en/workbooks/{boek}/index.html" if taal == "en" else f"oefenboeken/broertjes/{boek}/index.html"


def hoofdstukken_gebouwd(site: str, boek: str, taal: str = "en") -> list[int] | None:
    """De hoofdstuknummers in de zijbalk van de gebouwde voorpagina; None als die er niet staat."""
    voor = voorpagina(boek, taal)
    pad = os.path.join(site, voor)
    if not os.path.isfile(pad):
        return None
    with open(pad, encoding="utf-8", errors="replace") as f:
        kaart = P.hoofdstukkaart({voor: ("", [], f.read())})
    return sorted(kaart.get((boek.upper(), taal), {}))
