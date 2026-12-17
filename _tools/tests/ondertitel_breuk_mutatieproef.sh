#!/usr/bin/env bash
# ============================================================
# ondertitel_breuk_mutatieproef.sh — bijt ondertitel_breuk_test.py nog?
#
#   bash _tools/tests/ondertitel_breuk_mutatieproef.sh [--wortel _site_spook]
#
# Een toets die groen staat, bewijst pas iets als hij ook rood kan worden. Deze proef
# draait hem eerst op de bouw zoals hij is (moet 0 geven), en dan drie keer met een
# mutant in PROEF_CSS (elk moet 1 geven, met de foutsoort die erbij hoort):
#   1. de regel weg     -> A: 'made clear' breekt weer op 1280 px (Engelse voorpagina)
#   2. de drempel weg   -> B: 'helder en inzichtelijk.' steekt uit op 320 px
#   3. een smal kader   -> B
#   4. de taalwissel van de 404 stuk (het Engelse blok blijft verborgen) -> D
# Afloop: 0 alles zoals verwacht · 1 een mutant overleefde of de schone run zakte ·
#         3 de toets kon niet kijken.
# ============================================================
set -uo pipefail
HIER="$(cd "$(dirname "$0")" && pwd)"
TOETS="$HIER/ondertitel_breuk_test.py"
fout=0

draai() {  # draai <verwachte afloop> <verwachte regel in de uitvoer> <naam> [css]
  local verwacht="$1" moet="$2" naam="$3" css="${4:-}"
  local uit afloop
  uit="$(PROEF_CSS="$css" python3 "$TOETS" "${@:5}" 2>&1)"
  afloop=$?
  if [ "$afloop" -eq 3 ]; then
    echo "BLIND  $naam: de toets kon niet kijken"; echo "$uit" | tail -3; exit 3
  fi
  if [ "$afloop" -ne "$verwacht" ]; then
    echo "FOUT   $naam: afloop $afloop, verwacht $verwacht"; echo "$uit" | tail -5; fout=1; return
  fi
  if [ -n "$moet" ] && ! printf '%s\n' "$uit" | command grep -qF -- "$moet"; then
    echo "FOUT   $naam: afloop klopt ($afloop), maar '$moet' staat niet in de uitvoer"
    echo "$uit" | tail -5; fout=1; return
  fi
  echo "ok     $naam: afloop $afloop${moet:+, met '$moet'}"
}

draai 0 "0 fout, 0 niet gemeten" "schoon" "" "$@"
draai 1 "FOUT A en/index.html op 1280 px" "mutant 1, de regel weg" \
  ".cc-tagline em { white-space: normal !important; }" "$@"
draai 1 "FOUT B index.html op 320 px" "mutant 2, de drempel weg" \
  ".cc-tagline em { white-space: nowrap !important; }" "$@"
draai 1 "FOUT B" "mutant 3, een smal kader" \
  ".cc-tagline { max-width: 6ch; }" "$@"
draai 1 "FOUT D en/bestaat-niet.html" "mutant 4, de taalwissel van de 404 stuk" \
  ".cc-404-en { display: none !important; } .cc-404-nl { display: block !important; }" "$@"

[ "$fout" -eq 0 ] && echo "ondertitel_breuk_mutatieproef: 5 van 5 zoals verwacht" \
                  || echo "ondertitel_breuk_mutatieproef: NIET zoals verwacht"
exit "$fout"
