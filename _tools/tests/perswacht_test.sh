#!/usr/bin/env bash
# ============================================================
# perswacht_test.sh — bijt de perswacht, op de echte geschiedenis?
#
#   bash _tools/tests/perswacht_test.sh
#
# Op 23-11-2026 stonden er 44 interne bestanden op de site, twee met een regel
# die niet naar buiten hoorde, en elke wachter stond groen. Deze toets eist dat
# _tools/perswacht.py dat nu wél ziet, op de bomen waar het echt gebeurde:
#
#   A  de wachter zelf: ROOD op 17f88b2^ (de 44, live tot die commit) en op
#      a4f8eb0 (de OZP 1-pers die hetzelfde zou doen, nooit geduwd), GROEN op
#      de huidige stand, en rood op een kopie van de echte bestanden waar één
#      persoonlijke regel bijgezet is -- een VERZONNEN regel, met een verzonnen
#      privélijst (PERSWACHT_PRIVE). Deze repo is openbaar: een toets met het
#      echte detail zet het er alsnog in. Of de echte privélijst de echte
#      geschiedenis vangt, toetst ~/Ben_OS_brain/tools/tests/perswacht_prive_test.sh;
#      hier alleen dat hij er staat en de huidige stand groen laat (A3).
#   B  publish_workbook.py, echt gedraaid in een proefsite in /tmp: weglaten,
#      bij naam noemen, weigeren zonder het vorige boek aan te raken.
#   C  naar_buiten.sh, de echte, in een nep-repo met de echte perswacht, en de
#      bedrading: welke weg roept hem hoe aan, en vóór de push.
#
# Hoeveel bestanden er rood moeten zijn, rekent deze toets uit de geschiedenis
# uit (git diff van 17f88b2 en a4f8eb0); niets daarvan staat hier met de hand.
#
# PERSWACHT=, POORT= en NAAR_BUITEN= laten perswacht_mutatieproef.sh een kreupele
# kopie doorschuiven. PERSWACHT moet in een map staan met de twee .tsv's ernaast.
# De privélijst gaat via PERSWACHT_PRIVE mee naar elk kind (wachter, pers, poort).
# ============================================================
set -uo pipefail
cd "$(dirname "$0")/../.."
REPO="$PWD"
PERSWACHT="${PERSWACHT:-_tools/perswacht.py}"
POORT="${POORT:-_tools/publish_workbook.py}"
NAAR_BUITEN="${NAAR_BUITEN:-_tools/naar_buiten.sh}"
PW_MAP="$(cd "$(dirname "$PERSWACHT")" && pwd)"   # waar de .tsv's naast staan
M="$(mktemp -d)"
trap 'rm -rf "$M"' EXIT
gezakt=0
getoetst=0

ok()   { getoetst=$((getoetst + 1)); echo "  ok    $1"; }
zakt() { getoetst=$((getoetst + 1)); echo "  ZAKT  $1"; gezakt=$((gezakt + 1)); }

# De persoonlijke regel waarmee deze toets werkt, en de privélijst die hem vangt:
# allebei verzonnen. Twee delen, zodat een wachter die op één deel al afgaat
# (A4) of de delen niet meer splitst, zakt. perswacht_mutatieproef.sh leest
# GEHEIM en PROEF_PATROON hier uit, zodat de twee niet uit elkaar lopen.
GEHEIM="De proefpersoon heeft een zebra-allergie; daarom geen strepen in de figuren"
PROEF_PATROON='(?i:\bproefpersoon\b) && (?i:zebra-allergie)'
PRIVE="$M/prive.tsv"
printf '# verzonnen privélijst van perswacht_test.sh\n%s\t%s\t%s\t%s\n' \
  proefgeheim "$PROEF_PATROON" 2026-12-02 "verzonnen reden die niet in de uitvoer mag" > "$PRIVE"
export PERSWACHT_PRIVE="$PRIVE"
# Zo heet hij in de uitvoer: regel n van de privélijst, nooit zijn naam.
PRIVE_LABEL="privé r$(grep -n '^proefgeheim' "$PRIVE" | cut -d: -f1)"
# toon() haalt de regel uit elke dump: ook een verzonnen regel hoort niet in een
# log, want het principe is dat geen enkele vondst zichzelf herhaalt.
toon() {  # $M/uit, ingesprongen, de eerste 40 regels, zonder de regel zelf
  python3 -c '
import sys
s = open(sys.argv[1], encoding="utf-8", errors="replace").read()
if sys.argv[2]:
    s = s.replace(sys.argv[2], "(de verzonnen regel)")
print("\n".join("          " + r for r in s.splitlines()[:40]))' "$M/uit" "$GEHEIM"
}
# Wat er van een privéregel nooit in de uitvoer mag: zijn naam, een deel van zijn
# patroon, zijn reden, en de regel die hij vond.
niets_van_prive() {  # $1 = waar
  niet "  en noemt de naam van de privéregel niet ($1)" "proefgeheim"
  niet "  en niet een deel van zijn patroon ($1)"       "(?i:zebra-allergie)"
  niet "  en niet zijn reden ($1)"                      "verzonnen reden"
  niet "  en herhaalt de regel zelf niet ($1)"          "$GEHEIM" "de verzonnen regel"
}

