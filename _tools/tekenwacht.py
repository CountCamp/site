#!/usr/bin/env python3
"""tekenwacht.py — staan er bytes op een bladzij waar een teken hoort?

    python3 _tools/tekenwacht.py                 de repo waarin dit script staat
    python3 _tools/tekenwacht.py --wortel <map>  een andere map (voor de toets)

WAAROM (23-12-2026, spoor manuscript_minteken). Ben zag het zelf: in tabel 1.2 van
manuscript/h1.html stond <e2><88><92>0.6 waar −0.6 hoort. Dat zijn de drie bytes
van het minteken (U+2212), zoals R ze afdrukt als het draait in een tekenset
zonder UTF-8 (een kale ssh of een zettershell: LC_CTYPE=C). De levering van
17-12-2026 (site-commit 7e0e1cd6, H1 H3 H4 H5 H6 H7 H12) is zo gerenderd, en geen
enkele poort zag het: de pagina bouwde, de stempel klopte, de bladzij stond er.
boek/publiceer.sh in het lab kiest sinds 18-12 zelf UTF-8, maar dat beschermt
alleen die ene pers, en wat er al stond bleef staan.

WAT HIJ ZOEKT. Vier vormen van hetzelfde ding, alle vier gemeten op de site:
  &lt;e2&gt;   een bytetoken, ge-escaped. Zo staat het in een formule of een
             tabelcel: pandoc escapet de < en >.
  <e2>       hetzelfde token, RAUW. Pandoc ziet <e2> als een HTML-tag (een letter
             en dan een cijfer) en laat hem staan, met een </e2> erachter. De
             browser toont zo'n onbekende tag niet, dus de lezer ziet <88><92>110
             en het eerste byte is weg. Een wachter op alleen &lt;e2&gt; mist dit.
  &lt;U+2212&gt; en <U+2212>
             wat R schrijft voor een teken dat als UTF-8 gemarkeerd is (gemeten in
             het lab op 18-12, H10).
Alleen bytes van 80 tot ff tellen: R schrijft alleen niet-ASCII zo, en met die grens
gaat hij nergens anders af. Gemeten op 23-12-2026 over 598 bladzijden: buiten
manuscript/ nul treffers; elke hex-waarde toelaten gaf er 516, allemaal <dd>.
Om dezelfde reden telt <dd> (de HTML-tag) nooit mee, ook ge-escaped niet.
En een vijfde vorm, die geen bytes toont maar een teken stil vervangt:
  'e'en      macOS maakt in een kale tekenset van é een 'e. Zo stond er in H3 sinds
             17-12 "afgerond op 'e'en cijfer". Hij zoekt letter-apostrof-klinker-
             letter buiten <script> en <style>: 1 treffer op 598 bladzijden, die in H3.

WAT HIJ LEEST. Elke .html onder de wortel: wat in de repo staat en dus meegaat.
Niet: .git, .claude (werkkopieën van zetters), _logs, .quarto, __pycache__,
node_modules en _site* (bouwuitvoer; die is morgen anders). De Nederlandse
bladzijden die pas de Action uit een .qmd bouwt, staan niet in de repo en ziet
hij dus niet; die bouwt de Action in een UTF-8-omgeving.

AFLOOP (huisafspraak): 0 schoon · 1 minstens één bladzij met bytenotatie ·
3 kon niet kijken (de map bestaat niet, er staat geen enkele .html in, of een
bladzij is niet te lezen). Bij 1 noemt hij per bladzij het aantal plekken, welk
teken er had moeten staan en één plek met zijn omgeving.

WAT DIT NIET DEKT. Van de stille vervangingen alleen de apostrof-vorm, want alleen
die is gezien. Een ë die "e wordt, een à die `a wordt, een teken dat R als ?
afdrukt: niet. Een vervanging aan het eind van een woord (caf'e) ook niet; het
patroon wil een letter erna, anders gaat het af op elke Engelse apostrof.
Andersom gaat hij WEL af op Franse elisie in lezerstekst (l'eau, d'ici); op de
site stond die op 23-12 nergens. Komt hij, zet hem dan in <span lang="fr"> en
laat deze wachter dat overslaan, of schrijf hem met ’ (U+2019).
Getoetst door _tools/tests/tekenwacht_test.sh.
"""
from __future__ import annotations

import argparse
import os
import re
import sys

SLA_OVER = {".git", ".claude", "_logs", ".quarto", "__pycache__", "node_modules"}

# Eén bytetoken in een van de drie gedaanten. <dd> (de HTML-tag) nooit.
_HEX = r"(?![dD][dD])([89a-fA-F][0-9a-fA-F])"
TOKEN = re.compile(r"&lt;" + _HEX + r"&gt;|<" + _HEX + r">|</" + _HEX + r">")
# Een plek: tokens die direct op elkaar volgen (zo komt één teken in twee tot vier bytes).
PLEK = re.compile(r"(?:(?:&lt;|</?)(?![dD][dD])[89a-fA-F][0-9a-fA-F](?:&gt;|>))+")
UNICODE = re.compile(r"(?:&lt;|<)U\+([0-9A-Fa-f]{4,6})(?:&gt;|>)")
# De stille vervanging: macOS maakt in een kale tekenset van é een 'e, dus van
# "één" "'e'en" (H8 op 18-12, H3 op 17-12: "afgerond op 'e'en cijfer"). Alleen de
# vorm letter-apostrof-klinker-letter, en buiten <script> en <style>. Gemeten op
# 23-12-2026 over 598 bladzijden: 1 treffer (die in H3), elders 0. "zo'n", "auto's",
# "'s avonds", "y'all" en "o'clock" vallen erbuiten (medeklinker of a na de apostrof).
VERVANGING = re.compile(r"[a-z](?:&#39;|&#x27;|')[eiou][a-z]")


