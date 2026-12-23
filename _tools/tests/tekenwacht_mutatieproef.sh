#!/usr/bin/env bash
# ============================================================
# tekenwacht_mutatieproef.sh — meet de TOETS (tekenwacht_test.sh), niet de wachter.
#
#   bash _tools/tests/tekenwacht_mutatieproef.sh
#
# Een toets die nooit rood kán worden, staat ook groen. Hier wordt een KOPIE van
# tekenwacht.py of naar_buiten.sh telkens op één plek verminkt, en de toets krijgt
# die kopie (GEREEDSCHAP=... of NAAR_BUITEN=...). Hij moet rood worden, en met de
# zaak die erbij hoort -- een verminking die om een andere reden rood wordt,
# bewijst niets. De echte bestanden worden nooit aangeraakt.
#
# Afloop: 0 elke mutatie gevangen door de verwachte zaak, 1 niet.
# ============================================================
set -uo pipefail
cd "$(dirname "$0")/../.." || exit 3
M="$(mktemp -d)"
trap 'rm -rf "$M"' EXIT
slecht=0

proef() {  # $1 = naam, $2 = wacht|poort, $3 = zaak die moet zakken, $4 = python over s
  local bron uit
  if [ "$2" = wacht ]; then bron=_tools/tekenwacht.py; mkdir -p "$M/g"; uit="$M/g/tekenwacht.py"
  else bron=_tools/naar_buiten.sh; uit="$M/kreupel.sh"; fi
  python3 - "$bron" "$uit" "$4" <<'PY'
import sys
bron, uit, expr = sys.argv[1], sys.argv[2], sys.argv[3]
s = open(bron, encoding="utf-8").read()
n = eval(expr)
if n == s:
    sys.exit("mutatie veranderde niets")
open(uit, "w", encoding="utf-8").write(n)
PY
  if [ $? -ne 0 ]; then
    echo "  MISLUKT    $1 -- de mutatie paste niet meer op de code"
    slecht=$((slecht + 1)); return
  fi
  local ok
  if [ "$2" = wacht ]; then
    GEREEDSCHAP="$M/g" bash _tools/tests/tekenwacht_test.sh > "$M/uit" 2>&1; ok=$?
  else
    NAAR_BUITEN="$M/kreupel.sh" bash _tools/tests/tekenwacht_test.sh > "$M/uit" 2>&1; ok=$?
  fi
  if [ "$ok" = 0 ]; then
    echo "  VERSIERING $1 -- de toets bleef groen"
    slecht=$((slecht + 1)); return
  fi
  if grep -q "^  ZAKT  $3" "$M/uit"; then
    echo "  opgemerkt  $1 -- door zaak $3"
  else
    echo "  MISLUKT    $1 -- rood, maar niet door zaak $3:"
    grep '^  ZAKT' "$M/uit" | head -3 | sed 's/^/               /'
    slecht=$((slecht + 1))
  fi
}

echo "mutatieproef -- verminkt een kopie en kijkt of tekenwacht_test.sh dat merkt"
# De wachter
proef "alleen de ge-escapete vorm, de rauwe <e2>-tag niet" wacht "B2" \
  's.replace("TOKEN = re.compile(r\"&lt;\" + _HEX + r\"&gt;|<\" + _HEX + r\">|</\" + _HEX + r\">\")", "TOKEN = re.compile(r\"&lt;\" + _HEX + r\"&gt;\")").replace("(?:&lt;|</?)(?![dD][dD])", "(?:&lt;)(?![dD][dD])")'
proef "de <U+XXXX>-vorm vergeten" wacht "B5" \
  's.replace("    for m in UNICODE.finditer(tekst):", "    for m in []:")'
proef "<dd> telt toch mee" wacht "A1" \
  's.replace("_HEX = r\"(?![dD][dD])(", "_HEX = r\"(").replace("(?:&lt;|</?)(?![dD][dD])", "(?:&lt;|</?)")'
proef "elke hex-waarde telt (ook <16> in JavaScript)" wacht "A3" \
  's.replace("([89a-fA-F][0-9a-fA-F])", "([0-9a-fA-F][0-9a-fA-F])").replace("(?![dD][dD])[89a-fA-F][0-9a-fA-F]", "(?![dD][dD])[0-9a-fA-F][0-9a-fA-F]")'
proef "bouwuitvoer en werkruimte worden ook gelezen" wacht "A4" \
  's.replace("if m not in SLA_OVER and not m.startswith(\"_site\")", "if m != \".git\"")'
proef "submappen worden niet gelezen" wacht "B7" \
  's.replace("        mappen[:] = sorted(", "        mappen[:] = [] and sorted(")'
proef "een losse sluittag telt niet" wacht "B8" \
  's.replace("            plekken, eerste = 1, m\n", "            pass\n").replace("            tekens[\"losse bytetag\"] = 1\n", "")'
proef "de stille vervanging 'e'en wordt niet gezocht" wacht "B10" \
  's.replace("    for m in VERVANGING.finditer(tekst_zonder_code):", "    for m in []:")'
proef "JavaScript telt mee bij de stille vervanging" wacht "A5" \
  's.replace("    tekst_zonder_code = zonder_code(tekst)", "    tekst_zonder_code = tekst")'
proef "een a na de apostrof telt ook (y-apostrof-all)" wacht "A5" \
  's.replace("(?:&#39;|&#x27;|'"'"')[eiou][a-z]", "(?:&#39;|&#x27;|'"'"')[aeiou][a-z]")'
proef "niets gelezen heet schoon" wacht "C2" \
  's.replace("    if gelezen == 0:\n", "    if False:\n")'
proef "een onleesbare bladzij wordt overgeslagen" wacht "C3" \
  's.replace("    if onleesbaar:\n", "    if False:\n")'
# De bedrading
proef "--nakijken roept de tekenwacht niet aan" poort "D1" \
  's.replace("  tekens_nakijken      blokkerend || code=1\n", "")'
proef "--productie gaat door bij rood" poort "D1" \
  's.replace("  tekens_nakijken blokkerend      || { echo \"  Niet geleverd.\"; exit 1; }", "  tekens_nakijken blokkerend")'
proef "de poort houdt nooit tegen" poort "D1" \
  '(lambda i: s[:i] + s[i:].replace("  if [ \"$streng\" = blokkerend ]; then return 1; fi\n", "", 1))(s.index("tekens_nakijken() {"))'
proef "de poort ziet een blinde wachter (afloop 3) als groen" poort "D1" \
  '(lambda i: s[:i] + s[i:].replace("if [ \"$code\" -eq 0 ]; then return 0; fi", "if [ \"$code\" -eq 0 ] || [ \"$code\" -eq 3 ]; then return 0; fi", 1))(s.index("tekens_nakijken() {"))'
proef "--proefdruk roept hem niet aan" poort "D1" \
  '(lambda i: s[:i] + s[i:].replace("  tekens_nakijken melden\n", "", 1))(s.index("--proefdruk)\n"))'

echo
if [ "$slecht" -eq 0 ]; then
  echo "Alle mutaties opgemerkt, elk door de zaak die erbij hoort."
else
  echo "$slecht mutatie(s) niet opgemerkt, of om de verkeerde reden."
fi
[ "$slecht" -eq 0 ]
