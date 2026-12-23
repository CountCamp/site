#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""notatiewacht.py — leest een GEBOUWDE site na: ziet een lezer ergens kapotte notatie?

    python3 _tools/notatiewacht.py                 # _site/
    python3 _tools/notatiewacht.py --site <map>    # een andere bouw, of een kopie van gh-pages

Ben, 23-12-2026, na `1.0 − 1.6 =< e2 >< 88 >< 92 > 0.6` in H1 van het live boek:
"Er moet even goed gescanned worden, wat er mis gaat soms met notatie". De scan
van die avond (spoor notatie_scan, _logs/notatie_scan_2026-12-23.md) las alle 605
bladzijden van gh-pages; deze wachter is wat daaruit bleef.

Wat hem rood maakt (afloop 1) -- elke soort ving op 23-12 een echt geval live
----------------------------------------------------------------------------
    bytes       een teken dat als zijn bytes op de bladzij staat: `<e2><88><92>`,
                `<88><92>` (de browser slikte `<e2>` in als onbekende tag),
                `<U+2212>`. Overal waar de lezer kijkt, ook in R-uitvoer en in
                formules. Ving: manuscript H1 H3 H4 H5 H6 H7 H12, levering van
                17-12 in een kale tekenset (260 plekken op 7 bladzijden).
    dollar      TeX tussen dollars die niets tekent: `$p$` in lopende tekst, een
                tabel of een title/alt. MathJax staat hier niet op `$` afgesteld,
                en in een title tekent niets. Ving: de opgavekaders van het
                MVDA-oefenboek (NL en EN): title="Vraag 0.4.c — Een $p$ opzoeken
                in de $F$-tabel", als tooltip zichtbaar; en de handleiding (2018).
    sterretjes  markdown-nadruk die als sterretjes blijft staan: `*M*`, `**vet**`.
                Ving: MVDA, title="Vraag E2 — Box's *M* test …".

Wat hij alleen MELDT (telling per vak, één voorbeeld; afloop blijft 0)
--------------------------------------------------------------------
    streepje    een koppelteken (-) voor een getal in tekst of tabel, waar het
                huis een minteken (−) wil (gt_apa.R apa_minus; OZP2 getallen.R).
                Op 23-12 alleen in OZP 2 (nagebootste SPSS-schermen, die mogen:
                OZP2 getallen.R r10) en in de handleiding van 2018.
    p_nul       p met voorloopnul (p = 0.03) of p = .000 (TAALGIDS r446).
                Op 23-12: JASP-schermaflezingen (die volgen het scherm, TAALGIDS
                r369) en de handleiding.
    enot        e-notatie (1.2e-05) buiten code. In R-uitvoer mag het (Leiden
                toont het zo); daarbuiten op 23-12 alleen bewust, in de
                handleiding, als uitleg van die notatie.
    na          NA, NaN of Inf zichtbaar buiten code. Op 23-12 alleen bewust: de
                R-tabel in 90_basishandelingen die laat zien wat cor() met
                ontbrekende waarden doet, en het NaN-kader in MVDA 5.
Waarom die vier niet blokkeren: ze vingen op 23-12 niets dat per ongeluk zo
stond. Een wachter die afgaat op wat bewust zo staat, leer je wegklikken
(zelfde lat als _tools/perswacht_regels.tsv). Blijkt er één echt mis, dan schuift
hij naar boven -- met het geval erbij.

Wat "zichtbaar" is: zie _tools/notatieregel.py. Kort: tekst, tabelcellen,
code(-uitvoer), de TeX die MathJax tekent, MathML, alt/title/aria-label en
<title>; niet <script>, <style>, <svg> en de TeX-bron in <annotation>.

Wat dit NIET ziet: letters in een plaatje (een R-figuur als png), tekst die een
script pas in de browser neerzet, en of MathJax een formule ook echt kán tekenen
(een onbekende macro). Dat laatste is op 23-12 één keer in een browser nagemeten:
91 van de 92 bladzijden met TeX, 6311 formules, nul tekenfouten.

