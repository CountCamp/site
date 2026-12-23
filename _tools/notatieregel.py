#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""notatieregel.py — wat een lezer van een bladzij ZIET, in stukjes met hun soort.

Gedeeld door _tools/notatiewacht.py (de wachter) en de verkenning van 23-12-2026
(spoor notatie_scan). Eén ontleder, zodat de wachter en het rapport hetzelfde
woord voor "zichtbaar" gebruiken.

Wat een stukje is
-----------------
Een `Stuk(regel, soort, tekst, cursief)`: tekst zoals de browser hem toont (de
entiteiten al teruggezet), met het regelnummer in het .html-bestand. De soort:

    proza    lopende tekst, koppen, lijsten, bijschriften
    tabel    tekst in een <td>/<th> (een R-tabel die als HTML-tabel is gezet)
    code     tekst in <pre>, <code>, <kbd>, <samp>, <textarea> -- R-code en R-uitvoer
    tex      de TeX-bron in <span class="math ...">: MathJax of KaTeX zet die in
             de browser om, dus de lezer ziet wat deze TeX wordt
    mathml   de zichtbare tekens van een <math>-element (<mi>, <mn>, <mo>, ...)
    attr     alt, title, aria-label: zichtbaar bij aanwijzen of voorlezen
    titel    <title>: de tabkop

Wat NIET meetelt, met opzet: <script>, <style>, <noscript>, <template>, <svg>
(een R-figuur tekent zijn letters als paden; een tekst-element erin is zeldzaam
en hoort bij de figuur, niet bij de zin), en <annotation> in MathML (de TeX-bron
die de browser niet toont). `annotatie` levert die laatste wel apart aan, omdat
hij de oorzaak van een kapotte MathML-formule vaak het duidelijkst laat zien.

