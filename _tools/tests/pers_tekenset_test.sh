#!/usr/bin/env bash
# ============================================================
# pers_tekenset_test.sh — kiest _tools/pers_en_oefenboek.sh zelf een UTF-8-tekenset?
#
#   bash _tools/tests/pers_tekenset_test.sh
#   PERS=<kreupele kopie> bash _tools/tests/pers_tekenset_test.sh   # tegenproef
#
# Waarom (23-12-2026, spoor notatiewacht_bedraden): de boekpers renderde op 17-12 in
# een kale tekenset, en R zette <e2><88><92>0.6 op de site waar −0.6 hoort. De
# boekpers in het lab kiest sinds 18-12 zelf UTF-8 (boek/publiceer.sh r61-95); deze
# site-pers rendert ook R (het Engelse R-oefenboek) en deed dat niet. Wat deze toets
# eist:
#
#   1. Het blok staat er één keer, na de rijregels en vóór de eerste quarto render.
#   2. Het blok zelf, losgeknipt uit de pers en gedraaid in een kale omgeving
#      (env -i, LANG=C): het zet een UTF-8-tekenset en zegt welke, en een KIND ziet
#      die (zo krijgt quarto, en daarmee R, hem). Met LC_ALL=C: LC_ALL gaat om, want
#      die gaat boven LC_CTYPE. Al UTF-8: ongemoeid. Geen UTF-8-locale te vinden:
#      afloop 3, BLIND. En R zelf: kaal maakt hij van "één −" <c3><a9><c3><a9>n
#      <e2><88><92>, na het blok niet meer (2g; gemeten 23-12 op broodje).
#   3. De echte pers in een kale omgeving zegt het, vóór hij het lab aanraakt (met
#      een PERS_LAB die niet bestaat stopt hij daarna met afloop 2).
#   4. Tegenproef: zonder `export` ziet het kind geen UTF-8 -- zaak 2 zakt dan.
#
# WAAROM env -i. Python zet een C-tekenset bij het opstarten zelf om naar
# LC_CTYPE=C.UTF-8 (PEP 538), en elk kind erft dat. Wie deze toets uit Python start,
# zou zonder env -i een omgeving meten die de pers in een kale ssh nooit krijgt.
#
# Afloop: 0 alles goed, 1 minstens één zaak zakt.
# ============================================================
set -uo pipefail
cd "$(dirname "$0")/../.."
PERS="${PERS:-_tools/pers_en_oefenboek.sh}"
M="$(mktemp -d)"
trap 'rm -rf "$M"' EXIT
gezakt=0
getoetst=0
ok()   { getoetst=$((getoetst + 1)); echo "  ok    $1"; }
zakt() { getoetst=$((getoetst + 1)); gezakt=$((gezakt + 1)); echo "  ZAKT  $1"; shift; for r in "$@"; do echo "          $r"; done; }
KAAL=(env -i HOME="$HOME" PATH="$PATH")

# ---- 1. waar het staat --------------------------------------------------------
uit="$(python3 - "$PERS" <<'PY'
import sys
s = open(sys.argv[1], encoding="utf-8").read()
b, e = "# ---- tekenset: begin", "# ---- tekenset: eind"
fout = []
if s.count(b) != 1 or s.count(e) != 1:
    fout.append("begin- of eindmarkering staat er niet precies één keer")
else:
    i, j = s.index(b), s.index(e)
    rij = s.find('if [ "$FASE" = rijregels ]; then')
    render = s.find("quarto render \"$BOEKMAP\"")
    lab = s.find('is_lab "$LAB" ||')
    if not (0 <= rij < i < j):
        fout.append("het blok staat niet na de rijregels")
    if not (0 <= j < render):
        fout.append("het blok staat niet vóór de render (blok eindigt op %d, render op %d)" % (j, render))
    if not (0 <= j < lab):
        fout.append("het blok staat niet vóór het lab wordt aangeraakt")
print("; ".join(fout) or "ok")
PY
)"
if [ "$uit" = ok ]; then ok "1  het blok staat er één keer, na de rijregels, vóór lab en render"
else zakt "1  plaats van het blok" "$uit"; fi