draai() {  # $1 = naam, $2 = verwachte afloop, $3.. = commando -> uitvoer in $M/uit
  local naam="$1" verwacht="$2"; shift 2
  "$@" > "$M/uit" 2>&1
  local echt=$?
  if [ "$echt" = "$verwacht" ]; then
    ok "$naam (afloopcode $echt)"
  else
    zakt "$naam — verwacht afloopcode $verwacht, kreeg $echt"
    toon
  fi
}

verwacht() {  # $1 = naam, $2 = tekst die in $M/uit moet staan
  if grep -qF -e "$2" "$M/uit"; then
    ok "$1"
  else
    zakt "$1 — '$2' staat niet in de uitvoer"
    toon
  fi
}

niet() {  # $1 = naam, $2 = tekst die NIET in $M/uit mag staan, $3 = hoe die tekst heet in de melding
  local wat="${3:-}"
  [ -n "$wat" ] || wat="'$2'"
  if grep -qF -e "$2" "$M/uit"; then
    zakt "$1 — $wat staat er toch"
  else
    ok "$1"
  fi
}

wacht() { python3 "$PERSWACHT" "$@"; }

echo "perswacht_test — $PERSWACHT, $POORT, $NAAR_BUITEN"
echo ""

# ============================================================
echo "A. de wachter op de echte geschiedenis"
# ============================================================

# --- A1. 17f88b2^: de 44 die tot 23-11-2026 live stonden -------------------
OPGERUIMD="$(git diff --name-only --diff-filter=D '17f88b2^' 17f88b2)"
N_OPGERUIMD="$(printf '%s\n' "$OPGERUIMD" | grep -c .)"
draai "A1 17f88b2^ (de stand vóór het opruimen): ROOD" 1 wacht --site "$REPO" --commit '17f88b2^' --alles
verwacht "  en telt precies de bestanden die 17f88b2 weghaalde ($N_OPGERUIMD, uit git diff)" \
         "NIET TOEGELATEN: $N_OPGERUIMD bestand(en)"
mist=0
while IFS= read -r p; do
  grep -qxF -e "    - $p" "$M/uit" || { mist=$((mist + 1)); echo "          niet genoemd: $p"; }
done <<< "$OPGERUIMD"
if [ "$mist" = 0 ] && [ "$N_OPGERUIMD" -gt 0 ]; then ok "  en noemt elk van die $N_OPGERUIMD bij naam"
else zakt "  $mist van de $N_OPGERUIMD niet bij naam genoemd"; fi
for regel in "en/workbooks/inferential-statistics/common/data/maak_sav.R:4  [thuispad]" \
             "en/workbooks/inferential-statistics/common/data/maak_sav_opgaven.R:4  [thuispad]"; do
  verwacht "  en vindt het thuispad ${regel%%  *}" "    - $regel"
done

# --- A2. a4f8eb0: de OZP 1-pers die nooit geduwd is ------------------------
if git cat-file -e 'a4f8eb0^{commit}' 2>"$M/fout"; then
  # Wat telt als intern, volgt uit 17f88b2 (de soorten die toen opgeruimd zijn),
  # niet uit de soortenlijst van de wachter: anders toetst de wachter zichzelf.
  INTERNE_SOORTEN="$(printf '%s\n' "$OPGERUIMD" | sed -n 's/.*\(\.[A-Za-z0-9]*\)$/\1/p' | tr 'A-Z' 'a-z' | sort -u | tr '\n' ' ')"
  OZP1="$(git diff --name-only --diff-filter=A 'a4f8eb0^' a4f8eb0 | python3 -c '
import sys, os
soorten = set(sys.argv[1].split())
print("\n".join(p for p in sys.stdin.read().split() if os.path.splitext(p)[1].lower() in soorten))' "$INTERNE_SOORTEN")"
  N_OZP1="$(printf '%s\n' "$OZP1" | grep -c .)"
  draai "A2 a4f8eb0 (de OZP 1-pers met _common): ROOD" 1 wacht --site "$REPO" --commit a4f8eb0 --alles
  mist=0
  while IFS= read -r p; do
    grep -qxF -e "    - $p" "$M/uit" || { mist=$((mist + 1)); echo "          niet genoemd: $p"; }
  done <<< "$OZP1"
  if [ "$mist" = 0 ] && [ "$N_OZP1" -gt 0 ]; then
    ok "  en noemt elk intern bestand dat a4f8eb0 toevoegt ($N_OZP1, soorten uit 17f88b2: $INTERNE_SOORTEN)"
  else zakt "  $mist van de $N_OZP1 interne bestanden van a4f8eb0 niet genoemd"; fi
  verwacht "  en vindt het thuispad in OZP 1"     "    - oefenboeken/ozp1/common/data/maak_sav.R:4  [thuispad]"
