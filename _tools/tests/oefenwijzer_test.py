#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""oefenwijzer_test.py — vult _tools/oefenwijzer.py de wegwijzers in zoals afgesproken,
en bijt zijn wachter waar hij moet?

    python3 _tools/tests/oefenwijzer_test.py

Elk geval draait het echte script als losse aanroep, op een kladsite in een tijdelijke
map. Het gereedschap (oefenwijzer.py, oefenwijzer_proef.py, taalparen.tsv en de stand
per regel) wordt eerst naar <tijdelijk>/_tools/ gekopieerd: zo kan een geval een andere
stand per regel zetten zonder het echte bestand aan te raken.

DE ZIJBALKEN IN DE KLADSITE ZIJN NAGEMAAKT, in de vorm die Quarto bouwt (een <nav
id="quarto-sidebar">, sectiekoppen "H4 · …" / "Chapter 4 · …" in <span
class="menu-text">, de oefenbladzijden eronder als href). Waarom niet de echte: de eerste
versie van deze toets nam ze uit de repo, en twee gevallen zakten een uur later, toen
de wachtrij het Engelse R-hoofdstuk 4 perste (en_r_h4, 5-12-2026, 11:03). Een toets die
rood wordt omdat het werk opschiet, meet het werk en niet het script. Hier staan dus
vaste standen: Nederlands H0–H12 voor alle drie, Engels R H0–H3 en JASP H0–H5.
Dat het script de ECHTE zijbalken kan lezen, toetst C1 apart, op de repo zelf.

De mutatieproef (oefenwijzer_mutatieproef.sh) geeft met OEFENWIJZER_GEREEDSCHAP een map
met kreupele kopieën; dan moet hier minstens één geval zakken.

