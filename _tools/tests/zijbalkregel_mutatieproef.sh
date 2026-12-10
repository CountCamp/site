#!/usr/bin/env bash
# ============================================================
# zijbalkregel_mutatieproef.sh — meet de TOETS, niet de regel.
#
#   bash _tools/tests/zijbalkregel_mutatieproef.sh
#
# zijbalkregel_test.py groen is een bewering. Hier wordt telkens één plek in een
# KOPIE van _tools/zijbalkregel.py kreupel gemaakt, en de toets moet dat merken.
# Blijft hij groen, dan was die plek versiering. De eerste mutatie zet de lezing
# van vóór 10-12-2026 terug (alleen dubbele aanhalingstekens): daarop moet de toets
# rood zijn, want daarmee stond "0 to 6" op de plank terwijl H7 online was.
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
  local k="$M/mutant_$getal"
  mkdir -p "$k" && cp _tools/oefenwijzer_proef.py "$k/" || { echo "  MISLUKT    $1 -- kon _tools/ niet kopiëren"; zorgelijk=$((zorgelijk + 1)); return; }
  if ! python3 - _tools/zijbalkregel.py "$k/zijbalkregel.py" "$2" "$3" <<'PY'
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
  if GEREEDSCHAP="$k" python3 _tools/tests/zijbalkregel_test.py > "$M/uit" 2>&1; then
    echo "  VERSIERING $1 -- de toets bleef groen"
    zorgelijk=$((zorgelijk + 1))
  else
    echo "  opgemerkt  $1 -- $(grep -c '^FOUT' "$M/uit") geval(len) rood, bv. $(grep -m1 '^FOUT' "$M/uit" | cut -c7-110)"
  fi
}

proef "alleen dubbele aanhalingstekens (de lezing van vóór 10-12-2026)" \
  "section:\\s*[\\\"']?\" + re.escape(kop)" "section:\\s*\\\"\" + re.escape(kop)"
proef "commentaar telt mee" \
  'r"^\s*(?:-\s+)?section:' 'r"^.*section:'
proef "een nummer twee keer" \
  '{int(m.group(1)) for r in f.read().splitlines() for m in [rx.match(r)] if m}' \
  '[int(m.group(1)) for r in f.read().splitlines() for m in [rx.match(r)] if m]'
proef "gebouwd: altijd de Nederlandse kaart" \
  'kaart.get((boek.upper(), taal), {})' 'kaart.get((boek.upper(), "nl"), {})'
proef "gebouwd: geen voorpagina wordt 'geen hoofdstukken'" \
  '        return None' '        return []'

echo
echo "$getal mutatie(s), $((getal - zorgelijk)) opgemerkt, $zorgelijk versiering of mislukt"
[ "$zorgelijk" -eq 0 ] && exit 0 || exit 1