Afloopcode (huisafspraak): 0 schoon · 1 een blokkerende vondst · 3 kon niet kijken
(geen map, nul .html, een bestand dat niet te lezen is, of de wachter brak).
"""
from __future__ import annotations

import argparse
import collections
import os
import re
import sys

sys.dont_write_bytecode = True
HIER = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HIER)
try:
    from notatieregel import CODETEKEN, FORMULE, lees, omgeving  # noqa: E402
except Exception as _e:  # noqa: BLE001
    print('KON NIET KIJKEN -- de ontleder laat zich niet laden: %s: %s' % (type(_e).__name__, _e))
    sys.exit(3)

REPO = os.path.dirname(HIER)
OVERSLAAN = {'.claude', '.git'}
ALLES = {'proza', 'tabel', 'code', 'tex', 'mathml', 'attr', 'titel'}
LEESTEKST = {'proza', 'tabel', 'attr', 'titel'}

# ------------------------------------------------------------- blokkerend ----
# Een UTF-8-teken in bytes: een vervolgbyte (80-bf) als <xx> of &lt;xx&gt; is
# genoeg -- de leidende byte (c2-f4) kan door de browser zijn ingeslikt. Alleen
# vervolgbytes, zodat <dd>, <de> of <fe> in een codevoorbeeld nooit meetelt.
BYTE_TEKST = re.compile(r'(?:<[c-fC-F][0-9a-fA-F]>)?(?:<[89abAB][0-9a-fA-F]>)+|<U\+[0-9A-Fa-f]{4,6}>')
# In de bron: een leidende byte als rauwe tag direct gevolgd door een vervolgbyte.
# Die ziet html.parser als tag, net als de browser; de lezer ziet dan alleen de
# vervolgbytes -- of, als die ook met een letter beginnen (<c3><a9> voor é),
# NIETS: het teken verdwijnt stil. Daarom ook rauw gezocht. Zelfde lot voor een
# rauwe <U+2212>: voor de browser een element met de naam "u+2212", en het
# minteken is weg -- de lezer leest 0.6 waar −0.6 staat (gevonden door zaak B3).
BYTE_RAUW = re.compile(r'<[c-fC-F][0-9a-fA-F]><[89abAB][0-9a-fA-F]>|<U\+[0-9A-Fa-f]{4,6}>')
DOLLAR = re.compile(r'\$([^$\n]{1,160}?)\$')
STERRETJES = re.compile(r'(?<![\w*\\])(\*{1,2})(?=[^\s*])[^*\n]{1,80}?(?<=[^\s*])\1(?![\w*])')

# ---------------------------------------------------------------- meldend ----
STREEPJE = re.compile(r'(?:(?<=^)|(?<=[\s(\[=:;/≈<>]))-(?=\d)')
P_NUL = re.compile(r'(?<![\w\\])p\s*(?:=|<|>|≤|≥|\\le|\\ge)\s*(?:0[.,]\d|0?[.,]000(?!\d*[1-9]))')
ENOT = re.compile(r'(?<![\w.])\d+(?:[.,]\d+)?[eE][-+−]?\d{1,3}(?![\w])')
NA = re.compile(r'(?<![\w.$-])(?:NA|NaN|-?Inf)(?![\w(])')

BLOKKEREND = ('bytes', 'dollar', 'sterretjes')
MELDEND = ('streepje', 'p_nul', 'enot', 'na')
UITLEG = {
    'bytes': 'een teken als zijn bytes (<e2><88><92> waar − hoort)',
    'dollar': 'TeX tussen dollars die niets tekent ($p$)',
    'sterretjes': 'markdown-nadruk als letterlijke sterretjes (*M*)',
    'streepje': 'koppelteken (-) voor een getal, waar een minteken (−) hoort',
    'p_nul': 'p met voorloopnul (p = 0.03) of p = .000',
    'enot': 'e-notatie (1.2e-05) buiten code',
    'na': 'NA / NaN / Inf zichtbaar buiten code',
}


def vak(rel: str) -> str:
    """`oefenboeken/ozp1/03_x/a.html` -> `oefenboeken/ozp1`; de broertjes en de
    Engelse werkboeken een niveau dieper, want daar is elk een eigen boek."""
    d = rel.split(os.sep)
    if len(d) == 1:
        return '(wortel)'
    if d[0] == 'en' and len(d) > 3 and d[1] in ('workbooks', 'toys'):
        return os.sep.join(d[:3])
    if d[0] in ('oefenboeken', 'werkboeken') and len(d) > 3 and d[1] == 'broertjes':
        return os.sep.join(d[:3])
    if d[0] in ('oefenboeken', 'werkboeken', 'manuscript', 'en') and len(d) > 2:
        return os.sep.join(d[:2])
    return d[0]


def _zonder_script(tekst: str) -> str:
    """De bron met <script> en <style> leeggemaakt (regels blijven kloppen)."""
    def leeg(m):
        return re.sub(r'[^\n]', ' ', m.group(0))
    return re.sub(r'<(script|style)\b.*?</\1\s*>', leeg, tekst, flags=re.S | re.I)


def keur(tekst: str) -> list[tuple[str, int, str]]:
    """(soort, regel, omgeving) voor elke vondst op één bladzij, blokkerend en meldend."""
    uit: list[tuple[str, int, str]] = []
    lz = lees(tekst)
    gezien_bytes: set[int] = set()
    for s in lz.stukken:
        if s.soort in ALLES:
            for m in BYTE_TEKST.finditer(s.tekst):
                uit.append(('bytes', s.regel, '[%s] %s' % (s.waar, omgeving(s.tekst, m.start(), m.end()))))
                gezien_bytes.add(s.regel)
        if s.soort in LEESTEKST:
            for m in DOLLAR.finditer(s.tekst):
                binnen = m.group(1)
                twee_bedragen = (m.end() < len(s.tekst) and s.tekst[m.end()].isdigit()
                                 and binnen[:1].isdigit())
                if binnen.strip() and not twee_bedragen:
                    uit.append(('dollar', s.regel, '[%s] %s' % (s.waar, omgeving(s.tekst, m.start(), m.end()))))
            for m in STERRETJES.finditer(s.tekst):
                uit.append(('sterretjes', s.regel, '[%s] %s' % (s.waar, omgeving(s.tekst, m.start(), m.end()))))
        if s.soort in ('tabel',):
            for m in STREEPJE.finditer(s.tekst):
                uit.append(('streepje', s.regel, '[tabel] %s' % omgeving(s.tekst, m.start(), m.end() + 4)))
        if s.soort in ('tex', 'tabel'):
            for m in P_NUL.finditer(s.tekst):
                uit.append(('p_nul', s.regel, '[%s] %s' % (s.waar, omgeving(s.tekst, m.start(), m.end()))))
        if s.soort in ('proza', 'tabel', 'tex', 'mathml', 'attr'):
            for m in ENOT.finditer(s.tekst):
                uit.append(('enot', s.regel, '[%s] %s' % (s.waar, omgeving(s.tekst, m.start(), m.end()))))
        if s.soort in ('proza', 'tabel', 'tex', 'mathml'):
            for m in NA.finditer(s.tekst):
                uit.append(('na', s.regel, '[%s] %s' % (s.waar, omgeving(s.tekst, m.start(), m.end()))))
    # De doorlopende proza (over <em> en andere tags heen): streepje en p-waarde.
    st = lz.stroom
    for m in STREEPJE.finditer(st):
        if not lz.stroom_tabel[m.start()]:
            uit.append(('streepje', lz.stroom_regel[m.start()], '[proza] %s' % omgeving(st, m.start(), m.end() + 4)))
    for m in P_NUL.finditer(st):
        if not lz.stroom_tabel[m.start()]:
            uit.append(('p_nul', lz.stroom_regel[m.start()], '[proza] %s' % omgeving(st, m.start(), m.end())))
    # Rauw: een leidende byte die als tag werd ingeslikt (zie BYTE_RAUW).
    bron = _zonder_script(tekst)
    for m in BYTE_RAUW.finditer(bron):
        regel = bron.count('\n', 0, m.start()) + 1
        if regel not in gezien_bytes:
            uit.append(('bytes', regel, '[bron] %s' % omgeving(bron, m.start(), m.end())))
    return uit


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('--site', default=os.path.join(REPO, '_site'), metavar='PAD')
    args = ap.parse_args()
    site = os.path.abspath(args.site)

    print('notatiewacht -- %s' % site)
    print('gereedschap: os.walk over elke .html; _tools/notatieregel.py (html.parser) voor wat een '
          'lezer ziet, plus een rauwe zoektocht naar ingeslikte bytes in de bron zonder script/style')
    if not os.path.isdir(site):
        print('\nKON NIET KIJKEN -- %s bestaat niet. Eerst bouwen.' % site)
        return 3

    tel = collections.defaultdict(collections.Counter)      # soort -> vak -> n
    bladz = collections.defaultdict(set)                     # soort -> {rel}
    voorbeeld: dict[tuple[str, str], str] = {}               # (soort, vak) -> eerste vondst
    blok: list[str] = []
    per_vak = collections.Counter()
    onleesbaar: list[str] = []
    n_html = 0

    for dp, dn, fn in os.walk(site):
        dn[:] = sorted(d for d in dn if d not in OVERSLAAN)
        for f in sorted(fn):
            if not f.endswith('.html'):
                continue
            pad = os.path.join(dp, f)
            rel = os.path.relpath(pad, site)
            try:
                with open(pad, encoding='utf-8', errors='strict') as h:
                    tekst = h.read()
            except (OSError, UnicodeDecodeError) as e:
                onleesbaar.append('%s (%s)' % (rel, e))
                continue
            n_html += 1
            v = vak(rel)
            per_vak[v] += 1
            for soort, regel, omg in keur(tekst):
                tel[soort][v] += 1
                bladz[soort].add(rel)
                voorbeeld.setdefault((soort, v), '%s:%d %s' % (rel, regel, omg))
                if soort in BLOKKEREND:
                    blok.append('%s:%d: %s: %s' % (rel, regel, soort, omg))

    if n_html == 0 and not onleesbaar:
        print('\nKON NIET KIJKEN -- nul .html gezien in %s. Stilte betekent ongeldig, nooit goed.' % site)
        return 3

    if blok:
        print('\nKAPOTTE NOTATIE IN ZICHT (%d):' % len(blok))
        for b in blok[:400]:
            print('  ' + b)
        if len(blok) > 400:
            print('  … en nog %d (hierboven de eerste 400)' % (len(blok) - 400))

    print('\n  %-10s %7s %10s   %s' % ('soort', 'vondsten', 'bladzijden', 'wat'))
    for soort in BLOKKEREND + MELDEND:
        n = sum(tel[soort].values())
        print('  %-10s %7d %10d   %s%s' % (soort, n, len(bladz[soort]), UITLEG[soort],
                                           '   <-- BLOKKEERT' if soort in BLOKKEREND and n else ''))
    for soort in BLOKKEREND + MELDEND:
        if not tel[soort]:
            continue
        print('\n  %s per vak (één voorbeeld per vak)%s:' % (soort, '' if soort in BLOKKEREND else ' -- meldt alleen'))
        for v, n in tel[soort].most_common():
            print('    %-48s %5d   bv. %s' % (v, n, voorbeeld[(soort, v)]))
    print('\n  bladzijden gelezen: %d in %d vakken' % (n_html, len(per_vak)))

    if onleesbaar:
        print('\nNIET TE LEZEN (%d) -- daarover zegt deze wachter niets:' % len(onleesbaar))
        for o in onleesbaar:
            print('  ' + o)
    if blok:
        print('\nFOUT -- %d keer kapotte notatie in zicht, op %d bladzijden. Herstellen in de BRON, niet in '
              '_site/: bytes komen uit een pers zonder UTF-8 (opnieuw persen met LC_CTYPE=C.UTF-8, zie '
              'countcamp_lab/boek/publiceer.sh); een $…$ of *…* in een title komt uit een callout-titel in '
              'de .qmd van het boek (schrijf de titel als kopje in de callout, of zonder TeX). Zie de kop '
              'van _tools/notatiewacht.py.' % (len(blok), len({b.split(':', 1)[0] for b in blok})))
        return 1
    if onleesbaar:
        print('\nKON NIET (HELEMAAL) KIJKEN -- zie hierboven.')
        return 3
    print('\nSchoon: geen kapotte notatie in %d bladzijden (bytes, dollars, sterretjes). '
          'Wat hierboven onder "meldt alleen" staat, blokkeert niet.' % n_html)
    return 0


if __name__ == '__main__':
    # Een wachter die breekt, heeft niet gekeken: afloop 3, niet 1 (zie commentaarwacht.py).
    try:
        sys.exit(main())
    except SystemExit:
        raise
    except BaseException as e:  # noqa: BLE001
        print('KON NIET KIJKEN -- de wachter brak af: %s: %s' % (type(e).__name__, e))
        import traceback
        traceback.print_exc()
        sys.exit(3)