WAT HET EIST
  vul (adressen vol, https://countcamp.org/…, zoals het lab ze schrijft)
    A1  H4: de JASP-link naar de Engelse oefening (hreflang="en", geen label); R en SPSS
        naar de Nederlandse, met hreflang="nl" en "(in Dutch)"
    A2  het label komt vóór een slotpijl "→"
    A3  een tweede vul verandert geen byte; vul --controleer zegt dan afloop 0
    A4  krijgt het Engelse R-boek een hoofdstuk 4, dan wordt de R-link Engels en gaat het
        label eraf -- zonder dat iemand de bladzij aanraakt; en weer terug
    A5  vul --controleer op een verouderde bladzij: afloop 1, en schrijft niets
    A6  een onbekend data-oefenboek: afloop 1, NIET INGEVULD, de link blijft staan
    A7  twee wegwijzers voor hetzelfde boek in één hoofdstuk: afloop 1, gezegd
    A8  een wegwijzer in een <script> of in HTML-commentaar: onaangeroerd
    A9  een Nederlands hoofdstuk (manuscript/h4.html) met een wegwijzer: geen byte anders
    A10 geen enkele wegwijzer: afloop 0, en hij zegt dat
    A11 de rest van de bladzij (de stempel van het lab na </html>) blijft byte voor byte
    A12 H0: de eerste bladzij onder "H0 ·" is installatie.html, niet een blok
  wacht
    B1  R4 (Engels) zakt vóór vul en is groen erna; het Nederlandse hoofdstuk telt niet mee
    B2  met R4 op blokkeert: afloop 1 vóór vul, 0 erna
    B3  R3 blokkeert (de echte stand): "(in Dutch)" bij een Engels doel geeft afloop 1
    B4  een regel die waarschuwt en op nul staat: "KAN BLOKKEREN"
    B5  een stand zonder R2: afloop 3
    B6  een Nederlandse zijbalk zonder herkenbaar H7: BLIND, met H7 erbij; afloop 3 als R4
        blokkeert, 0 (maar hardop) als hij waarschuwt
    B7  het boekoverzicht: een kaart op het vangnet terwijl het Engelse boek er is, en een
        overzicht zonder enige kaart met data-oefenboek, zakken allebei voor R4; een kaart
        met een vol adres naar het goede boek zakt niet
    B8  R1, R2 en R5 vangen elk hun eigen geval, met de bladzij erbij
    B9  de link "naar de echte site" in de proefdrukbalk telt niet voor R1 en R2 (zonder
        dit zakte elke Engelse bladzij van een spooksite, gemeten 5-12-2026)
  de echte zijbalken
    C1  op de repo zelf: geen BLIND, en elk Nederlands broertje heeft een kaart

Afloop: 0 alles goed, 1 minstens één geval zakt, 3 kon niet kijken.
"""
from __future__ import annotations

import os
import re
import shutil
import subprocess
import sys
import tempfile

REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
GEREEDSCHAP = os.environ.get("OEFENWIJZER_GEREEDSCHAP") or os.path.join(REPO, "_tools")
DEELS = ("oefenwijzer.py", "oefenwijzer_proef.py")
ECHT = os.path.join(REPO, "_tools")
SITE = "https://countcamp.org/"
NL = list(range(13))
EN = {"r": list(range(4)), "jasp": list(range(6))}

fout = 0
n = 0


def uitslag(goed: bool, wat: str, extra: str = "") -> None:
    global fout, n
    n += 1
    print(("ok    " if goed else "FOUT  ") + wat + ("" if goed or not extra else f"\n        {extra[:700]}"))
    fout += not goed


def schrijf(pad: str, tekst: str) -> None:
    os.makedirs(os.path.dirname(pad), exist_ok=True)
    with open(pad, "w", encoding="utf-8", newline="") as f:
        f.write(tekst)


def lees(pad: str) -> str:
    with open(pad, encoding="utf-8", newline="") as f:
        return f.read()


def bladzijden(h: int) -> list[str]:
    return ["installatie.html", "20_blokken/blok_voor_je_begint.html"] if h == 0 else \
           [f"20_blokken/blok_h{h}.html", f"20_blokken/blok_h{h}b.html"]


def voorpagina(taal: str, hoofdstukken, tekst: str = "", kapot: tuple = ()) -> str:
    """Een voorpagina met een zijbalk in Quarto's vorm. kapot: hoofdstukken waarvan de kop
    niet te herkennen is ("H7 – …" in plaats van "H7 · …")."""
    kop = "H{n}{s}Titel {n}" if taal == "nl" else "Chapter {n}{s}Title {n}"
    d = ['<nav id="quarto-sidebar" class="sidebar collapse"><div class="sidebar-menu-container"><ul class="list-unstyled">',
         '<li class="sidebar-item"><a href="./index.html" class="sidebar-link"><span class="menu-text">Start</span></a></li>']
    for h in hoofdstukken:
        s = " – " if h in kapot else " · "
        d.append('<li class="sidebar-item sidebar-item-section"><div class="sidebar-item-container">'
                 f'<a class="sidebar-item-text sidebar-link text-start"><span class="menu-text">{kop.format(n=h, s=s)}</span></a>'
                 '</div><ul class="list-unstyled sidebar-section depth2">')
        for i, b in enumerate(bladzijden(h), 1):
            d.append(f'<li class="sidebar-item"><a href="./{b}" class="sidebar-item-text sidebar-link">'
                     f'<span class="menu-text">{"Oefening" if taal == "nl" else "Exercise"} {h}.{i}</span></a></li>')
        d.append("</ul></li>")
    naslag = "Naslag" if taal == "nl" else "Reference"
    d.append(f'<li class="sidebar-item sidebar-item-section"><a class="sidebar-item-text"><span class="menu-text">{naslag}'
             '</span></a><ul><li class="sidebar-item"><a href="./91_datasets.html" class="sidebar-link">'
             '<span class="menu-text">Datasets</span></a></li></ul></li></ul></div></nav>')
    return f'<!DOCTYPE html>\n<html lang="{taal}"><body>\n{"".join(d)}\n<main>{tekst}</main></body></html>\n'


STEMPEL = "\n<!-- countcamp-publicatie H4 bron-hash=" + "a" * 64 + " geleverd=2026-12-05T10:00:00 -->\n"
VANG_EN = SITE + "en/workbooks/index.html#with-the-book"


def hoofdstuk(lang: str, binnen: str) -> str:
    return (f'<!DOCTYPE html>\n<html lang="{lang}"><head><title>h</title></head><body>\n'
            f'<main class="content" id="quarto-document-content">\n{binnen}\n</main>\n'
            f"<script>var t = '<a href=\"x.html\" data-oefenboek=\"r\">R</a>';</script>\n"
            f'<!-- <a href="{VANG_EN}" data-oefenboek="jasp">oud</a> -->\n'
            f"</body></html>{STEMPEL}")


WEGWIJZERS_EN = (f'<p>Do it yourself? <a href="{VANG_EN}" data-oefenboek="r" hreflang="en">R</a> · '
                 f'<a href="{VANG_EN}" data-oefenboek="jasp" hreflang="en">JASP</a> · '
                 f'<a class="x" href="{VANG_EN}" data-oefenboek="spss">SPSS →</a></p>')
WEGWIJZERS_NL = f'<p>Zelf doen? <a href="{SITE}oefenboeken/index.html#bij-het-boek" data-oefenboek="r" hreflang="nl">R</a></p>'


class Proef:
    def __init__(self, stand: dict | None = None):
        self.t = tempfile.mkdtemp(prefix="oefenwijzer_test_")
        self.tools = os.path.join(self.t, "_tools")
        os.makedirs(self.tools)
        for f in DEELS:
            shutil.copy(os.path.join(GEREEDSCHAP, f), self.tools)
        shutil.copy(os.path.join(ECHT, "taalparen.tsv"), self.tools)
        regels = lees(os.path.join(ECHT, "oefenwijzer_regels.tsv"))
        for r, s in (stand or {}).items():
            if s is None:
                regels = re.sub(rf"(?m)^{r}\t.*\n", "", regels)
            else:
                regels = re.sub(rf"(?m)^{r}\t\w+", f"{r}\t{s}", regels)
        schrijf(os.path.join(self.tools, "oefenwijzer_regels.tsv"), regels)
        self.site = os.path.join(self.t, "site")
        for b in ("r", "jasp", "spss"):
            self.zijbalk(b, "nl", NL)
        for b, hs in EN.items():
            self.zijbalk(b, "en", hs)
        for k in NL:
            schrijf(self.pad(f"manuscript/h{k}.html"), '<html lang="nl"><body>leeg</body></html>')
        schrijf(self.pad("manuscript/h4.html"), hoofdstuk("nl", WEGWIJZERS_NL))
        schrijf(self.pad("en/book/h4.html"), hoofdstuk("en", WEGWIJZERS_EN))
        schrijf(self.pad("en/book/index.html"), '<html lang="en"><body><main>'
                '<h3><a href="../workbooks/r/index.html" data-oefenboek="r" hreflang="en">R</a></h3>'
                '<h3><a href="../workbooks/jasp/index.html" data-oefenboek="jasp" hreflang="en">JASP</a></h3>'
                '<h3><a href="../../oefenboeken/broertjes/spss/index.html" data-oefenboek="spss" hreflang="nl">'
                'SPSS <span class="cc-oefen-nl">(in Dutch)</span></a></h3></main></body></html>')

    def zijbalk(self, b: str, taal: str, hs, tekst: str = "", kapot: tuple = ()):
        voor = f"oefenboeken/broertjes/{b}/index.html" if taal == "nl" else f"en/workbooks/{b}/index.html"
        if b == "jasp" and taal == "en" and not tekst:
            tekst = "<p>This English edition covers chapters 0 to 3.</p>"
        schrijf(self.pad(voor), voorpagina(taal, hs, tekst, kapot))

    def pad(self, rel: str) -> str:
        return os.path.join(self.site, rel)

    def draai(self, *args) -> tuple[int, str]:
        r = subprocess.run([sys.executable, os.path.join(self.tools, "oefenwijzer.py"), *args],
                           capture_output=True, text=True, timeout=300)
        return r.returncode, r.stdout + r.stderr

    def vul(self, *extra):
        return self.draai("vul", "--site", self.site, *extra)

    def wacht(self):
        return self.draai("wacht", self.site)

    def weg(self):
        shutil.rmtree(self.t, ignore_errors=True)


def link(t: str, boek: str) -> str:
    """De eerste wegwijzer voor boek in t (niet in script of commentaar)."""
    s = re.sub(r"(?is)<script\b.*?</script>|<!--.*?-->", "", t)
    m = re.search(r'<a\b[^>]*data-oefenboek="%s"[^>]*>.*?</a>' % re.escape(boek), s, re.S)
    return m.group(0) if m else ""


def regel(uit: str, r: str) -> int:
    m = re.search(rf"^\s*{r} \[\w+\] .*?: (\d+) gezakt", uit, re.M)
    return int(m.group(1)) if m else -1


def main() -> int:
    for f in DEELS:
        if not os.path.isfile(os.path.join(GEREEDSCHAP, f)):
            print(f"KON NIET KIJKEN: {os.path.join(GEREEDSCHAP, f)} ontbreekt")
            return 3

    # ---------------------------------------------------------------- vul ----
    p = Proef()
    nl_voor = lees(p.pad("manuscript/h4.html"))
    rc_w0, uit_w0 = p.wacht()
    code, uit = p.vul()
    t = lees(p.pad("en/book/h4.html"))
    r, j, s = link(t, "r"), link(t, "jasp"), link(t, "spss")
    uitslag(code == 0, f"A1 vul geeft afloop 0 (kreeg {code})", uit)
    uitslag(f'href="{SITE}oefenboeken/broertjes/r/20_blokken/blok_h4.html"' in r
            and 'hreflang="nl"' in r and '<span class="cc-oefen-nl">(in Dutch)</span>' in r,
            "A1 R (Engels tot H3) → de Nederlandse oefening van H4, vol adres, hreflang=\"nl\", met (in Dutch)", r)
    uitslag(f'href="{SITE}en/workbooks/jasp/20_blokken/blok_h4.html"' in j
            and 'hreflang="en"' in j and "in Dutch" not in j,
            "A1 JASP (Engels tot H5) → de Engelse oefening van H4, hreflang=\"en\", zonder label", j)
    uitslag(f'href="{SITE}oefenboeken/broertjes/spss/20_blokken/blok_h4.html"' in s
            and 'hreflang="nl"' in s and 'class="x"' in s,
            "A1 SPSS (zonder hreflang in de bron) → Nederlands, hreflang erbij, andere attributen blijven", s)
    uitslag(s.endswith('>SPSS <span class="cc-oefen-nl">(in Dutch)</span> →</a>'), "A2 het label staat vóór de slotpijl", s)
    uitslag(t.endswith(STEMPEL), "A11 de stempel van het lab na </html> staat er nog, byte voor byte")
    uitslag("<script>var t = '<a href=\"x.html\" data-oefenboek=\"r\">R</a>';</script>" in t
            and f'<!-- <a href="{VANG_EN}" data-oefenboek="jasp">oud</a> -->' in t,
            "A8 een wegwijzer in een script of in HTML-commentaar blijft onaangeroerd")
    uitslag(lees(p.pad("manuscript/h4.html")) == nl_voor, "A9 het Nederlandse hoofdstuk: geen byte anders")
    code2, uit2 = p.vul()
    uitslag(lees(p.pad("en/book/h4.html")) == t and code2 == 0, "A3 een tweede vul verandert geen byte", uit2)
    code3, uit3 = p.vul("--controleer")
    uitslag(code3 == 0 and "0 bladzij(den) zou(den) veranderen" in uit3, f"A3 vul --controleer na vul: afloop 0 (kreeg {code3})", uit3)

    # ------------------------------------------------------------- wacht ----
    rc_w1, uit_w1 = p.wacht()
    uitslag(regel(uit_w0, "R4") >= 3 and regel(uit_w1, "R4") == 0,
            f"B1 R4 (Engels): {regel(uit_w0, 'R4')} vóór vul, {regel(uit_w1, 'R4')} erna (moet ≥ 3, dan 0)", uit_w1)
    uitslag("manuscript/h4.html" not in uit_w1, "B1 het Nederlandse hoofdstuk telt niet mee in R4 (dat is van het lab)")
    uitslag(rc_w0 == 0 and rc_w1 == 0, f"B1 R4 waarschuwt: afloop 0 vóór en na (kreeg {rc_w0}, {rc_w1})")
    uitslag(regel(uit_w1, "R5") == 1 and "en/workbooks/jasp/index.html: zegt 'chapters 0 to 3', de zijbalk loopt tot 5" in uit_w1,
            "B8 R5: de JASP-voorpagina zegt 'chapters 0 to 3', de zijbalk loopt tot 5", uit_w1)
    uitslag("KAN BLOKKEREN: R4" in uit_w1 and "KAN BLOKKEREN: R3" not in uit_w1,
            "B4 R4 op nul en waarschuwend: KAN BLOKKEREN (R3 blokkeert al, en wordt niet genoemd)", uit_w1)
    p.weg()

    # A4: het Engelse R-boek krijgt hoofdstuk 4, en daarna weer niet
    p = Proef()
    p.vul()
    p.zijbalk("r", "en", list(range(5)))
    p.vul()
    r = link(lees(p.pad("en/book/h4.html")), "r")
    uitslag(f'href="{SITE}en/workbooks/r/20_blokken/blok_h4.html"' in r and 'hreflang="en"' in r and "in Dutch" not in r,
            "A4 met een Engels R-hoofdstuk 4 wordt de R-link Engels, het label gaat eraf", r)
    p.zijbalk("r", "en", EN["r"])
    p.vul()
    r = link(lees(p.pad("en/book/h4.html")), "r")
    uitslag(r.count("cc-oefen-nl") == 1 and 'hreflang="nl"' in r, "A4 zonder dat hoofdstuk weer Nederlands, één label", r)
    p.weg()

    # A5: --controleer op een verouderde bladzij
    p = Proef()
    voor = lees(p.pad("en/book/h4.html"))
    code, uit = p.vul("--controleer")
    uitslag(code == 1 and lees(p.pad("en/book/h4.html")) == voor and "1 bladzij(den) zou(den) veranderen" in uit,
            f"A5 vul --controleer op een bladzij met wegwijzers op het vangnet: afloop 1, niets geschreven (kreeg {code})", uit)
    p.weg()

    # A6, A7, A10, A12
    p = Proef()
    schrijf(p.pad("en/book/h4.html"), hoofdstuk("en", WEGWIJZERS_EN + f'<p><a href="{VANG_EN}" data-oefenboek="stata">Stata</a></p>'))
    code, uit = p.vul()
    st = link(lees(p.pad("en/book/h4.html")), "stata")
    uitslag(code == 1 and "NIET INGEVULD" in uit and 'data-oefenboek="stata" kent dit script niet' in uit
            and f'href="{VANG_EN}"' in st, f"A6 een onbekend data-oefenboek: afloop 1, gezegd, link blijft (kreeg {code})", uit)
    schrijf(p.pad("en/book/h4.html"), hoofdstuk("en", WEGWIJZERS_EN + WEGWIJZERS_EN.replace("Do it", "Again")))
    code, uit = p.vul()
    uitslag(code == 1 and '2 wegwijzers met data-oefenboek="r" in één hoofdstuk' in uit,
            f"A7 twee wegwijzers voor hetzelfde boek: afloop 1, gezegd (kreeg {code})", uit)
    schrijf(p.pad("en/book/h4.html"), hoofdstuk("en", "<p>Nothing here.</p>"))
    code, uit = p.vul()
    uitslag(code == 0 and "geen enkele wegwijzer" in uit, f"A10 geen wegwijzers: afloop 0, en hij zegt het (kreeg {code})", uit)
    schrijf(p.pad("en/book/h0.html"), hoofdstuk("en", WEGWIJZERS_EN))
    p.vul()
    s0 = link(lees(p.pad("en/book/h0.html")), "spss")
    uitslag(f'href="{SITE}oefenboeken/broertjes/spss/installatie.html"' in s0,
            "A12 H0: de eerste bladzij onder \"H0 ·\" (installatie.html)", s0)
    p.weg()

    # B2: R4 blokkeert
    p = Proef({"R4": "blokkeert"})
    c0, u0 = p.wacht()
    p.vul()
    c1, u1 = p.wacht()
    uitslag(c0 == 1 and c1 == 0, f"B2 R4 op blokkeert: afloop 1 vóór vul, 0 erna (kreeg {c0}, {c1})", u0 if c0 != 1 else u1)
    p.weg()

    # B3: R3 blokkeert met de echte stand
    p = Proef()
    p.vul()
    schrijf(p.pad("en/r3.html"), '<html lang="en"><body><main><a href="workbooks/r/index.html">'
            "The R practice book (in Dutch)</a></main></body></html>")
    c, u = p.wacht()
    uitslag(c == 1 and regel(u, "R3") == 1 and "en/r3.html" in u,
            f"B3 R3 blokkeert: \"(in Dutch)\" bij een Engels doel geeft afloop 1 (kreeg {c})", u)
    p.weg()

    # B5: een stand zonder R2
    p = Proef({"R2": None})
    c, u = p.wacht()
    uitslag(c == 3 and "R2" in u, f"B5 een stand zonder R2: afloop 3 (kreeg {c})", u)
    p.weg()

    # B6: een Nederlandse zijbalk zonder herkenbaar H7
    for stand, verwacht in (("waarschuwt", 0), ("blokkeert", 3)):
        p = Proef({"R4": stand})
        p.vul()
        p.zijbalk("r", "nl", NL, kapot=(7,))
        c, u = p.wacht()
        uitslag(c == verwacht and "BLIND" in u and "niet herkend: H7" in u,
                f"B6 R4 {stand}, zijbalk zonder herkenbaar H7: BLIND met H7, afloop {verwacht} (kreeg {c})", u)
        p.weg()

    # B7: het boekoverzicht
    p = Proef()
    p.vul()
    schrijf(p.pad("en/book/index.html"), '<html lang="en"><body><main>'
            '<h3><a href="../workbooks/index.html#with-the-book" data-oefenboek="r" hreflang="en">R</a></h3>'
            "</main></body></html>")
    c, u = p.wacht()
    uitslag("en/book/index.html: de kaart R wijst naar en/workbooks/index.html, terwijl en/workbooks/r/index.html er is" in u,
            "B7 een kaart op het vangnet terwijl het Engelse R-boek er is: R4", u)
    schrijf(p.pad("en/book/index.html"), f'<html lang="en"><body><main><h3><a href="{SITE}en/workbooks/r/index.html" '
            'data-oefenboek="r" hreflang="en">R</a></h3></main></body></html>')
    c, u = p.wacht()
    uitslag("en/book/index.html" not in u, "B7 een kaart met een vol adres naar het Engelse R-boek: geen zakker", u)
    schrijf(p.pad("en/book/index.html"), '<html lang="en"><body><main><h3><a href="../workbooks/r/index.html">R</a></h3>'
            "</main></body></html>")
    c, u = p.wacht()
    uitslag("geen enkele oefenboekkaart met data-oefenboek" in u, "B7 een overzicht zonder data-oefenboek: R4", u)
    p.weg()

    # B8: R1 en R2
    p = Proef()
    p.vul()
    schrijf(p.pad("en/rest.html"), '<html lang="en"><body><main>'
            '<a href="../oefenboeken/broertjes/r/index.html" hreflang="nl">the R book</a> '
            '<a href="../speeltjes/iets.html">a toy</a></main></body></html>')
    c, u = p.wacht()
    uitslag(regel(u, "R1") == 1 and "en/rest.html: „the R book” → oefenboeken/broertjes/r/index.html, terwijl "
            "en/workbooks/r/index.html bestaat" in u, "B8 R1: naar het Nederlandse R-boek terwijl het Engelse er is", u)
    uitslag(regel(u, "R2") == 1 and "en/rest.html: „a toy” → speeltjes/iets.html" in u,
            "B8 R2: naar een Nederlandse bladzij zonder hreflang=\"nl\"", u)
    uitslag(c == 0, f"B8 R1 en R2 waarschuwen: afloop 0 (kreeg {c})")
    p.weg()

    # B9: de proefdrukbalk van een spooksite is geen wegwijzer
    p = Proef()
    p.vul()
    schrijf(p.pad("en/balk.html"), '<html lang="en"><body><main><div class="spookbalk" role="status">'
            '<span class="spookbalk-thuis"><a href="https://countcamp.org">naar de echte site</a></span></div>'
            "<p>Nothing else.</p></main></body></html>")
    c, u = p.wacht()
    uitslag("en/balk.html" not in u and regel(u, "R1") == 0 and regel(u, "R2") == 0,
            "B9 de link in de proefdrukbalk (naar de Nederlandse thuispagina) telt niet voor R1 en R2", u)
    p.weg()

    # C1: de echte zijbalken van deze repo. Met het gereedschap uit de kladmap (Proef), want
    # daar staan de stand per regel en taalparen.tsv naast; in OEFENWIJZER_GEREEDSCHAP van de
    # mutatieproef staan ze niet, en dan zakte C1 bij elke mutatie en leek elke mutatie gevangen.
    if os.path.isfile(os.path.join(REPO, "oefenboeken/broertjes/r/index.html")):
        p = Proef()
        c, u = p.draai("wacht", REPO)
        p.weg()
        kaart = re.search(r"hoofdstukkaart: (.*)", u)
        uitslag("BLIND" not in u and kaart is not None and all(f"{b} nl H0–" in kaart.group(1) for b in ("R", "JASP", "SPSS")),
                "C1 de echte zijbalken in deze repo: geen BLIND, elk Nederlands broertje een kaart"
                + (f"   [{kaart.group(1)[:160]}]" if kaart else ""), u)
    else:
        uitslag(False, "C1 de echte zijbalken staan niet in deze repo (oefenboeken/broertjes/r/index.html) — niet gekeken")

    print()
    print(f"{n - fout} ok, {fout} fout, van {n}")
    return 0 if fout == 0 else 1


if __name__ == "__main__":
    sys.exit(main())