# ---- 2. het blok zelf ---------------------------------------------------------
sed -n '/^# ---- tekenset: begin/,/^# ---- tekenset: eind/p' "$PERS" > "$M/blok.sh"
{ cat "$M/blok.sh"; printf 'echo "kind ziet: $(locale charmap)"\n'; } > "$M/blok_kind.sh"
blok() {  # $1 = naam, $2 = verwachte afloop, $3 = regex in de uitvoer, $4.. = extra env
  local naam="$1" verwacht="$2" re="$3"; shift 3
  "${KAAL[@]}" "$@" bash "$M/blok_kind.sh" > "$M/uit" 2>&1
  local echt=$?
  if [ "$echt" = "$verwacht" ] && command grep -qE -- "$re" "$M/uit"; then ok "$naam (afloop $echt)"
  else zakt "$naam — verwacht afloop $verwacht en /$re/, kreeg $echt" "$(cat "$M/uit")"; fi
}
if [ "$(command grep -c '' "$M/blok.sh")" -gt 10 ]; then
  blok "2a kaal (LANG=C): LC_CTYPE gezet, en het kind ziet UTF-8" 0 \
       '^tekenset: US-ASCII -> LC_CTYPE=[^ ]+ gezet door de pers$' LANG=C
  command grep -qx 'kind ziet: UTF-8' "$M/uit" && ok "2b ... het kind (quarto, R) ziet UTF-8" \
    || zakt "2b het kind ziet geen UTF-8" "$(cat "$M/uit")"
  blok "2c LC_ALL=C: LC_ALL gaat om (die gaat boven LC_CTYPE)" 0 \
       '^tekenset: US-ASCII -> LC_ALL=[^ ]+ gezet door de pers$' LC_ALL=C
  command grep -qx 'kind ziet: UTF-8' "$M/uit" && ok "2d ... en het kind ziet UTF-8" \
    || zakt "2d met LC_ALL=C ziet het kind geen UTF-8" "$(cat "$M/uit")"
  blok "2e al UTF-8: ongemoeid" 0 '^tekenset: UTF-8, ongemoeid$' LC_ALL=en_US.UTF-8
  # Geen UTF-8 te vinden: een nagemaakte `locale` die altijd US-ASCII zegt, vóór in PATH.
  mkdir -p "$M/kaal_bin"
  printf '#!/bin/sh\necho US-ASCII\n' > "$M/kaal_bin/locale"; chmod +x "$M/kaal_bin/locale"
  env -i HOME="$HOME" PATH="$M/kaal_bin:$PATH" LANG=C bash "$M/blok.sh" > "$M/uit" 2>&1; code=$?
  if [ "$code" = 3 ] && command grep -qF "BLIND: de tekenset is US-ASCII" "$M/uit"; then
    ok "2f geen UTF-8-locale te vinden: afloop 3, BLIND"
  else
    zakt "2f geen UTF-8-locale: verwacht afloop 3 en BLIND, kreeg $code" "$(cat "$M/uit")"
  fi
  # 2g: wat R er echt van maakt. Kaal zet R "één" om in <c3><a9><c3><a9>n -- de vorm
  # die op 17-12 live stond; na het blok in één. De kale meting is de tegenproef:
  # zakt die niet, dan bewijst de tweede niets. Zonder Rscript: niet gemeten, niet groen.
  if command -v Rscript > /dev/null 2>&1; then
    R_CODE='cat(iconv("één −", "UTF-8", "", sub = "byte"), "\n")'
    kaal="$("${KAAL[@]}" LANG=C Rscript -e "$R_CODE" 2>&1)"
    blokr="$("${KAAL[@]}" LANG=C R_CODE="$R_CODE" bash -c '. "$1"; Rscript -e "$R_CODE"' _ "$M/blok.sh" 2>&1 | command grep -v '^tekenset:')"
    if [ "$kaal" = "<c3><a9><c3><a9>n <e2><88><92> " ] && [ "$blokr" = "één − " ]; then
      ok "2g R kaal: '$kaal'; na het blok: '$blokr'"
    else
      zakt "2g R: kaal verwacht '<c3><a9><c3><a9>n <e2><88><92> ', na het blok 'één − '" "kaal: '$kaal'" "na het blok: '$blokr'"
    fi
  else
    zakt "2g niet gemeten: geen Rscript in PATH -- niet gemeten is niet groen"
  fi
else
  zakt "2  kon het blok niet losknippen (tussen de markeringen: $(command grep -c '' "$M/blok.sh") regels)"
fi

# ---- 3. de echte pers ---------------------------------------------------------
"${KAAL[@]}" LANG=C PERS_LAB="$M/bestaat_niet" bash "$PERS" jasp spook > "$M/uit" 2>&1; code=$?
if [ "$code" = 2 ] && command grep -qE '^tekenset: US-ASCII -> LC_CTYPE=' "$M/uit" \
   && command grep -qF "geen Engels jasp-oefenboek gevonden in $M/bestaat_niet" "$M/uit"; then
  ok "3  de echte pers, kaal: zet de tekenset en stopt pas daarna bij het lab (afloop 2)"
else
  zakt "3  de echte pers, kaal: verwacht de tekensetregel en daarna afloop 2 op het lab, kreeg $code" "$(head -5 "$M/uit")"
fi
"${KAAL[@]}" LANG=C bash "$PERS" jasp rijregels > "$M/uit" 2>&1; code=$?
if [ "$code" = 0 ] && ! command grep -qE '^tekenset:' "$M/uit" && command grep -q $'^#: pers_schrijft\t' "$M/uit"; then
  ok "3b de rijregels blijven zonder tekensetregel (hun uitvoer gaat de wachtrij in)"
else
  zakt "3b rijregels: afloop $code, of er staat een tekensetregel in" "$(head -3 "$M/uit")"
fi

# ---- 4. tegenproef ------------------------------------------------------------
sed 's/^\(  *\)export LC_CTYPE=/\1LC_CTYPE=/' "$M/blok_kind.sh" > "$M/zonder_export.sh"
if ! cmp -s "$M/blok_kind.sh" "$M/zonder_export.sh"; then
  "${KAAL[@]}" LANG=C bash "$M/zonder_export.sh" > "$M/uit" 2>&1
  if command grep -qx 'kind ziet: UTF-8' "$M/uit"; then
    zakt "4  tegenproef: zonder export ziet het kind tóch UTF-8 -- dan meet 2b niets"
  else
    ok "4  tegenproef: zonder export ziet het kind $(command grep -o 'kind ziet: .*' "$M/uit" | cut -d' ' -f3-) -- 2b meet dus echt"
  fi
else
  zakt "4  tegenproef: er viel geen export LC_CTYPE weg te halen"
fi

echo
if [ "$gezakt" -eq 0 ]; then
  echo "pers_tekenset_test: $getoetst zaken, alle groen"
  exit 0
fi
echo "pers_tekenset_test: $getoetst zaken, $gezakt gezakt"
exit 1
