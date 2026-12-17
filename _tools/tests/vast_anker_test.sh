#!/usr/bin/env bash
# ============================================================
# vast_anker_test.sh — bijtproef voor het vaste anker per vak in agenda/agenda.ejs.
#
#   bash _tools/tests/vast_anker_test.sh
#   SJABLOON=<kreupele agenda.ejs> bash _tools/tests/vast_anker_test.sh
#   bash _tools/tests/vast_anker_test.sh --sjabloon <kreupele agenda.ejs> [--bewaar]
#
# Bijtproef, 17-12-2026: met agenda.ejs van 38189b29 (nog zonder vast anker)
# zakken A, D en E (4 van de 9); zonder de botsingswacht (alleen "if (!m)
# continue;") zakken A en C (2 van de 9, het id "ts" staat er dan twee keer);
# met het sjabloon van deze tak 0.
#
# Spoor links_repareren, 17-12-2026. Een anker met een maand erin (ts-2026-12)
# verloopt: na de les laat de bouw de kaart weg, en een link naar
# agenda/#ts-2026-12 komt nergens meer uit. Op 17-12 wezen twee links in het
# TS-oefenboek nog naar de les van 13 december (spoor site_linkcheck). Sindsdien
# draagt de eerste komende kaart met zo'n anker ook het anker zonder maand (#ts).
# Wat deze toets eist, in een wegwerpbouw met het echte sjabloon:
#
#   A. Het vaste anker staat er precies één keer, vlak vóór de eerste KOMENDE
#      kaart met dat voorvoegsel; niet bij een les die voorbij is.
#   B. Een anker zonder maand (ozp2) krijgt niets extra's.
#   C. Nooit twee keer hetzelfde id: heeft een kaart al het anker "ts" als haar
#      eigen anker, dan krijgt ts-2099-01 er geen tweede bij.
#   D. Twee vakken: elk zijn eigen vaste anker.
#   E. De echte agenda (agenda/lessen.yml), gebouwd alsof het 17-12-2026 is: #ts
#      staat vóór de kaart ts-2027-01 (de les van 13-12 is dan voorbij). Die dag
#      is nagebootst met AGENDA_BOUWDAG; de proefdruk zegt dat hardop met een merk,
#      en dat is hier de bedoeling.
#
# De tellingen doet Python op de gebouwde html, niet grep -c: een regel met twee
# keer hetzelfde id telt dan twee keer.
# Afloop: 0 alles goed, 1 minstens één zaak zakt, 3 kon niet bouwen (geen quarto).
# ============================================================
set -uo pipefail
cd "$(dirname "$0")/../.."
REPO="$(pwd)"
SJABLOON="${SJABLOON:-agenda/agenda.ejs}"
BEWAAR=""
while [ $# -gt 0 ]; do
  case "$1" in
    --sjabloon) SJABLOON="$2"; shift 2 ;;   # zelfde als SJABLOON=..., voor wie geen omgevingsvariabele kan zetten
    --bewaar) BEWAAR=1; shift ;;            # laat de wegwerpbouw staan, om in te kijken
    *) echo "  onbekend argument: $1"; exit 2 ;;
  esac