Waarom niet met regexen over de ruwe HTML
-----------------------------------------
Omdat de vraag "ziet de lezer dit?" over de soort gaat: `NA` in een R-uitvoerblok
is R die praat, `NA` in een tabelcel is een gat dat de lezer niet kan lezen, en
`-0.6` in TeX is een minteken (MathJax zet het om) terwijl `-0.6` in proza een
streepje is. Een regex over de ruwe bladzij weet dat niet. De eerste ruwe telling
van 23-12 (C, `NaN` 894 keer op 30 bladzijden) kwam bijna geheel uit scripts.
"""
from __future__ import annotations

import html as htmlmod
import re
from dataclasses import dataclass, field
from html.parser import HTMLParser

OVERSLAAN = {'script', 'style', 'noscript', 'template', 'svg'}
CODE = {'pre', 'code', 'kbd', 'samp', 'textarea'}
CURSIEF = {'em', 'i', 'var'}
BLOK = {'p', 'div', 'li', 'dd', 'dt', 'td', 'th', 'tr', 'br', 'h1', 'h2', 'h3', 'h4',
        'h5', 'h6', 'figcaption', 'caption', 'blockquote', 'section', 'table', 'ul',
        'ol', 'dl', 'hr', 'pre', 'summary', 'details', 'header', 'footer', 'nav'}
LEEG = {'area', 'base', 'br', 'col', 'embed', 'hr', 'img', 'input', 'link', 'meta',
        'param', 'source', 'track', 'wbr'}
ZICHTBARE_ATTR = ('alt', 'title', 'aria-label')
# Teken dat in de doorlopende proza een formule vervangt: zo grenzen de woorden
# vóór en na een formule niet aan elkaar, en matcht een regex er niet doorheen.
FORMULE = ''
# Zelfde idee voor inline code (`brand`, een menunaam): de zin loopt eromheen.
CODETEKEN = ''
RENDERER_URL = re.compile(r'''https?://[^"'\s<>]*?(mathjax|katex)''', re.I)


@dataclass
class Stuk:
    regel: int
    soort: str
    tekst: str
    cursief: bool = False
    attr: str = ''          # bij soort 'attr': welk attribuut (alt, title, aria-label)

    @property
    def waar(self) -> str:
        """'tabel', 'attr title', ... -- voor in een melding."""
        return '%s %s' % (self.soort, self.attr) if self.attr else self.soort


@dataclass
class Lezing:
    stukken: list[Stuk] = field(default_factory=list)
    annotaties: list[Stuk] = field(default_factory=list)
    # doorlopende tekst van proza en tabel, met per teken het regelnummer en of
    # het cursief staat; een formule is één FORMULE-teken, een blokgrens een '\n'.
    stroom: str = ''
    stroom_regel: list[int] = field(default_factory=list)
    stroom_cursief: list[bool] = field(default_factory=list)
    stroom_tabel: list[bool] = field(default_factory=list)
    math_spans: int = 0          # <span class="math ..."> (TeX voor MathJax/KaTeX)
    math_elementen: int = 0      # <math> (MathML)
    renderer: set[str] = field(default_factory=set)   # 'mathjax', 'katex' -- geladen?


class _Lezer(HTMLParser):
    def __init__(self):
        super().__init__(convert_charrefs=True)
        self.l = Lezing()
        self.skip = 0
        self.code = 0
        self.cursief = 0
        self.tabelcel = 0
        self.mathml = 0
        self.annot = 0
        self.titel = 0
        self.spans: list[bool] = []   # per open <span>: is het een math-span?
        self.in_mathspan = 0
        self._sb: list[str] = []
        self._sr: list[int] = []
        self._sc: list[bool] = []
        self._st: list[bool] = []
        self._mathspan_buf: list[str] = []
        self._mathspan_regel = 0

    # -- de doorlopende stroom ------------------------------------------------
    def _stroom(self, tekst: str, regel: int):
        for ch in tekst:
            self._sb.append(ch)
            if ch == '\n':
                regel += 1
            self._sr.append(regel)
            self._sc.append(self.cursief > 0)
            self._st.append(self.tabelcel > 0)

    def _grens(self):
        if self._sb and self._sb[-1] != '\n':
            self._sb.append('\n')
            self._sr.append(self.getpos()[0])
            self._sc.append(False)
            self._st.append(False)

    # -- tags -----------------------------------------------------------------
    def handle_starttag(self, tag, attrs):
        a = dict(attrs)
        if tag in ('script', 'link'):
            src = (a.get('src') or a.get('href') or '').lower()
            if 'mathjax' in src:
                self.l.renderer.add('mathjax')
            if 'katex' in src:
                self.l.renderer.add('katex')
        if tag in OVERSLAAN:
            if tag not in LEEG:
                self.skip += 1
            return
        if self.skip:
            return
        regel = self.getpos()[0]
        for k in ZICHTBARE_ATTR:
            v = a.get(k)
            if v and v.strip():
                self.l.stukken.append(Stuk(regel, 'attr', v, attr=k))
        if tag in BLOK and not self.in_mathspan:
            self._grens()
        if tag in LEEG:
            return
        if tag in CODE:
            if not self.code and not self.in_mathspan and not self.mathml:
                self._stroom(CODETEKEN, regel)
            self.code += 1
        elif tag in CURSIEF:
            self.cursief += 1
        elif tag in ('td', 'th'):
            self.tabelcel += 1
        elif tag == 'math':
            self.mathml += 1
            self.l.math_elementen += 1
            if not self.in_mathspan:
                self._stroom(FORMULE, regel)
        elif tag in ('annotation', 'annotation-xml'):
            self.annot += 1
        elif tag == 'title':
            self.titel += 1
        elif tag == 'span':
            klassen = (a.get('class') or '').split()
            is_math = 'math' in klassen and ('inline' in klassen or 'display' in klassen)
            self.spans.append(is_math)
            if is_math:
                self.l.math_spans += 1
                if not self.in_mathspan:
                    self._stroom(FORMULE, regel)
                    self._mathspan_buf = []
                    self._mathspan_regel = regel
                self.in_mathspan += 1

    def handle_endtag(self, tag):
        if tag in OVERSLAAN:
            if tag not in LEEG:
                self.skip = max(0, self.skip - 1)
            return
        if self.skip:
            return
        if tag in CODE:
            self.code = max(0, self.code - 1)
        elif tag in CURSIEF:
            self.cursief = max(0, self.cursief - 1)
        elif tag in ('td', 'th'):
            self.tabelcel = max(0, self.tabelcel - 1)
        elif tag == 'math':
            self.mathml = max(0, self.mathml - 1)
        elif tag in ('annotation', 'annotation-xml'):
            self.annot = max(0, self.annot - 1)
        elif tag == 'title':
            self.titel = max(0, self.titel - 1)
        elif tag == 'span' and self.spans:
            if self.spans.pop():
                self.in_mathspan -= 1
                if not self.in_mathspan:
                    self.l.stukken.append(Stuk(self._mathspan_regel, 'tex',
                                               ''.join(self._mathspan_buf)))
        if tag in BLOK and not self.in_mathspan:
            self._grens()

    def handle_startendtag(self, tag, attrs):
        # <br/>, <img .../>: geen inhoud, wel attributen en een blokgrens
        self.handle_starttag(tag, attrs)
        if tag not in LEEG:
            self.handle_endtag(tag)

    def handle_data(self, data):
        if self.skip:
            # Quarto en bookdown laden MathJax vaak met een scriptje dat zelf een
            # <script src=...> aanmaakt; de bron staat dan alleen in de scripttekst.
            for m in RENDERER_URL.finditer(data):
                self.l.renderer.add(m.group(1).lower())
            return
        if not data:
            return
        regel = self.getpos()[0]
        if self.in_mathspan:
            self._mathspan_buf.append(data)
            return
        if self.annot:
            self.l.annotaties.append(Stuk(regel, 'annotatie', data))
            return
        if self.mathml:
            if data.strip():
                self.l.stukken.append(Stuk(regel, 'mathml', data))
            return
        if self.titel:
            self.l.stukken.append(Stuk(regel, 'titel', data))
            return
        if self.code:
            self.l.stukken.append(Stuk(regel, 'code', data))
            return
        soort = 'tabel' if self.tabelcel else 'proza'
        self.l.stukken.append(Stuk(regel, soort, data, self.cursief > 0))
        self._stroom(data, regel)

    def close(self):
        super().close()
        self.l.stroom = ''.join(self._sb)
        self.l.stroom_regel = self._sr
        self.l.stroom_cursief = self._sc
        self.l.stroom_tabel = self._st


def lees(tekst: str) -> Lezing:
    """Lees één bladzij. `tekst` is de HTML als str."""
    p = _Lezer()
    p.feed(tekst)
    p.close()
    return p.l


def kort(s: str, n: int = 110) -> str:
    s = ' '.join(s.split())
    return s if len(s) <= n else s[:n - 1] + '…'


def omgeving(s: str, b: int, e: int, breed: int = 45) -> str:
    """Het stukje rond s[b:e], op één regel, de vondst tussen »«."""
    a = max(0, b - breed)
    z = min(len(s), e + breed)
    uit = s[a:b] + '»' + s[b:e] + '«' + s[e:z]
    return kort(uit.replace(FORMULE, '⟨formule⟩').replace(CODETEKEN, '⟨code⟩'), 200)
