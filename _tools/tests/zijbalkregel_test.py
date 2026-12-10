#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""zijbalkregel_test.py — de twee lezingen uit _tools/zijbalkregel.py, geval voor geval.

    python3 _tools/tests/zijbalkregel_test.py

Elk geval is een zijbalk zoals hij in een _quarto.yml kan staan (lezing 1) of zoals
Quarto hem bouwt (lezing 2), met de hoofdstukken die er gelezen moeten worden. Bij
elk geval staat waarom het erin zit. Het eerste geval dat ertoe doet is de regel uit
het Engelse JASP-oefenboek die op 9-12-2026 onzichtbaar was:
    - section: 'Chapter 7 · Ten Times "Not at All"'

Afloop: 0 alles goed, 1 minstens één geval zakt.
"""
from __future__ import annotations
import os
import sys
import tempfile

sys.dont_write_bytecode = True
# GEREEDSCHAP: een kopie van _tools/ om te proeven (zijbalkregel_mutatieproef.sh
# geeft een kreupele). Zonder: de echte, naast deze map.
TOOLS = os.path.abspath(os.environ.get('GEREEDSCHAP')
                        or os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, TOOLS)
from zijbalkregel import hoofdstukken_gebouwd, hoofdstukken_yml  # noqa: E402

KOP = 'website:\n  sidebar:\n    contents:\n      - index.qmd\n'

# (naam, kop, zijbalk zonder de kop hierboven, verwacht, waarom)
YML = [
    ('dubbel', 'Chapter ',
     '      - section: "Chapter 0 · In the Beginning"\n'
     '        contents:\n          - installatie.qmd\n'
     '      - section: "Chapter 1 · The Average Gulp"\n',
     [0, 1], 'de gewone vorm, zoals elk hoofdstuk tot H7 erin stond'),
    ('enkel, met " erin', 'Chapter ',
     '      - section: "Chapter 6 · How Do You Decide?"\n'
     '      - section: \'Chapter 7 · Ten Times "Not at All"\'\n'
     '        contents:\n          - 20_blokken/blok_cronbach_alpha.md\n',
     [6, 7], 'JASP en/_quarto.yml regel 108 (9-12-2026): de titel draagt " en staat daarom tussen \' \'; '
             'de pers zag hem niet, en de plank zei "0 to 6"'),
    ('zonder aanhalingstekens', 'Chapter ',
     '      - section: Chapter 8 · More Than One Difference\n',
     [8], 'YAML kent een titel zonder aanhalingstekens ook; niemand hoeft er een te zetten'),
    ('Nederlands, enkel', 'H',
     '      - section: "H6 · Hoe beslis je?"\n'
     '      - section: \'H7 · Tien keer "welnee"\'\n'
     '      - section: H8 · Meer dan één verschil\n',
     [6, 7, 8], 'de Nederlandse lezing van de pers (kop "H") had dezelfde zwakte'),
    ('sleutel onder een lijstitem', 'Chapter ',
     '      - contents:\n          - blok.md\n        section: "Chapter 3 · The Little Rectangle"\n',
     [3], 'section hoeft niet de eerste sleutel van het item te zijn'),
    ('commentaar telt niet', 'Chapter ',
     '      - section: "Chapter 0 · In the Beginning"\n'
     '      # - section: "Chapter 9 · Groups Are Numbers Too"\n'
     '      #- section: \'Chapter 10 · Difference in Difference\'\n',
     [0], 'een uitgecommentarieerd hoofdstuk staat niet in de zijbalk; zo deed de pers het al'),
    ('bewegingen en naslag tellen niet', 'Chapter ',
     '      - section: "First movement · Difference under the microscope"\n'
     '        contents:\n'
     '          - section: "Chapter 2 · The Shape of the Heap"\n'
     '      - section: "Reference"\n'
     '      - text: "Chapter 5 · a link, not a section"\n',
     [2], 'alleen een section met "Chapter <n> ·" is een hoofdstuk; een kop erboven of een link niet'),
    ('Engelse kop leest geen Nederlands', 'Chapter ',
     '      - section: "H4 · De grabbelton geschud"\n',
     [], 'kop "Chapter " en kop "H" mogen elkaars hoofdstukken niet tellen'),
    ('twee keer hetzelfde', 'H',
     '      - section: "H2 · De vorm van de hoop"\n      - section: \'H2 · De vorm van de hoop\'\n',
     [2], 'elk nummer één keer, zoals de pers het rekende (een verzameling)'),
]


def zijbalk_html(koppen: list[tuple[str, str]]) -> str:
    """Een gebouwde voorpagina, alleen wat oefenwijzer_proef leest: de zijbalk."""
    items = ''.join(f'<li><span class="menu-text">{t}</span></li><li><a href="{h}">x</a></li>'
                    for t, h in koppen)
    return f'<html><body><nav id="quarto-sidebar"><ul>{items}</ul></nav></body></html>'


# (naam, boek, taal, koppen of None voor geen voorpagina, verwacht, waarom)
GEBOUWD = [
    ('Engels, met &ldquo;', 'jasp', 'en',
     [('Chapter 6 · How Do You Decide?', '20_blokken/blok_p_waarde.html'),
      ('Chapter 7 · Ten Times &ldquo;Not at All&rdquo;', '20_blokken/blok_cronbach_alpha.html')],
     [6, 7], 'zo bouwt Quarto de titel die tussen \' \' stond: de aanhalingstekens zijn tekst geworden'),
    ('Nederlands', 'r', 'nl',
     [('H0 · In den beginne', 'installatie.html'), ('H1 · De gemiddelde slok', 'blok.html')],
     [0, 1], 'dezelfde lezing voor een Nederlandse voorpagina'),
    ('lege zijbalk', 'jasp', 'en', [], [],
     'een voorpagina zonder hoofdstukken geeft er nul ([]), en dat is iets anders dan None'),
    ('geen voorpagina', 'jasp', 'en', None, None,
     'staat de voorpagina er niet, dan is dat "niet gekeken" (None), niet "geen hoofdstukken" ([])'),
]


def main() -> int:
    zakt = 0
    with tempfile.TemporaryDirectory() as tmp:
        for naam, kop, zijbalk, verwacht, waarom in YML:
            pad = os.path.join(tmp, 'zijbalk.yml')
            with open(pad, 'w', encoding='utf-8') as f:
                f.write(KOP + zijbalk)
            kreeg = hoofdstukken_yml(pad, kop)
            if kreeg == verwacht:
                print(f'ok    yml: {naam} -> {kreeg}')
            else:
                zakt += 1
                print(f'FOUT  yml: {naam}: verwacht {verwacht}, kreeg {kreeg} -- {waarom}')
        for i, (naam, boek, taal, koppen, verwacht, waarom) in enumerate(GEBOUWD):
            site = os.path.join(tmp, f'site{i}')
            os.makedirs(site)
            if koppen is not None:
                voor = f'en/workbooks/{boek}/index.html' if taal == 'en' else f'oefenboeken/broertjes/{boek}/index.html'
                os.makedirs(os.path.join(site, os.path.dirname(voor)))
                with open(os.path.join(site, voor), 'w', encoding='utf-8') as f:
                    f.write(zijbalk_html(koppen))
            kreeg = hoofdstukken_gebouwd(site, boek, taal)
            if kreeg == verwacht:
                print(f'ok    gebouwd: {naam} -> {kreeg}')
            else:
                zakt += 1
                print(f'FOUT  gebouwd: {naam}: verwacht {verwacht}, kreeg {kreeg} -- {waarom}')
    n = len(YML) + len(GEBOUWD)
    print(f'\n{n} geval(len), {n - zakt} goed, {zakt} zakt')
    return 1 if zakt else 0


if __name__ == '__main__':
    sys.exit(main())
