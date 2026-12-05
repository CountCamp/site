#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""oefenwijzer_proef.py — wie wijst waar naar een oefenboek, en klopt dat nog?

EEN PROEF, GEEN WACHTER. Hoort bij het voorstel
_tools/VOORSTEL_oefenboek_wegwijzer_2026-12-05.md (spoor oefenboek_wegwijzer). Het
verandert geen enkele bladzij. Het bestaat zodat elk getal in dat voorstel na te rekenen
is, en zodat de regels die het voorstel als wachter voorstelt al op de huidige site
kunnen proefdraaien.

SINDS 5-12-2026 (spoor wegwijzer_site) leest de echte wachter hiermee:
_tools/oefenwijzer.py importeert het lezen (lees_site, lees_paren, hoofdstukkaart) en de
vijf regels (regels(), hieronder) uit dit bestand, zodat proef en wachter nooit twee
lezingen van dezelfde site hebben. `wacht` hier blijft het meetinstrument van het
voorstel: beide talen van R4, geen stand per regel, afloop 1 bij elke zakker. De wachter
in de keuring en in naar_buiten.sh is `oefenwijzer.py wacht`. Verander je hier een
regel, dan verander je hem daar mee -- en de mutatieproef
(_tools/tests/oefenwijzer_mutatieproef.sh) knipt hier, omdat hij hier staat.

    python3 _tools/oefenwijzer_proef.py kruip [<map>]   haal countcamp.org binnen (alle
                                                        bladzijden die vanaf /, /en/ en de
                                                        sitemap te bereiken zijn) naar
                                                        <map>/pages/ (standaard
                                                        _site_en_werk/oefenwijzer, gitignored)
    python3 _tools/oefenwijzer_proef.py tel  <wortel>   de inventaris: elke link naar een
                                                        oefenboek, per soort, met één voorbeeld
    python3 _tools/oefenwijzer_proef.py wacht <wortel>  de voorgestelde regels R1-R5; afloop 1
                                                        als er één zakt

<wortel> is een map met bladzijden op hun sitepad: <map>/pages na `kruip`, of de repo
zelf (.) -- daar staan alle Engelse bladzijden als gebouwde HTML, maar de Nederlandse
Quarto-bladzijden (index.html, oefenboeken/index.html, manuscript/index.html) niet: die
bouwt de Action. `wacht` heeft genoeg aan de repo; `tel` is pas volledig op een kruip.

Het kruipen draait geen JavaScript, dus GoatCounter ziet het niet als bezoek.