else
  zakt "A2 commit a4f8eb0 bestaat hier niet ($(head -c 120 "$M/fout")) — niet gekeken is niet groen"
fi

# --- A3. de huidige stand: GROEN, en hij heeft echt gekeken ----------------
# Hoeveel bestanden er in een oefenboek staan, telt git hier met een pathspec;
# de wachter telt het in Python met in_een_boek(). Twee tellingen, één getal.
N_BOEK="$(git ls-files -- 'oefenboeken/*/*' 'en/workbooks/*/*' | grep -c .)"
draai "A3 de bijgehouden bestanden van nu: GROEN" 0 wacht --site "$REPO"
verwacht "  en toetste elk oefenboekbestand op soort ($N_BOEK, met git ls-files nageteld)" \
         "$N_BOEK in een oefenboek op soort getoetst"
if grep -qE "gelezen: [1-9][0-9]* tekstbestand" "$M/uit"; then
  ok "  en las echt tekst ($(grep -oE 'gelezen: [0-9]+ tekstbestand' "$M/uit"))"
else zakt "  en las geen enkel tekstbestand — niet gekeken is niet groen"; fi
verwacht "  en las de verzonnen privélijst" "1 privé patronen, die uit"
# Met de ECHTE privélijst, zoals naar_buiten.sh en de pers hem lezen: staat hij
# er, en laat hij de huidige stand groen? Wat erin staat, toetst deze openbare
# toets niet (zie de kop); dat hij er is en gelezen wordt, wel. Ontbreekt hij op
# deze machine, dan zakt dit -- en terecht: dan kijkt de echte poort ook niet.
draai "A3 dezelfde stand met de echte privélijst uit het brein: GROEN" 0 env -u PERSWACHT_PRIVE python3 "$PERSWACHT" --site "$REPO"
if grep -qE "[1-9][0-9]* privé patronen, die uit ~/Ben_OS_brain/tools/perswacht_prive.tsv" "$M/uit"; then
  ok "  en las daar minstens één privépatroon ($(grep -oE '[0-9]+ privé patronen' "$M/uit"))"
else zakt "  en las daar geen privépatroon uit ~/Ben_OS_brain/tools/perswacht_prive.tsv"; toon; fi

# --- A4. de mutatie op echte bestanden: een kopie, één regel terug ---------
KOPIE="$M/kopie"
# De bijgehouden bestanden, en alleen die: een kopie met de hand heeft geen git,
# dus --map leest alles wat er staat. Telt de kopie minder dan git, dan zakt dit.
N_KOPIE="$(git ls-files -z -- oefenboeken en | python3 -c '
import os, shutil, sys
doel = sys.argv[1]; n = 0
for p in filter(None, sys.stdin.buffer.read().decode().split("\0")):
    os.makedirs(os.path.dirname(os.path.join(doel, p)), exist_ok=True)
    shutil.copy2(p, os.path.join(doel, p)); n += 1
print(n)' "$KOPIE")"
N_GIT="$(git ls-files -- oefenboeken en | grep -c .)"
if [ "$N_KOPIE" = "$N_GIT" ] && [ "$N_GIT" -gt 0 ]; then ok "A4 kopie gemaakt: $N_KOPIE bestanden, zoveel als git er bijhoudt"
else zakt "A4 de kopie telt ${N_KOPIE:-niets}, git houdt er $N_GIT bij"; fi
draai "A4 een kopie van oefenboeken/ en en/, onaangeroerd: GROEN" 0 wacht --map "$KOPIE"
CSS="$KOPIE/oefenboeken/ozp1/common/styles/countcamp.css"
if [ -f "$CSS" ]; then
  printf '/* %s */\n' "$GEHEIM" >> "$CSS"
  REGELNR="$(wc -l < "$CSS" | tr -d ' ')"
  draai "A4 dezelfde kopie, een persoonlijke regel (verzonnen) in een live stijlblad: ROOD" 1 wacht --map "$KOPIE"
  verwacht "  en wijst bestand en regel aan, als regel van de privélijst" \
           "    - oefenboeken/ozp1/common/styles/countcamp.css:$REGELNR  [$PRIVE_LABEL]"
  niets_van_prive "A4"
  # Eén deel van het patroon is niet genoeg: "proefpersoon" en "zebra-allergie"
  # moeten in dezelfde regel staan.
  git show 'HEAD:oefenboeken/ozp1/common/styles/countcamp.css' > "$CSS"
  printf '/* de proefpersoon kiest zelf */\n/* een zebra-allergie bestaat niet */\n' >> "$CSS"
  draai "A4 de twee delen van het patroon elk in een eigen regel: GROEN" 0 wacht --map "$KOPIE"
  git show 'HEAD:oefenboeken/ozp1/common/styles/countcamp.css' > "$CSS"
