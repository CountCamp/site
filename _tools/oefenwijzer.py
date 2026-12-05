#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""oefenwijzer.py — van elk Engels boekhoofdstuk naar de oefening van dát hoofdstuk, en
de wachter die een verouderde wegwijzer naar een oefenboek vangt.

    python3 _tools/oefenwijzer.py vul [--site <map>] [--controleer]
        vult in elk Engels boekhoofdstuk (en/book/h<n>.html) het adres in van elke
        wegwijzer die het lab daar zette: de Engelse oefening van dat hoofdstuk als die
        er is, anders de Nederlandse, met hreflang="nl" en "(in Dutch)". Met
        --controleer schrijft hij niets en zegt hij alleen wat er anders zou worden
        (afloop 1 als er iets anders zou worden).
    python3 _tools/oefenwijzer.py wacht [<wortel>]
        de vijf regels R1-R5 (voorstel §6.3) op een gebouwde site of op de repo, met per
        regel de stand uit _tools/oefenwijzer_regels.tsv: een regel die waarschuwt, zegt
        zijn zakkers; een regel die blokkeert, geeft afloop 1. Standaard: de repo.

WAAROM. Ben, 5-12-2026, op het voorstel _logs/VOORSTEL_oefenboek_wegwijzer_2026-12-05.md:
"1 t/m 7 allemaal Ja!". Het boek noemde een oefenboek 55 keer en linkte er nul keer heen
(P1); waar wel een link stond, typte iemand met de hand welk oefenboek in welke taal tot
welk hoofdstuk bestaat, en dat liep achter (P2, P3). Dus noemt een bladzij het BOEK en
kiest de bouw het ADRES, uit wat er al op schijf staat (voorstel §6.1, regel 1):

  * de zijbalk van elk gebouwd oefenboek zegt welke oefening bij welk hoofdstuk hoort
    ("H4 · …" / "Chapter 4 · …" → de bladzijden eronder);
  * dat het Engelse boek die bladzij heeft, zegt diezelfde Engelse zijbalk.

Het lezen staat in _tools/oefenwijzer_proef.py (lees_site, hoofdstukkaart, regels): één
lezing voor proef en wachter. Hier staan het invullen, de stand per regel en de dekking.

