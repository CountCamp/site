#!/usr/bin/env bash
# ============================================================
# filmkaarten_browser_mutatieproef.sh — ziet filmkaarten_browser_test.py het
# als de filmkaarten op videos/ kapot gaan?
#
#   bash _tools/tests/filmkaarten_browser_mutatieproef.sh [--site _site]
#
# Een toets die altijd groen staat, toetst niets. Elke mutatie is een kopie van
# de gebouwde site (alles gelinkt, behalve styles.css of videos/index.html, die
# gekopieerd en kreupel gemaakt worden), en op elke kopie moet de toets zakken
# (afloop 1). Afloop 3 telt als ontsnapt: dan keek hij niet.
#   1. één kolom op elk scherm (grid-template-columns weg);
#   2. het gewone filmpje niet meer breed (variant B, 2+1);
#   3. de film weer zo breed als de binnenkant van de kaart (width: auto weg);
#   4. twee kolommen al vanaf 768 px (de grens van vóór de testlezers);
#   5. de film weer boven de kop (order: -1);
#   6. de omhulling cc-films weg uit de bladzij;
#   7. de kopregel weer zonder section.level2 (dan wint Quarto's margin-top
#      1rem op de eerste kop onder 992 px: de fout van 23-12-2026).
# Vooraf nodig: wat filmkaarten_browser_test.py nodig heeft (Chrome, een gebouwde
# videos/index.html). Afloop: 0 elke mutatie gevangen, 1 minstens één ontsnapt
# of paste niet meer, 3 de echte site zelf is niet groen (dan zegt dit niets).
# Spoor videopagina, ronde 4, 23-12-2026.
# ============================================================
set -uo pipefail
cd "$(dirname "$0")/../.."
SITE="_site"
[ "${1:-}" = "--site" ] && SITE="${2:?geef een map}"
SITE="$(cd "$SITE" && pwd)"
M="$(mktemp -d)"
trap 'rm -rf "$M"' EXIT
ontsnapt=0
gedaan=0

if ! python3 _tools/tests/filmkaarten_browser_test.py --site "$SITE" > "$M/schoon" 2>&1; then
  echo "  de echte site is zelf niet groen; een mutatieproef zegt dan niets:"
  sed 's/^/          /' "$M/schoon"
  exit 3
fi

kopie() {  # $1 = naam; zet een kopie van de site neer in $M/$1 en geeft het pad
  local w="$M/$1"
  mkdir -p "$w/videos"
  local e
  for e in "$SITE"/*; do
    case "$(basename "$e")" in styles.css|videos) ;; *) ln -s "$e" "$w/$(basename "$e")" ;; esac
  done
  cp "$SITE/styles.css" "$w/styles.css"
  cp "$SITE/videos/index.html" "$w/videos/index.html"
  echo "$w"
}
kreupel() {  # $1 = bestand, $2 = oud, $3 = nieuw; faalt als $2 er niet staat
  python3 - "$1" "$2" "$3" <<'PY'
import sys
p, oud, nieuw = sys.argv[1:4]
s = open(p, encoding="utf-8").read()
if oud not in s:
    sys.exit("mutatie past niet meer: %r" % oud)
open(p, "w", encoding="utf-8").write(s.replace(oud, nieuw, 1))
PY
}
proef() {  # $1 = naam, $2 = bestand in de kopie (styles.css | videos/index.html), $3 = oud, $4 = nieuw
           # en eventueel $5 = oud, $6 = nieuw: een tweede vervanging in hetzelfde bestand
  gedaan=$((gedaan + 1))
  local w
  w="$(kopie "m$gedaan")"
  if ! kreupel "$w/$2" "$3" "$4" 2> "$M/kreupel"; then
    echo "  PAST NIET $1 — $(cat "$M/kreupel")"; ontsnapt=$((ontsnapt + 1)); return
  fi
  if [ $# -ge 6 ] && ! kreupel "$w/$2" "$5" "$6" 2> "$M/kreupel"; then
    echo "  PAST NIET $1 — $(cat "$M/kreupel")"; ontsnapt=$((ontsnapt + 1)); return
  fi
  python3 _tools/tests/filmkaarten_browser_test.py --site "$w" > "$M/uit" 2>&1
  local c=$?
  if [ "$c" = 1 ]; then
    echo "  gevangen  $1 — $(command grep -m1 'ZAKT' "$M/uit" | sed 's/^ *//' | cut -c1-160)"
  else
    echo "  ONTSNAPT  $1 — afloop $c"; sed 's/^/          /' "$M/uit"; ontsnapt=$((ontsnapt + 1))
  fi
}

proef "1 één kolom op elk scherm" styles.css \
  "  grid-template-columns: repeat(2, minmax(0, 1fr));
  gap: 1.4rem;" "  gap: 1.4rem;"
proef "2 het gewone filmpje niet breed (2+1)" styles.css \
  ".cc-films > section:first-child { grid-column: 1 / -1; }" ""
proef "3 de film niet van rand tot rand" styles.css \
  ".cc-films > section > .quarto-video {
  width: auto;" ".cc-films > section > .quarto-video {"
proef "4 twee kolommen al vanaf 768 px" styles.css \
  "@media (max-width: 899.98px) {
  .cc-films { grid-template-columns" "@media (max-width: 767.98px) {
  .cc-films { grid-template-columns"
# order doet alleen iets in een flexkolom, dus de kaart wordt er ook weer een.
proef "5 de film boven de kop" styles.css \
  ".cc-films > section > .quarto-video {
  width: auto;" ".cc-films > section > .quarto-video {
  order: -1;
  width: auto;" \
  ".cc-films > section {
  min-width: 0;" ".cc-films > section {
  display: flex; flex-direction: column;
  min-width: 0;"
proef "6 de omhulling weg uit de bladzij" videos/index.html \
  '<div class="cc-films">' '<div>'
proef "7 de kopregel zonder section.level2" styles.css \
  "main#quarto-document-content .cc-films > section.level2 > h2 {" \
  "main#quarto-document-content .cc-films > section > h2 {"

echo
[ "$ontsnapt" = 0 ] && echo "alle $gedaan mutaties gevangen" || echo "$ontsnapt van de $gedaan mutatie(s) ontsnapt"
[ "$ontsnapt" = 0 ]
