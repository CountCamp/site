#!/usr/bin/env bash
# ============================================================
# oefenboek_kaart_en_mutatieproef.sh — meet de TOETS, niet het filter.
#
#   bash _tools/tests/oefenboek_kaart_en_mutatieproef.sh
#
# oefenboek_kaart_en_test.sh groen is een bewering. Hier wordt telkens één plek in een
# KOPIE van _tools/oefenboek_kaart_en.lua kreupel gemaakt, en de toets moet dat merken.
# Blijft hij groen, dan was die plek versiering.
# Afloop: 0 elke mutatie opgemerkt, 1 minstens één versiering of mislukte mutatie.
# ============================================================
set -uo pipefail
cd "$(dirname "$0")/../.." || exit 3
M="$(mktemp -d)"
trap 'rm -rf "$M"' EXIT
zorgelijk=0
getal=0

proef() {  # $1 = naam, $2 = oud, $3 = nieuw  (oud moet er precies één keer in staan)
  getal=$((getal + 1))
  local k="$M/mutant_$getal.lua"
  if ! python3 - _tools/oefenboek_kaart_en.lua "$k" "$2" "$3" <<'PY'
import sys
bron, uit, oud, nieuw = sys.argv[1:5]
s = open(bron, encoding="utf-8").read()
if s.count(oud) != 1:
    sys.exit("mutatie niet toepasbaar: %r staat er %d keer in" % (oud[:70], s.count(oud)))
open(uit, "w", encoding="utf-8").write(s.replace(oud, nieuw))
PY
  then
    echo "  MISLUKT    $1 -- de mutatie paste niet meer op de code"
    zorgelijk=$((zorgelijk + 1)); return
  fi
  if OEFENBOEK_KAART_LUA="$k" OEFENBOEK_KAART_PROEF_ACHTER="_mutant" bash _tools/tests/oefenboek_kaart_en_test.sh > "$M/uit" 2>&1; then
    echo "  VERSIERING $1 -- de toets bleef groen"
    zorgelijk=$((zorgelijk + 1))
  else
    echo "  opgemerkt  $1 -- $(grep -c '^FOUT' "$M/uit") zaak/zaken rood, bv. $(grep -m1 '^FOUT' "$M/uit" | cut -c7-90)"
  fi
}

proef "het Engelse oefenboek nooit kiezen" 'if bestaat(wortel .. "/" .. en) then' 'if false then'
proef "geen hreflang=\"nl\" bij een Nederlands doel" '        link.attributes["hreflang"] = "nl"' '        link.attributes["hreflang"] = "en"'
proef "geen (in Dutch) bij een Nederlands doel" '        link.content = met_label(link.content)' '        link.content = link.content'
proef "het label achter de slotpijl" 'if n > 0 and inhoud[n].t == "Str" and inhoud[n].text == "→" then' 'if false then'
proef "het vangnet niet melden" '  if #vangnet > 0 then' '  if false then'
proef "geen MELD-regel als alles klopt" '      meld("oefenboekkaarten " .. NAAM' '      local _ = ("oefenboekkaarten " .. NAAM'

echo
echo "$getal mutatie(s), $((getal - zorgelijk)) opgemerkt, $zorgelijk versiering of mislukt"
[ "$zorgelijk" -eq 0 ] && exit 0 || exit 1