else
  zakt "A4 het stijlblad ontbreekt in de kopie — de mutatie kan niet aanslaan"
fi
BLADZ="$KOPIE/oefenboeken/ozp2/index.html"
cp "$BLADZ" "$M/bladz.bewaard"
printf '<!-- OUT <- "/Users/iemand/Documents/werk/_common/data" -->\n' >> "$BLADZ"
draai "A4 een thuispad terug in een bladzij: ROOD" 1 wacht --map "$KOPIE"
verwacht "  en noemt het een thuispad" "oefenboeken/ozp2/index.html:"
verwacht "  met de naam van het patroon" "[thuispad]"
cp "$M/bladz.bewaard" "$BLADZ"
git show '17f88b2^:oefenboeken/mvda/common/R/venn.R' > "$KOPIE/oefenboeken/mvda/common/venn.R" 2>"$M/fout"
draai "A4 een R-hulpje uit 17f88b2^ terug in een oefenboek: ROOD" 1 wacht --map "$KOPIE"
verwacht "  en noemt het bij naam" "    - oefenboeken/mvda/common/venn.R"
rm -f "$KOPIE/oefenboeken/mvda/common/venn.R"
# Een NAAM in de soortenlijst (sinds 2-12-2026: OFL.txt, de licentie van het
# wiskundelettertype) laat dat ene bestand door, niet de hele soort .txt.
mkdir -p "$KOPIE/oefenboeken/mvda/common/proeflicentie"
printf 'SIL OPEN FONT LICENSE Version 1.1\n' > "$KOPIE/oefenboeken/mvda/common/proeflicentie/OFL.txt"
draai "A4 een OFL.txt op een nieuwe plek: GROEN (hij staat op naam in de lijst)" 0 wacht --map "$KOPIE"
printf 'nog doen: kleuren nalopen\n' > "$KOPIE/oefenboeken/mvda/common/proeflicentie/notities.txt"
draai "A4 een notities.txt ernaast: ROOD (de naam laat niet de hele soort door)" 1 wacht --map "$KOPIE"
verwacht "  en noemt de notitie" "    - oefenboeken/mvda/common/proeflicentie/notities.txt"
niet     "  en niet de licentie" "    - oefenboeken/mvda/common/proeflicentie/OFL.txt"
rm -rf "$KOPIE/oefenboeken/mvda/common/proeflicentie"
draai "A4 alles teruggezet: weer GROEN" 0 wacht --map "$KOPIE"