Afloop (huisafspraak): 0 schoon · 1 er zakt een regel · 2 verkeerd aangeroepen ·
3 kon niet kijken (geen bladzijden, of taalparen.tsv onleesbaar). Stilte is nooit
groen: elke stap zegt hoeveel hij bekeek.
"""
from __future__ import annotations

import collections
import html
import os
import re
import sys
import threading
import queue
import time
import urllib.parse
import urllib.request
from html.parser import HTMLParser

HIER = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(HIER)
PAREN = os.path.join(HIER, "taalparen.tsv")
SITE = "https://countcamp.org/"
LEEG = {"area", "base", "br", "col", "embed", "hr", "img", "input", "link", "meta",
        "param", "source", "track", "wbr"}

# Welke map welk oefenboek is. Nederlands onder oefenboeken/, Engels onder en/workbooks/.
BOEKEN_NL = {"broertjes/r": "R", "broertjes/jasp": "JASP", "broertjes/spss": "SPSS",
             "ts": "TS", "mvda": "MVDA", "psychometrie": "PM", "ozp1": "OZP1",
             "ozp2": "OZP2", "ggz_vs": "GGZ-VS", "begrippen": "BEGRIPPEN"}
BOEKEN_EN = {"r": "R", "jasp": "JASP", "inferential-statistics": "TS",
             "psychometrics": "PM", "mvda": "MVDA"}
BROERTJES = ("R", "JASP", "SPSS")


# ------------------------------------------------------------------ kruip ----
def kruip(uit: str) -> int:
    os.makedirs(os.path.join(uit, "pages"), exist_ok=True)
    gezien, slot, rij, rijen = set(), threading.Lock(), queue.Queue(), []

    def norm(url):
        u = urllib.parse.urlsplit(url)
        if u.netloc not in ("countcamp.org", "www.countcamp.org"):
            return None
        pad = u.path or "/"
        if pad.startswith("/pr-preview/"):
            return None
        if pad.endswith("/"):
            pad += "index.html"
        if os.path.splitext(pad)[1].lower() not in ("", ".html", ".htm"):
            return None
        return "https://countcamp.org" + urllib.parse.quote(urllib.parse.unquote(pad))

    def zet(u):
        if u is None:
            return
        with slot:
            if u in gezien:
                return
            gezien.add(u)
        rij.put(u)

    with urllib.request.urlopen(SITE + "sitemap.xml", timeout=60) as r:
        sm = r.read().decode("utf-8")
    for loc in re.findall(r"<loc>([^<]+)</loc>", sm):
        zet(norm(loc))
    zet(norm(SITE)); zet(norm(SITE + "en/"))

    def werker():
        while True:
            try:
                u = rij.get(timeout=20)
            except queue.Empty:
                return
            try:
                req = urllib.request.Request(u, headers={"User-Agent": "countcamp-oefenwijzer/1"})
                with urllib.request.urlopen(req, timeout=60) as r:
                    st, eind, inhoud, soort = r.status, r.geturl(), r.read(), r.headers.get("Content-Type", "")
            except urllib.error.HTTPError as e:
                st, eind, inhoud, soort = e.code, u, b"", ""
            except Exception as e:  # noqa: BLE001 -- een kruipfout is een regel in de telling
                st, eind, inhoud, soort = "FOUT " + type(e).__name__, u, b"", ""
            pad = urllib.parse.unquote(urllib.parse.urlsplit(u).path).lstrip("/")
            with slot:
                rijen.append((u, str(st)))
            if inhoud and "html" in soort:
                doel = os.path.join(uit, "pages", pad)
                os.makedirs(os.path.dirname(doel), exist_ok=True)
                with open(doel, "wb") as f:
                    f.write(inhoud)
                for h in re.findall(r'<a\b[^>]*\bhref="([^"]+)"', inhoud.decode("utf-8", "replace")):
                    zet(norm(urllib.parse.urljoin(eind, html.unescape(h))))
            time.sleep(0.05)

    ws = [threading.Thread(target=werker) for _ in range(6)]
    for w in ws:
        w.start()
    for w in ws:
        w.join()
    niet200 = [r for r in rijen if r[1] != "200"]
    print(f"gekropen: {len(rijen)} adressen, waarvan {len(rijen) - len(niet200)} met status 200")
    for u, st in niet200:
        print(f"  {st}  {u}")
    return 0 if rijen else 3


# --------------------------------------------------------------- inlezen ----
class Bladzij(HTMLParser):
    """Elke <a href> met zijn plek (menubalk, zijbalk, voet, taalknop, tekst)."""

    def __init__(self):
        super().__init__(convert_charrefs=True)
        self.stapel, self.taal, self.links, self.a = [], "", [], None

    def plek(self):
        klassen = [set(c.lower().split()) for _, _, c in self.stapel]
        ids = [i.lower() for _, i, _ in self.stapel]
        tags = [t for t, _, _ in self.stapel]
        # De proefdrukbalk (_spooksite/banner.html, alleen in een proefdruk) linkt "naar de echte
        # site", de Nederlandse thuispagina. Telde hij als tekst, dan zakte elke Engelse bladzij van
        # een spooksite voor R1 en R2 (gemeten 5-12-2026 in de keuring van wegwijzer_site: R1 52 en
        # R2 74 op de spooksite, tegen 8 en 10 op de repo). Hij is geen wegwijzer van de bladzij.
        if any("spookbalk" in k for k in klassen):
            return "proefbalk"
        if "footer" in tags or any("nav-footer" in k for k in klassen):
            return "voet"
        if "quarto-header" in ids or any("navbar" in k for k in klassen):
            return "menubalk"
        if "quarto-sidebar" in ids or any("sidebar" in k for k in klassen):
            return "zijbalk"
        if any("page-navigation" in k for k in klassen):
            return "vorige-volgende"
        if any("taalwissel" in i for i in ids) or any(any("taal" in x for x in k) for k in klassen):
            return "taalknop"
        return "tekst"

    def handle_starttag(self, tag, attrs):
        a = dict(attrs)
        if tag == "html":
            self.taal = (a.get("lang") or "")[:2]
        if tag == "a" and a.get("href") is not None:
            self.a = {"href": a["href"], "hreflang": a.get("hreflang") or "", "plek": self.plek(), "tekst": []}
        if tag not in LEEG:
            self.stapel.append((tag, a.get("id") or "", a.get("class") or ""))

    def handle_endtag(self, tag):
        if tag == "a" and self.a is not None:
            self.a["tekst"] = re.sub(r"\s+", " ", "".join(self.a["tekst"])).strip()
            self.links.append(self.a)
            self.a = None
        if tag in LEEG:
            return
        for k in range(len(self.stapel) - 1, -1, -1):
            if self.stapel[k][0] == tag:
                del self.stapel[k:]
                break

    def handle_data(self, d):
        if self.a is not None:
            self.a["tekst"].append(d)


def lees_site(wortel: str):
    """{sitepad: (taal, [links], ruwe html)} voor elke .html onder wortel (zonder libs en werkkopieën)."""
    site = {}
    for dp, ds, fs in os.walk(wortel):
        ds[:] = [d for d in ds if d not in (".git", ".claude", "site_libs", "libs", "_site_en_werk", "_site",
                                            "_site_spook", "_site_en", "node_modules")
                 and not d.startswith("_proefdruk")]
        for f in fs:
            if not f.endswith(".html"):
                continue
            vol = os.path.join(dp, f)
            pad = os.path.relpath(vol, wortel).replace(os.sep, "/")
            with open(vol, encoding="utf-8", errors="replace") as fh:
                ruw = fh.read()
            b = Bladzij()
            try:
                b.feed(ruw)
            except Exception as e:  # noqa: BLE001
                print(f"LET OP: {pad} niet te lezen ({e})", file=sys.stderr)
            links = []
            bron = SITE + urllib.parse.quote(pad)
            for L in b.links:
                doel = urllib.parse.urljoin(bron, L["href"])
                u = urllib.parse.urlsplit(doel)
                if u.netloc in ("countcamp.org", "www.countcamp.org"):
                    p = urllib.parse.unquote(u.path).lstrip("/")
                    if p == "" or p.endswith("/"):
                        p += "index.html"
                    L["doel"] = p
                else:
                    L["doel"] = None
                links.append(L)
            site[pad] = (b.taal, links, ruw)
    return site


def lees_paren(site) -> dict[str, str]:
    paren = {}
    with open(PAREN, encoding="utf-8") as f:
        for regel in f:
            if regel.startswith("#") or not regel.strip():
                continue
            nl, en = regel.rstrip("\n").split("\t")[:2]
            if nl == "nl":
                continue
            if "<n>" in nl:
                for n in range(100):
                    a, b = nl.replace("<n>", str(n)), en.replace("<n>", str(n))
                    if b in site or os.path.exists(os.path.join(REPO, b)):
                        paren[a] = b
            else:
                paren[nl] = en
    return paren


def oefendoel(p: str | None):
    """(soort, boek, taal) als p een oefenboek, plank of handleiding is, anders None."""
    if not p:
        return None
    if p == "oefenboeken/index.html":
        return ("plank", "-", "nl")
    if p == "en/workbooks/index.html":
        return ("plank", "-", "en")
    if p == "oefenboeken/broertjes/index.html":
        return ("broertjes-overzicht", "-", "nl")
    if p.startswith("werkboeken/"):
        return ("oud adres", "-", "nl")
    if p.startswith("manuscript/handleiding/"):
        return ("handleiding", "HANDLEIDING", "nl")
    m = re.match(r"oefenboeken/(broertjes/[a-z]+|[a-z0-9_]+)/(.*)$", p)
    if m and m.group(1) in BOEKEN_NL:
        return ("voorpagina" if m.group(2) == "index.html" else "binnenpagina", BOEKEN_NL[m.group(1)], "nl")
    m = re.match(r"en/workbooks/([a-z\-]+)/(.*)$", p)
    if m and m.group(1) in BOEKEN_EN:
        return ("voorpagina" if m.group(2) == "index.html" else "binnenpagina", BOEKEN_EN[m.group(1)], "en")
    return None


def bronsoort(p: str) -> str:
    if p in ("index.html", "en/index.html"):
        return "thuispagina"
    if p in ("oefenboeken/index.html", "en/workbooks/index.html"):
        return "plank"
    if p in ("manuscript/index.html", "en/book/index.html"):
        return "boekoverzicht"
    if re.match(r"(manuscript|en/book)/h\d+\.html$", p):
        return "boekhoofdstuk"
    if p.startswith("speeltjes/") or p.startswith("en/toys/") or p.endswith("_grabbel.html"):
        return "speeltje"
    if oefendoel(p):
        return "oefenboekpagina"
    return "andere bladzij"


def hoofdstukkaart(site):
    """{(boek, taal): {hoofdstuk: [pad, ...]}} uit de zijbalk van de gebouwde voorpagina.
    Een sectiekop 'H4 · …' of 'Chapter 4 · …' opent een hoofdstuk; de links eronder horen erbij.
    Dit is de kaart die het voorstel als enige bron noemt: hij staat al in de bladzijden."""
    kaart = {}
    for (boek, taal), voor in (((b, "nl"), f"oefenboeken/broertjes/{b.lower()}/index.html") for b in BROERTJES):
        kaart[(boek, taal)] = _zijbalk(site, voor)
    # Elk broertje, ook als zijn Engelse boek er (nog) niet is: dan is zijn kaart leeg. Tot
    # 5-12-2026 alleen R en JASP; zo ziet de wachter een Engels SPSS-boek zodra het landt.
    for boek in BROERTJES:
        kaart[(boek, "en")] = _zijbalk(site, f"en/workbooks/{boek.lower()}/index.html")
    return kaart


def _zijbalk(site, voor):
    if voor not in site:
        return {}
    ruw = site[voor][2]
    i = ruw.find('id="quarto-sidebar"')
    j = ruw.find("</nav>", i)
    if i < 0:
        return {}
    map_ = os.path.dirname(voor)
    uit, h = {}, None
    for m in re.finditer(r'<span class="menu-text">(.*?)</span>|href="([^"]+)"', ruw[i:j], re.S):
        if m.group(1):
            t = html.unescape(re.sub(r"<.*?>", "", m.group(1))).strip()
            k = re.match(r"(?:H|Chapter )(\d+) ·", t)
            if k:
                h = int(k.group(1))
            elif re.match(r"(Naslag|Reference|Schud|Shuffle|Kiezen|Naast|Slot)", t) and not re.match(r"Slot", t):
                h = None
        elif m.group(2) and h is not None:
            href = m.group(2)
            if href.startswith("http") or href in ("./", "./index.html"):
                continue
            p = os.path.normpath(os.path.join(map_, href)).replace(os.sep, "/")
            if p not in uit.setdefault(h, []):
                uit[h].append(p)
    return uit


# -------------------------------------------------------------------- tel ----
def tel(wortel: str) -> int:
    site = lees_site(wortel)
    if not site:
        print(f"geen enkele .html onder {wortel} — niets geteld")
        return 3
    paren = lees_paren(site)
    nlinks = sum(len(v[1]) for v in site.values())
    print(f"gelezen: {len(site)} bladzijden, {nlinks} links (wortel {wortel})")

    rijen = []
    for bron, (taal, links, _) in site.items():
        bb = oefendoel(bron)
        for L in links:
            d = oefendoel(L["doel"])
            if not d or L["doel"] == bron:
                continue
            zelfde = bb is not None and bb[1] == d[1] and bb[2] == d[2] and d[1] != "-"
            rijen.append(dict(bron=bron, taal=taal, soort=bronsoort(bron), plek=L["plek"], tekst=L["tekst"],
                              doel=L["doel"], dsoort=d[0], boek=d[1], dtaal=d[2], zelfde=zelfde,
                              hreflang=L["hreflang"]))
    binnen = [r for r in rijen if r["zelfde"] and r["soort"] == "oefenboekpagina"]
    buiten = [r for r in rijen if r not in binnen]
    print(f"links naar een oefenboek, de plank of de handleiding: {len(rijen)}")
    pb = collections.Counter(r["plek"] for r in binnen)
    print(f"  binnen hetzelfde boek in dezelfde taal: {len(binnen)} "
          f"({', '.join(f'{k} {v}' for k, v in pb.most_common())})")
    print(f"  de rest — van buiten dat boek, of naar de andere taal: {len(buiten)} "
          f"(vanaf {len({r['bron'] for r in buiten})} bladzijden)")
    print()
    sleutel = lambda r: (r["soort"], r["taal"], r["plek"], r["dsoort"], r["dtaal"])
    c = collections.Counter(sleutel(r) for r in buiten)
    vb = {}
    for r in buiten:
        vb.setdefault(sleutel(r), r)
    print("aantal | bron · taal · plek · doel · taal van het doel | één voorbeeld")
    for k, v in sorted(c.items(), key=lambda kv: (-kv[1], kv[0])):
        e = vb[k]
        print(f"{v:5d}  {' · '.join(k)}  |  {e['bron']} → {e['doel']}  „{e['tekst'][:60]}”")

    print()
    # Dezelfde links, in de groepen van het voorstel (§2), per taal van de bron.
    def groep(r):
        if r["plek"] == "menubalk":
            return "1 menubalk → plank"
        if r["plek"] == "taalknop":
            return "2 taalknop → dezelfde bladzij in de andere taal"
        return {"plank": "3 plank → oefenboek", "thuispagina": "4 thuispagina → oefenboek of plank",
                "boekoverzicht": "5 boekoverzicht → oefenboek of plank",
                "boekhoofdstuk": "7 boekhoofdstuk → oefenboek",
                "oefenboekpagina": "8 oefenboek → ander oefenboek, plank of andere taal"}.get(
            r["soort"], "6 andere bladzij (over, cv, speelkist) → oefenboek of plank")
    g = collections.Counter((groep(r), r["taal"]) for r in buiten)
    gvb = {}
    for r in buiten:
        gvb.setdefault((groep(r), r["taal"]), r)
    alle = sorted({k[0] for k in g} | {"7 boekhoofdstuk → oefenboek"})
    print("GROEPEN (voorstel §2) | nl | en | voorbeeld")
    for k in alle:
        vb_ = gvb.get((k, "en")) or gvb.get((k, "nl"))
        vbt = f"{vb_['bron']} → {vb_['doel']} „{vb_['tekst'][:50]}”" if vb_ else "—"
        print(f"  {k:55s} {g.get((k, 'nl'), 0):4d} {g.get((k, 'en'), 0):4d}   {vbt}")
    print()
    # De andere richting: van een oefenbladzij in de tekst terug naar zijn EIGEN boekhoofdstuk.
    # Alleen links op de plek "tekst": de zijbalklink "← Back to the book" (naar h0) telt niet,
    # anders zou elke Engelse bladzij meetellen, ook als geen enkele haar hoofdstuk noemde.
    kaart0 = hoofdstukkaart(site)
    for taal, boekpre in (("nl", "manuscript/h{}.html"), ("en", "en/book/h{}.html")):
        n = k = 0
        vbn = vbk = None
        for (boek, t), hk in sorted(kaart0.items()):
            if t != taal:
                continue
            for h, paden in hk.items():
                for p in paden:
                    if "/20_blokken/" not in p or p not in site:
                        continue
                    n += 1
                    eigen = boekpre.format(h)
                    if any(L["doel"] == eigen and L["plek"] == "tekst" for L in site[p][1]):
                        k += 1
                        vbk = vbk or f"{p} → {eigen}"
                    else:
                        vbn = vbn or f"{p} (hoofdstuk {h})"
        print(f"oefenbladzijden ({taal}, broertjes, 20_blokken/, in een hoofdstuk van de zijbalk): {n}, "
              f"waarvan {k} met een tekstlink naar hun eigen hoofdstuk"
              + (f"; wel: {vbk}" if vbk else "") + (f"; niet: {vbn}" if vbn else ""))
    print()
    # De teller en de kliktelling, per bladzij.
    met_teller = sum("gc.zgo.at/count.js" in v[2] for v in site.values())
    met_klik = sum("data-goatcounter-click" in v[2] for v in site.values())
    print(f"GoatCounter: {met_teller} van {len(site)} bladzijden laden count.js; "
          f"{met_klik} hebben een data-goatcounter-click")
    # Het taalknopje op elke Nederlandse bladzij met een Engelse tweeling (oefenboeken).
    nl_tw = [nl for nl in paren if nl.startswith("oefenboeken/") and nl in site]
    met_knop = [nl for nl in nl_tw if any(L["plek"] == "taalknop" and L["doel"] == paren[nl] for L in site[nl][1])]
    print(f"Nederlandse oefenbladzijden met een Engelse tweeling: {len(nl_tw)}, waarvan {len(met_knop)} met "
          f"een taalknopje naar die tweeling" + (f" (bv. {met_knop[0]})" if met_knop else ""))
    print()
    hfd = sorted(p for p in site if bronsoort(p) == "boekhoofdstuk")
    naar_oefen = [r for r in rijen if r["soort"] == "boekhoofdstuk"]
    genoemd = collections.Counter()
    for p in hfd:
        genoemd[site[p][0]] += _noemingen_zonder_link(site[p][2])
    print(f"boekhoofdstukken: {len(hfd)}; links daarop naar een oefenboek: {len(naar_oefen)}; "
          f"keren dat de tekst een oefenboek noemt zonder link: "
          + ", ".join(f"{t or '?'} {n}" for t, n in sorted(genoemd.items())))
    print()
    kaart = hoofdstukkaart(site)
    for (boek, taal), k in sorted(kaart.items()):
        if k:
            print(f"hoofdstukkaart {boek} {taal}: hoofdstukken {min(k)}–{max(k)}, "
                  f"{sum(len(v) for v in k.values())} oefenbladzijden")
    print(f"taalparen gelezen: {len(paren)}")
    return 0


NOEM = re.compile(r"(?i)(?:R-|JASP-|SPSS-)?oefenboek(?:en)?|exercise books?|practice books?")


def _noemingen_zonder_link(ruw: str) -> int:
    s = re.sub(r"(?is)<script.*?</script>|<style.*?</style>|<!--.*?-->", "", ruw)
    s = s[s.find("<body"):] if "<body" in s else s
    diepte, n = 0, 0
    for m in re.finditer(r"(?is)<(/?)a\b[^>]*>|<[^>]+>|([^<]+)", s):
        if m.group(0).lower().startswith("<a") or m.group(0).lower().startswith("</a"):
            diepte = max(0, diepte + (-1 if m.group(1) else 1))
        elif m.group(2) and diepte == 0:
            n += len(NOEM.findall(html.unescape(m.group(2))))
    return n


# ------------------------------------------------------------------ wacht ----
def wacht(wortel: str) -> int:
    site = lees_site(wortel)
    if not site:
        print(f"geen enkele .html onder {wortel} — niet gekeken")
        return 3
    try:
        paren = lees_paren(site)
    except OSError as e:
        print(f"taalparen.tsv niet te lezen: {e}")
        return 3
    en_paginas = sorted(p for p, v in site.items() if v[0] == "en")
    print(f"bekeken: {len(site)} bladzijden, waarvan {len(en_paginas)} Engels; {len(paren)} taalparen")
    gezakt = regels(site, paren)
    for r in ("R1", "R2", "R3", "R4", "R5"):
        print(f"{r} {UITLEG[r]}: {len(gezakt[r])} gezakt")
        for regel in gezakt[r][:12]:
            print(f"    {regel}")
        if len(gezakt[r]) > 12:
            print(f"    … en {len(gezakt[r]) - 12} meer")
    return 1 if any(gezakt.values()) else 0


UITLEG = {"R1": "Engels → Nederlands terwijl het Engels er is",
          "R2": "Engels → Nederlands zonder hreflang=\"nl\"",
          "R3": "\"(in Dutch)\" bij een Engels doel",
          "R4": "boekhoofdstuk zonder link naar zijn oefening",
          "R5": "'chapters 0 to N' klopt niet met de zijbalk"}


def regels(site, paren, r4_talen=("en", "nl"), kaart=None) -> dict[str, list[str]]:
    """De vijf regels op een ingelezen site: {"R1": [zakker, ...], ...}. Drukt niets af.
    r4_talen: welke boekhoofdstukken R4 nakijkt. De proef kijkt beide talen na; de wachter in
    de keuring van de Engelse site alleen "en" (de Nederlandse helft is van het lab, voorstel
    §6.3). kaart: de hoofdstukkaart, als de aanroeper hem al heeft."""
    en_paginas = sorted(p for p, v in site.items() if v[0] == "en")
    gezakt = collections.defaultdict(list)

    # R1 — een Engelse bladzij wijst in haar tekst naar een Nederlandse bladzij (oefenboek of boek)
    #      waarvan de Engelse tweeling bestaat, en wijst in haar tekst nergens naar die tweeling.
    #      Naast elkaar (zoals de Engelse plank: Engelse kaart boven de Nederlandse) mag dus.
    for p in en_paginas:
        links = site[p][1]
        tekstdoelen = {L["doel"] for L in links if L["plek"] in ("tekst", "zijbalk")}
        for L in links:
            d = L["doel"]
            if L["plek"] in ("taalknop", "menubalk", "voet", "proefbalk") or d not in paren:
                continue
            tw = paren[d]
            if tw == p or tw in tekstdoelen:
                continue
            gezakt["R1"].append(f"{p}: „{L['tekst'][:50]}” → {d}, terwijl {tw} bestaat")

    # R2 — een Engelse bladzij wijst in haar tekst naar een Nederlandse bladzij zonder hreflang="nl".
    #      (Het taalmerk op de planken en de wachter van de plank leunen al op dat attribuut.)
    #      Staat het doel niet onder de wortel (op de repo: de Nederlandse bladzijden die Quarto
    #      pas in de Action bouwt, zoals index.html), dan volgt de taal uit het pad: onder en/ of
    #      aan de Engelse kant van een paar is Engels, de rest Nederlands. Zonder dat was deze
    #      regel op de repo blind voor twee links die live wel bestaan (nakijker, 5-12-2026).
    en_kant = set(paren.values())

    def taal_van(d):
        if d in site:
            return site[d][0]
        return "en" if d.startswith("en/") or d in en_kant else "nl"

    for p in en_paginas:
        for L in site[p][1]:
            d = L["doel"]
            if L["plek"] != "tekst" or not d or not d.endswith(".html") or taal_van(d) != "nl":
                continue
            if L["hreflang"] != "nl":
                gezakt["R2"].append(f"{p}: „{L['tekst'][:50]}” → {d} (Nederlands, zonder hreflang=\"nl\")")

    # R3 — een linktekst zegt "(in Dutch)" maar het doel is Engels.
    for p in en_paginas:
        for L in site[p][1]:
            d = L["doel"]
            if d and d in site and site[d][0] == "en" and re.search(r"\(in Dutch\)", L["tekst"]):
                gezakt["R3"].append(f"{p}: „{L['tekst'][:50]}” → {d} (Engels)")

    # R4 — elk boekhoofdstuk wijst per broertje naar de beste oefenbladzij van dát hoofdstuk:
    #      Engels hoofdstuk → de Engelse bladzij als die er is, anders de Nederlandse;
    #      Nederlands hoofdstuk → de Nederlandse. (Vandaag bestaat zo'n voet nergens.)
    kaart = kaart if kaart is not None else hoofdstukkaart(site)
    for p in sorted(x for x in site if bronsoort(x) == "boekhoofdstuk"):
        n = int(re.search(r"h(\d+)\.html$", p).group(1))
        taal = "en" if p.startswith("en/") else "nl"
        if taal not in r4_talen:
            continue
        doelen = {L["doel"] for L in site[p][1]}
        for boek in BROERTJES:
            beste = kaart.get((boek, "en"), {}).get(n) if taal == "en" else None
            beste = beste or kaart.get((boek, "nl"), {}).get(n)
            if not beste:
                continue
            if not doelen & set(beste):
                gezakt["R4"].append(f"{p}: geen link naar {boek} hoofdstuk {n} ({beste[0]})")

    # R5 — "covers chapters 0 to N" op de voorpagina van een Engels oefenboek is het hoogste
    #      hoofdstuk in zijn eigen zijbalk.
    for boek in BROERTJES:
        voor = f"en/workbooks/{boek.lower()}/index.html"
        if voor not in site:
            continue
        t = html.unescape(re.sub(r"<[^>]+>", " ", site[voor][2]))
        m = re.search(r"covers chapters 0 to (\d+)", t)
        k = kaart.get((boek, "en"), {})
        if m and k and int(m.group(1)) != max(k):
            gezakt["R5"].append(f"{voor}: zegt 'chapters 0 to {m.group(1)}', de zijbalk loopt tot {max(k)}")
    return gezakt


def main(argv) -> int:
    if len(argv) < 2 or argv[1] not in ("kruip", "tel", "wacht"):
        print(__doc__)
        return 2
    if argv[1] == "kruip":
        return kruip(argv[2] if len(argv) > 2 else os.path.join(REPO, "_site_en_werk", "oefenwijzer"))
    if len(argv) != 3:
        print("geef een wortel: de map met bladzijden op hun sitepad (pages/ na kruip, of .)")
        return 2
    return tel(argv[2]) if argv[1] == "tel" else wacht(argv[2])


if __name__ == "__main__":
    sys.exit(main(sys.argv))
