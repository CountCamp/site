#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Kopieert de speeltjes uit het lab naar alle plekken waar ze staan.

De bron is countcamp_lab/boek/04_speeltjes/. Draai dit na elke wijziging:

    python3 _tools/bouw_speelkist.py

Er zijn vier bestemmingen, en ze raken alle vier verouderd als je er maar een
ververst — zie DUBBELINGEN.md:

  1. speeltjes/                          de speelkist (terugknop naar /speeltjes/)
  2. tabellen/ tables/ power/            de losse adressen die al gedeeld zijn
  3. oefenboeken/broertjes/{r,jasp,spss}/speeltjes/
                                         de kopieen die de hoofdstukken aanroepen
  4. en/toys/                            de Engelse speelkist (terugknop naar /en/toys/);
                                         bron <naam>_en.html, zonder MIEKE-/BEN-notities

Onderweg wordt gecontroleerd of elk bestand een GoatCounter-teller heeft, en
gemeld wat er in een doelmap staat zonder bron. De hub (speeltjes/index.qmd) is
handwerk en wordt niet aangeraakt.
"""
import re
import sys
from pathlib import Path

HIER = Path(__file__).resolve().parent.parent
# Het lab staat naast de site, of waar $PERS_LAB zegt — dezelfde regel als
# _tools/pers_en_boek.sh. Zonder die uitgang vond dit script in een werkkopie van
# een zetter (.claude/worktrees/<naam>/) nooit een bron: daar is HIER.parent
# .claude/worktrees/, en staat er geen countcamp_lab naast (spoor en_voorpagina,
# 25-10-2026: "bron niet gevonden").
import os  # noqa: E402
BRON = Path(os.environ.get("PERS_LAB") or HIER.parent / "countcamp_lab") / "boek" / "04_speeltjes"
sys.path.insert(0, str(HIER / "_tools"))
from taalonderdelen import pas_toe_los  # noqa: E402

KIST = {
    "h3_grabbel.html":          "grabbelton.html",
    "w6_trek_interval.html":    "trek-opnieuw.html",
    "w4_schud_correlatie.html": "schud-correlatie.html",
    "w6_schud_verschil.html":   "schud-verschil.html",
    "w6_p_planten.html":        "schud-labels.html",
    "s2_schud_tabel.html":      "schud-tabel.html",
    "w12_schud_odds.html":      "schud-odds.html",
    "olifantengeheugen.html":   "olifantengeheugen.html",
    "casino_kleine_n.html":     "casino.html",
    # Spoor dummy_speeltje (lab, merge 9a149fcd, 11-11-2026). De naam is de titel
    # van het speeltje, "Kies je vertrekpunt". Sinds spoor speeltje_links (lab,
    # merge 2228c8f7, 11-11-2026) linken er twee plekken naartoe. H9 §3 linkt
    # absoluut naar deze kopie (https://countcamp.org/speeltjes/vertrekpunt.html),
    # dus een manuscript/-kopie zoals bij de grabbelton hoort er niet bij. De drie
    # broertjes linken hun eigen kopie speeltjes/dummy_speeltje.html; die ververst
    # de lus over de broertjes hieronder.
    "dummy_speeltje.html":      "vertrekpunt.html",
    # Spoor speeltje_omdraaien (lab, 30-12-2026; Ben: "Zet maar online"). De naam is
    # de titel, "Draai het om". Alleen in de kist: geen kopie bij de broertjes, geen
    # Engelse tweeling en dus geen regel in taalparen.tsv (spoor omdraaien_kist).
    "omdraaien.html":           "draai-het-om.html",
}

LOSSE_ADRESSEN = {
    "tabellen_aflezen.html":    "tabellen/index.html",
    "tabellen_aflezen_en.html": "tables/index.html",
    "power_speeltje.html":      "power/index.html",
    # Hoofdstuk 3 linkt naar zijn eigen kopie: manuscript/h3.html heeft
    # <a href="h3_grabbel.html">. Die kopie stond hier tot 10-8-2026 NIET in,
    # en liep dus stil achter -- 25006 bytes tegen 25990 in de bron. Wie op
    # "Open de grabbelton" klikte in het boek, kreeg een oudere grabbelton dan
    # wie hem uit de speelkist pakte. Geen 404, geen klacht, geen alarm.
    # De terugknop hoeft hier niet omgeschreven: de bron wijst al naar
    # /manuscript/, en dat is precies waar deze kopie staat.
    "h3_grabbel.html":          "manuscript/h3_grabbel.html",
}

BROERTJES = ["r", "jasp", "spss"]

# De Engelse speelkist (spoor en_speeltjes, 25-10-2026). De bron is de Engelse
# tweeling in het lab, AFGELEID uit de Nederlandse door
# countcamp_lab/boek/04_speeltjes/_vertaal_speeltjes_en.py. Het paar met de
# Nederlandse kopie staat in _tools/taalparen.tsv (los), zodat beide kanten hier
# hun knopje krijgen.
# Spoor speeltjes_en (lab, merge 040e475e2, 17-12-2026): de zeven waar Engelse
# bladzijden al naar wezen. De namen spiegelen de Nederlandse kistnamen (C).
EN_KIST = {
    "olifantengeheugen_en.html":   "en/toys/elephants-memory.html",
    "w4_schud_correlatie_en.html": "en/toys/shuffle-correlation.html",
    "h3_grabbel_en.html":          "en/toys/lucky-dip.html",
    "w6_trek_interval_en.html":    "en/toys/draw-again.html",
    "w6_p_planten_en.html":        "en/toys/shuffle-labels.html",
    "w6_schud_verschil_en.html":   "en/toys/shuffle-difference.html",
    "s2_schud_tabel_en.html":      "en/toys/shuffle-table.html",
    "w12_schud_odds_en.html":      "en/toys/shuffle-odds.html",
    "dummy_speeltje_en.html":      "en/toys/starting-point.html",
}

TERUG = re.compile(
    r'(<a\b[^>]*?)href="[^"]*"([^>]*>)\s*(?:&larr;|←)\s*Terug naar CountCamp\s*</a>'
)
TERUG_EN = re.compile(
    r'(<a\b[^>]*?)href="[^"]*"([^>]*>)\s*(?:&larr;|←)\s*Back to CountCamp\s*</a>'
)
# De werkbriefjes van de vertaling: voor Mieke en Ben, niet voor een bezoeker die de
# bron opent. Dezelfde drie soorten als taalwissel.lua weghaalt en keuring 6 van
# en_bouw.py weigert. Alleen een commentaar op een eigen regel; staat er daarna nog
# één, dan stopt de kopie (zie kopieer_en).
# "BEN" gevolgd door ":", witruimte of "(", zoals taalwissel.lua en en_bouw.py (25-10-2026).
WERKBRIEFJE = re.compile(r"^[ \t]*<!--\s*(?:MIEKE|BEN[:\s(]|Vertaling van).*?-->[ \t]*\n", re.M | re.S)
NOG_EEN_BRIEFJE = re.compile(r"<!--\s*(?:MIEKE|BEN[:\s(]|Vertaling van)")

fout = 0
veranderd = []          # welke doelen liepen achter en zijn nu bijgewerkt

def lees(naam):
    global fout
    b = BRON / naam
    if not b.exists():
        print("ONTBREEKT   %s" % naam); fout += 1; return None
    t = b.read_text()
    if "goatcounter" not in t:
        print("GEEN TELLER %s — voeg de GoatCounter-regel toe in <head>" % naam); fout += 1
    return t

def schrijf(doel, t):
    """Schrijft en onthoudt of er iets veranderde.

    Zonder deze boekhouding meldt het script "7 bestanden ververst" of de
    kopieën nou al bij waren of zeven weken achterliepen — en dat is precies
    wat er tot 10-8-2026 gebeurde: alle 21 broertjes-kopieën stonden achter,
    18 daarvan zonder GoatCounter-regel, en de uitvoer zag er schoon uit. Een
    run die zijn eigen stilte niet kan onderscheiden van succes, bewaakt niets.
    """
    oud = doel.read_text() if doel.exists() else None
    if oud == t:
        return False
    doel.write_text(t)
    veranderd.append(str(doel.relative_to(HIER)))
    return True

TELWOORD = ["nul", "één", "twee", "drie", "vier", "vijf", "zes", "zeven", "acht",
            "negen", "tien", "elf", "twaalf", "dertien", "veertien", "vijftien",
            "zestien", "zeventien", "achttien", "negentien", "twintig"]

def tel_de_kist():
    """Klopt het telwoord in de kist en op de voordeur nog met het aantal tegels?

    "Twaalf kleine dingen" stond met de hand getypt op twee plekken
    (speeltjes/index.qmd en de tegel op index.qmd). Bij het dertiende
    speeltje, Solomon (8-10-2026), moest het op beide plekken mee — en een
    getypt getal verloopt stil zodra er een tegel bij komt. Dit telt de tegels
    en vergelijkt. Geeft het aantal problemen terug.
    """
    hub = (HIER / "speeltjes" / "index.qmd").read_text()
    n = len(re.findall(r"^::: \{\.cc-card \.cc-card-", hub, re.M))
    woord = TELWOORD[n] if n < len(TELWOORD) else str(n)
    problemen = 0
    for pad in ("speeltjes/index.qmd", "index.qmd"):
        t = (HIER / pad).read_text()
        m = re.search(r"\b(\w+) kleine dingen die", t)
        if not m:
            print("TELWOORD NIET GEVONDEN in %s (zocht '<woord> kleine dingen die')" % pad); problemen += 1
        elif m.group(1).lower() != woord:
            print("TELWOORD KLOPT NIET in %s: er staat '%s', er zijn %d tegels (%s)" % (pad, m.group(1), n, woord)); problemen += 1
        else:
            print("   %-22s '%s kleine dingen' — %d tegels, klopt" % (pad, m.group(1), n))
    return problemen

def main():
    global fout
    print("— het telwoord —")
    fout += tel_de_kist()
    if not BRON.is_dir():
        sys.exit("bron niet gevonden: %s" % BRON)

    print("— de speelkist —")
    kist = HIER / "speeltjes"
    kist.mkdir(parents=True, exist_ok=True)
    for bron, doel in sorted(KIST.items()):
        t = lees(bron)
        if t is None: continue
        t, n = TERUG.subn(
            lambda m: m.group(1) + 'href="/speeltjes/"' + m.group(2)
                      + "← Terug naar de speelkist</a>", t)
        # Een speeltje met een Engelse tweeling krijgt hier het knopje NL · EN en
        # hreflang, en (Nederlandse kant) de taalbalk — net als tabellen/ hieronder.
        # Zonder tweeling in _tools/taalparen.tsv komt de tekst onveranderd terug.
        t = pas_toe_los(t, "speeltjes/" + doel)
        nieuw = schrijf(kist / doel, t)
        print("   %-26s -> speeltjes/%-24s %s%s" % (
            bron, doel, "terugknop om" if n else "terugknop ongewijzigd",
            "  BIJGEWERKT" if nieuw else ""))

    print("— losse adressen —")
    for bron, doel in sorted(LOSSE_ADRESSEN.items()):
        t = lees(bron)
        if t is None: continue
        d = HIER / doel
        if not d.parent.is_dir():
            print("   MAP BESTAAT NIET: %s" % d.parent); fout += 1; continue
        # Het taalknopje, hreflang en (Nederlandse kant) de taalbalk staan niet in
        # de bron in het lab, maar komen er bij het kopiëren in — anders haalde
        # elke run ze weer weg (spoor en_schil, 24-10-2026). Alleen voor wat in
        # _tools/taalparen.tsv als `los` staat; de rest komt onveranderd terug.
        t = pas_toe_los(t, doel)
        nieuw = schrijf(d, t)
        print("   %-26s -> %-30s %s" % (bron, doel, "BIJGEWERKT" if nieuw else ""))

    print("— de Engelse speelkist —")
    for bron, doel in sorted(EN_KIST.items()):
        t = lees(bron)
        if t is None: continue
        d = HIER / doel
        if not d.parent.is_dir():
            print("   MAP BESTAAT NIET: %s (en/toys/index.qmd hoort er te staan)" % d.parent); fout += 1; continue
        t, n_w = WERKBRIEFJE.subn("", t)
        if NOG_EEN_BRIEFJE.search(t):
            print("   WERKBRIEFJE BLEEF STAAN in %s — staat er een MIEKE-/BEN-regel niet op een eigen regel?" % bron)
            fout += 1; continue
        t, n = TERUG_EN.subn(
            lambda m: m.group(1) + 'href="/en/toys/"' + m.group(2)
                      + "← Back to the toy box</a>", t)
        t = pas_toe_los(t, doel)
        nieuw = schrijf(d, t)
        print("   %-28s -> %-34s %d werkbriefje(s) eruit, %s%s" % (
            bron, doel, n_w, "terugknop om" if n else "TERUGKNOP NIET GEVONDEN",
            "  BIJGEWERKT" if nieuw else ""))
        if not n:
            fout += 1

    print("— de broertjes —")
    # Geteld, niet getikt: de eindregel noemde tot 11-11-2026 `7 * len(BROERTJES)`
    # kopieën. Met het vertrekpunt-speeltje zijn het er 8 per broertje, en dan was
    # het totaal in "x van de N kopieën" 3 te laag, zonder dat iets het zei.
    n_broertjes = 0
    for tak in BROERTJES:
        map_ = HIER / "oefenboeken" / "broertjes" / tak / "speeltjes"
        if not map_.is_dir():
            print("   map ontbreekt: %s" % map_); fout += 1; continue
        n_bij = 0
        for f in sorted(map_.glob("*.html")):
            t = lees(f.name)
            if t is None:
                print("   %s/%s heeft geen bron meer" % (tak, f.name)); continue
            if schrijf(f, t):
                n_bij += 1
        totaal = len(list(map_.glob("*.html")))
        n_broertjes += totaal
        print("   %-4s %d bestanden, waarvan %d bijgewerkt" % (tak, totaal, n_bij))

    verwacht = set(KIST.values()) | {"index.qmd", "_LEESMIJ.md"}
    for o in sorted(p.name for p in kist.iterdir() if p.name not in verwacht):
        print("ONBEKEND IN DE KIST: %s (staat niet in de lijst van dit script)" % o)
    en_kist = HIER / "en" / "toys"
    verwacht_en = {Path(d).name for d in EN_KIST.values()} | {"index.qmd", "index.html"}
    if en_kist.is_dir():
        for o in sorted(p.name for p in en_kist.iterdir() if p.name not in verwacht_en):
            print("ONBEKEND IN DE ENGELSE KIST: en/toys/%s (staat niet in EN_KIST)" % o)

    if veranderd:
        print("\n%d van de %d kopieën liepen achter en zijn bijgewerkt:" % (
            len(veranderd), len(KIST) + len(LOSSE_ADRESSEN) + len(EN_KIST) + n_broertjes))
        for v in veranderd:
            print("   %s" % v)
    else:
        print("\nAlle kopieën waren al gelijk aan de bron.")

    if fout:
        sys.exit("\n%d probleem(en) — niet publiceren zonder dit op te lossen." % fout)
    print("\nKlaar. Nu: rm -rf _site && quarto render --to html, dan committen en pushen.")

if __name__ == "__main__":
    main()