# --- A5. niet gekeken is niet groen -------------------------------------------
mkdir -p "$M/leeg/oefenboeken"
draai "A5 een lege map: NIET GEKEKEN" 3 wacht --map "$M/leeg"
verwacht "  en zegt dat het een blinde is" "NIETS GELEZEN"
draai "A5 een commit die niet bestaat: NIET GEKEKEN" 3 wacht --site "$REPO" --commit 0000000deadbeef
mkdir -p "$M/zonderlijst/_tools"
cp "$PERSWACHT" "$M/zonderlijst/_tools/perswacht.py"
cp "$PW_MAP/perswacht_soorten.tsv" "$M/zonderlijst/_tools/"
draai "A5 zonder perswacht_regels.tsv: NIET GEKEKEN" 3 python3 "$M/zonderlijst/_tools/perswacht.py" --map "$KOPIE"
verwacht "  en zegt welke lijst er niet is" "perswacht_regels.tsv bestaat niet"
# Een lijst met alleen commentaar: zonder patronen vindt hij niets, zonder
# soorten is alles vreemd -- geen van beide is een uitslag.
grep '^#' "$PW_MAP/perswacht_regels.tsv" > "$M/zonderlijst/_tools/perswacht_regels.tsv"
draai "A5 een patronenlijst met alleen commentaar: NIET GEKEKEN" 3 python3 "$M/zonderlijst/_tools/perswacht.py" --map "$KOPIE"
verwacht "  en zegt dat hij niets noemt" "perswacht_regels.tsv noemt niets"
cp "$PW_MAP/perswacht_regels.tsv" "$M/zonderlijst/_tools/"
grep '^#' "$PW_MAP/perswacht_soorten.tsv" > "$M/zonderlijst/_tools/perswacht_soorten.tsv"
draai "A5 een soortenlijst met alleen commentaar: NIET GEKEKEN" 3 python3 "$M/zonderlijst/_tools/perswacht.py" --map "$KOPIE"
verwacht "  en zegt dat hij niets noemt" "perswacht_soorten.tsv noemt niets"
# Een joker in plaats van een extensie of een naam: dan weet niemand wat er door mag.
cp "$PW_MAP/perswacht_soorten.tsv" "$M/zonderlijst/_tools/"
printf '*.txt\t2026-12-02\teen joker\n' >> "$M/zonderlijst/_tools/perswacht_soorten.tsv"
draai "A5 een joker in de soortenlijst: NIET GEKEKEN" 3 python3 "$M/zonderlijst/_tools/perswacht.py" --map "$KOPIE"
verwacht "  en zegt wat er mis is" "geen extensie als .html en geen bestandsnaam als OFL.txt"
cp "$PW_MAP/perswacht_soorten.tsv" "$M/zonderlijst/_tools/"
printf 'kapot\tzonder\tgenoeg kolommen\n' >> "$M/zonderlijst/_tools/perswacht_regels.tsv"
draai "A5 een kapotte regel in de lijst: NIET GEKEKEN" 3 python3 "$M/zonderlijst/_tools/perswacht.py" --map "$KOPIE"
verwacht "  en noemt de regel" "verwacht 4 gevulde kolommen"
# De privélijst: ontbreekt hij, is hij leeg of noemt hij niets, dan is maar de
# openbare helft gekeken -- en dat is geen schone uitslag.
draai "A5 zonder privélijst: NIET GEKEKEN" 3 env PERSWACHT_PRIVE="$M/geen_prive.tsv" python3 "$PERSWACHT" --map "$KOPIE"
verwacht "  en zegt hardop dat het de privélijst is" "de PRIVÉLIJST is niet te gebruiken"
verwacht "  en welke" "geen_prive.tsv bestaat niet"
: > "$M/lege_prive.tsv"
draai "A5 een lege privélijst (0 bytes): NIET GEKEKEN" 3 env PERSWACHT_PRIVE="$M/lege_prive.tsv" python3 "$PERSWACHT" --map "$KOPIE"
verwacht "  en zegt dat hij niets noemt" "lege_prive.tsv noemt niets"
grep '^#' "$PRIVE" > "$M/commentaar_prive.tsv"
draai "A5 een privélijst met alleen commentaar: NIET GEKEKEN" 3 env PERSWACHT_PRIVE="$M/commentaar_prive.tsv" python3 "$PERSWACHT" --map "$KOPIE"
verwacht "  en zegt dat hij niets noemt" "commentaar_prive.tsv noemt niets"
# --meet telt per deel van elk patroon; van een privépatroon alleen de telling.
draai "A5 --meet met de privélijst" 0 wacht --site "$REPO" --meet
verwacht "  en telt het privépatroon onder zijn nummer" "  $PRIVE_LABEL: "
niets_van_prive "--meet"
# Een bijgehouden wegwijzer: de inhoud staat elders, dus niet gezien.
WW="$M/wegwijzer"
mkdir -p "$WW/oefenboeken/boek"
printf '<html><body>x</body></html>\n' > "$WW/oefenboeken/boek/index.html"
ln -s index.html "$WW/oefenboeken/boek/ander.html"
git -C "$WW" init -q && git -C "$WW" add -A
draai "A5 een bijgehouden wegwijzer: NIET VOLLEDIG" 3 wacht --site "$WW"
verwacht "  en noemt hem" "NIET GELEZEN: oefenboeken/boek/ander.html — wegwijzer"
echo ""

# ============================================================
echo "B. publish_workbook.py, echt gedraaid in een proefsite"
# ============================================================
PROEFSITE="$M/proefsite"
mkdir -p "$PROEFSITE/_tools"
cp "$POORT" "$PROEFSITE/_tools/publish_workbook.py"
cp _tools/tellerregel.py "$PROEFSITE/_tools/"
cp "$PERSWACHT" "$PROEFSITE/_tools/perswacht.py"
cp "$PW_MAP/perswacht_soorten.tsv" "$PW_MAP/perswacht_regels.tsv" "$PROEFSITE/_tools/"
TELLER='<script data-goatcounter="https://countcamp.goatcounter.com/count" async src="//gc.zgo.at/count.js"></script>'
DOEL="$PROEFSITE/oefenboeken/proefboek"

bouw_project() {  # een lab-project met _site/ en een bron-_common ernaast, zoals OZP 1
  rm -rf "$M/project"
  mkdir -p "$M/project/_site/00_thema" "$M/project/_site/_common/styles" \
           "$M/project/_common/R" "$M/project/_common/data" "$M/project/_common/styles"
  printf '<!doctype html>\n<html><head><title>W</title>\n%s\n<link rel="stylesheet" href="_common/styles/cc.css">\n</head><body><a href="00_thema/00_thema.html">t</a> <a href="_common/data/set.sav">data</a></body></html>\n' \
    "$TELLER" > "$M/project/_site/index.html"
  printf '<!doctype html>\n<html><head><title>T</title>\n%s\n</head><body>thema</body></html>\n' \
    "$TELLER" > "$M/project/_site/00_thema/00_thema.html"
  printf 'p { color: #222; }\n' > "$M/project/_site/_common/styles/cc.css"
  printf 'helper <- function() 1\n' > "$M/project/_common/R/figuren.R"
  printf 'OUT <- "data"\n' > "$M/project/_common/data/maak_sav.R"
  printf 'SAV' > "$M/project/_common/data/set.sav"
  printf '%% tex\n' > "$M/project/_common/styles/countcamp.tex"
}
pers() {  # $1 = naam, $2 = verwachte afloop, $3.. = extra
  local naam="$1" v="$2"; shift 2
  draai "$naam" "$v" python3 "$PROEFSITE/_tools/publish_workbook.py" --src "$M/project/_site" --name proefboek "$@"
}

