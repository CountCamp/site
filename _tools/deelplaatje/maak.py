#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""maak.py — de deelplaatjes van countcamp.org: drie ontwerpen, elk in het
Nederlands en het Engels, 1200 × 630 px, getekend uit de data van het boek.

    python3 _tools/deelplaatje/maak.py                 # zes png's + MANIFEST.tsv in images/deelplaatje/

Het deelplaatje is het plaatje dat WhatsApp en Facebook boven een gedeelde link
zetten. Welk ontwerp live staat, en hoe het in elke bladzij komt, staat in
_tools/deelplaatjeregel.py; dit script maakt alleen de plaatjes.

WAT ER OP STAAT, EN WAAR HET VANDAAN KOMT
  De tekst: alleen wat op de thuispagina staat, en hier uit de bron gelezen,
  niet overgetikt: de naam uit `# CountCamp`, de ondertitel (.cc-tagline), de
  naamregel (.cc-naamregel) en de telregel (.cc-telregel), uit index.qmd en
  en/index.qmd. Verandert de thuispagina, dan klopt het plaatje niet meer:
  MANIFEST.tsv legt vast met welke tekst het gemaakt is, en
  _tools/tests/deelplaatje_test.sh zakt zodra die uiteenlopen.
  De figuren: uit de data, met de getallen hier uitgerekend.
    streepjes    H1, "De gokfouten" (h1_streepjes, _bouw_ontbrekend.R in het
                 lab): de twaalf diamantjes, elk met zijn blauwe streepje naar
                 het gemiddelde, op ruitjespapier. Data: glans uit
                 oefenboeken/broertjes/r/10_data/diamantjes.csv.
    verdelingen  H4, de ton, het kistje en de muur (h3_drie_verdelingen,
                 _bouw_figuren.R): de klok met gemiddelde en SD van de twaalf
                 diamantjes, hun histogram (bakjes van 10 vanaf 15), en de klok
                 van de gemiddelden van kistjes van twaalf (SD gedeeld door de
                 wortel uit 12). Zoals in het boek: drie panelen, elk met de
                 glans-lijn van -2 tot 102 en een eigen hoogte; alleen naast
                 elkaar in plaats van onder elkaar. Alle drie op één lijn en één
                 schaal is geprobeerd: dan dekken de balken van het
                 kistje de ton bijna helemaal af.
    pinguins     De pinguïns uit de oefenboeken en het speeltje Schud de
                 correlatie: snavellengte tegen snaveldiepte van 342 echte
                 pinguïns (Palmer, via het R-pakket palmerpenguins), met de
                 kleuren en vormen per soort uit dat speeltje. Data:
                 oefenboeken/broertjes/r/10_data/penguins.csv.
  Kleuren: die van de boekfiguren (_stijl.R in het lab: inkt #3b352b, blauw
  #3f6f95, groen #4d9e70, ruitjes #e7dcc2) en van de site (papier #fdfcf9,
  koppen #1a3a5c, streep #2A79A7; styles.css). Letters: die van de site,
  Georgia voor de naam en de ondertitel, zoals de held van de thuispagina.

HET VIERKANT IN HET MIDDEN. WhatsApp toont een link soms met een groot plaatje
en soms met een klein vierkantje ernaast, en dat vierkantje is het midden van
het plaatje (630 × 630 van de 1200 × 630). Daarom staat de naam in elk ontwerp
in het midden, en smaller dan 630 px.

Afdrukken gaat via afdruk.py (Chrome zonder scherm en zonder internet).
Afloop: 0 gemaakt, 1 een afdruk of een toets mislukte, 3 kon niet kijken.
"""
from __future__ import annotations

import argparse
import csv
import hashlib
import html
import os
import re
import statistics
import subprocess
import sys
import tempfile
from math import sqrt

HIER = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(HIER))
sys.path.insert(0, os.path.dirname(HIER))
import deelplaatjeregel as D  # noqa: E402

DIAMANTJES = "oefenboeken/broertjes/r/10_data/diamantjes.csv"
PINGUINS = "oefenboeken/broertjes/r/10_data/penguins.csv"
THUIS = {"nl": "index.qmd", "en": "en/index.qmd"}
ONTWERPEN = tuple(D.ONTWERPEN)

# de boekfiguren (_stijl.R) en de site (styles.css)
PAPIER, KOP, STREEP, ONDER = "#fdfcf9", "#1a3a5c", "#2A79A7", "#3a4a59"
INKT, BLAUW, GROEN, GRIJS, RUIT = "#3b352b", "#3f6f95", "#4d9e70", "#8d8475", "#e7dcc2"
# het speeltje Schud de correlatie (speeltjes/schud-correlatie.html, r. 304-308)
SOORT = {"Adelie": ("#c8913a", "rond"), "Chinstrap": ("#b0495a", "driehoek"),
         "Gentoo": ("#4d8a5a", "vierkant")}


# ------------------------------------------------------------------ tekst --
def blok(qmd: str, klasse: str) -> str:
    """De tekst in `::: {.klasse}` ... `:::`, zonder html-commentaar."""
    m = re.search(r"^::: \{\.%s\}\n(.*?)^:::" % re.escape(klasse), qmd, re.M | re.S)
    if not m:
        raise ValueError("geen blok .%s" % klasse)
    t = re.sub(r"<!--.*?-->", "", m.group(1), flags=re.S).strip()
    if not t or "\n\n" in t:
        raise ValueError("blok .%s is leeg of heeft meer dan één alinea: %r" % (klasse, t))
    return " ".join(t.split())


def teksten(taal: str) -> dict[str, str]:
    """Wat er op het plaatje komt, gelezen uit de thuispagina van die taal."""
    with open(os.path.join(REPO, THUIS[taal]), encoding="utf-8") as f:
        q = f.read()
    held = re.search(r"^::: \{\.cc-hero\}\n# (.+)$", q, re.M)
    if not held:
        raise ValueError("%s: geen `# <naam>` bovenin .cc-hero" % THUIS[taal])
    return {"naam": held.group(1).strip(), "ondertitel": blok(q, "cc-tagline"),
            "auteur": blok(q, "cc-naamregel"), "telregel": blok(q, "cc-telregel")}


def opmaak(t: str) -> str:
    """Markdown-cursief (*x*) naar <em>, de rest veilig voor html."""
    return re.sub(r"\*([^*]+)\*", r"<em>\1</em>", html.escape(t, quote=False))


def ondertitel_html(t: str) -> str:
    """Op twee regels, na het gedachtestreepje: de titel van het boek, dan wat het is.
    Alleen een afbreking; de woorden blijven die van de thuispagina."""
    if " — " not in t:
        return opmaak(t)
    a, b = t.split(" — ", 1)
    return opmaak(a + " —") + "<br>" + opmaak(b)


# ------------------------------------------------------------------- data --
def lees_csv(rel: str) -> list[dict]:
    with open(os.path.join(REPO, rel), encoding="utf-8", newline="") as f:
        return list(csv.DictReader(f))


def diamantjes() -> list[float]:
    rijen = lees_csv(DIAMANTJES)
    return [float(r["glans"]) for r in rijen]


def pinguins() -> list[tuple[str, float, float]]:
    uit = []
    for r in lees_csv(PINGUINS):
        if r["snavellengte"] in ("", "NA") or r["snaveldiepte"] in ("", "NA"):
            continue
        uit.append((r["soort"], float(r["snavellengte"]), float(r["snaveldiepte"])))
    return uit


def sha(rel: str) -> str:
    with open(os.path.join(REPO, rel), "rb") as f:
        return hashlib.sha256(f.read()).hexdigest()[:12]


# ---------------------------------------------------------------- figuren --
def f(x: float) -> str:
    return ("%.1f" % x).rstrip("0").rstrip(".")


def fig_streepjes(g: list[float]) -> str:
    """De gokfouten: x = diamant 1..12, y = glans 5..100 (zoals h1_streepjes)."""
    gem = statistics.mean(g)
    x0, x1, y0, y1 = 60, 1140, 600, 338          # de band onder de tekst
    stap = (x1 - x0) / len(g)
    px = lambda i: x0 + (i + 0.5) * stap          # noqa: E731
    py = lambda v: y0 - (v - 5) * (y0 - y1) / 95  # noqa: E731
    s = []
    # ruitjespapier: een verticale lijn op elk diamantje, een horizontale per 10 glans
    for i in range(len(g)):
        s.append('<line x1="%s" y1="%s" x2="%s" y2="%s" stroke="%s" stroke-width="1.6"/>'
                 % (f(px(i)), f(py(5)), f(px(i)), f(py(100)), RUIT))
    for v in range(10, 101, 10):
        s.append('<line x1="%s" y1="%s" x2="%s" y2="%s" stroke="%s" stroke-width="1.6"/>'
                 % (x0, f(py(v)), x1, f(py(v)), RUIT))
    s.append('<line x1="%s" y1="%s" x2="%s" y2="%s" stroke="%s" stroke-width="2.6" '
             'stroke-dasharray="9 9"/>' % (x0, f(py(gem)), x1, f(py(gem)), GRIJS))
    for i, v in enumerate(g):
        if v != gem:
            s.append('<line x1="%s" y1="%s" x2="%s" y2="%s" stroke="%s" stroke-width="6.5" '
                     'stroke-linecap="round"/>' % (f(px(i)), f(py(gem)), f(px(i)), f(py(v)), BLAUW))
    for i, v in enumerate(g):
        s.append('<circle cx="%s" cy="%s" r="11" fill="%s" fill-opacity=".75"/>'
                 % (f(px(i)), f(py(v)), INKT))
    return "\n".join(s)


def fig_verdelingen(g: list[float]) -> str:
    """De ton, het kistje en de muur (h3_drie_verdelingen): zoals het boek drie
    panelen met elk de glans-lijn -2..102 en een eigen hoogte
    (facet_wrap(scales = "free")), maar naast elkaar in plaats van onder elkaar."""
    gem, sd, n = statistics.mean(g), statistics.stdev(g), len(g)
    ton, muur = statistics.NormalDist(gem, sd), statistics.NormalDist(gem, sd / sqrt(n))
    bakjes = []                                   # het kistje: bakjes van 10 vanaf 15
    for links in range(15, 85, 10):
        aantal = sum(1 for v in g if links <= v < links + 10)
        bakjes.append((links, aantal / (n * 10)))  # als dichtheid: aantal / (n × 10)

    def paneel(x0: float, x1: float, basis: float, hoog: float, wat: str) -> list[str]:
        px = lambda v: x0 + (v + 2) / 104 * (x1 - x0)  # noqa: E731
        if wat == "kistje":
            top = max(d for _l, d in bakjes)
        else:
            top = (ton if wat == "ton" else muur).pdf(gem)
        k = hoog / top
        py = lambda d: basis - d * k                   # noqa: E731
        s = []
        if wat == "kistje":
            for links, d in bakjes:
                if d:
                    s.append('<rect x="%s" y="%s" width="%s" height="%s" fill="#e8d8b8" '
                             'stroke="#a08040" stroke-width="2.6"/>'
                             % (f(px(links)), f(py(d)), f(px(links + 10) - px(links)), f(d * k)))
        else:
            nd, vul, lijn = (ton, "#dceaf4", BLAUW) if wat == "ton" else (muur, "#dfe9df", GROEN)
            xs = [x / 2 for x in range(-4, 205)]
            pts = " ".join("%s,%s" % (f(px(x)), f(py(nd.pdf(x)))) for x in xs)
            s.append('<polygon points="%s,%s %s %s,%s" fill="%s"/>'
                     % (f(px(xs[0])), f(basis), pts, f(px(xs[-1])), f(basis), vul))
            s.append('<polyline points="%s" fill="none" stroke="%s" stroke-width="3.4" '
                     'stroke-linejoin="round"/>' % (pts, lijn))
        s.append('<line x1="%s" y1="%s" x2="%s" y2="%s" stroke="#7f7f7f" stroke-width="2.4"/>'
                 % (f(x0), f(basis), f(x1), f(basis)))
        for v in range(0, 101, 10):
            s.append('<line x1="%s" y1="%s" x2="%s" y2="%s" stroke="#7f7f7f" stroke-width="2"/>'
                     % (f(px(v)), f(basis), f(px(v)), f(basis + (9 if v % 50 == 0 else 5))))
        return s

    s = []
    breed, tussen, x = 336, 36, 60                # ton | kistje | muur, van links naar rechts
    for wat in ("ton", "kistje", "muur"):
        s += paneel(x, x + breed, 596, 218, wat)
        x += breed + tussen
    return "\n".join(s)


def fig_pinguins(p: list[tuple[str, float, float]]) -> str:
    """Snavellengte (x) tegen snaveldiepte (y), de hele breedte; het kaartje komt erover."""
    px = lambda v: (v - 30.6) / (61.0 - 30.6) * 1200      # noqa: E731
    py = lambda v: 630 - (v - 12.3) / (22.3 - 12.3) * 630  # noqa: E731
    s = []
    for soort, lengte, diepte in p:
        kleur, vorm = SOORT[soort]
        x, y = px(lengte), py(diepte)
        rand = 'fill="%s" fill-opacity=".85" stroke="rgba(60,45,25,.45)" stroke-width="1.4"' % kleur
        if vorm == "rond":
            s.append('<circle cx="%s" cy="%s" r="8" %s/>' % (f(x), f(y), rand))
        elif vorm == "vierkant":
            s.append('<rect x="%s" y="%s" width="14" height="14" %s/>' % (f(x - 7), f(y - 7), rand))
        else:
            s.append('<polygon points="%s,%s %s,%s %s,%s" %s/>'
                     % (f(x), f(y - 9), f(x - 8.5), f(y + 6.5), f(x + 8.5), f(y + 6.5), rand))
    return "\n".join(s)


# --------------------------------------------------------------- bladzijde --
STIJL = """
html,body{margin:0;width:1200px;height:630px;overflow:hidden;background:%(papier)s}
body{position:relative}
svg{position:absolute;left:0;top:0}
.tekst{position:absolute;left:0;right:0;text-align:center}
h1{font-family:Georgia,"Times New Roman",serif;font-weight:700;color:%(kop)s;margin:0;
   line-height:1;letter-spacing:-1px}
.streep{height:6px;border-radius:3px;background:%(streep)s;margin-left:auto;margin-right:auto}
.onder{font-family:Georgia,"Times New Roman",serif;font-style:italic;color:%(onder)s;margin:0}
.onder em{font-style:normal;font-weight:600;color:%(streep)s}
.auteur,.tel{font-family:Georgia,"Times New Roman",serif;color:%(onder)s;margin:0;
   letter-spacing:.02em}
""" % {"papier": PAPIER, "kop": KOP, "streep": STREEP, "onder": ONDER}


# Per ontwerp: de maat van elke regel (px) en de ruimte erboven. WELKE regels
# erop staan, zegt deelplaatjeregel.ONTWERPEN[...]['tekst'], en de alt-tekst
# volgt daaruit; hier staat alleen hoe ze eruitzien.
REGELS = {
    # regel:       (klasse,   maat, ruimte erboven)
    "groot":  {"naam": ("h1", 96, 0), "streep": ("streep", 84, 20), "ondertitel": ("onder", 31, 20),
               "auteur": ("auteur", 22, 12), "telregel": ("tel", 22, 8)},
    "kaartje": {"naam": ("h1", 88, 0), "streep": ("streep", 76, 18), "ondertitel": ("onder", 28, 18),
                "auteur": ("auteur", 22, 18), "telregel": ("tel", 22, 10)},
}


def tekstblok(ontwerp: str, t: dict[str, str], stijl: str, top: int) -> str:
    velden = D.ONTWERPEN[ontwerp]["tekst"]
    if velden[:2] != ("naam", "ondertitel"):
        raise ValueError("%s: de naam en de ondertitel horen bovenaan te staan" % ontwerp)
    delen = []
    for veld in velden[:1] + ("streep",) + velden[1:]:
        klasse, maat, boven = REGELS[stijl][veld]
        if veld == "streep":
            delen.append('<div class="streep" style="width:%dpx;margin-top:%dpx"></div>' % (maat, boven))
        elif veld == "naam":
            delen.append('<h1 style="font-size:%dpx">%s</h1>' % (maat, html.escape(t["naam"])))
        else:
            inhoud = ondertitel_html(t[veld]) if veld == "ondertitel" else html.escape(t[veld])
            hoogte = ";line-height:1.3" if veld == "ondertitel" else ""
            delen.append('<p class="%s" style="font-size:%dpx;margin-top:%dpx%s">%s</p>'
                         % (klasse, maat, boven, hoogte, inhoud))
    return '<div class="tekst" style="top:%dpx">%s</div>' % (top, "".join(delen))


def bladzijde(ontwerp: str, taal: str, t: dict[str, str], g, p) -> str:
    if ontwerp == "streepjes":
        fig, tekst = fig_streepjes(g), tekstblok(ontwerp, t, "groot", 42)
    elif ontwerp == "verdelingen":
        fig, tekst = fig_verdelingen(g), tekstblok(ontwerp, t, "groot", 40)
    elif ontwerp == "pinguins":
        fig = fig_pinguins(p)
        # het kaartje van de thuispagina (.cc-card: wit, zachte rand, gekleurde
        # bovenrand); oranje is de kleur van de speelkist, waar de pinguïns wonen.
        # Doorschijnend (82 % wit): helemaal wit dekte het 208 van de 342
        # pinguïns af, en 64 van de 68 Chinstraps, want die zitten precies in het
        # midden. Zo schemert de hele wolk erdoor en
        # blijft de tekst donker op bijna-wit.
        tekst = ('<div style="position:absolute;left:295px;top:120px;width:610px;height:356px;'
                 'box-sizing:border-box;background:rgba(255,255,255,.82);border:1px solid #ece8e0;'
                 'border-top:7px solid #EC8346;border-radius:10px;'
                 'box-shadow:0 8px 28px rgba(26,58,92,.14)"></div>'
                 + tekstblok(ontwerp, t, "kaartje", 150))
    else:
        raise ValueError("onbekend ontwerp %r" % ontwerp)
    return ('<!doctype html><html lang="%s"><head><meta charset="utf-8"><style>%s</style></head>'
            '<body><svg width="1200" height="630" viewBox="0 0 1200 630" '
            'xmlns="http://www.w3.org/2000/svg">%s</svg>%s</body></html>'
            % (taal, STIJL, fig, tekst))


# ---------------------------------------------------------------- afdruk --
def afdruk(html_tekst: str, uit: str, breed: int = 1200, hoog: int = 630) -> None:
    with tempfile.TemporaryDirectory(prefix="deelplaatje_") as werk:
        invoer = os.path.join(werk, "plaatje.html")
        with open(invoer, "w", encoding="utf-8") as fh:
            fh.write(html_tekst)
        r = subprocess.run([sys.executable, os.path.join(HIER, "afdruk.py"), invoer, uit,
                            "--breed", str(breed), "--hoog", str(hoog)],
                           capture_output=True, text=True)
        print("  " + (r.stdout.strip() or r.stderr.strip()))
        if r.returncode != 0:
            raise SystemExit(r.returncode)


def getallen(ontwerp: str, g: list[float], p) -> str:
    """Wat de alt-tekst over de figuur telt, uitgerekend uit de data (niet
    overgetikt): `naam=waarde;...`. deelplaatjeregel.alt vult ze in."""
    if ontwerp == "streepjes":
        gem = statistics.mean(g)
        op = sum(1 for v in g if v == gem)         # geen streepje: precies op het gemiddelde
        tal = {"n": len(g), "af": len(g) - op, "op": op}
    elif ontwerp == "verdelingen":
        tal = {"n": len(g)}
    else:
        tal = {"n": len(p), "soorten": len(SOORT)}
    return ";".join("%s=%d" % kv for kv in tal.items())


def maak_alle() -> int:
    g, p = diamantjes(), pinguins()
    tekst = {taal: teksten(taal) for taal in D.TALEN}
    print("data: %d diamantjes (glans: gemiddelde %s, SD %.4f), %d pinguïns (%s)" % (
        len(g), f(statistics.mean(g)), statistics.stdev(g), len(p),
        ", ".join("%s %d" % (s, sum(1 for q in p if q[0] == s)) for s in SOORT)))
    map_ = os.path.join(REPO, D.MAP)
    os.makedirs(map_, exist_ok=True)
    regels = ["# MANIFEST van images/deelplaatje/ -- geschreven door _tools/deelplaatje/maak.py.",
              "# Elke png is gemaakt uit deze tekst en deze data. deelplaatje_test.sh vergelijkt",
              "# de tekst met de thuispagina van nu: loopt hij uiteen, dan draagt het plaatje",
              "# een oude tekst en moet maak.py opnieuw. op_het_plaatje: welke van de vier regels",
              "# het plaatje echt toont (de andere staan erbij, maar niet erop).",
              "\t".join(("bestand", "bytes", "breed", "hoog", "op_het_plaatje", "naam", "ondertitel",
                         "auteur", "telregel", "getallen", "diamantjes_sha", "pinguins_sha"))]
    for ontwerp in ONTWERPEN:
        for taal in D.TALEN:
            rel = D.pad(taal, ontwerp)
            uit = os.path.join(REPO, rel)
            afdruk(bladzijde(ontwerp, taal, tekst[taal], g, p), uit)
            b, h = D.png_maat(uit)
            grootte = os.path.getsize(uit)
            if grootte > D.GRENS_BYTES:
                print("  TE GROOT: %s is %d bytes (grens %d)" % (rel, grootte, D.GRENS_BYTES))
                return 1
            t = tekst[taal]
            regels.append("\t".join((rel, str(grootte), str(b), str(h),
                                     ",".join(D.ONTWERPEN[ontwerp]["tekst"]), t["naam"], t["ondertitel"],
                                     t["auteur"], t["telregel"], getallen(ontwerp, g, p),
                                     sha(DIAMANTJES), sha(PINGUINS))))
    with open(os.path.join(map_, "MANIFEST.tsv"), "w", encoding="utf-8") as fh:
        fh.write("\n".join(regels) + "\n")
    print("manifest: %s/MANIFEST.tsv (%d plaatjes)"
          % (D.MAP, sum(1 for r in regels if r.startswith(D.MAP + "/"))))
    return 0


def main() -> int:
    ap = argparse.ArgumentParser(description="de deelplaatjes maken")
    ap.parse_args()
    return maak_alle()


if __name__ == "__main__":
    sys.exit(main())
