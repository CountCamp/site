#!/usr/bin/env bash
# ============================================================
# notatiewacht_bedrading_mutatieproef.sh — meet de TOETS van de draad, niet de draad.
#
#   bash _tools/tests/notatiewacht_bedrading_mutatieproef.sh
#
# `notatiewacht_bedrading_test.sh` groen is een bewering: een toets die nooit rood
# kán worden, staat ook groen. Hier wordt een KOPIE van naar_buiten.sh, publish.yml
# of proefdruk.yml telkens op één plek verminkt, en de toets krijgt die kopie
# (NAAR_BUITEN= / PUBLISH_YML= / PROEFDRUK_YML=). Hij moet rood worden, en met de
# zaak die erbij hoort -- een verminking die om een andere reden rood wordt,
# bewijst niets. De echte bestanden worden nooit aangeraakt.
# Ontstaan 23-12-2026 (spoor notatiewacht_bedraden), naar naar_buiten_poort_mutatieproef.sh.
#
# Afloop: 0 elke mutatie gevangen door de verwachte zaak, 1 niet.
# ============================================================
set -uo pipefail
cd "$(dirname "$0")/../.." || exit 3
M="$(mktemp -d)"
trap 'rm -rf "$M"' EXIT
slecht=0

proef() {  # $1 = naam, $2 = nb|pub|proef, $3 = tekst in de ZAKT-regel die moet zakken, $4 = python over s
  local bron uit
  case "$2" in
    nb)    bron=_tools/naar_buiten.sh ;;
    pub)   bron=.github/workflows/publish.yml ;;
    proef) bron=.github/workflows/proefdruk.yml ;;
  esac
  uit="$M/kreupel.$2"
  if ! python3 - "$bron" "$uit" "$4" <<'PY'
import re, sys
bron, uit, expr = sys.argv[1], sys.argv[2], sys.argv[3]
s = open(bron, encoding="utf-8").read()
# in_functie(oud, nieuw): vervang alleen binnen notatie_nakijken() -- dezelfde regels
# staan ook in de andere poorten van naar_buiten.sh.
def in_functie(oud, nieuw):
    i = s.index("notatie_nakijken() {")
    j = s.index("\n}\n", i)
    deel = s[i:j]
    if deel.count(oud) != 1:
        sys.exit("niet precies één keer in de functie: %r" % oud)
    return s[:i] + deel.replace(oud, nieuw) + s[j:]
def een_keer(oud, nieuw):
    if s.count(oud) != 1:
        sys.exit("niet precies één keer: %r (%d keer)" % (oud, s.count(oud)))
    return s.replace(oud, nieuw)
n = eval(expr)
if n == s:
    sys.exit("mutatie veranderde niets")
open(uit, "w", encoding="utf-8").write(n)
PY
  then
    echo "  MISLUKT    $1 -- de mutatie paste niet meer op de code"
    slecht=$((slecht + 1)); return
  fi
  local env=(ALLEEN_DE_DRAAD=1)
  case "$2" in
    nb)    env+=(NAAR_BUITEN="$uit") ;;
    pub)   env+=(PUBLISH_YML="$uit") ;;
    proef) env+=(PROEFDRUK_YML="$uit") ;;
  esac
  if env "${env[@]}" bash _tools/tests/notatiewacht_bedrading_test.sh > "$M/uit" 2>&1; then
    echo "  VERSIERING $1 -- de toets bleef groen"
    slecht=$((slecht + 1)); return
  fi
  if command grep '^  ZAKT' "$M/uit" | command grep -qF -- "$3"; then
    echo "  opgemerkt  $1 -- door '$3' ($(command grep -c '^  ZAKT' "$M/uit") zaak/zaken zakten)"
  else
    echo "  MISLUKT    $1 -- rood, maar niet door '$3':"
    command grep '^  ZAKT' "$M/uit" | head -3 | sed 's/^/               /'
    slecht=$((slecht + 1))
  fi
}

echo "nulmeting: de echte bestanden"
if ALLEEN_DE_DRAAD=1 bash _tools/tests/notatiewacht_bedrading_test.sh > "$M/uit" 2>&1; then
  echo "  ok         $(tail -1 "$M/uit")"
else
  echo "  MISLUKT    de toets staat al rood met de echte bestanden; dit is geen uitslag"
  command grep '^  ZAKT' "$M/uit" | head -5; exit 1
fi