bouw_project
pers "B1 een render met R, TeX en een generator in de bron-_common: door" 0
verwacht "  en zegt hoeveel er niet mee ging, per soort" "3 bestand(en) NIET meegenomen"
verwacht "  en noemt het R-hulpje, met waar het vandaan kwam" \
         "NIET MEE: oefenboeken/proefboek/common/R/figuren.R  (uit de bron-_common, stap 2b)"
verwacht "  en de generator" "NIET MEE: oefenboeken/proefboek/common/data/maak_sav.R"
verwacht "  en de TeX" "NIET MEE: oefenboeken/proefboek/common/styles/countcamp.tex"
verwacht "  en de dataset ging wél mee (1 uit de bron-_common)" "bron-_common gemerged in common/: 1 bestand(en)"
if [ ! -e "$DOEL/common/R/figuren.R" ] && [ ! -e "$DOEL/common/data/maak_sav.R" ] && [ -f "$DOEL/common/data/set.sav" ]; then
  ok "  en op schijf: geen .R, wel de .sav"
else zakt "  op schijf: $(cd "$DOEL" 2>/dev/null && find . -type f | sort | tr '\n' ' ')"; fi
if ls -a "$PROEFSITE/oefenboeken" | grep -q '^\.pers-'; then zakt "  de bouwplaats bleef staan"
else ok "  en de bouwplaats is opgeruimd"; fi

bouw_project
mkdir -p "$M/project/_site/_common/R"
printf 'x <- 1\n' > "$M/project/_site/_common/R/in_de_render.R"
pers "B2 een R-bestand in de render zelf: door, en hernoemd genoemd" 0
verwacht "  en noemt hem onder zijn plek op de site" \
         "NIET MEE: oefenboeken/proefboek/common/R/in_de_render.R  (uit de render)"
[ -e "$DOEL/common/R/in_de_render.R" ] && zakt "  en hij staat er toch" || ok "  en hij staat er niet"

# Vanaf hier weigert de pers. Het boek van B2 moet er dan byte voor byte nog
# staan, met een merkbestand dat geen render meebrengt (zie publish_teller_test 7).
echo "neergezet in B2" > "$DOEL/VORIGE_LEVERING"
VORIG="$(shasum -a 256 "$DOEL/index.html" | cut -d' ' -f1)"
onaangeraakt() {
  if [ -f "$DOEL/VORIGE_LEVERING" ] && [ "$(shasum -a 256 "$DOEL/index.html" | cut -d' ' -f1)" = "$VORIG" ] \
     && ! ls -a "$PROEFSITE/oefenboeken" | grep -q '^\.pers-'; then
    ok "  $1"
  else zakt "  $1 — het vorige boek is weg of veranderd, of de bouwplaats bleef staan"; fi
}

bouw_project
printf '<!-- OUT <- "/Users/iemand/Documents/x" -->\n' >> "$M/project/_site/00_thema/00_thema.html"
pers "B3 een thuispad in een bladzij: WEIGEREN" 1
verwacht "  en noemt bladzij en regel" "oefenboeken/proefboek/00_thema/00_thema.html:5  [thuispad]"
verwacht "  en zegt dat hij niets aanraakte" "Niets aangeraakt: het vorige boek staat er nog."
onaangeraakt "en het vorige boek staat er nog"

bouw_project
printf '/* %s */\n' "$GEHEIM" >> "$M/project/_common/styles/extra.css"
pers "B4 een persoonlijke regel (verzonnen), in een stijlblad uit de bron-_common: WEIGEREN" 1
verwacht "  en noemt het stijlblad" "oefenboeken/proefboek/common/styles/extra.css:1  [$PRIVE_LABEL]"
niets_van_prive "B4"
onaangeraakt "en het vorige boek staat er nog"

bouw_project
printf '<!doctype html>\n<html><head><title>C</title>\n%s\n</head><body><a href="../_common/R/figuren.R">bekijk de code</a></body></html>\n' \
  "$TELLER" > "$M/project/_site/00_thema/code.html"
pers "B5 een bladzij die het weggelaten R-hulpje aanwijst: WEIGEREN" 1
verwacht "  en noemt de verwijzing" "WIJST NAAR IETS DAT NIET MEEGAAT: 00_thema/code.html  ->  common/R/figuren.R"
onaangeraakt "en het vorige boek staat er nog"

