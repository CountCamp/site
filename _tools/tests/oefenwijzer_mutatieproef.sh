#!/usr/bin/env bash
# ============================================================
# oefenwijzer_mutatieproef.sh — meet de TOETS, niet de wachter.
#
#   bash _tools/tests/oefenwijzer_mutatieproef.sh
#
# oefenwijzer_test.py groen is een bewering: een toets die nooit rood kán worden,
# staat ook groen. Hier wordt telkens één plek in een KOPIE van _tools/oefenwijzer.py
# of _tools/oefenwijzer_proef.py kreupel gemaakt -- als eerste elk van de vijf regels
# R1-R5 helemaal weggehaald --, en de toets krijgt die kopie
# (OEFENWIJZER_GEREEDSCHAP=...). Hij moet rood worden. Blijft hij groen, dan was die
# plek versiering. De echte bestanden worden nooit aangeraakt.
#
# Afloop: 0 elke mutatie opgemerkt, 1 minstens één versiering of mislukte mutatie.
# ============================================================
set -uo pipefail
cd "$(dirname "$0")/../.." || exit 3
M="$(mktemp -d)"
trap 'rm -rf "$M"' EXIT
zorgelijk=0
getal=0

proef() {  # $1 = naam, $2 = bestand (oefenwijzer.py | oefenwijzer_proef.py), $3 = oud, $4 = nieuw
  getal=$((getal + 1))
  local k="$M/mutant_$getal"
  mkdir -p "$k"
  cp _tools/oefenwijzer.py _tools/oefenwijzer_proef.py "$k/"
  if ! python3 - "$k/$2" "$3" "$4" <<'PY'
import sys
pad, oud, nieuw = sys.argv[1:4]
s = open(pad, encoding="utf-8").read()
if s.count(oud) != 1:
    sys.exit("mutatie niet toepasbaar: %r staat er %d keer in" % (oud[:70], s.count(oud)))
open(pad, "w", encoding="utf-8").write(s.replace(oud, nieuw))
PY
  then
    echo "  MISLUKT    $1 -- de mutatie paste niet meer op de code"
    zorgelijk=$((zorgelijk + 1)); return
  fi
  if OEFENWIJZER_GEREEDSCHAP="$k" python3 _tools/tests/oefenwijzer_test.py > "$M/uit" 2>&1; then
    echo "  VERSIERING $1 -- de toets bleef groen"
    zorgelijk=$((zorgelijk + 1))
  else
    echo "  opgemerkt  $1 -- $(grep -c '^FOUT' "$M/uit") geval(len) rood, bv. $(grep -m1 '^FOUT' "$M/uit" | cut -c7-95)"
  fi
}

echo "mutatieproef -- verminkt een kopie van oefenwijzer.py / oefenwijzer_proef.py en kijkt of de toets dat merkt"
# De vijf regels, elk helemaal weg: wat hij zou melden, verdwijnt in het niets.
for r in R1 R2 R3 R4 R5; do
  proef "regel $r weggehaald" oefenwijzer_proef.py "gezakt[\"$r\"].append(" "(lambda *_a: None)("
done
# De proefdrukbalk weer als tekst lezen: dan zakt elke Engelse bladzij van een spooksite.
proef "de proefdrukbalk telt als tekst" oefenwijzer_proef.py \
  '        if any("spookbalk" in k for k in klassen):
            return "proefbalk"' \
  '        if False:
            return "proefbalk"'
# Het invullen.
proef "het Engels nooit als doel (altijd de Nederlandse oefening)" oefenwijzer.py \
  'for taal in ("en", "nl"):
        paden = kaart.get' \
  'for taal in ("nl",):
        paden = kaart.get'
proef "geen (in Dutch) bij een Nederlands doel" oefenwijzer.py \
  '            inhoud = met_label(inhoud)' '            inhoud = inhoud'
proef "het oude label blijft staan als het Engels er is" oefenwijzer.py \
  'inhoud = LABEL.sub("", m.group("inhoud"))' 'inhoud = m.group("inhoud")'
proef "het label achter de slotpijl" oefenwijzer.py \
  'm = re.search(r"\s*→\s*$", inhoud)' 'm = None'
proef "--controleer schrijft toch" oefenwijzer.py \
  '            if not a.controleer:' '            if True:'
proef "ook wegwijzers in een script of commentaar invullen" oefenwijzer.py \
  'return [m for m in MERK.finditer(t) if not any(a <= m.start() < b for a, b in weg)]' \
  'return list(MERK.finditer(t))'
proef "twee wegwijzers voor één boek niet melden" oefenwijzer.py 'if k > 1:' 'if k > 99:'
# De wachter.
proef "een regel die blokkeert, houdt niets tegen" oefenwijzer.py \
  '        if stand[r] == "blokkeert":
            gaten +=' \
  '        if False:
            gaten +='
proef "blind voor een blokkerende regel telt als groen" oefenwijzer.py \
  'code = 1 if gaten else (3 if blind_gaten else 0)' 'code = 1 if gaten else 0'
proef "een Nederlandse zijbalk met een hoofdstuk te weinig is niet blind" oefenwijzer.py \
  'if taal == "nl" and hfd - set(nrs):' 'if False:'
proef "R4 telt ook de Nederlandse hoofdstukken (die van het lab zijn)" oefenwijzer.py \
  'r4_talen=("en",), kaart=kaart)' 'r4_talen=("en", "nl"), kaart=kaart)'
proef "het boekoverzicht niet nakijken" oefenwijzer.py \
  'gezakt["R4"] = gezakt["R4"] + r4_overzicht(site)' 'gezakt["R4"] = gezakt["R4"]'
proef "een stand zonder een van de vijf regels niet opmerken" oefenwijzer.py '    if mist:' '    if False:'
proef "KAN BLOKKEREN nooit zeggen" oefenwijzer.py '        elif not z and not (blind and r in KAARTREGELS):' '        elif False:'

echo
echo "$getal mutatie(s), $((getal - zorgelijk)) opgemerkt, $zorgelijk versiering of mislukt"
[ "$zorgelijk" -eq 0 ] && exit 0 || exit 1