HET MERKTEKEN (afgesproken met spoor wegwijzer_lab, 5-12-2026, via het bord): een gewone
<a> met data-oefenboek="r", "jasp" of "spss", precies één per broertje per hoofdstuk. Het
lab zet hem in elk hoofdstuk, met als adres het VANGNET: de plank in de eigen taal (in het
Engels https://countcamp.org/en/workbooks/index.html#with-the-book). Draait dit script
niet, dan landt een lezer op de plank — nooit op een dode link of een link in de
verkeerde taal. VOLLE ADRESSEN, op verzoek van het lab: zijn toets boek/en/_en_toets.py
(toets 5) weigert elke lokale href in een Engelse hoofdstukbladzij, en de hoofdstukken
linken al zo (https://countcamp.org/manuscript/h3_grabbel.html). Dit script schrijft dus
ook https://countcamp.org/<pad>; de keuring (en_bouw.py, los_op) kijkt zo'n adres na als
een bladzij van de eigen site. Het hoofdstuk volgt uit de bestandsnaam
(h4.html), niet uit een attribuut: een tweede plek voor hetzelfde getal kan het
oneens zijn met de eerste. De linktekst is van het lab (de woorden zijn aan Ben en
Mieke); dit script verandert alleen href, hreflang en een eigen span
<span class="cc-oefen-nl">(in Dutch)</span> aan het eind binnen de <a>, vóór een
slotpijl "→". Die span zet het als het doel Nederlands is, en haalt het weg zodra het
Engels er is — zoals Wikipedia's {{ill}}-label vanzelf verdwijnt (voorstel §4).

ALLEEN ENGELS (voorstel §6.1, regel 2). Een Nederlandse wegwijzer wijst naar een
Nederlandse oefening, en die vult het lab zelf in: het heeft de kaart in dezelfde repo.
Dit script raakt geen enkele Nederlandse bladzij — de wachtrij van het Engelse spoor stopt
elke stap die Nederlandse uitvoer verandert.

STOPT NIETS. Kan vul een wegwijzer niet invullen (een onbekend boek, twee wegwijzers voor
hetzelfde boek in één hoofdstuk, een zijbalk die hij niet kan lezen), dan zegt hij dat
(afloop 1 of 3) en blijft die link op zijn vangnet. De persen gaan door: stoppen doen de
keuring en naar_buiten.sh, met `wacht` (R4: een hoofdstuk zonder link naar zijn oefening).

WAT DE WACHTER NIET ZIET (voorstel §6.3). Of een zin als "the rest in Dutch" nog klopt:
daarvoor geldt §6.1 regel 4, zulke zinnen niet schrijven. En hoofdstukken die hij in een
zijbalk niet herkent -- maar dat zegt hij dan, als BLIND, met welke hoofdstukken hij
mist: een Nederlandse zijbalk die minder hoofdstukken heeft dan het boek, een Engelse die
niet aaneen loopt vanaf 0, of een voorpagina waarvan hij de zijbalk niet kan lezen.

Afloop (huisafspraak): 0 schoon (een regel die waarschuwt, mag zakken) · 1 er is een gat
(een blokkerende regel zakt, of vul --controleer zou iets veranderen, of vul kon een
wegwijzer niet invullen) · 2 verkeerd aangeroepen · 3 kon niet kijken (geen bladzijden,
de stand of taalparen.tsv onleesbaar, of BLIND voor een regel die blokkeert). Stilte is
nooit groen: elke stap zegt hoeveel hij bekeek, met een voorbeeld.

Ontstaan: spoor wegwijzer_site, 5-12-2026. Getoetst door _tools/tests/oefenwijzer_test.py
en _tools/tests/oefenwijzer_mutatieproef.sh.
"""
from __future__ import annotations

import argparse
import collections
import os
import re
import sys
import urllib.parse

HIER = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(HIER)
sys.path.insert(0, HIER)
import oefenwijzer_proef as P  # noqa: E402

STAND = os.path.join(HIER, "oefenwijzer_regels.tsv")
REGELS = ("R1", "R2", "R3", "R4", "R5")
# R4 en R5 lezen de hoofdstukkaart: is die blind, dan zijn zij het ook.
KAARTREGELS = ("R4", "R5")
BOEK = {"r": "R", "jasp": "JASP", "spss": "SPSS"}
EN_BOEK = "en/book"
SITE = "https://countcamp.org/"
VANGNET_EN = SITE + "en/workbooks/index.html#with-the-book"

MERK = re.compile(r'<a\b(?P<attrs>[^>]*?\sdata-oefenboek="(?P<boek>[^"]*)"[^>]*)>(?P<inhoud>.*?)</a>', re.S)
LABEL = re.compile(r'\s*<span class="cc-oefen-nl">\s*\(in Dutch\)\s*</span>')
LABEL_HTML = '<span class="cc-oefen-nl">(in Dutch)</span>'
NIET_HIER = re.compile(r"(?is)<script\b.*?</script>|<!--.*?-->")


def lees(pad: str) -> str:
    with open(pad, encoding="utf-8", newline="") as f:
        return f.read()


# ------------------------------------------------------------- de kaart ----
def kaart_van_schijf(wortel: str):
    """De hoofdstukkaart uit alleen de voorpagina's van de broertjes: genoeg voor vul,
    zonder de hele site in te lezen."""
    site = {}
    for b in BOEK:
        for voor in (f"oefenboeken/broertjes/{b}/index.html", f"en/workbooks/{b}/index.html"):
            pad = os.path.join(wortel, voor)
            if os.path.isfile(pad):
                site[voor] = ("", [], lees(pad))
    return P.hoofdstukkaart(site), site


def boekhoofdstukken(wortel: str, site=None) -> set[int]:
    """Welke hoofdstukken het boek heeft: manuscript/h<n>.html (de Nederlandse pers zet ze
    daar), anders en/book/h<n>.html."""
    for map_ in ("manuscript", EN_BOEK):
        if site is not None:
            nrs = {int(m.group(1)) for p in site for m in [re.fullmatch(map_ + r"/h(\d+)\.html", p)] if m}
        else:
            d = os.path.join(wortel, map_)
            nrs = {int(m.group(1)) for f in (os.listdir(d) if os.path.isdir(d) else [])
                   for m in [re.fullmatch(r"h(\d+)\.html", f)] if m}
        if nrs:
            return nrs
    return set()


def dekking(kaart, voorpaginas, hfd: set[int]) -> tuple[list[str], list[str]]:
    """(regels om te tonen, BLIND-meldingen). voorpaginas: de paden die er staan."""
    toon, blind = [], []
    for b, naam in BOEK.items():
        for taal, voor in (("nl", f"oefenboeken/broertjes/{b}/index.html"), ("en", f"en/workbooks/{b}/index.html")):
            k = kaart.get((naam, taal), {})
            if voor not in voorpaginas:
                if taal == "nl":
                    blind.append(f"{voor} staat er niet: geen kaart voor {naam} in het Nederlands")
                continue
            if not k:
                blind.append(f"{voor}: geen enkel hoofdstuk herkend in de zijbalk (\"H<n> ·\" / \"Chapter <n> ·\") "
                             f"— veranderde de vorm van de zijbalk?")
                continue
            nrs = sorted(k)
            toon.append(f"{naam} {taal} H{nrs[0]}–H{nrs[-1]} ({len(nrs)} hoofdstuk(ken), "
                        f"{sum(len(v) for v in k.values())} oefenbladzijden)")
            if taal == "nl" and hfd - set(nrs):
                blind.append(f"{naam} nl: de zijbalk noemt {len(nrs)} van de {len(hfd)} hoofdstukken van het boek; "
                             f"niet herkend: {', '.join('H' + str(n) for n in sorted(hfd - set(nrs)))}")
            if taal == "en" and nrs != list(range(nrs[-1] + 1)):
                blind.append(f"{naam} en: de hoofdstukken lopen niet aaneen vanaf 0 ({', '.join(map(str, nrs))}) "
                             f"— een hoofdstuk niet herkend?")
    return toon, blind


def beste_doel(kaart, naam: str, n: int) -> str | None:
    """De oefening van hoofdstuk n in boek naam: de eerste bladzij onder dat hoofdstuk in
    de Engelse zijbalk, anders in de Nederlandse (voorstel §6.1, regel 3)."""
    for taal in ("en", "nl"):
        paden = kaart.get((naam, taal), {}).get(n)
        if paden:
            return paden[0]
    return None


def beste_voorpagina(bestaat, b: str) -> str | None:
    for voor in (f"en/workbooks/{b}/index.html", f"oefenboeken/broertjes/{b}/index.html"):
        if bestaat(voor):
            return voor
    return None


# ------------------------------------------------------------------ vul ----
def zet_attr(attrs: str, naam: str, waarde: str) -> str:
    rx = re.compile(r'(?<![\w-])' + naam + r'="[^"]*"')
    if rx.search(attrs):
        return rx.sub(f'{naam}="{waarde}"', attrs, count=1)
    return attrs + f' {naam}="{waarde}"'


def met_label(inhoud: str) -> str:
    """" (in Dutch)" aan het eind van de linktekst, vóór een slotpijl."""
    m = re.search(r"\s*→\s*$", inhoud)
    if m:
        return inhoud[:m.start()] + " " + LABEL_HTML + inhoud[m.start():]
    kaal = inhoud.rstrip()
    return kaal + " " + LABEL_HTML + inhoud[len(kaal):]


def merken(t: str):
    """Elke wegwijzer in t, behalve in een script of HTML-commentaar."""
    weg = [(m.start(), m.end()) for m in NIET_HIER.finditer(t)]
    return [m for m in MERK.finditer(t) if not any(a <= m.start() < b for a, b in weg)]


def doel_van(href: str, bron: str) -> str:
    """Het sitepad waar href op bladzij bron heen gaat: relatief of een vol countcamp.org-adres."""
    u = urllib.parse.urlsplit(urllib.parse.urljoin(SITE + bron, href))
    if u.netloc not in ("countcamp.org", "www.countcamp.org"):
        return href
    p = urllib.parse.unquote(u.path).lstrip("/")
    return p + "index.html" if p == "" or p.endswith("/") else p


def vul_tekst(t: str, n: int, kaart):
    """(nieuwe tekst, [ingevulde links], [fouten]) voor één hoofdstuk."""
    stukken, laatst, links, fouten = [], 0, [], []
    gezien = collections.Counter()
    for m in merken(t):
        b = m.group("boek")
        naam = BOEK.get(b)
        if naam is None:
            fouten.append(f'data-oefenboek="{b}" kent dit script niet (r, jasp of spss) — de link blijft zoals hij staat')
            continue
        gezien[b] += 1
        doel = beste_doel(kaart, naam, n)
        if doel is None:
            fouten.append(f"geen oefening voor hoofdstuk {n} in {naam}, in geen van beide zijbalken — de link blijft op "
                          f"zijn vangnet")
            continue
        taal = "en" if doel.startswith("en/") else "nl"
        attrs = zet_attr(zet_attr(m.group("attrs"), "href", SITE + doel), "hreflang", taal)
        inhoud = LABEL.sub("", m.group("inhoud"))
        if taal == "nl":
            inhoud = met_label(inhoud)
        stukken += [t[laatst:m.start()], f"<a{attrs}>{inhoud}</a>"]
        laatst = m.end()
        links.append({"boek": naam, "doel": doel, "taal": taal})
    for b, k in gezien.items():
        if k > 1:
            fouten.append(f'{k} wegwijzers met data-oefenboek="{b}" in één hoofdstuk (hoort 1) — allebei ingevuld, '
                          f"maar welke bedoelde het lab?")
    stukken.append(t[laatst:])
    return "".join(stukken), links, fouten


def cmd_vul(a) -> int:
    site = os.path.abspath(a.site)
    map_ = os.path.join(site, EN_BOEK)
    if not os.path.isdir(map_):
        print(f"oefenwijzer vul: {map_} bestaat niet — kon niet kijken")
        return 3
    hfd = sorted((int(m.group(1)), f) for f in os.listdir(map_) for m in [re.fullmatch(r"h(\d+)\.html", f)] if m)
    kaart, voor = kaart_van_schijf(site)
    toon, blind = dekking(kaart, set(voor), boekhoofdstukken(site))
    soort = "nagekeken (--controleer, er wordt niets geschreven)" if a.controleer else "ingevuld"
    print(f"oefenwijzer vul: {len(hfd)} Engelse boekhoofdstuk(ken) in {EN_BOEK}/, {soort}")
    print(f"  hoofdstukkaart uit de zijbalken: {'; '.join(toon) if toon else '(leeg)'}")
    for r in blind:
        print(f"  BLIND: {r}")
    met, links, anders, fouten = 0, [], [], []
    for n, f in hfd:
        pad = os.path.join(map_, f)
        oud = lees(pad)
        nieuw, ls, fs = vul_tekst(oud, n, kaart)
        met += bool(ls or fs)
        links += [dict(l, pad=f"{EN_BOEK}/{f}") for l in ls]
        fouten += [f"{EN_BOEK}/{f}: {x}" for x in fs]
        if nieuw != oud:
            anders.append(f"{EN_BOEK}/{f}")
            if not a.controleer:
                with open(pad, "w", encoding="utf-8", newline="") as fh:
                    fh.write(nieuw)
    talen = collections.Counter(l["taal"] for l in links)
    if not links and not fouten:
        print(f"  geen enkele wegwijzer (data-oefenboek) in {EN_BOEK}/h<n>.html — het lab zette ze er (nog) niet in; "
              f"R4 in `wacht` telt de gaten")
    else:
        vb = next((l for l in links if l["taal"] == "nl"), links[0] if links else None)
        print(f"  {len(links)} wegwijzer(s) in {met} hoofdstuk(ken): {talen['en']} naar een Engelse oefening, "
              f"{talen['nl']} naar een Nederlandse (in Dutch)"
              + (f" — bv. {vb['pad']} {vb['boek']} → {vb['doel']}" if vb else ""))
    werkw = "zou(den) veranderen" if a.controleer else "bijgewerkt"
    print(f"  {len(anders)} bladzij(den) {werkw}" + (f": {', '.join(anders[:6])}" + (" …" if len(anders) > 6 else "")
                                                   if anders else " (alles stond al goed)"))
    for x in fouten:
        print(f"  NIET INGEVULD: {x}")
    if fouten or (a.controleer and anders):
        return 1
    return 3 if blind else 0


# ---------------------------------------------------------------- wacht ----
def lees_stand(pad: str = STAND) -> dict[str, str]:
    stand = {}
    with open(pad, encoding="utf-8") as f:
        for i, regel in enumerate(f, 1):
            if regel.startswith("#") or not regel.strip():
                continue
            velden = regel.rstrip("\n").split("\t")
            if len(velden) < 2 or velden[1] not in ("waarschuwt", "blokkeert"):
                raise ValueError(f"{os.path.basename(pad)} regel {i}: {regel.strip()[:60]!r} — "
                                 f"verwacht <regel>\\twaarschuwt|blokkeert\\t<sinds>\\t<waarom>")
            stand[velden[0]] = velden[1]
    mist = [r for r in REGELS if r not in stand]
    if mist:
        raise ValueError(f"{os.path.basename(pad)} noemt {', '.join(mist)} niet")
    return stand


def r4_overzicht(site) -> list[str]:
    """Het Engelse boekoverzicht: wijst elke kaart met data-oefenboek naar de beste
    voorpagina (Engels als die er is)? Een kaart op het vangnet terwijl er een doel is, is
    een zakker van R4; geen enkele kaart ook (dan zijn ze weer met de hand getikt)."""
    p = f"{EN_BOEK}/index.html"
    if p not in site:
        return []
    ms = merken(site[p][2])
    if not ms:
        return [f"{p}: geen enkele oefenboekkaart met data-oefenboek — staan de kaarten weer met de hand? "
                f"(_tools/oefenboek_kaart_en.lua kiest het adres alleen bij data-oefenboek)"]
    uit = []
    for m in ms:
        b = m.group("boek")
        beste = beste_voorpagina(lambda x: x in site, b) if b in BOEK else None
        href = re.search(r'(?<![\w-])href="([^"]*)"', m.group("attrs"))
        doel = doel_van(href.group(1), p) if href else "?"
        if beste and doel != beste:
            uit.append(f"{p}: de kaart {BOEK[b]} wijst naar {doel}, terwijl {beste} er is")
    return uit


def oordeel(wortel: str) -> dict:
    """Alles wat `wacht` en de keuring nodig hebben: {"code", "regels" (te tonen), "gaten"}."""
    toon: list[str] = []
    try:
        stand = lees_stand()
    except (OSError, ValueError) as e:
        return {"code": 3, "regels": [f"de stand per regel is niet te lezen: {e} — kon niet oordelen"],
                "gaten": [f"oefenwijzer: de stand per regel is niet te lezen ({e})"]}
    site = P.lees_site(wortel)
    if not site:
        return {"code": 3, "regels": [f"geen enkele .html onder {wortel} — niet gekeken"],
                "gaten": [f"oefenwijzer: geen enkele bladzij onder {wortel} — niet gekeken"]}
    try:
        paren = P.lees_paren(site)
    except (OSError, ValueError) as e:
        return {"code": 3, "regels": [f"taalparen.tsv niet te lezen: {e}"],
                "gaten": [f"oefenwijzer: taalparen.tsv niet te lezen ({e})"]}
    kaart = P.hoofdstukkaart(site)
    gezakt = P.regels(site, paren, r4_talen=("en",), kaart=kaart)
    gezakt["R4"] = gezakt["R4"] + r4_overzicht(site)
    kaartregels, blind = dekking(kaart, set(site), boekhoofdstukken(wortel, site))
    en = sum(v[0] == "en" for v in site.values())
    toon.append(f"bekeken: {len(site)} bladzijden, waarvan {en} Engels; {len(paren)} taalparen")
    toon.append(f"hoofdstukkaart: {'; '.join(kaartregels) if kaartregels else '(leeg)'}")
    for r in blind:
        toon.append(f"BLIND ({', '.join(KAARTREGELS)} zien dit niet): {r}")
    uitleg = dict(P.UITLEG, R4="Engels boekhoofdstuk of -overzicht zonder link naar zijn oefening "
                               "(de Nederlandse helft is van het lab)")
    gaten, kan = [], []
    for r in REGELS:
        z = gezakt[r]
        toon.append(f"{r} [{stand[r]}] {uitleg[r]}: {len(z)} gezakt")
        toon += [f"    {x}" for x in z[:8]] + ([f"    … en {len(z) - 8} meer"] if len(z) > 8 else [])
        if stand[r] == "blokkeert":
            gaten += [f"oefenwijzer {r} ({uitleg[r]}): {x}" for x in z]
        elif not z and not (blind and r in KAARTREGELS):
            kan.append(r)
    blind_gaten = [f"oefenwijzer BLIND voor {r}, en {r} blokkeert: {b}"
                   for r in KAARTREGELS if stand[r] == "blokkeert" for b in blind]
    waarsch = [f"{r} {len(gezakt[r])}" for r in REGELS if stand[r] == "waarschuwt" and gezakt[r]]
    toon.append(f"oordeel: {sum(1 for r in REGELS if stand[r] == 'blokkeert')} regel(s) blokkeren "
                f"({', '.join(r for r in REGELS if stand[r] == 'blokkeert') or 'geen'}), {len(gaten)} zakker(s) daarin; "
                f"waarschuwen: {', '.join(waarsch) if waarsch else 'niets'}")
    for r in kan:
        toon.append(f"KAN BLOKKEREN: {r} staat op nul en waarschuwt nog — zet hem in _tools/oefenwijzer_regels.tsv op "
                    f"'blokkeert' (voorstel §6.3, punt 9)")
    code = 1 if gaten else (3 if blind_gaten else 0)
    return {"code": code, "regels": toon, "gaten": gaten + blind_gaten}


def cmd_wacht(a) -> int:
    wortel = os.path.abspath(a.wortel)
    o = oordeel(wortel)
    print(f"oefenwijzer wacht {wortel}")
    for r in o["regels"]:
        print("  " + r)
    if o["code"] == 1:
        print(f"  NIET GROEN: {len(o['gaten'])} zakker(s) in een regel die blokkeert")
    elif o["code"] == 3:
        print("  NIET GEMETEN: de wachter kon niet (helemaal) kijken — stilte is geen groen")
    else:
        print("  geen zakker in een regel die blokkeert")
    return o["code"]


def keur(site: str) -> tuple[list[str], list[str]]:
    """Voor en_bouw.py keur: (regels om te tonen, gaten)."""
    o = oordeel(site)
    return o["regels"], o["gaten"]


def main(argv=None) -> int:
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    sub = ap.add_subparsers(dest="cmd")
    v = sub.add_parser("vul")
    v.add_argument("--site", default=REPO)
    v.add_argument("--controleer", action="store_true")
    w = sub.add_parser("wacht")
    w.add_argument("wortel", nargs="?", default=REPO)
    a = ap.parse_args(argv)
    if a.cmd == "vul":
        return cmd_vul(a)
    if a.cmd == "wacht":
        return cmd_wacht(a)
    print(__doc__)
    return 2


if __name__ == "__main__":
    sys.exit(main())
