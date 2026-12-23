#!/usr/bin/env bash
# ============================================================
# filmteller_browser_mutatieproef.sh — ziet filmteller_browser_test.py het als
# de telling van de afspeelkaarten (_tools/filmpje.js) kapot gaat?
#
#   bash _tools/tests/filmteller_browser_mutatieproef.sh [--site _site]
#
# Elke mutatie is een kopie van de gebouwde site (alles gelinkt, behalve
# videos/index.html, die naar een kreupele kopie van filmpje.js wijst), en op
# elke kopie moet de toets zakken (afloop 1). Afloop 3 telt als ontsnapt.
#   1. de naam komt niet meer uit de sectie maar uit het eerste element met een
#      id daarboven (main#quarto-document-content): elk filmpje telt dan als
#      hetzelfde;
#   2. een vaste naam in plaats van het anker (video/film/play);
#   3. de speler weer op youtube.com in plaats van youtube-nocookie.com;
#   4. zonder autoplay=1 (dan moet je twee keer klikken);
#   5. de stub ook op countcamp.org (dan telt de echte site niets, en ziet elke
#      bezoeker het bordje);
#   6. de telling zonder event: true (dan wordt het een gewone paginaweergave
#      van een bladzij die niet bestaat);
#   7. tellen bij het openen van de bladzij in plaats van bij de klik;
#   8. de referrerpolicy weg (YouTube-fout 153);
#   9. een proefdruk op countcamp.org/pr-preview/ telt als de echte site (dan
#      zou een proefdruk meetellen in Bens cijfers, en heeft hij geen stub).
# Spoor videopagina, opdracht goatcounter, 23-12-2026.
# ============================================================
set -uo pipefail
cd "$(dirname "$0")/../.."
SITE="_site"
[ "${1:-}" = "--site" ] && SITE="${2:?geef een map}"
SITE="$(cd "$SITE" && pwd)"
JS="$SITE/site_libs/quarto-contrib/cc-filmpje-1/filmpje.js"
M="$(mktemp -d)"
trap 'rm -rf "$M"' EXIT
ontsnapt=0
gedaan=0

[ -f "$JS" ] || { echo "  geen $JS: is de bladzij gebouwd?"; exit 3; }
if ! python3 _tools/tests/filmteller_browser_test.py --site "$SITE" > "$M/schoon" 2>&1; then
  echo "  de echte site is zelf niet groen; een mutatieproef zegt dan niets:"
  sed 's/^/          /' "$M/schoon"
  exit 3
fi

kopie() {  # $1 = naam; een kopie van de site in $M/$1, met videos/index.html naar videos/__mutant.js
  local w="$M/$1" e
  mkdir -p "$w/videos"
  for e in "$SITE"/*; do
    case "$(basename "$e")" in videos) ;; *) ln -s "$e" "$w/$(basename "$e")" ;; esac
  done
  for e in "$SITE"/videos/*; do
    case "$(basename "$e")" in index.html) ;; *) ln -s "$e" "$w/videos/$(basename "$e")" ;; esac
  done
  python3 - "$SITE/videos/index.html" "$w/videos/index.html" <<'PY'
import sys
s = open(sys.argv[1], encoding="utf-8").read()
oud = 'src="../site_libs/quarto-contrib/cc-filmpje-1/filmpje.js"'
assert s.count(oud) == 1, "de bladzij laadt filmpje.js niet (meer) zo"
open(sys.argv[2], "w", encoding="utf-8").write(s.replace(oud, 'src="__mutant.js"'))
PY
  cp "$JS" "$w/videos/__mutant.js"
  echo "$w"
}
proef() {  # $1 = naam, $2 = oud, $3 = nieuw (in filmpje.js)
  gedaan=$((gedaan + 1))
  local w
  w="$(kopie "m$gedaan")" || { echo "  PAST NIET $1 — de kopie lukte niet"; ontsnapt=$((ontsnapt + 1)); return; }
  if ! python3 - "$w/videos/__mutant.js" "$2" "$3" 2> "$M/kreupel" <<'PY'
import sys
p, oud, nieuw = sys.argv[1:4]
s = open(p, encoding="utf-8").read()
if oud not in s:
    sys.exit("mutatie past niet meer: %r" % oud)
open(p, "w", encoding="utf-8").write(s.replace(oud, nieuw, 1))
PY
  then echo "  PAST NIET $1 — $(cat "$M/kreupel")"; ontsnapt=$((ontsnapt + 1)); return; fi
  python3 _tools/tests/filmteller_browser_test.py --site "$w" > "$M/uit" 2>&1
  local c=$?
  if [ "$c" = 1 ]; then
    echo "  gevangen  $1 — $(command grep -m1 'ZAKT' "$M/uit" | sed 's/^ *//' | cut -c1-170)"
  else
    echo "  ONTSNAPT  $1 — afloop $c"; sed 's/^/          /' "$M/uit"; ontsnapt=$((ontsnapt + 1))
  fi
}

proef "1 de naam uit het verkeerde element" "kaart.closest('section[id]')" "kaart.closest('[id]:not(section)')"
proef "2 een vaste naam" "tel('video/' + naam + '/play', titel)" "tel('video/film/play', titel)"
proef "3 de speler op youtube.com" "'https://www.youtube-nocookie.com/embed/'" "'https://www.youtube.com/embed/'"
proef "4 zonder autoplay" "'?autoplay=1'" "''"
proef "5 de stub ook op de echte site" "  if (!echt) {" "  if (true) {"
proef "6 geen event" "{path: pad, title: titel, event: true}" "{path: pad, title: titel}"
proef "7 tellen bij het openen" "  document.addEventListener('click', function (e) {" \
  "  document.querySelectorAll('a.cc-filmpje-start').forEach(function (k) { var n = anker(k.parentNode); if (n) tel('video/' + n + '/play', ''); });
  document.addEventListener('click', function (e) {"
proef "8 geen referrerpolicy" "  f.setAttribute('referrerpolicy', 'strict-origin-when-cross-origin');
" ""
proef "9 een proefdruk telt als echt" " && p.indexOf('/pr-preview/') !== 0;" ";"

echo
[ "$ontsnapt" = 0 ] && echo "alle $gedaan mutaties gevangen" || echo "$ontsnapt van de $gedaan mutatie(s) ontsnapt"
[ "$ontsnapt" = 0 ]