bouw_project
printf 'FONT' > "$M/project/_site/_common/styles/letter.ttf"
printf '@font-face { src: url("letter.ttf"); }\n' >> "$M/project/_site/_common/styles/cc.css"
pers "B6 een stijlblad dat een weggelaten lettertype nodig heeft: WEIGEREN" 1
verwacht "  en noemt het (validate_assets leest geen stijlbladen)" \
         "WIJST NAAR IETS DAT NIET MEEGAAT: common/styles/cc.css  ->  common/styles/letter.ttf"
onaangeraakt "en het vorige boek staat er nog"

bouw_project
mv "$PROEFSITE/_tools/perswacht.py" "$M/perswacht.weg"
pers "B7 zonder perswacht.py: NIET GEKEKEN, niets aangeraakt" 3
verwacht "  en zegt waarom" "de perswacht kan niet kijken"
onaangeraakt "en het vorige boek staat er nog"
mv "$M/perswacht.weg" "$PROEFSITE/_tools/perswacht.py"

bouw_project
draai "B7 zonder privélijst: NIET GEKEKEN, niets aangeraakt" 3 \
  env PERSWACHT_PRIVE="$M/geen_prive.tsv" python3 "$PROEFSITE/_tools/publish_workbook.py" --src "$M/project/_site" --name proefboek
verwacht "  en zegt waarom" "de PRIVÉLIJST is niet te gebruiken"
onaangeraakt "en het vorige boek staat er nog"

bouw_project
draai "B8 --dry-run: noemt wat niet meegaat, schrijft niets" 0 \
  python3 "$PROEFSITE/_tools/publish_workbook.py" --src "$M/project/_site" --name proefboek --dry-run
verwacht "  en noemt het R-hulpje" "NIET MEE: oefenboeken/proefboek/common/R/figuren.R"
onaangeraakt "en het vorige boek staat er nog"

bouw_project
draai "B9 --section manuscript: de soortenlijst geldt daar niet, en dat zegt hij" 0 \
  python3 "$PROEFSITE/_tools/publish_workbook.py" --src "$M/project/_site" --name proefboek --section manuscript
verwacht "  en zegt het" "de soortenlijst geldt niet voor manuscript/"
printf '<!-- /Users/iemand/x -->\n' >> "$M/project/_site/index.html"
draai "B9 maar een thuispad houdt hij daar ook tegen" 1 \
  python3 "$PROEFSITE/_tools/publish_workbook.py" --src "$M/project/_site" --name proefboek --section manuscript
echo ""

# ============================================================
echo "C. naar_buiten.sh, de echte, met de echte perswacht"
# ============================================================
nep_repo() {  # $1 = naam -> een git-werkkopie met naar_buiten.sh en een schoon oefenboek
  local r="$M/$1"
  mkdir -p "$r/_tools" "$r/oefenboeken/proefboek"
  cp "$NAAR_BUITEN" "$r/_tools/naar_buiten.sh"
  printf 'print("plankwacht - nagemaakt, alles in orde")\n' > "$r/_tools/plankwacht.py"
  printf 'print("tellers - nagemaakt, alles in orde")\n'    > "$r/_tools/controleer_tellers.py"
  printf 'print("doorstuurders - nagemaakt, alles in orde")\n' > "$r/_tools/doorstuurders.py"
  printf 'print("  losse bladzijden: 0 nagelopen, 0 gat(en) - nagemaakt")\n' > "$r/_tools/taalonderdelen.py"
  # Sinds de merge met main (2-12-2026) ook de namen- en de variabelenpoort; hun
  # eigen zaken staan in namenwacht_test.sh en variabelenwacht_test.sh.
  printf 'print("namenwacht - nagemaakt, alles in orde")\n' > "$r/_tools/namenwacht.py"
  printf 'print("variabelenwacht - nagemaakt, alles in orde")\n' > "$r/_tools/variabelenwacht.py"
  cp "$PERSWACHT" "$r/_tools/perswacht.py"
  # Sinds 5-12-2026 ook de oefenwijzer (zijn eigen toets: oefenwijzer_test.py).
  printf 'print("oefenwijzer - nagemaakt, geen zakker in een regel die blokkeert")\n' > "$r/_tools/oefenwijzer.py"
  # Sinds 23-12-2026 ook de tekenwacht (zijn eigen toets: tekenwacht_test.sh).
  printf 'print("tekenwacht - nagemaakt, geen bytenotatie")\n' > "$r/_tools/tekenwacht.py"
  # En de notatiewacht (zijn eigen toets: notatiewacht_bedrading_test.sh).
  printf 'print("notatiewacht - nagemaakt, geen blokkerende vondst")\n' > "$r/_tools/notatiewacht.py"
  cp "$PW_MAP/perswacht_soorten.tsv" "$PW_MAP/perswacht_regels.tsv" "$r/_tools/"
  printf '<html><head><title>p</title></head><body>schoon</body></html>\n' > "$r/oefenboeken/proefboek/index.html"
  git -C "$r" init -q && git -C "$r" add -A
  echo "$r"
}
NB="$(nep_repo nb_groen)"
draai "C1 --nakijken op een schoon oefenboek: GROEN" 0 bash "$NB/_tools/naar_buiten.sh" --nakijken
verwacht "  en de perswacht las echt" "perswacht — bijgehouden bestanden"
verwacht "  ook de privélijst" "1 privé patronen, die uit"
verwacht "  en de uitslag" "Alle poorten staan groen"

