#!/usr/bin/env bash
# ============================================================
# invulwacht_test.sh — bijtproef voor _tools/invulwacht.py, zijn bedrading, en het
# agenda-sjabloon dat zijn merken maakt.
#
#   bash _tools/tests/invulwacht_test.sh
#   GEREEDSCHAP=<map met een kreupele invulwacht.py> bash _tools/tests/invulwacht_test.sh
#   SJABLOON=<kreupele agenda.ejs> bash _tools/tests/invulwacht_test.sh
#
# Wat de wachter moet vangen (5-12-2026, spoor stoom_agenda): de agenda van de
# stoomcursussen gaat live met PRIJS_NOG_KIEZEN erop, of met een prijs die iemand
# alvast invulde. Wat deze toets eist, in acht delen (G en H sinds ronde 5):
#
#   A. SCHOON IS SCHOON. Een gebouwde site zonder merk: afloop 0, en hij zegt
#      hoeveel bestanden hij las. Woorden die op een merk lijken maar het niet zijn
#      (kleine letters, geen voorvoegsel, <IETS>_NOG_KIEZEN uit een uitleg): 0.
#   B. HIJ BIJT. Een merk in een .html, alleen in search.json, of in een .xml, op
#      een echte bouw: afloop 1, en hij noemt bestand en merk. Ook zonder profiel
#      (streng), en ook PRIJS_ONLEESBAAR_NOG_KIEZEN.
#   C. EEN PROEFDRUK MAG HET TONEN. QUARTO_PROFILE=spook,nl: afloop 0, en hij noemt
#      het merk toch. Staan spook en echt er allebei in: spook (als teller_zetten).
#   D. HIJ ZEGT NIET "SCHOON" ALS HIJ NIET KEEK. Geen uitvoermap, een lege, of een
#      met alleen .css: afloop 3.
#   E. HET SJABLOON. Een wegwerpbouw met het echte agenda/agenda.ejs: de dag van de
#      week en het verschil met UTC worden uitgerekend (zondag 13 december 2099,
#      +01:00; woensdag 8 juli 2099, +02:00), een waarde in een onleesbare vorm wordt
#      <VELD>_ONLEESBAAR_NOG_KIEZEN, een les op "volgt" toont geen prijs, de JSON-LD
#      is gewone JSON (niet &quot;-geëscapet), een les die voorbij is, valt weg;
#      de keuzes voor de hele bladzij (template-params) komen op de kaart: de knop
#      "Houd me op de hoogte" gaat meteen naar de maillijst, de betaalzin staat
#      onder Aanmelden, en zonder template-params worden ze allebei een merk.
#      Ronde 2 (6-12-2026), een CURSUS: het aantal lessen over de stof, de uren
#      samen en de eerste en laatste dag worden uitgerekend uit de lessen; *t*
#      wordt cursief; bevestigd: <IETS>_NOG_KIEZEN komt op de kaart (en op de
#      losse tentamenles die naar de cursus wijst, die datum en tijden van de
#      cursus overneemt); aanmelden_tot in het verleden sluit het aanmelden; een
#      onleesbare lesdatum of sluitdatum wordt een merk; een cursus die voorbij
#      is valt weg; de JSON-LD is één Event met de lessen als subEvent; de
#      lengte van een losse les in de JSON-LD komt uit begin en eind.
#      Ronde 4 (7-12-2026), aanmelden_tot bij een LOSSE les: staat hij er, dan een
#      regel "Aanmelden: kan tot ..." (23:59 wordt "tot en met <dag>") en
#      validThrough in de JSON-LD; ontbreekt hij, dan geen regel en geen
#      validThrough; voorbij: "gesloten", geen knop en geen betaalzin; onleesbaar:
#      een merk. Ligt de sluitdag na de dag van proeftentamen of doorgaan_bekend,
#      dan zegt laat_aangemeld wat een late aanmelding krijgt (achter allebei de
#      regels), en zonder dat veld komt er een merk; sluit het aanmelden eerder,
#      dan geen staart.
#      Ronde 5 (7-12-2026), doorgaat: ja wordt "Doorgaan: ja, de les gaat door",
#      zonder regel Groep; nee wordt vet bovenaan "Deze les gaat niet door. Heb je
#      betaald, dan krijg je je geld terug.", boven de datum, zonder knop,
#      betaalzin of regels Aanmelden, Proeftentamen, Prijs en Groep, en met
#      EventCancelled als enige verschil in de JSON-LD; een andere waarde (true) is
#      een merk; bij een cursus hetzelfde, en een afgelaste cursus biedt zijn
#      tentamenles niet meer los aan. Is de doorgaan-dag voorbij en doorgaat
#      leeg: DOORGAAT_NOG_KIEZEN in plaats van de staart.
#   G. DE DAG VAN DE BOUW NAGEBOOTST (AGENDA_BOUWDAG). De TS-les van 13-12-2026 met
#      haar echte datums, gebouwd alsof het woensdag 9, donderdag 10 en vrijdag 11
#      december is: vóór en óp de doorgaan-dag geen DOORGAAT_NOG_KIEZEN, erna wel;
#      ja en nee op vrijdag (ja: de betaalzin uit agenda/index.qmd zonder zijn
#      staart over geld terug); bovenaan het bouwdag-merk, zodat --echt op elke
#      nagebootste bouw zakt; een onleesbare AGENDA_BOUWDAG is ook een merk.
#   H. DE ECHTE BOUW, ZONDER NABOOTSEN. Vier kleine sites met één les: de wachter
#      zakt alleen als de doorgaan-dag voorbij is en doorgaat leeg, en dan met
#      DOORGAAT_NOG_KIEZEN als enige merk; ja en nee laten hem door.
#   F. DE BEDRADING. _quarto.yml draait hem na elke bouw, vóór sitemap_zetten.py.
#
# Afloop: 0 alles goed, 1 minstens één zaak zakt, 3 kon niet bouwen (geen quarto).
# ============================================================
set -uo pipefail
cd "$(dirname "$0")/../.."
REPO="$(pwd)"
GEREEDSCHAP="${GEREEDSCHAP:-_tools}"
SJABLOON="${SJABLOON:-agenda/agenda.ejs}"
WACHT="$REPO/$GEREEDSCHAP/invulwacht.py"
case "$GEREEDSCHAP" in /*) WACHT="$GEREEDSCHAP/invulwacht.py" ;; esac
case "$SJABLOON" in /*) ;; *) SJABLOON="$REPO/$SJABLOON" ;; esac
M="$(mktemp -d)"
trap 'rm -rf "$M"' EXIT
gezakt=0
getoetst=0

zaak() {  # $1 = naam, $2 = verwachte afloopcode, $3.. = commando
  local naam="$1" verwacht="$2"; shift 2
  getoetst=$((getoetst + 1))
  "$@" > "$M/uit" 2>&1
  local echt=$?
  if [ "$echt" = "$verwacht" ]; then
    echo "  ok    $naam (afloopcode $echt)"
  else
    echo "  ZAKT  $naam — verwacht afloopcode $verwacht, kreeg $echt"
    sed 's/^/          /' "$M/uit" | tail -12
    gezakt=$((gezakt + 1))
  fi
}

in_uitvoer() {  # $1 = naam, $2 = tekst die in de laatste `zaak`-uitvoer moet staan
  getoetst=$((getoetst + 1))
  if command grep -qF -- "$2" "$M/uit"; then
    echo "  ok    $1"
  else
    echo "  ZAKT  $1 — '$2' staat niet in de uitvoer"
    sed 's/^/          /' "$M/uit" | tail -10
    gezakt=$((gezakt + 1))
  fi
}

in_bestand() {  # $1 = naam, $2 = bestand, $3 = tekst die erin moet staan
  getoetst=$((getoetst + 1))
  if command grep -qF -- "$3" "$2"; then echo "  ok    $1"
  else echo "  ZAKT  $1 — '$3' staat niet in $(basename "$2")"; gezakt=$((gezakt + 1)); fi
}

niet_in_bestand() {  # $1 = naam, $2 = bestand, $3 = tekst die er NIET in mag staan
  getoetst=$((getoetst + 1))
  if command grep -qF -- "$3" "$2"; then echo "  ZAKT  $1 — '$3' staat in $(basename "$2")"; gezakt=$((gezakt + 1))
  else echo "  ok    $1"; fi
}

site() {  # $1 = map; maakt een kleine gebouwde site met één schone bladzij
  mkdir -p "$1/agenda"
  printf '<!doctype html><html><head><title>t</title></head><body><p>Prijs: 35</p></body></html>\n' > "$1/index.html"
  printf '[{"title":"Agenda","text":"Prijs 35"}]\n' > "$1/search.json"
}

wacht() { env -u QUARTO_PROFILE -u QUARTO_PROJECT_OUTPUT_DIR python3 -B "$WACHT" "$@"; }
wacht_profiel() { local p="$1"; shift; env -u QUARTO_PROJECT_OUTPUT_DIR QUARTO_PROFILE="$p" python3 -B "$WACHT" "$@"; }

echo "== A. schoon is schoon"
site "$M/a"
zaak "een site zonder merk (--echt)" 0 wacht --echt --site "$M/a"
in_uitvoer "hij zegt hoeveel hij las" "2 bestanden gelezen"
site "$M/a2"
printf '<p>nog_kiezen, _NOG_KIEZEN, NOG_KIEZEN, &lt;IETS&gt;_NOG_KIEZEN en <IETS>_NOG_KIEZEN</p>\n' > "$M/a2/uitleg.html"
zaak "woorden die op een merk lijken, maar het niet zijn" 0 wacht --echt --site "$M/a2"

echo "== B. hij bijt"
site "$M/b1"; printf '<dd>€&nbsp;PRIJS_NOG_KIEZEN</dd>\n' > "$M/b1/agenda/index.html"
zaak "een merk in een .html (--echt)" 1 wacht --echt --site "$M/b1"
in_uitvoer "hij noemt bestand en merk" "agenda/index.html: PRIJS_NOG_KIEZEN"
site "$M/b2"; printf '[{"text":"vanaf MINIMUM_NOG_KIEZEN deelnemers"}]\n' > "$M/b2/search.json"
zaak "een merk alleen in search.json" 1 wacht --echt --site "$M/b2"
site "$M/b3"; printf '<x>MAILLIJST_NOG_KIEZEN</x>\n' > "$M/b3/feed.xml"
zaak "een merk in een .xml" 1 wacht --echt --site "$M/b3"
zaak "zonder profiel is hij streng" 1 wacht --site "$M/b1"
zaak "QUARTO_PROFILE=echt,nl" 1 wacht_profiel "echt,nl" --site "$M/b1"
site "$M/b4"; printf '<a href="AANMELDEN_ONLEESBAAR_NOG_KIEZEN">x</a>\n' > "$M/b4/agenda/index.html"
zaak "een onleesbare waarde uit het sjabloon" 1 wacht --echt --site "$M/b4"
site "$M/b5"; printf '"price":"PRIJS_NOG_KIEZEN"\n' > "$M/b5/agenda/index.html"
zaak "QUARTO_PROJECT_OUTPUT_DIR wijst de map aan (zoals Quarto hem zet)" 1 \
  env QUARTO_PROFILE=echt QUARTO_PROJECT_OUTPUT_DIR="$M/b5" python3 -B "$WACHT"

echo "== C. een proefdruk mag het tonen"
zaak "QUARTO_PROFILE=spook,nl" 0 wacht_profiel "spook,nl" --site "$M/b1"
in_uitvoer "en hij noemt het merk toch" "PRIJS_NOG_KIEZEN"
zaak "spook en echt allebei: spook wint" 0 wacht_profiel "spook,echt" --site "$M/b1"
zaak "--spook" 0 wacht --spook --site "$M/b1"

echo "== D. niet gekeken is niet schoon"
zaak "geen uitvoermap" 3 wacht --echt --site "$M/bestaat_niet"
mkdir -p "$M/d1"
zaak "een lege uitvoermap" 3 wacht --echt --site "$M/d1"
mkdir -p "$M/d2"; printf 'p{color:red}\n' > "$M/d2/styles.css"
zaak "alleen een .css" 3 wacht --echt --site "$M/d2"

echo "== E. het sjabloon, in een wegwerpbouw"
if ! command -v quarto >/dev/null 2>&1; then
  echo "  KON NIET BOUWEN — quarto staat niet op het pad"; exit 3
fi
P="$M/proef"
mkdir -p "$P/agenda"
cp "$SJABLOON" "$P/agenda/agenda.ejs"
printf 'project:\n  type: website\n  render:\n    - "*.qmd"\nwebsite:\n  title: proef\nlang: nl\n' > "$P/_quarto.yml"
printf -- '---\ntitle: thuis\n---\nhoi\n' > "$P/index.qmd"
cat > "$P/agenda/index.qmd" <<'QMD'
---
title: "Agenda"
betalen: &betalen "Zodra de les doorgaat, krijg je een Tikkie."
betalen_cursus: &betalen_cursus "Gaat de cursus proef niet door, dan geld terug."
maillijst: &maillijst "mailto:proef@example.org?subject=Hou%20me"
listing:
  id: lessen
  contents: lessen.yml
  template: agenda.ejs
  sort: false
  sort-ui: false
  filter-ui: false
  template-params:
    betalen: *betalen
    betalen_cursus: *betalen_cursus
    maillijst: *maillijst
---

::: {#lessen}
:::
QMD
# Dezelfde lessen op een tweede bladzij ZONDER template-params: dan het merk.
sed -e '/^betalen:/d' -e '/^betalen_cursus:/d' -e '/^maillijst:/d' -e '/template-params:/,/maillijst: \*maillijst/d' \
  "$P/agenda/index.qmd" > "$P/agenda/kaal.qmd"
cat > "$P/agenda/lessen.yml" <<'YML'
- anker: "winter"
  vak: "Winter & co"
  opleiding: "Proef"
  soort: "tentamen"
  tentamen: "2099-12-16"
  lesdatum: "2099-12-13"
  begin: "14:00"
  eind: "18:00"
  prijs: "35"
  minimum: "7"
  aanmelden: "https://example.org/a?b=1&c=2"
  proeftentamen: "2099-12-10"
  doorgaan_bekend: "2099-12-10"
  laat_aangemeld: "meteen"
  aanmelden_tot: "2099-12-12 23:59"
- anker: "zomer"
  vak: "Zomer"
  opleiding: "Proef"
  soort: "tentamen"
  tentamen: "2099-07-10"
  lesdatum: "2099-07-08"
  begin: "10:00"
  eind: "13:00"
  prijs: "35,-"
  minimum: "zeven"
  aanmelden: "www.example.org"
- anker: "volgt"
  vak: "Volgt"
  opleiding: "Proef"
  soort: "hertentamen"
  tentamen: "2099-01-22"
  lesdatum: "volgt"
  prijs: "PRIJS_VERBORGEN_NOG_KIEZEN"
- anker: "volgt-met-prijs"
  vak: "Volgt met prijs"
  opleiding: "Proef"
  soort: "hertentamen"
  tentamen: "2099-01-27"
  lesdatum: "volgt"
  prijs: "40"
- anker: "voorbij"
  vak: "Voorbij"
  opleiding: "Proef"
  soort: "tentamen"
  tentamen: "2000-01-05"
  lesdatum: "2000-01-02"
  begin: "14:00"
  eind: "18:00"
  prijs: "35"
  minimum: "7"
  aanmelden: "https://example.org/voorbij"
- anker: "herfst"
  vak: "Herfst"
  opleiding: "Proef"
  voor: "tweedejaars en premaster"
  soort: "hertentamen"
  tentamen: "2099-10-16"
  bevestigd: "DATUMS_PROEF_NOG_KIEZEN"
  aanmelden_tot: "2099-09-28 12:00"
  doorgaan_bekend: "2099-09-29"
  prijs: "169"
  minimum: "7"
  aanmelden: "https://example.org/cursus"
  oefenboek: "oefenboeken/ozp2/index.html"
  lessen:
    - datum: "2099-10-04"
      begin: "19:00"
      eind: "22:00"
      onderwerp: "het toetsingsschema, *t*-toetsen"
    - datum: "2099-10-06"
      begin: "19:30"
      eind: "21:30"
      onderwerp: "rangtoetsen"
    - datum: "2099-10-11"
      begin: "14:00"
      eind: "18:00"
      onderwerp: "het proeftentamen"
      tentamenles: "ja"
- anker: "herfst-los"
  vak: "Herfst"
  opleiding: "Proef"
  soort: "hertentamen"
  tentamen: "2099-10-16"
  tentamenles_van: "herfst"
  prijs: "35"
  minimum: "7"
  aanmelden: "https://example.org/los"
- anker: "dicht"
  vak: "Dicht"
  opleiding: "Proef"
  soort: "tentamen"
  tentamen: "2099-11-12"
  bevestigd: "ja"
  aanmelden_tot: "2000-01-01 12:00"
  prijs: "169"
  minimum: "7"
  aanmelden: "https://example.org/dicht"
  lessen:
    - datum: "2099-11-01"
      begin: "14:00"
      eind: "17:00"
      onderwerp: "x"
    - datum: "2099-11-08"
      begin: "14:00"
      eind: "18:00"
      onderwerp: "y"
      tentamenles: "ja"
- anker: "kapot"
  vak: "Kapot"
  opleiding: "Proef"
  soort: "tentamen"
  tentamen: "2099-12-20"
  aanmelden_tot: "28-12"
  prijs: "169"
  minimum: "7"
  aanmelden: "https://example.org/kapot"
  lessen:
    - datum: "1-12-2099"
      begin: "14:00"
      eind: "17:00"
      onderwerp: "x"
- anker: "voorbij-cursus"
  vak: "Voorbij-cursus"
  opleiding: "Proef"
  soort: "tentamen"
  tentamen: "2000-02-10"
  aanmelden_tot: "2000-01-20 12:00"
  prijs: "169"
  minimum: "7"
  aanmelden: "https://example.org/voorbij-cursus"
  lessen:
    - datum: "2000-02-01"
      begin: "14:00"
      eind: "17:00"
      onderwerp: "x"
- anker: "lente"
  vak: "Lente & zo"
  opleiding: "Proef"
  soort: "hertentamen"
  tentamen: "2099-03-19"
  in_voorbereiding: "ja"
  wat: "Een cursus is in voorbereiding."
- anker: "voorbij-voorbereiding"
  vak: "Voorbij-voorbereiding"
  opleiding: "Proef"
  soort: "hertentamen"
  tentamen: "2000-03-01"
  in_voorbereiding: "ja"
  wat: "x"
- anker: "lesdicht"
  vak: "Lesdicht"
  opleiding: "Proef"
  soort: "tentamen"
  tentamen: "2099-05-12"
  lesdatum: "2099-05-10"
  begin: "14:00"
  eind: "18:00"
  prijs: "35"
  minimum: "7"
  aanmelden: "https://example.org/lesdicht"
  proeftentamen: "2099-05-08"
  laat_aangemeld: "meteen"
  aanmelden_tot: "2000-01-01 12:00"
- anker: "laat"
  vak: "Laat"
  opleiding: "Proef"
  soort: "tentamen"
  tentamen: "2099-05-19"
  lesdatum: "2099-05-17"
  begin: "14:00"
  eind: "18:00"
  prijs: "35"
  minimum: "7"
  aanmelden: "https://example.org/laat"
  proeftentamen: "2099-05-12"
  doorgaan_bekend: "2099-05-12"
  aanmelden_tot: "2099-05-14 20:00"
- anker: "leskapot"
  vak: "Leskapot"
  opleiding: "Proef"
  soort: "tentamen"
  tentamen: "2099-05-26"
  lesdatum: "2099-05-24"
  begin: "14:00"
  eind: "18:00"
  prijs: "35"
  minimum: "7"
  aanmelden: "https://example.org/leskapot"
  proeftentamen: "2099-05-20"
  laat_aangemeld: "direct"
  aanmelden_tot: "zaterdag"
- anker: "dichtlaat"
  vak: "Dichtlaat"
  opleiding: "Proef"
  soort: "tentamen"
  tentamen: "2099-06-09"
  lesdatum: "2099-06-07"
  begin: "14:00"
  eind: "18:00"
  prijs: "35"
  minimum: "7"
  aanmelden: "https://example.org/dichtlaat"
  proeftentamen: "1999-12-30"
  doorgaan_bekend: "1999-12-30"
  laat_aangemeld: "meteen"
  aanmelden_tot: "2000-01-01 23:59"
- anker: "vroeg"
  vak: "Vroeg"
  opleiding: "Proef"
  soort: "tentamen"
  tentamen: "2099-06-23"
  lesdatum: "2099-06-21"
  begin: "14:00"
  eind: "18:00"
  prijs: "35"
  minimum: "7"
  aanmelden: "https://example.org/vroeg"
  proeftentamen: "2099-06-18"
  laat_aangemeld: "meteen"
  aanmelden_tot: "2099-06-16 12:00"
- anker: "geentot"
  vak: "Geentot"
  opleiding: "Proef"
  soort: "tentamen"
  tentamen: "2099-06-02"
  lesdatum: "2099-05-31"
  begin: "14:00"
  eind: "18:00"
  prijs: "35"
  minimum: "7"
  aanmelden: "https://example.org/geentot"
  proeftentamen: "2099-05-27"
- anker: "dg-verlopen"
  vak: "Doorgaan"
  opleiding: "Proef"
  soort: "tentamen"
  tentamen: "2099-08-18"
  lesdatum: "2099-08-16"
  begin: "14:00"
  eind: "18:00"
  prijs: "35"
  minimum: "7"
  aanmelden: "https://example.org/dg-verlopen"
  proeftentamen: "2099-08-12"
  doorgaan_bekend: "2000-01-04"
  laat_aangemeld: "meteen"
  aanmelden_tot: "2099-08-15 23:59"
- anker: "dg-ja"
  vak: "Doorgaan"
  opleiding: "Proef"
  soort: "tentamen"
  tentamen: "2099-08-18"
  lesdatum: "2099-08-16"
  begin: "14:00"
  eind: "18:00"
  prijs: "35"
  minimum: "7"
  aanmelden: "https://example.org/dg-ja"
  proeftentamen: "2099-08-12"
  doorgaan_bekend: "2000-01-04"
  doorgaat: ja
  laat_aangemeld: "meteen"
  aanmelden_tot: "2099-08-15 23:59"
- anker: "dg-nee"
  vak: "Doorgaan"
  opleiding: "Proef"
  soort: "tentamen"
  tentamen: "2099-08-18"
  lesdatum: "2099-08-16"
  begin: "14:00"
  eind: "18:00"
  prijs: "35"
  minimum: "7"
  aanmelden: "https://example.org/dg-nee"
  proeftentamen: "2099-08-12"
  doorgaan_bekend: "2000-01-04"
  doorgaat: "Nee"
  laat_aangemeld: "meteen"
  aanmelden_tot: "2099-08-15 23:59"
- anker: "dg-ja-zonder-dag"
  vak: "Ja zonder dag"
  opleiding: "Proef"
  soort: "tentamen"
  tentamen: "2099-08-25"
  lesdatum: "2099-08-23"
  begin: "14:00"
  eind: "18:00"
  prijs: "35"
  minimum: "7"
  aanmelden: "https://example.org/dg-ja-zonder-dag"
  doorgaat: "ja"
- anker: "dg-kapot"
  vak: "Kapot doorgaan"
  opleiding: "Proef"
  soort: "tentamen"
  tentamen: "2099-08-25"
  lesdatum: "2099-08-23"
  begin: "14:00"
  eind: "18:00"
  prijs: "35"
  minimum: "7"
  aanmelden: "https://example.org/dg-kapot"
  doorgaan_bekend: "2099-08-20"
  doorgaat: true
- anker: "dg-cursus-nee"
  vak: "Cursus nee"
  opleiding: "Proef"
  soort: "hertentamen"
  tentamen: "2099-09-16"
  aanmelden_tot: "2099-08-30 23:59"
  doorgaan_bekend: "2000-01-04"
  doorgaat: "nee"
  prijs: "169"
  minimum: "7"
  aanmelden: "https://example.org/dg-cursus-nee"
  lessen:
    - datum: "2099-09-01"
      begin: "19:00"
      eind: "22:00"
      onderwerp: "x"
    - datum: "2099-09-08"
      begin: "14:00"
      eind: "18:00"
      onderwerp: "y"
      tentamenles: "ja"
- anker: "dg-cursus-nee-los"
  vak: "Cursus nee"
  opleiding: "Proef"
  soort: "hertentamen"
  tentamen: "2099-09-16"
  tentamenles_van: "dg-cursus-nee"
  doorgaat: "nee"
  prijs: "35"
  minimum: "7"
  aanmelden: "https://example.org/dg-cursus-nee-los"
- anker: "dg-cursus-verlopen"
  vak: "Cursus verlopen"
  opleiding: "Proef"
  soort: "hertentamen"
  tentamen: "2099-09-16"
  aanmelden_tot: "2099-08-30 23:59"
  doorgaan_bekend: "2000-01-04"
  laat_aangemeld: "meteen"
  prijs: "169"
  minimum: "7"
  aanmelden: "https://example.org/dg-cursus-verlopen"
  lessen:
    - datum: "2099-09-01"
      begin: "19:00"
      eind: "22:00"
      onderwerp: "x"
YML
( cd "$P" && quarto render ) > "$M/bouw.log" 2>&1
code=$?
H="$P/_site/agenda/index.html"
getoetst=$((getoetst + 1))
if [ "$code" = 0 ] && [ -f "$H" ]; then echo "  ok    de wegwerpbouw slaagt (quarto $(quarto --version))"
else echo "  ZAKT  de wegwerpbouw (afloop $code)"; tail -15 "$M/bouw.log" | sed 's/^/          /'; gezakt=$((gezakt + 1)); H=/dev/null; fi
# De weekdagen zijn hier uitgerekend, niet overgetikt: 13-12-2099 en 8-7-2099, met opzet
# twee verschillende dagen: een sjabloon dat altijd "zondag" schrijft, moet zakken.
WINTER="$(python3 -c 'import datetime as d; n=["maandag","dinsdag","woensdag","donderdag","vrijdag","zaterdag","zondag"]; print(n[d.date(2099,12,13).weekday()])')"
ZOMER="$(python3 -c 'import datetime as d; n=["maandag","dinsdag","woensdag","donderdag","vrijdag","zaterdag","zondag"]; print(n[d.date(2099,7,8).weekday()])')"
in_bestand "weekdag uit de datum ($WINTER 13 december 2099)" "$H" "$WINTER 13 december 2099, <span class=\"cc-les-tijd\">14:00–18:00</span>"
in_bestand "winter: +01:00 in de JSON-LD" "$H" '"startDate":"2099-12-13T14:00:00+01:00"'
in_bestand "weekdag in de zomer ($ZOMER 8 juli 2099)" "$H" "$ZOMER 8 juli 2099"
in_bestand "prijs \"35,-\" wordt een merk" "$H" "PRIJS_ONLEESBAAR_NOG_KIEZEN"
in_bestand "minimum \"zeven\" wordt een merk" "$H" "MINIMUM_ONLEESBAAR_NOG_KIEZEN"
in_bestand "aanmelden zonder https:// wordt een merk" "$H" 'href="AANMELDEN_ONLEESBAAR_NOG_KIEZEN"'
in_bestand "een les op volgt: datum volgt" "$H" "datum volgt"
in_bestand "de knop op een les zonder datum gaat meteen naar de maillijst, met het vak in het onderwerp" "$H" 'href="mailto:proef@example.org?subject=Hou%20me%3A%20Volgt%20(hertentamen)">Houd me op de hoogte'
in_bestand "onder Aanmelden staat hoe je betaalt" "$H" '<p class="cc-les-betalen">'
in_bestand "de betaalzin komt uit template-params" "$H" "Zodra de les doorgaat, krijg je een Tikkie."
PROEFDAG="$(python3 -c 'import datetime as d; n=["maandag","dinsdag","woensdag","donderdag","vrijdag","zaterdag","zondag"]; print(n[d.date(2099,12,10).weekday()])')"
in_bestand "proeftentamen: een regel als de datum er staat" "$H" "krijg je uiterlijk $PROEFDAG 10 december 2099"
# Op de kaart zomer zelf, niet geteld over de bladzij: sinds ronde 4 hebben ook
# laat en leskapot een proeftentamen.
getoetst=$((getoetst + 1))
if python3 - "$H" > "$M/uit" 2>&1 <<'PY'
import re, sys
s = open(sys.argv[1], encoding="utf-8").read()
assert "krijg je uiterlijk" not in re.search(r'id="zomer">(.*?)</article>', s, re.S).group(1)
PY
then echo "  ok    en geen regel waar hij ontbreekt (niet bij zomer)"
else echo "  ZAKT  proeftentamen-regel staat op zomer"; sed 's/^/          /' "$M/uit"; gezakt=$((gezakt + 1)); fi
K="$P/_site/agenda/kaal.html"
in_bestand "zonder template-params: de maillijst wordt een merk" "$K" 'href="MAILLIJST_NOG_KIEZEN"'
in_bestand "zonder template-params: de betaalzin wordt een merk" "$K" "BETAALROUTE_NOG_KIEZEN"
niet_in_bestand "een les op volgt toont een open prijs niet" "$H" "PRIJS_VERBORGEN_NOG_KIEZEN"
in_bestand "een les op volgt toont een gekozen prijs wel" "$H" "€&nbsp;40"
niet_in_bestand "een les die voorbij is, valt weg" "$H" "example.org/voorbij"
in_bestand "de JSON-LD is gewone JSON" "$H" '{"@context":"https://schema.org","@type":"Event"'
niet_in_bestand "en niet &quot;-geëscapet" "$H" '&quot;@context'
in_bestand "een & in de vaknaam komt als &amp; op de kaart" "$H" "Winter &amp; co"
# -- de cursus (ronde 2). De weekdagen weer uitgerekend, niet overgetikt.
dag() { python3 -c 'import datetime as d,sys; n=["maandag","dinsdag","woensdag","donderdag","vrijdag","zaterdag","zondag"]; j,m,t=map(int,sys.argv[1].split("-")); print(n[d.date(j,m,t).weekday()])' "$1"; }
in_bestand "cursus: lessen over de stof geteld, uren opgeteld (3+2+4)" "$H" \
  "Twee lessen over de stof, en als laatste de tentamenles met het proeftentamen. In totaal 9 uur."
in_bestand "cursus: van de eerste tot de laatste les, jaartal één keer" "$H" \
  "$(dag 2099-10-04) 4 oktober tot en met $(dag 2099-10-11) 11 oktober 2099"
in_bestand "cursus: *t* wordt cursief in het rooster, en *t*-toetsen breekt niet" "$H" 'het toetsingsschema, <span class="cc-heel"><em>t</em>-toetsen</span>'
in_bestand "cursus: sluitdatum met weekdag en uur" "$H" "tot $(dag 2099-09-28) 28 september 2099, 12:00"
in_bestand "cursus: 'voor' achter de opleiding" "$H" "Proef, tweedejaars en premaster · hertentamen"
in_bestand "cursus: de betaalzin voor een cursus komt uit template-params" "$H" "Gaat de cursus proef niet door, dan geld terug."
in_bestand "cursus: wijst naar de losse tentamenles, met diens prijs" "$H" 'ook <a href="#herfst-los">los boeken</a>, voor €&nbsp;35.'
in_bestand "cursus: en naar het oefenboek" "$H" 'href="../oefenboeken/ozp2/index.html">oefenboek Herfst</a>'
in_bestand "losse tentamenles: datum en tijden uit de cursus" "$H" \
  "$(dag 2099-10-11) 11 oktober 2099, <span class=\"cc-les-tijd\">14:00–18:00</span>"
in_bestand "losse tentamenles: zegt bovenaan dat hij de laatste les van de cursus is" "$H" 'Alleen de laatste les van de <a href="#herfst">cursus Herfst</a>: de tentamenles'
in_bestand "cursus: de dagen en dagdelen uit het rooster" "$H" \
  "$(dag 2099-10-04)avond, $(dag 2099-10-06)avond en $(dag 2099-10-11)middag"
# Op een eigen regel "Doorgaan of niet" (ronde 3; de testlezer las "...deelnemers; of de
# les doorgaat, hoor je..." twee keer). Quarto zet dt en dd elk op eigen regels, dus
# hier de tekst zonder de opmaak ertussen.
in_bestand "doorgaan_bekend: een eigen regel Doorgaan of niet" "$H" "Doorgaan of niet"
in_bestand "doorgaan_bekend: de dag waarop je hoort of hij doorgaat" "$H" \
  "hoor je uiterlijk $(dag 2099-09-29) 29 september 2099"
niet_in_bestand "doorgaan_bekend: niet meer achter de puntkomma bij Groep" "$H" "; of de cursus doorgaat"
# Per kaart en niet geteld over de bladzij: sinds ronde 4 hebben ook winter en laat
# een doorgaan_bekend.
getoetst=$((getoetst + 1))
if python3 - "$H" > "$M/uit" 2>&1 <<'PY'
import re, sys
s = open(sys.argv[1], encoding="utf-8").read()
for anker in ("zomer", "geentot", "lesdicht"):
    assert "hoor je uiterlijk" not in re.search(r'id="%s">(.*?)</article>' % anker, s, re.S).group(1), anker
PY
then echo "  ok    doorgaan_bekend: en geen regel waar hij ontbreekt (zomer, geentot, lesdicht)"
else echo "  ZAKT  'hoor je uiterlijk' staat op een kaart zonder doorgaan_bekend"; sed 's/^/          /' "$M/uit"; gezakt=$((gezakt + 1)); fi
getoetst=$((getoetst + 1))
if [ "$(command grep -c 'DATUMS_PROEF_NOG_KIEZEN' "$H")" = 2 ]; then echo "  ok    bevestigd: het merk op de cursus én op de losse les die ervan erft (2 regels)"
else echo "  ZAKT  bevestigd-merk staat er $(command grep -c 'DATUMS_PROEF_NOG_KIEZEN' "$H") keer, verwacht 2"; gezakt=$((gezakt + 1)); fi
in_bestand "aanmelden_tot voorbij: gesloten" "$H" "Aanmelden voor deze cursus is gesloten."
niet_in_bestand "aanmelden_tot voorbij: geen knop" "$H" 'href="https://example.org/dicht"'
in_bestand "onleesbare lesdatum in een cursus wordt een merk" "$H" "DATUM_ONLEESBAAR_NOG_KIEZEN"
in_bestand "onleesbare sluitdatum wordt een merk" "$H" "AANMELDEN_TOT_ONLEESBAAR_NOG_KIEZEN"
niet_in_bestand "een cursus die voorbij is, valt weg" "$H" "Voorbij-cursus"
in_bestand "zonder template-params: de cursus-betaalzin wordt een merk" "$K" "BETAALROUTE_CURSUS_NOG_KIEZEN"
in_bestand "meer dan één vak: een regel 'Ga naar' bovenaan, per vak de eerste kaart" "$H" \
  'Ga naar: <a href="#winter">Winter &amp; co</a> (Proef) · <a href="#zomer">Zomer</a> (Proef)'
getoetst=$((getoetst + 1))
if python3 - "$H" > "$M/uit" 2>&1 <<'PY'
import re, sys
s = open(sys.argv[1], encoding="utf-8").read()
kaart = re.search(r'<article class="cc-les cc-cursus" id="herfst">(.*?)</article>', s, re.S).group(1)
knop, rooster = kaart.find("Aanmelden voor de cursus"), kaart.find('<ol class="cc-rooster">')
assert 0 <= knop < rooster, (knop, rooster)
print("knop op %d, rooster op %d" % (knop, rooster))
PY
then echo "  ok    cursus: de knop staat vóór het rooster ($(cat "$M/uit"))"
else echo "  ZAKT  cursus: de knop staat niet vóór het rooster"; sed 's/^/          /' "$M/uit"; gezakt=$((gezakt + 1)); fi
getoetst=$((getoetst + 1))
if python3 - "$H" > "$M/uit" 2>&1 <<'PY'
import json, re, sys
s = open(sys.argv[1], encoding="utf-8").read()
blokken = re.findall(r'<script type="application/ld\+json">(.*?)</script>', s, re.S)
d = {b["url"].split("#")[1]: b for b in (json.loads(x) for x in blokken)}
# winter, zomer, herfst (cursus), herfst-los, dicht, en de losse lessen van ronde 4
# (lesdicht, laat, leskapot); niet kapot (onleesbare datum), niet de voorbije
assert sorted(d) == ["dg-cursus-nee", "dg-cursus-nee-los", "dg-cursus-verlopen", "dg-ja", "dg-ja-zonder-dag", "dg-kapot", "dg-nee", "dg-verlopen",
                     "dicht", "dichtlaat", "geentot", "herfst", "herfst-los", "laat", "lesdicht", "leskapot", "vroeg", "winter", "zomer"], sorted(d)
# doorgaat (ronde 5): nee is EventCancelled, en verder verandert er niets (Google:
# "keep all values as the same as they were before the cancelation"); ja en nog
# niet besloten blijven EventScheduled.
GEPLAND, AFGELAST = "https://schema.org/EventScheduled", "https://schema.org/EventCancelled"
for a in ("dg-nee", "dg-cursus-nee"):
    assert d[a]["eventStatus"] == AFGELAST, (a, d[a]["eventStatus"])
for a in ("winter", "herfst", "dg-ja", "dg-verlopen", "dg-cursus-verlopen"):
    assert d[a]["eventStatus"] == GEPLAND, (a, d[a]["eventStatus"])
nee, ja = dict(d["dg-nee"]), dict(d["dg-ja"])
for x in (nee, ja):
    x.pop("eventStatus"); x["url"] = x["url"].split("#")[0]; x["offers"] = dict(x["offers"], url=""); x["location"] = {}
assert nee == ja, "nee verschilt van ja in meer dan eventStatus, url en aanmeldadres"
assert d["dg-nee"]["offers"]["validThrough"] == "2099-08-15T23:59:00+02:00", d["dg-nee"]["offers"]
# aanmelden_tot bij een losse les (ronde 4): validThrough als hij leesbaar is, anders niet
assert d["winter"]["offers"]["validThrough"] == "2099-12-12T23:59:00+01:00", d["winter"]["offers"]
assert d["laat"]["offers"]["validThrough"] == "2099-05-14T20:00:00+02:00", d["laat"]["offers"]
assert "validThrough" not in d["zomer"]["offers"], d["zomer"]["offers"]
assert "validThrough" not in d["leskapot"]["offers"], d["leskapot"]["offers"]
assert "validThrough" not in d["geentot"]["offers"], d["geentot"]["offers"]
assert d["winter"]["offers"]["price"] == "35" and d["winter"]["offers"]["url"] == "https://example.org/a?b=1&c=2", d["winter"]["offers"]
assert "online les van vier uur" in d["winter"]["description"], d["winter"]["description"]
assert d["zomer"]["startDate"].endswith("+02:00"), d["zomer"]["startDate"]
assert "online les van drie uur" in d["zomer"]["description"], d["zomer"]["description"]
c = d["herfst"]
assert c["@type"] == "Event" and len(c["subEvent"]) == 3, c
assert c["startDate"] == "2099-10-04T19:00:00+02:00" and c["endDate"] == "2099-10-11T18:00:00+02:00", (c["startDate"], c["endDate"])
assert c["offers"]["validThrough"] == "2099-09-28T12:00:00+02:00", c["offers"]
assert c["subEvent"][0]["name"] == "Les 1: het toetsingsschema, t-toetsen", c["subEvent"][0]["name"]
assert c["subEvent"][2]["name"].startswith("Tentamenles: "), c["subEvent"][2]["name"]
assert d["herfst-los"]["startDate"] == "2099-10-11T14:00:00+02:00", d["herfst-los"]["startDate"]
print("%d blokken; winter 35 en vier uur, zomer +02:00 en drie uur, cursus 3 subEvents van 4 tot 11 oktober, los op 11 oktober; validThrough bij winter en laat, niet bij zomer, leskapot en geentot" % len(d))
PY
then echo "  ok    de JSON-LD leest terug als JSON ($(cat "$M/uit"))"
else echo "  ZAKT  de JSON-LD leest niet terug"; sed 's/^/          /' "$M/uit"; gezakt=$((gezakt + 1)); fi

# -- in voorbereiding en de knoppen (ronde 3, 7-12-2026)
in_bestand "in voorbereiding: een kaart met eigen klasse en anker" "$H" '<article class="cc-les cc-les-voorbereiding" id="lente">'
in_bestand "in voorbereiding: het etiket zegt het" "$H" 'Lente &amp; zo <span class="cc-les-vorm">in voorbereiding</span>'
in_bestand "in voorbereiding: weekdag van het tentamen uitgerekend" "$H" "Proef · hertentamen $(dag 2099-03-19) 19 maart 2099"
in_bestand "in voorbereiding: de zin uit wat" "$H" "Een cursus is in voorbereiding."
in_bestand "in voorbereiding: knop met vak in het onderwerp, & veilig gecodeerd" "$H" \
  'href="mailto:proef@example.org?subject=Hou%20me%3A%20Lente%20%26%20zo%20(hertentamen)">Houd me op de hoogte'
in_bestand "Ga naar: ook naar een vak in voorbereiding" "$H" '<a href="#lente">Lente &amp; zo</a> (Proef)'
niet_in_bestand "in voorbereiding: na het tentamen valt hij weg" "$H" 'id="voorbij-voorbereiding"'
getoetst=$((getoetst + 1))
if python3 - "$H" "$P/_site/agenda/kaal.html" > "$M/uit" 2>&1 <<'PY'
import re, sys
s = open(sys.argv[1], encoding="utf-8").read()
k = open(sys.argv[2], encoding="utf-8").read()
kaart = re.search(r'<article class="cc-les cc-les-voorbereiding" id="lente">(.*?)</article>', s, re.S).group(1)
for niet in ("€", "Aanmelden", "Prijs", "Groep", "ld+json"):
    assert niet not in kaart, "in voorbereiding toont %r" % niet
# De regel wat de mailknop doet: boven elke mailknop op een kaart (volgt, volgt-met-prijs,
# lente), en niet als de maillijst geen mailto: is (kaal: het merk).
regel = "De knop opent een mail aan proef@example.org, met het vak al ingevuld. Versturen is genoeg."
n, knoppen = s.count(regel), s.count(">Houd me op de hoogte</a>")
assert n == knoppen == 3, (n, knoppen)
assert k.count(regel) == 0, k.count(regel)
for anker in ("volgt", "lente"):
    c = re.search(r'id="%s">(.*?)</article>' % anker, s, re.S).group(1)
    assert 0 <= c.find(regel) < c.find("Houd me op de hoogte</a>"), anker
# De betaalzin staat BOVEN de knop, bij een les en bij een cursus.
w = re.search(r'id="winter">(.*?)</article>', s, re.S).group(1)
assert 0 <= w.find("cc-les-betalen") < w.find(">Aanmelden</a>"), "les"
h = re.search(r'id="herfst">(.*?)</article>', s, re.S).group(1)
assert 0 <= h.find("cc-les-betalen") < h.find(">Aanmelden voor de cursus</a>"), "cursus"
print("lente zonder prijs/knop Aanmelden/JSON-LD; mailregel 3 van 3 knoppen, 0 op kaal; betaalzin boven de knop bij les en cursus")
PY
then echo "  ok    in voorbereiding en de knoppen ($(cat "$M/uit"))"
else echo "  ZAKT  in voorbereiding en de knoppen"; sed 's/^/          /' "$M/uit"; gezakt=$((gezakt + 1)); fi

# -- aanmelden_tot bij een losse les (ronde 4, 7-12-2026). Per kaart, met de
# regelovergangen die Quarto tussen de tags zet eruit.
kaart() {  # $1 = anker; schrijft de kaart naar $M/kaart_$1 en geeft dat pad
  python3 - "$H" "$1" > "$M/kaart_$1" <<'PY'
import re, sys
s = open(sys.argv[1], encoding="utf-8").read()
m = re.search(r'id="%s">(.*?)</article>' % re.escape(sys.argv[2]), s, re.S)
print(m.group(1).replace("\n", "") if m else "")
PY
  echo "$M/kaart_$1"
}
KW="$(kaart winter)"; KZ="$(kaart zomer)"; KD="$(kaart lesdicht)"; KL="$(kaart laat)"; KK="$(kaart leskapot)"; KG="$(kaart geentot)"
in_bestand "losse les, aanmelden_tot 23:59: 'kan tot en met <dag>', zonder uur" "$KW" \
  "<dt>Aanmelden</dt><dd>kan tot en met $(dag 2099-12-12) 12 december 2099</dd>"
in_bestand "losse les, aanmelden_tot: de knop blijft zolang het open is" "$KW" '>Aanmelden</a>'
in_bestand "losse les, laat_aangemeld meteen: wie laat komt, krijgt het proeftentamen meteen" "$KW" \
  "<dd>krijg je uiterlijk $(dag 2099-12-10) 10 december 2099; meld je je later aan, dan krijg je het meteen</dd>"
in_bestand "losse les, laat_aangemeld meteen: en hoort meteen of hij doorgaat" "$KW" \
  "<dd>hoor je uiterlijk $(dag 2099-12-10) 10 december 2099; meld je je later aan, dan hoor je het meteen</dd>"
in_bestand "losse les, aanmelden_tot met een ander uur: dag en uur" "$KL" \
  "<dt>Aanmelden</dt><dd>kan tot $(dag 2099-05-14) 14 mei 2099, 20:00</dd>"
in_bestand "losse les, sluitdag na proeftentamen zonder laat_aangemeld: het merk" "$KL" \
  "<dd>krijg je uiterlijk $(dag 2099-05-12) 12 mei 2099; LAAT_AANGEMELD_NOG_KIEZEN</dd>"
in_bestand "losse les, sluitdag na doorgaan_bekend zonder laat_aangemeld: het merk" "$KL" \
  "<dd>hoor je uiterlijk $(dag 2099-05-12) 12 mei 2099; LAAT_AANGEMELD_NOG_KIEZEN</dd>"
niet_in_bestand "losse les, met laat_aangemeld: geen merk" "$KW" "_NOG_KIEZEN"
# Op een kaart die nog OPEN is: is ze dicht, dan valt de staart toch al weg, en dan
# toetst dit niets (gemerkt aan mutatie 21, die er zo doorheen glipte).
KV="$(kaart vroeg)"
in_bestand "losse les, laat_aangemeld maar het aanmelden sluit eerder: knop staat er" "$KV" '>Aanmelden</a>'
in_bestand "losse les, laat_aangemeld maar het aanmelden sluit eerder: geen staart" "$KV" \
  "<dd>krijg je uiterlijk $(dag 2099-06-18) 18 juni 2099</dd>"
# Dicht, terwijl de sluitdag wél na proeftentamen en doorgaan lag: geen uitnodiging
# om je later aan te melden boven "is gesloten" (neerlandicus, ronde 4).
KDL="$(kaart dichtlaat)"
in_bestand "losse les dicht: de zin in plaats van de knop" "$KDL" "Aanmelden voor deze les is gesloten."
in_bestand "losse les dicht: proeftentamen zonder staart" "$KDL" "<dd>krijg je uiterlijk $(dag 1999-12-30) 30 december 1999</dd>"
# Sinds ronde 5 krijgt doorgaan hier het merk in plaats van de staart: de dag ligt
# voorbij en doorgaat staat er niet. Dicht en nog niet besloten kan niet anders
# (dicht = de sluitdag is voorbij, en die lag na de doorgaan-dag).
in_bestand "losse les dicht: doorgaan zonder staart (wel het merk: de dag is voorbij)" "$KDL" "<dd>hoor je uiterlijk $(dag 1999-12-30) 30 december 1999; DOORGAAT_NOG_KIEZEN</dd>"
niet_in_bestand "losse les dicht: nergens 'meld je je later aan'" "$KDL" "meld je je later aan"
in_bestand "losse les zonder aanmelden_tot: de knop staat er" "$KZ" '>Aanmelden</a>'
niet_in_bestand "losse les zonder aanmelden_tot: geen regel Aanmelden" "$KZ" "<dt>Aanmelden</dt>"
in_bestand "losse les met proeftentamen, zonder aanmelden_tot: de regel zoals vóór ronde 4" "$KG" \
  "<dd>krijg je uiterlijk $(dag 2099-05-27) 27 mei 2099</dd>"
niet_in_bestand "losse les met proeftentamen, zonder aanmelden_tot: geen regel Aanmelden" "$KG" "<dt>Aanmelden</dt>"
niet_in_bestand "losse les met proeftentamen, zonder aanmelden_tot: geen merk" "$KG" "_NOG_KIEZEN"
in_bestand "losse les, aanmelden_tot voorbij: 'gesloten' bij Aanmelden" "$KD" "<dt>Aanmelden</dt><dd>gesloten</dd>"
in_bestand "losse les, aanmelden_tot voorbij: de zin in plaats van de knop" "$KD" \
  '<p class="cc-les-knop cc-les-dicht">Aanmelden voor deze les is gesloten.</p>'
niet_in_bestand "losse les, aanmelden_tot voorbij: geen knop" "$KD" 'href="https://example.org/lesdicht"'
niet_in_bestand "losse les, aanmelden_tot voorbij: geen betaalzin" "$KD" "cc-les-betalen"
in_bestand "losse les, onleesbare sluitdatum: het merk" "$KK" "AANMELDEN_TOT_ONLEESBAAR_NOG_KIEZEN"
in_bestand "losse les, onleesbare laat_aangemeld: het merk" "$KK" "LAAT_AANGEMELD_ONLEESBAAR_NOG_KIEZEN"
in_bestand "cursus, aanmelden_tot: dezelfde regel als een losse les" "$H" "kan tot $(dag 2099-09-28) 28 september 2099, 12:00"

# -- doorgaat (ronde 5, 7-12-2026). Hier met de echte dag van de bouw: de
# doorgaan-dag 4 januari 2000 ligt dus altijd voorbij. Per kaart, zoals hierboven.
KDV="$(kaart dg-verlopen)"; KDJ="$(kaart dg-ja)"; KDN="$(kaart dg-nee)"; KDZ="$(kaart dg-ja-zonder-dag)"
KDK="$(kaart dg-kapot)"; KCN="$(kaart dg-cursus-nee)"; KCV="$(kaart dg-cursus-verlopen)"
in_bestand "doorgaan voorbij, doorgaat leeg: het merk in plaats van de staart" "$KDV" \
  "<dt>Doorgaan of niet</dt><dd>hoor je uiterlijk $(dag 2000-01-04) 4 januari 2000; DOORGAAT_NOG_KIEZEN</dd>"
in_bestand "doorgaan voorbij: de regel Proeftentamen blijft zoals in ronde 4" "$KDV" \
  "<dd>krijg je uiterlijk $(dag 2099-08-12) 12 augustus 2099; meld je je later aan, dan krijg je het meteen</dd>"
in_bestand "doorgaat ja: de uitkomst" "$KDJ" "<dt>Doorgaan</dt><dd>ja, de les gaat door</dd>"
niet_in_bestand "doorgaat ja: geen 'hoor je uiterlijk' meer" "$KDJ" "hoor je uiterlijk"
niet_in_bestand "doorgaat ja: geen merk" "$KDJ" "_NOG_KIEZEN"
in_bestand "doorgaat ja: de knop blijft" "$KDJ" 'href="https://example.org/dg-ja">Aanmelden</a>'
in_bestand "doorgaat ja: de betaalzin blijft" "$KDJ" '<p class="cc-les-betalen">'
in_bestand "doorgaat ja: aanmelden kan tot de sluitdag" "$KDJ" "<dt>Aanmelden</dt><dd>kan tot en met $(dag 2099-08-15) 15 augustus 2099</dd>"
in_bestand "doorgaat ja: wie laat komt, houdt de zin van ronde 4 bij Proeftentamen" "$KDJ" \
  "<dd>krijg je uiterlijk $(dag 2099-08-12) 12 augustus 2099; meld je je later aan, dan krijg je het meteen</dd>"
in_bestand "doorgaat Nee (hoofdletter): de uitkomst en het geld terug, vet bovenaan" "$KDN" \
  '<p class="cc-les-wat cc-les-dicht">Deze les gaat niet door. Heb je betaald, dan krijg je je geld terug.</p>'
getoetst=$((getoetst + 1))
if python3 - "$KDN" > "$M/uit" 2>&1 <<'PY'
s = open(__import__("sys").argv[1], encoding="utf-8").read()
assert 0 <= s.find("Deze les gaat niet door.") < s.find("<dt>Les</dt>"), "de uitkomst staat niet boven de datum"
PY
then echo "  ok    doorgaat nee: de uitkomst staat boven de datum"
else echo "  ZAKT  doorgaat nee: de uitkomst staat niet boven de datum"; sed 's/^/          /' "$M/uit"; gezakt=$((gezakt + 1)); fi
niet_in_bestand "doorgaat nee: geen regel Doorgaan meer (die staat bovenaan)" "$KDN" "<dt>Doorgaan"
niet_in_bestand "doorgaat nee: geen prijs" "$KDN" "<dt>Prijs</dt>"
niet_in_bestand "doorgaat nee: geen regel Groep" "$KDN" "<dt>Groep</dt>"
niet_in_bestand "doorgaat ja: geen regel Groep" "$KDJ" "<dt>Groep</dt>"
in_bestand "doorgaat ja: de prijs blijft" "$KDJ" "<dt>Prijs</dt>"
in_bestand "nog niet besloten: de regel Groep blijft" "$KDV" "<dt>Groep</dt>"
niet_in_bestand "doorgaat nee: geen knop" "$KDN" 'href="https://example.org/dg-nee"'
niet_in_bestand "doorgaat nee: geen knop (ook niet onder een ander adres)" "$KDN" ">Aanmelden</a>"
niet_in_bestand "doorgaat nee: geen betaalzin" "$KDN" "cc-les-betalen"
niet_in_bestand "doorgaat nee: geen regel Aanmelden" "$KDN" "<dt>Aanmelden</dt>"
niet_in_bestand "doorgaat nee: geen 'is gesloten'" "$KDN" "is gesloten"
niet_in_bestand "doorgaat nee: geen regel Proeftentamen" "$KDN" "<dt>Proeftentamen</dt>"
niet_in_bestand "doorgaat nee: geen merk" "$KDN" "_NOG_KIEZEN"
in_bestand "doorgaat nee: datum en tijd van de les blijven" "$KDN" "$(dag 2099-08-16) 16 augustus 2099, <span class=\"cc-les-tijd\">14:00–18:00</span>"
in_bestand "doorgaat ja zonder doorgaan_bekend: toch de uitkomst" "$KDZ" "<dt>Doorgaan</dt><dd>ja, de les gaat door</dd>"
in_bestand "doorgaat true (geen ja of nee): het merk" "$KDK" "<dt>Doorgaan</dt><dd>DOORGAAT_ONLEESBAAR_NOG_KIEZEN</dd>"
in_bestand "cursus, doorgaat nee: de uitkomst, vet bovenaan" "$KCN" \
  '<p class="cc-les-wat cc-les-dicht">Deze cursus gaat niet door. Heb je betaald, dan krijg je je geld terug.</p>'
niet_in_bestand "cursus, doorgaat nee: geen prijs" "$KCN" "<dt>Prijs</dt>"
niet_in_bestand "cursus, doorgaat nee: biedt zijn tentamenles niet los aan" "$KCN" "los boeken"
KCL="$(kaart dg-cursus-nee-los)"
in_bestand "losse tentamenles, doorgaat nee: de uitkomst bovenaan" "$KCL" "Deze les gaat niet door. Heb je betaald, dan krijg je je geld terug."
niet_in_bestand "losse tentamenles, doorgaat nee: niet 'los te boeken' eronder" "$KCL" "los te boeken"
in_bestand "losse tentamenles zonder doorgaat: 'los te boeken' blijft" "$H" 'Alleen de laatste les van de <a href="#herfst">cursus Herfst</a>: de tentamenles met het proeftentamen, los te boeken.'
niet_in_bestand "cursus, doorgaat nee: geen knop" "$KCN" "Aanmelden voor de cursus"
niet_in_bestand "cursus, doorgaat nee: geen regel Aanmelden" "$KCN" "<dt>Aanmelden</dt>"
niet_in_bestand "cursus, doorgaat nee: geen betaalzin" "$KCN" "cc-les-betalen"
in_bestand "cursus, doorgaat nee: het rooster blijft" "$KCN" '<ol class="cc-rooster">'
in_bestand "cursus, doorgaan voorbij en doorgaat leeg: het merk" "$KCV" \
  "<dd>hoor je uiterlijk $(dag 2000-01-04) 4 januari 2000; DOORGAAT_NOG_KIEZEN</dd>"
niet_in_bestand "zonder AGENDA_BOUWDAG: geen bouwdag-merk" "$H" "BOUWDAG_"

# ============================================================
echo "== G. de dag van de bouw nagebootst (AGENDA_BOUWDAG), de TS-les van 13-12-2026"
# De les zoals hij op 7-12-2026 in lessen.yml staat, drie keer: nog niet besloten,
# ja en nee. Hier met de echte datums, en dan gebouwd alsof het woensdag 9,
# donderdag 10 en vrijdag 11 december is: vóór, óp en na de doorgaan-dag.
G="$M/dag"
mkdir -p "$G/agenda"
cp "$SJABLOON" "$G/agenda/agenda.ejs"
cp "$P/_quarto.yml" "$P/index.qmd" "$G/"
# Met de echte betaalzin uit agenda/index.qmd: op een ja-kaart valt zijn staart
# "gaat de les niet door, dan krijg je je geld terug" weg, en dat moet hier op de
# zin zelf geproefd worden. Verandert die zin, dan zegt deze toets het.
python3 - "$REPO/agenda/index.qmd" "$P/agenda/index.qmd" "$G/agenda/index.qmd" <<'PY'
import re, sys
echt = re.search(r'^betalen: &betalen "(.*)"$', open(sys.argv[1], encoding="utf-8").read(), re.M).group(1)
s = open(sys.argv[2], encoding="utf-8").read()
s = re.sub(r'^betalen: &betalen ".*"$', lambda m: 'betalen: &betalen "%s"' % echt, s, count=1, flags=re.M)
open(sys.argv[3], "w", encoding="utf-8").write(s)
PY
ts_blok() {  # $1 = anker, $2 = extra regel(s) of leeg
  cat <<YML
- anker: "$1"
  vak: "Toetsende Statistiek"
  opleiding: "Psychologie, Universiteit Leiden"
  soort: "tentamen"
  tentamen: "2026-12-16"
  lesdatum: "2026-12-13"
  begin: "14:00"
  eind: "18:00"
  prijs: "35"
  minimum: "7"
  aanmelden: "https://example.org/$1"
  proeftentamen: "2026-12-10"
  doorgaan_bekend: "2026-12-10"
$2  laat_aangemeld: "meteen"
  aanmelden_tot: "2026-12-12 23:59"
YML
}
{ ts_blok ts-open ""; ts_blok ts-ja $'  doorgaat: ja\n'; ts_blok ts-nee $'  doorgaat: nee\n'; } > "$G/agenda/lessen.yml"
bouw_op() {  # $1 = AGENDA_BOUWDAG, $2 = uitvoermap (naast de projectmap)
  ( cd "$G" && AGENDA_BOUWDAG="$1" quarto render --output-dir "$2" ) > "$M/bouw_$1.log" 2>&1
}
for d in 2026-12-09 2026-12-10 2026-12-11; do
  getoetst=$((getoetst + 1))
  if bouw_op "$d" "_site_$d" && [ -f "$G/_site_$d/agenda/index.html" ]; then echo "  ok    gebouwd alsof het $d is"
  else echo "  ZAKT  bouw op $d"; tail -8 "$M/bouw_$d.log" | sed 's/^/          /'; gezakt=$((gezakt + 1)); fi
done
kaart_op() {  # $1 = bouwdag, $2 = anker
  python3 - "$G/_site_$1/agenda/index.html" "$2" > "$M/k_$1_$2" <<'PY'
import re, sys
s = open(sys.argv[1], encoding="utf-8").read() if __import__("os").path.exists(sys.argv[1]) else ""
m = re.search(r'id="%s">(.*?)</article>' % re.escape(sys.argv[2]), s, re.S)
print(m.group(1).replace("\n", "") if m else "")
PY
  echo "$M/k_$1_$2"
}
WAAR="hoor je uiterlijk donderdag 10 december 2026; meld je je later aan, dan hoor je het meteen"
for d in 2026-12-09 2026-12-10; do
  in_bestand "$d, nog niet besloten: de zin van ronde 4" "$(kaart_op $d ts-open)" "<dt>Doorgaan of niet</dt><dd>$WAAR</dd>"
  niet_in_bestand "$d: nergens DOORGAAT_NOG_KIEZEN (de wachter bijt niet vóór of óp de dag)" "$G/_site_$d/agenda/index.html" "DOORGAAT_NOG_KIEZEN"
done
in_bestand "2026-12-09: bovenaan staat voor welke dag er gebouwd is" "$G/_site_2026-12-09/agenda/index.html" \
  "BOUWDAG_NAGEBOOTST_NOG_KIEZEN: deze bladzij is gebouwd alsof het woensdag 9 december 2026 is (AGENDA_BOUWDAG)."
KO="$(kaart_op 2026-12-11 ts-open)"; KJ="$(kaart_op 2026-12-11 ts-ja)"; KN="$(kaart_op 2026-12-11 ts-nee)"
in_bestand "2026-12-11, nog niet besloten: het merk" "$KO" \
  "<dt>Doorgaan of niet</dt><dd>hoor je uiterlijk donderdag 10 december 2026; DOORGAAT_NOG_KIEZEN</dd>"
in_bestand "2026-12-11, ja: de uitkomst" "$KJ" "<dt>Doorgaan</dt><dd>ja, de les gaat door</dd>"
in_bestand "2026-12-11, ja: aanmelden kan nog, tot en met zaterdag" "$KJ" "<dt>Aanmelden</dt><dd>kan tot en met zaterdag 12 december 2026</dd>"
in_bestand "2026-12-11, ja: de knop" "$KJ" 'href="https://example.org/ts-ja">Aanmelden</a>'
in_bestand "2026-12-11, ja: de betaalzin zonder 'gaat de les niet door'" "$KJ" \
  '<p class="cc-les-betalen">Je meldt je aan door te betalen via de knop Aanmelden, met iDEAL.</p>'
in_bestand "2026-12-11, nog niet besloten: de betaalzin heel" "$KO" \
  '<p class="cc-les-betalen">Je meldt je aan door te betalen via de knop Aanmelden, met iDEAL; gaat de les niet door, dan krijg je je geld terug.</p>'
in_bestand "2026-12-11, nee: de uitkomst" "$KN" "Deze les gaat niet door. Heb je betaald, dan krijg je je geld terug."
niet_in_bestand "2026-12-11, nee: geen knop" "$KN" 'href="https://example.org/ts-nee"'
# De wachter zelf, op elke nagebootste bouw. Op de echte site komt zo'n bouw nooit:
# het bouwdag-merk houdt hem tegen. Wat telt is welk merk hij noemt.
for d in 2026-12-09 2026-12-10 2026-12-11; do
  zaak "$d: --echt zakt (het bouwdag-merk)" 1 wacht --echt --site "$G/_site_$d"
  in_uitvoer "$d: en noemt BOUWDAG_NAGEBOOTST_NOG_KIEZEN" "BOUWDAG_NAGEBOOTST_NOG_KIEZEN"
  getoetst=$((getoetst + 1))
  if [ "$d" = 2026-12-11 ]; then
    if command grep -qF "DOORGAAT_NOG_KIEZEN" "$M/uit"; then echo "  ok    $d: de wachter noemt DOORGAAT_NOG_KIEZEN"
    else echo "  ZAKT  $d: DOORGAAT_NOG_KIEZEN ontbreekt in de uitvoer van de wachter"; gezakt=$((gezakt + 1)); fi
  else
    if command grep -qF "DOORGAAT_NOG_KIEZEN" "$M/uit"; then echo "  ZAKT  $d: de wachter noemt DOORGAAT_NOG_KIEZEN al"; gezakt=$((gezakt + 1))
    else echo "  ok    $d: de wachter noemt DOORGAAT_NOG_KIEZEN niet"; fi
  fi
done
zaak "2026-12-11 als proefdruk: afloop 0" 0 wacht --spook --site "$G/_site_2026-12-11"
in_uitvoer "en hij zegt wat er met DOORGAAT_NOG_KIEZEN moet" "doorgaat: ja of doorgaat: nee"
getoetst=$((getoetst + 1))
if python3 - "$G/_site_2026-12-11/agenda/index.html" > "$M/uit" 2>&1 <<'PY'
import json, re, sys
s = open(sys.argv[1], encoding="utf-8").read()
d = {b["url"].split("#")[1]: b for b in (json.loads(x) for x in re.findall(r'<script type="application/ld\+json">(.*?)</script>', s, re.S))}
assert d["ts-nee"]["eventStatus"] == "https://schema.org/EventCancelled", d["ts-nee"]["eventStatus"]
assert d["ts-ja"]["eventStatus"] == d["ts-open"]["eventStatus"] == "https://schema.org/EventScheduled"
assert d["ts-nee"]["startDate"] == "2026-12-13T14:00:00+01:00", d["ts-nee"]["startDate"]
print("ts-nee EventCancelled, startDate 2026-12-13T14:00:00+01:00; ts-ja en ts-open EventScheduled")
PY
then echo "  ok    2026-12-11: de JSON-LD ($(cat "$M/uit"))"
else echo "  ZAKT  2026-12-11: de JSON-LD"; sed 's/^/          /' "$M/uit"; gezakt=$((gezakt + 1)); fi
getoetst=$((getoetst + 1))
if bouw_op "zaterdag" "_site_onzin" && command grep -qF "BOUWDAG_ONLEESBAAR_NOG_KIEZEN: AGENDA_BOUWDAG is geen datum (zaterdag); gebouwd met de echte dag." "$G/_site_onzin/agenda/index.html"; then
  echo "  ok    AGENDA_BOUWDAG=zaterdag (geen datum): het merk BOUWDAG_ONLEESBAAR_NOG_KIEZEN, en dat de echte dag telde"
else echo "  ZAKT  AGENDA_BOUWDAG=zaterdag geeft geen merk"; gezakt=$((gezakt + 1)); fi

# ============================================================
echo "== H. de echte bouw, zonder nabootsen: zakt alleen op een verlopen doorgaan-dag"
# Vier kleine sites met elk één les en verder niets open; de doorgaan-dag ligt in
# 2099 (nog niet voorbij) of in 2000 (voorbij).
echt_site() {  # $1 = naam, $2 = doorgaan_bekend, $3 = extra regel of leeg
  local d="$M/echt_$1"
  mkdir -p "$d/agenda"
  cp "$SJABLOON" "$d/agenda/agenda.ejs"
  cp "$P/_quarto.yml" "$P/index.qmd" "$d/"
  cp "$P/agenda/index.qmd" "$d/agenda/index.qmd"
  printf -- '- anker: "les"\n  vak: "Echt"\n  opleiding: "Proef"\n  soort: "tentamen"\n  tentamen: "2099-12-16"\n  lesdatum: "2099-12-13"\n  begin: "14:00"\n  eind: "18:00"\n  prijs: "35"\n  minimum: "7"\n  aanmelden: "https://example.org/echt"\n  doorgaan_bekend: "%s"\n%s' "$2" "$3" > "$d/agenda/lessen.yml"
  ( cd "$d" && env -u AGENDA_BOUWDAG quarto render ) > "$M/bouw_echt_$1.log" 2>&1
  echo "$d/_site"
}
zaak "doorgaan-dag nog niet voorbij, doorgaat leeg: --echt 0" 0 wacht --echt --site "$(echt_site voor 2099-12-10 '')"
zaak "doorgaan-dag voorbij, doorgaat leeg: --echt 1" 1 wacht --echt --site "$(echt_site na 2000-01-04 '')"
in_uitvoer "en het enige merk is DOORGAAT_NOG_KIEZEN" "1 waarde(n) nog te kiezen"
in_uitvoer "(dat merk)" "DOORGAAT_NOG_KIEZEN"
zaak "doorgaan-dag voorbij, doorgaat: ja: --echt 0" 0 wacht --echt --site "$(echt_site ja 2000-01-04 $'  doorgaat: ja\n')"
zaak "doorgaan-dag voorbij, doorgaat: nee: --echt 0" 0 wacht --echt --site "$(echt_site nee 2000-01-04 $'  doorgaat: nee\n')"

echo "== F. de bedrading"
getoetst=$((getoetst + 1))
if python3 - > "$M/uit" 2>&1 <<'PY'
import re, sys
t = open("_quarto.yml", encoding="utf-8").read()
m = re.search(r"^  post-render:\n((?:    - .+\n)+)", t, re.M)
stappen = re.findall(r"- (\S+)", m.group(1)) if m else []
if "_tools/invulwacht.py" not in stappen:
    sys.exit("invulwacht.py staat niet in post-render: %s" % stappen)
if stappen.index("_tools/invulwacht.py") > stappen.index("_tools/sitemap_zetten.py"):
    sys.exit("invulwacht.py staat na sitemap_zetten.py: %s" % stappen)
print(stappen)
PY
then echo "  ok    _quarto.yml: invulwacht.py na elke bouw, vóór sitemap_zetten.py"
else echo "  ZAKT  bedrading"; sed 's/^/          /' "$M/uit"; gezakt=$((gezakt + 1)); fi

echo
echo "$getoetst getoetst, $gezakt gezakt"
[ "$gezakt" = 0 ]