done
case "$SJABLOON" in /*) ;; *) SJABLOON="$REPO/$SJABLOON" ;; esac
M="$(mktemp -d)"
if [ -n "$BEWAAR" ]; then echo "  (wegwerpbouw blijft staan: $M)"; else trap 'rm -rf "$M"' EXIT; fi
gezakt=0
getoetst=0

if ! command -v quarto >/dev/null 2>&1; then
  echo "  KON NIET BOUWEN — quarto staat niet op het pad"; exit 3
fi

# $1 = naam, $2 = gebouwde html, $3 = id, $4 = hoe vaak het id er moet staan,
# $5 = (niet verplicht) het id van de kaart waar het vlak vóór moet staan.
telt() {
  getoetst=$((getoetst + 1))
  uit="$(python3 - "$2" "$3" "$4" "${5:-}" <<'PY'
import re, sys
pad, id_, moet, voor = sys.argv[1], sys.argv[2], int(sys.argv[3]), sys.argv[4]
try:
    s = open(pad, encoding="utf-8").read()
except OSError as e:
    print(f"niet gebouwd ({e})"); sys.exit(1)
n = len(re.findall(r'\bid="' + re.escape(id_) + '"', s))
if n != moet:
    print(f'id="{id_}" staat er {n} keer, moet {moet}'); sys.exit(1)
if voor:
    # Quarto zet de attributen om (id vóór class); de volgorde telt dus niet.
    m = re.search(r'<span\b(?=[^>]*\bclass="cc-vast-anker")[^>]*\bid="' + re.escape(id_) + r'"[^>]*></span>\s*<article[^>]*\bid="([^"]+)"', s)
    if not m or m.group(1) != voor:
        print(f'id="{id_}" staat niet vlak vóór de kaart {voor} (wel: {m.group(1) if m else "nergens"})'); sys.exit(1)
print(f'{n} keer' + (f', vóór {voor}' if voor else ''))
PY
)"
  if [ $? -eq 0 ]; then echo "  ok    $1 — $uit"
  else echo "  ZAKT  $1 — $uit"; gezakt=$((gezakt + 1)); fi
}

P="$M/proef"
mkdir -p "$P/agenda"
cp "$SJABLOON" "$P/agenda/agenda.ejs"
printf 'project:\n  type: website\n  render:\n    - "*.qmd"\nwebsite:\n  title: proef\nlang: nl\n' > "$P/_quarto.yml"
printf -- '---\ntitle: thuis\n---\nhoi\n' > "$P/index.qmd"

geval() {  # $1 = naam; de lessen staan op stdin
  cat > "$P/agenda/$1.yml"
  cat > "$P/agenda/$1.qmd" <<QMD
---
title: "agenda $1"
listing:
  id: lessen
  contents: $1.yml
  template: agenda.ejs
  sort: false
  sort-ui: false
  filter-ui: false
---

::: {#lessen}
:::
QMD
}

les() {  # $1 = anker, $2 = vak, $3 = lesdatum
  cat <<YML
- anker: "$1"
  vak: "$2"
  opleiding: "Proef"
  soort: "tentamen"
  tentamen: "${3%-*}-28"
  lesdatum: "$3"
  begin: "14:00"
  eind: "18:00"
  prijs: "35"
  minimum: "7"
  aanmelden: "https://example.org/$1"
YML
}

{ les ts-2000-01 "TS" 2000-01-02; les ts-2099-01 "TS" 2099-01-10; les ts-2099-03 "TS" 2099-03-10; } | geval voorbij
les ozp2 "OZP" 2099-01-10 | geval zonder_maand
{ les ts "TS" 2099-01-03; les ts-2099-01 "TS" 2099-01-10; } | geval botsing
{ les ts-2099-01 "TS" 2099-01-10; les mvda-2099-02 "MVDA" 2099-02-10; } | geval twee_vakken

if ! (cd "$P" && quarto render > "$M/bouw.log" 2>&1); then
  echo "  ZAKT  de wegwerpbouw — quarto render zakte"; tail -15 "$M/bouw.log" | sed 's/^/          /'
  exit 1
fi
S="$P/_site/agenda"

echo "== A. eerste komende kaart"
telt "#ts precies één keer, vóór de eerste komende" "$S/voorbij.html" ts 1 ts-2099-01
telt "de les die voorbij is staat er niet" "$S/voorbij.html" ts-2000-01 0
echo "== B. anker zonder maand"
telt "ozp2 één keer (alleen de kaart)" "$S/zonder_maand.html" ozp2 1
getoetst=$((getoetst + 1))
if [ -f "$S/zonder_maand.html" ] && ! command grep -q 'cc-vast-anker' "$S/zonder_maand.html"; then
  echo "  ok    geen vast anker bij ozp2"
else echo "  ZAKT  geen vast anker bij ozp2 — er staat er een, of de bladzij is niet gebouwd"; gezakt=$((gezakt + 1)); fi
echo "== C. nooit twee keer hetzelfde id"
telt "#ts één keer: de kaart die hem zelf heeft" "$S/botsing.html" ts 1
echo "== D. twee vakken"
telt "#ts vóór ts-2099-01" "$S/twee_vakken.html" ts 1 ts-2099-01
telt "#mvda vóór mvda-2099-02" "$S/twee_vakken.html" mvda 1 mvda-2099-02

echo "== E. de echte agenda, gebouwd alsof het 17-12-2026 is"
E="$M/echt"
mkdir -p "$E/agenda"
cp "$SJABLOON" "$E/agenda/agenda.ejs"
cp "$REPO/agenda/lessen.yml" "$E/agenda/lessen.yml"
cp "$P/_quarto.yml" "$P/index.qmd" "$E/"
cat > "$E/agenda/index.qmd" <<'QMD'
---
title: "agenda"
listing:
  id: lessen
  contents: lessen.yml
  template: agenda.ejs
  sort: false
  sort-ui: false
  filter-ui: false
---

::: {#lessen}
:::
QMD
if ! (cd "$E" && AGENDA_BOUWDAG=2026-12-17 quarto render > "$M/echt.log" 2>&1); then
  echo "  ZAKT  de bouw van de echte agenda — quarto render zakte"; tail -15 "$M/echt.log" | sed 's/^/          /'
  gezakt=$((gezakt + 1))
else
  telt "#ts vóór ts-2027-01" "$E/_site/agenda/index.html" ts 1 ts-2027-01
  telt "de les van 13-12 is weg" "$E/_site/agenda/index.html" ts-2026-12 0
fi

echo
echo "getoetst: $getoetst, gezakt: $gezakt"
[ "$gezakt" -eq 0 ] && exit 0 || exit 1
