#!/usr/bin/env bash
# ============================================================
# deelplaatje_test.sh — proeft _tools/deelplaatje/nakijken.py: merkt hij dat
# een deelplaatje niet meer klopt met de thuispagina of de data?
#
#   bash _tools/tests/deelplaatje_test.sh
#
# Eerst op de repo zoals hij is (moet groen), dan op een kopie in /tmp waarin
# telkens één ding verandert (moet rood). Een toets die nooit rood kán worden,
# staat ook groen. De bouwstap en de wachter van het plaatje zelf (og:image in
# elke bladzij) toetst sitemapwacht_test.sh, zaken 45 t/m 63.
# ============================================================
set -uo pipefail
cd "$(dirname "$0")/../.."
M="$(mktemp -d)"
trap 'rm -rf "$M"' EXIT
gezakt=0
getoetst=0

zaak() {  # $1 = naam, $2 = verwachte afloopcode, $3.. = commando
  local naam="$1" verwacht="$2"; shift 2
  getoetst=$((getoetst + 1))
  "$@" > "$M/uit" 2>&1
  local echt=$?
  if [ "$echt" = "$verwacht" ]; then echo "  ok    $naam (afloopcode $echt)"
  else echo "  ZAKT  $naam — verwacht afloopcode $verwacht, kreeg $echt"; sed 's/^/          /' "$M/uit"
       gezakt=$((gezakt + 1)); fi
}
in_uitvoer() {  # $1 = naam, $2 = tekst die erin moet staan
  getoetst=$((getoetst + 1))
  if command grep -qF -- "$2" "$M/uit"; then echo "  ok    $1"
  else echo "  ZAKT  $1 — '$2' staat niet in de uitvoer:"; sed 's/^/          /' "$M/uit"
       gezakt=$((gezakt + 1)); fi
}

echo "== de repo zoals hij is"
zaak "1  nakijken op de repo: groen" 0 python3 _tools/deelplaatje/nakijken.py
in_uitvoer "1b ... en telt wat hij bekeek" "6 plaatjes bekeken (3 ontwerpen × 2 talen)"

# Een kopie met alleen wat nakijken.py leest.
verse_kopie() {
  rm -rf "$M/r"; mkdir -p "$M/r/_tools/deelplaatje" "$M/r/en" "$M/r/images" "$M/r/oefenboeken/broertjes/r"
  cp _tools/deelplaatjeregel.py _tools/sitemapregel.py "$M/r/_tools/"
  cp _tools/deelplaatje/maak.py _tools/deelplaatje/nakijken.py "$M/r/_tools/deelplaatje/"
  cp index.qmd "$M/r/"; cp en/index.qmd "$M/r/en/"
  cp -R images/deelplaatje "$M/r/images/"
  cp -R oefenboeken/broertjes/r/10_data "$M/r/oefenboeken/broertjes/r/"
}
muteer() {  # $1 = bestand, $2 = python-uitdrukking over s -> nieuwe inhoud
  python3 - "$1" "$2" <<'PY'
import sys
pad, expr = sys.argv[1], sys.argv[2]
s = open(pad, encoding="utf-8").read()
nieuw = eval(expr)
if nieuw == s:
    sys.exit("mutatie veranderde niets aan " + pad)
open(pad, "w", encoding="utf-8").write(nieuw)
PY
}
nk() { python3 "$M/r/_tools/deelplaatje/nakijken.py"; }

echo "== een kopie, telkens met één verandering"
verse_kopie
zaak "2  de kopie zelf: groen" 0 nk
muteer "$M/r/index.qmd" "s.replace('statistiek, *helder en inzichtelijk*.', 'statistiek, *helder*.')"
zaak "3  de ondertitel op de thuispagina verandert -> rood" 1 nk
in_uitvoer "3b ... en zegt welk plaatje welke oude tekst draagt" "draagt ondertitel 'De regressieve ruggengraat — statistiek, *helder en inzichtelijk*.'"
verse_kopie
muteer "$M/r/en/index.qmd" "s.replace('Do you count? Count with me.', 'Count with me.')"
zaak "4  de Engelse telregel verandert -> rood" 1 nk
in_uitvoer "4b ... bij het pinguïnplaatje, het enige dat hem toont" "images/deelplaatje/pinguins_en.png draagt telregel"
getoetst=$((getoetst + 1))
if ! command grep -qF "streepjes_en.png draagt telregel" "$M/uit"; then
  echo "  ok    4c ... en niet bij de streepjes, die hem niet tonen"
else echo "  ZAKT  4c de streepjes heten oud om een regel die er niet op staat"; gezakt=$((gezakt + 1)); fi
verse_kopie
muteer "$M/r/oefenboeken/broertjes/r/10_data/diamantjes.csv" "s.replace('Else,1.6,50', 'Else,1.6,55')"
zaak "5  de data van de diamantjes verandert -> rood" 1 nk
in_uitvoer "5b ... en de telling van de streepjes ook" "telt n=12;af=10;op=2, de data zegt nu"
verse_kopie
python3 -c 'import sys; open(sys.argv[1], "ab").write(b"\0")' "$M/r/images/deelplaatje/verdelingen_nl.png"
zaak "6  een plaatje met de hand vervangen (andere grootte) -> rood" 1 nk
in_uitvoer "6b ... bij naam" "verdelingen_nl.png: bytes is"
verse_kopie
rm "$M/r/images/deelplaatje/pinguins_en.png"
zaak "7  een plaatje weg -> rood" 1 nk
verse_kopie
muteer "$M/r/_tools/deelplaatjeregel.py" "__import__('re').sub(r\"^KEUZE = '[a-z_]+'\", \"KEUZE = 'omslag'\", s, flags=__import__('re').M)"
zaak "8  een keuze die geen ontwerp is -> rood" 1 nk
in_uitvoer "8b ... bij naam" "KEUZE = 'omslag' staat niet in ONTWERPEN"
verse_kopie
rm "$M/r/images/deelplaatje/MANIFEST.tsv"
zaak "9  geen manifest: kon niet kijken" 3 nk

echo "== de bedrading"
getoetst=$((getoetst + 1))
if command grep -qF '"images/deelplaatje/*.png"' _quarto-nl.yml; then
  echo "  ok    10 _quarto-nl.yml neemt de plaatjes mee als bijlage"
else echo "  ZAKT  10 _quarto-nl.yml noemt images/deelplaatje/*.png niet onder resources"; gezakt=$((gezakt + 1)); fi

echo
echo "$((getoetst - gezakt)) ok, $gezakt gezakt (van $getoetst)"
[ "$gezakt" -eq 0 ]