echo "mutaties in naar_buiten.sh"
proef "--nakijken roept de notatiepoort niet aan" nb "D7 dollar, schakelaar AAN: --nakijken HOUDT TEGEN" \
  'een_keer("  notatie_nakijken     blokkerend || code=1\n", "")'
proef "--nakijken: || true in plaats van || code=1" nb "D7 dollar, schakelaar AAN: --nakijken HOUDT TEGEN" \
  'een_keer("notatie_nakijken     blokkerend || code=1", "notatie_nakijken     blokkerend || true")'
proef "--productie roept hem meldend aan" nb "D8 dollar, schakelaar AAN: --productie HOUDT TEGEN" \
  'een_keer("  notatie_nakijken blokkerend     ||", "  notatie_nakijken melden     ||")'
proef "--productie stopt niet als hij rood is (set -e stopt hem dan zwijgend)" nb "D8b met 'Niet geleverd'" \
  'een_keer("  notatie_nakijken blokkerend     || { echo \"  Niet geleverd.\"; exit 1; }", "  notatie_nakijken blokkerend")'
proef "--lokaal roept hem niet aan" nb "D9a en zegt het" \
  's.replace("  tekens_nakijken melden\n  notatie_nakijken melden\n  doe bash", "  tekens_nakijken melden\n  doe bash", 1)'
proef "--proefdruk roept hem niet aan" nb "D10a en zegt het" \
  's.replace("  tekens_nakijken melden\n  notatie_nakijken melden\n  [ \"$TAK\"", "  tekens_nakijken melden\n  [ \"$TAK\"", 1)'
proef "de poort laat de bytes niet aan de tekenwacht: dubbel rood" nb "D2b en niet ook de notatiewacht (geen dubbel rood)" \
  'in_functie(" --repo --zonder-bytes |", " --repo |")'
proef "de poort leest _site/ in plaats van de werkkopie" nb "D1 schoon: --nakijken groen" \
  'in_functie(" --repo --zonder-bytes |", " --zonder-bytes |")'
proef "de poort houdt nooit tegen" nb "D7 dollar, schakelaar AAN: --nakijken HOUDT TEGEN" \
  'in_functie("  if [ \"$streng\" = blokkerend ]; then return 1; fi\n", "")'
proef "de poort ziet een blinde wachter (afloop 3) als groen" nb "D12 een notatiewacht die niet kan kijken" \
  'in_functie("if [ \"$code\" -eq 0 ]; then return 0; fi", "if [ \"$code\" -eq 0 ] || [ \"$code\" -eq 3 ]; then return 0; fi")'

echo "mutaties in publish.yml"
proef "de stap is weg" pub "B1" \
  're.sub(r"\n      - name: Notatiewacht\n(?:        .*\n)+", "\n", s, count=1)'
proef "de stap met || true" pub "B1" \
  'een_keer("run: python3 _tools/notatiewacht.py\n", "run: python3 _tools/notatiewacht.py || true\n")'
proef "de stap leest de werkkopie zonder bytes" pub "B1" \
  'een_keer("run: python3 _tools/notatiewacht.py\n", "run: python3 _tools/notatiewacht.py --repo --zonder-bytes\n")'
proef "de stap met continue-on-error" pub "B1" \
  'een_keer("        run: python3 _tools/notatiewacht.py\n", "        continue-on-error: true\n        run: python3 _tools/notatiewacht.py\n")'
proef "de stap ná de publicatie" pub "B1" \
  '(lambda m: s[:m.start()] + "\n" + s[m.end():] + "\n      - name: Notatiewacht\n        run: python3 _tools/notatiewacht.py\n")(re.search(r"\n      - name: Notatiewacht\n(?:        .*\n)+", s))'

echo "mutaties in proefdruk.yml"
proef "de regel is weg" proef "C1" \
  'een_keer("          python3 _tools/notatiewacht.py\n", "")'
proef "de regel met || true" proef "C1" \
  'een_keer("          python3 _tools/notatiewacht.py\n", "          python3 _tools/notatiewacht.py || true\n")'
proef "de regel zonder bytes" proef "C1" \
  'een_keer("          python3 _tools/notatiewacht.py\n", "          python3 _tools/notatiewacht.py --zonder-bytes\n")'

echo
if [ "$slecht" -eq 0 ]; then
  echo "Alle mutaties opgemerkt, elk door de zaak die erbij hoort."
else
  echo "$slecht mutatie(s) niet opgemerkt, of om de verkeerde reden."
fi
[ "$slecht" -eq 0 ]