def zonder_code(tekst: str) -> str:
    """De tekst zonder <script>…</script> en <style>…</style>. Met find en niet met
    een regex: <(script|style)\\b.*?</\\1> deed 9,5 s over de site (23-12-2026)."""
    laag, stukken, i = tekst.lower(), [], 0
    while True:
        begin = [p for p in (laag.find("<script", i), laag.find("<style", i)) if p >= 0]
        if not begin:
            stukken.append(tekst[i:])
            return " ".join(stukken)
        a = min(begin)
        eind = laag.find("</script" if laag.startswith("<script", a) else "</style", a)
        stukken.append(tekst[i:a])
        sluit = laag.find(">", eind) if eind >= 0 else -1
        i = len(tekst) if sluit < 0 else sluit + 1


def lees_teken(stuk: str) -> str:
    """Wat er had moeten staan: de bytes van een plek als UTF-8 gelezen."""
    bytes_ = bytes(int(m.group(1) or m.group(2), 16)
                   for m in re.finditer(r"&lt;([0-9a-fA-F]{2})&gt;|<([0-9a-fA-F]{2})>", stuk))
    try:
        t = bytes_.decode("utf-8")
        return f"{t} (U+{ord(t):04X})" if len(t) == 1 else repr(t)
    except UnicodeDecodeError:
        return "geen heel teken: " + " ".join(f"{b:02x}" for b in bytes_)


def bekijk(tekst: str):
    """Geef (aantal plekken, {teken: aantal}, eerste plek met omgeving)."""
    plekken, tekens, eerste = 0, {}, None
    for m in PLEK.finditer(tekst):
        if all(s.startswith("</") for s in re.findall(r"&lt;|</?", m.group(0))):
            continue  # alleen sluittags (</e2></e2>): die horen bij plekken die al geteld zijn
        plekken += 1
        t = lees_teken(m.group(0))
        tekens[t] = tekens.get(t, 0) + 1
        eerste = eerste or m
    for m in UNICODE.finditer(tekst):
        plekken += 1
        t = chr(int(m.group(1), 16))
        k = f"{t} (U+{ord(t):04X}, als <U+...>)"
        tekens[k] = tekens.get(k, 0) + 1
        eerste = eerste or m
    tekst_zonder_code = zonder_code(tekst)
    for m in VERVANGING.finditer(tekst_zonder_code):
        plekken += 1
        k = "stille vervanging (apostrof voor een klinker: 'e'en waar één hoort)"
        tekens[k] = tekens.get(k, 0) + 1
        if not eerste:
            # De plek in de tekst zonder code; de omgeving komt dan ook daaruit.
            tekst, eerste = tekst_zonder_code, m
    # Een losse sluittag zonder plek ervoor is ook bytenotatie; tel hem dan alsnog.
    if plekken == 0:
        m = TOKEN.search(tekst)
        if m:
            plekken, eerste = 1, m
            tekens["losse bytetag"] = 1
    omgeving = None
    if eerste:
        a, b = max(0, eerste.start() - 70), min(len(tekst), eerste.end() + 40)
        omgeving = re.sub(r"\s+", " ", tekst[a:b])
    return plekken, tekens, omgeving


def bladzijden(wortel: str):
    for d, mappen, bestanden in os.walk(wortel):
        mappen[:] = sorted(m for m in mappen if m not in SLA_OVER and not m.startswith("_site"))
        for b in sorted(bestanden):
            if b.endswith(".html"):
                yield os.path.join(d, b)


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--wortel", default=os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
    a = ap.parse_args()
    wortel = os.path.abspath(a.wortel)
    if not os.path.isdir(wortel):
        print(f"tekenwacht: BLIND — {wortel} bestaat niet; niets gelezen, dus niets gekeurd.")
        return 3
    gelezen, fout, onleesbaar = 0, [], []
    for pad in bladzijden(wortel):
        rel = os.path.relpath(pad, wortel)
        try:
            with open(pad, "rb") as f:
                tekst = f.read().decode("utf-8", "replace")
        except OSError as e:
            onleesbaar.append(f"{rel} ({e.strerror})")
            continue
        gelezen += 1
        plekken, tekens, omgeving = bekijk(tekst)
        if plekken:
            fout.append((rel, plekken, tekens, omgeving))
    if onleesbaar:
        print(f"tekenwacht: BLIND — {len(onleesbaar)} bladzij(den) niet te lezen: " + "; ".join(onleesbaar[:5]))
        return 3
    if gelezen == 0:
        print(f"tekenwacht: BLIND — geen enkele .html onder {wortel}; niets gelezen is niet schoon.")
        return 3
    if not fout:
        print(f"tekenwacht: {gelezen} bladzijden gelezen, geen bytenotatie (<e2>, &lt;e2&gt;, <U+2212>) "
              f"en geen stille vervanging ('e'en).")
        return 0
    print(f"tekenwacht: {len(fout)} van {gelezen} bladzijden dragen bytes of een vervangen teken waar een teken hoort:")
    for rel, plekken, tekens, omgeving in fout:
        welke = ", ".join(f"{n}× {t}" for t, n in sorted(tekens.items(), key=lambda kv: -kv[1]))
        print(f"  {rel}: {plekken} plek(ken) — {welke}")
        print(f"      bv. …{omgeving}…")
    return 1


if __name__ == "__main__":
    sys.exit(main())