NB="$(nep_repo nb_rood)"
printf 'OUT <- "/Users/iemand/x"\n' > "$NB/oefenboeken/proefboek/maak.R"; git -C "$NB" add -A
draai "C2 --nakijken met een bijgehouden generator met thuispad: ROOD" 1 bash "$NB/_tools/naar_buiten.sh" --nakijken
verwacht "  en noemt hem als vreemde soort" "    - oefenboeken/proefboek/maak.R"
verwacht "  en als persoonlijke regel" "oefenboeken/proefboek/maak.R:1  [thuispad]"
verwacht "  en zegt hoe je het herstelt" "git rm <pad>"
verwacht "  en dat productie hier zou stoppen" "--productie zou hier stoppen"

NB="$(nep_repo nb_blind)"
rm "$NB/_tools/perswacht_regels.tsv"
draai "C3 een perswacht die niet kan kijken: HOUDT TEGEN" 1 bash "$NB/_tools/naar_buiten.sh" --nakijken
verwacht "  en noemt dat blind" "stilte betekent ongeldig, nooit goed"
niet     "  en legt de schuld niet bij de bestanden" "Er gaat iets naar de site dat er niet hoort"

NB="$(nep_repo nb_zonder_prive)"
draai "C3 zonder privélijst: HOUDT TEGEN" 1 env PERSWACHT_PRIVE="$M/geen_prive.tsv" bash "$NB/_tools/naar_buiten.sh" --nakijken
verwacht "  en zegt welke lijst" "de PRIVÉLIJST is niet te gebruiken"
verwacht "  en noemt dat blind" "stilte betekent ongeldig, nooit goed"
niet     "  en legt de schuld niet bij de bestanden" "Er gaat iets naar de site dat er niet hoort"

NB="$(nep_repo nb_weg)"
rm "$NB/_tools/perswacht.py"
draai "C4 geen perswacht: HOUDT TEGEN" 1 bash "$NB/_tools/naar_buiten.sh" --nakijken
verwacht "  en zegt dat het ONGEMETEN is" "is dus ONGEMETEN"
niet     "  en legt de schuld niet bij de bestanden" "Er gaat iets naar de site dat er niet hoort"

# De bedrading: een poort die bestaat maar nergens hangt, gaat nooit af.
BEDRADING="$(python3 - "$NAAR_BUITEN" <<'PY'
import re, sys
s = open(sys.argv[1], encoding="utf-8").read()
def tak(naam):
    m = re.search(r"^%s\)\n(.*?)^  ;;" % re.escape(naam), s, re.S | re.M)
    return m.group(1) if m else ""
fout = []
for naam, hoe in (("--nakijken", "blokkerend"), ("--productie", "blokkerend"),
                  ("--proefdruk", "blokkerend"), ("--lokaal", "melden")):
    t = tak(naam)
    m = re.search(r"perswacht_nakijken +%s" % hoe, t)
    if not m:
        fout.append(f"{naam} roept de perswacht niet {hoe} aan")
        continue
    # Op DEZE regel, niet "binnen zoveel tekens": daar zit al eens de stop van de
    # poort eronder in (zaak 5g van naar_buiten_teller_test.sh, 23-11-2026).
    rest = t[m.start():t.find("\n", m.start())]
    duw = t.find("git push")
    if naam == "--nakijken" and "code=1" not in rest:
        fout.append("--nakijken laat een rode perswacht niet rood eindigen")
    if naam in ("--productie", "--proefdruk") and "exit 1" not in rest:
        fout.append(f"{naam} stopt niet als de perswacht rood is")
    if naam in ("--productie", "--proefdruk") and (duw < 0 or m.start() > duw):
        fout.append(f"{naam} roept de perswacht pas na de push aan (of duwt niet)")
    if naam == "--productie" and m.start() > t.find("schone_bouw.py"):
        fout.append("--productie roept de perswacht pas na de bouw aan")
    if naam == "--proefdruk" and '--commit "$TAK"' not in rest:
        fout.append("--proefdruk leest de werkkopie in plaats van de tak die hij duwt")
print("; ".join(fout) if fout else "ok")
PY
)"
if [ "$BEDRADING" = ok ]; then
  ok "C5 --nakijken, --productie en --proefdruk blokkerend en vóór de push (proefdruk op de tak), --lokaal meldend"
else zakt "C5 bedrading: $BEDRADING"; fi

echo ""
if [ "$gezakt" = "0" ]; then
  echo "$getoetst zaken getoetst, alles groen."
  exit 0
fi
echo "$getoetst zaken getoetst, $gezakt GEZAKT."
exit 1
