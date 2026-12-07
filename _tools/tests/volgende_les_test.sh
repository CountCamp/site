#!/usr/bin/env bash
# ============================================================
# volgende_les_test.sh — bijtproef voor agenda/volgende_les.ejs, de regel op de
# voorpagina die naar de eerstvolgende tentamenles wijst, en voor zijn bedrading.
#
#   bash _tools/tests/volgende_les_test.sh
#   SJABLOON=<kreupele volgende_les.ejs> bash _tools/tests/volgende_les_test.sh
#
# Spoor stoom_vindbaar, 7-12-2026. De regel komt uit agenda/lessen.yml en mag
# niet verouderen; wat deze toets eist, in een wegwerpbouw met het echte sjabloon
# (en het echte agenda/agenda.ejs ernaast, voor deel C):
#
#   A. WELKE LES. De vroegste op datum, niet de eerste in het bestand; een les
#      die voorbij is, een les op "volgt" en een blok in voorbereiding tellen
#      niet; een veld dat het sjabloon niet kent, breekt niets; aanmelden_tot in
#      het verleden haalt een les eraf, een onleesbare aanmelden_tot niet (dan
#      beslist de agenda, met een merk); een cursus telt op zijn eerste les, een
#      losse tentamenles (tentamenles_van) op de datum uit zijn cursus, en het merk
#      van bevestigd komt mee, ook geërfd. Geen les: geen regel.
#   B. DE REGEL ZELF. De dag van de week wordt uitgerekend (hier nagerekend met
#      Python, niet overgetikt), vak en datum zijn samen de link naar
#      agenda/index.html#<anker>, het vak wordt veilig gemaakt (een < wordt &lt;;
#      een kale & zegt niets, die maakt Quarto zelf al &amp;).
#   C. ZELFDE ALS DE AGENDA. Dezelfde lessen door agenda/agenda.ejs: de kaart met
#      het anker van de regel bestaat, en draagt dezelfde datum (met jaar).
#   D. DE BEDRADING. index.qmd zet de listing op agenda/lessen.yml met dit
#      sjabloon, en heeft de plek ervoor; het menu (_quarto-nl.yml) heeft
#      Tentamenlessen naar agenda/index.qmd, tussen Oefenboeken en Speeltjes, en
#      het Engelse menu niet.
#
# Afloop: 0 alles goed, 1 minstens één zaak zakt, 3 kon niet bouwen (geen quarto).
# ============================================================
set -uo pipefail
cd "$(dirname "$0")/../.."
REPO="$(pwd)"
SJABLOON="${SJABLOON:-agenda/volgende_les.ejs}"
case "$SJABLOON" in /*) ;; *) SJABLOON="$REPO/$SJABLOON" ;; esac
M="$(mktemp -d)"
trap 'rm -rf "$M"' EXIT
gezakt=0
getoetst=0

in_bestand() {  # $1 = naam, $2 = bestand, $3 = tekst die erin moet staan
  getoetst=$((getoetst + 1))
  if [ -f "$2" ] && command grep -qF -- "$3" "$2"; then echo "  ok    $1"
  else echo "  ZAKT  $1 — '$3' staat niet in ${2#$M/}"; gezakt=$((gezakt + 1)); fi
}

niet_in_bestand() {  # $1 = naam, $2 = bestand, $3 = tekst die er NIET in mag staan
  getoetst=$((getoetst + 1))
  if [ ! -f "$2" ]; then echo "  ZAKT  $1 — ${2#$M/} is niet gebouwd"; gezakt=$((gezakt + 1))
  elif command grep -qF -- "$3" "$2"; then echo "  ZAKT  $1 — '$3' staat in ${2#$M/}"; gezakt=$((gezakt + 1))
  else echo "  ok    $1"; fi
}

# "woensdag 8 juli": de dag van de week uit Python, los van het sjabloon. Met een
# tweede argument "nbsp" zoals op de regel: "woensdag&nbsp;8&nbsp;juli" (de datum
# breekt niet).
dag() {
  python3 - "$1" "${2:-}" <<'PY'
import datetime, sys
d = datetime.date.fromisoformat(sys.argv[1])
dagen = ["maandag", "dinsdag", "woensdag", "donderdag", "vrijdag", "zaterdag", "zondag"]
maanden = ["januari", "februari", "maart", "april", "mei", "juni", "juli", "augustus",
           "september", "oktober", "november", "december"]
tussen = "&nbsp;" if sys.argv[2] == "nbsp" else " "
print(f"{dagen[d.weekday()]}{tussen}{d.day}{tussen}{maanden[d.month - 1]}")
PY
}

if ! command -v quarto >/dev/null 2>&1; then
  echo "  KON NIET BOUWEN — quarto staat niet op het pad"; exit 3
fi
P="$M/proef"
mkdir -p "$P/agenda"
cp "$SJABLOON" "$P/agenda/volgende_les.ejs"
cp "$REPO/agenda/agenda.ejs" "$P/agenda/agenda.ejs"
printf 'project:\n  type: website\n  render:\n    - "*.qmd"\nwebsite:\n  title: proef\nlang: nl\n' > "$P/_quarto.yml"
printf -- '---\ntitle: thuis\n---\nhoi\n' > "$P/index.qmd"

geval() {  # $1 = naam; de lessen staan op stdin. Een voorpagina en een agenda op dezelfde lessen.
  cat > "$P/agenda/$1.yml"
  cat > "$P/$1.qmd" <<QMD
---
title: "$1"
listing:
  id: volgende-les
  contents: agenda/$1.yml
  template: agenda/volgende_les.ejs
  sort: false
  sort-ui: false
  filter-ui: false
---

::: {#volgende-les}
:::
QMD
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

# A/B/C: de vroegste op datum staat NIET bovenaan in het bestand.
geval volgorde <<'YML'
- anker: "later"
  vak: "Later"
  opleiding: "Proef"
  soort: "tentamen"
  tentamen: "2099-12-16"
  lesdatum: "2099-12-13"
  begin: "14:00"
  eind: "18:00"
  prijs: "35"
  minimum: "7"
  aanmelden: "https://example.org/later"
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
- anker: "volgt"
  vak: "Volgt"
  opleiding: "Proef"
  soort: "hertentamen"
  tentamen: "2099-01-22"
  lesdatum: "volgt"
- anker: "klaar"
  vak: "In voorbereiding"
  opleiding: "Proef"
  soort: "hertentamen"
  tentamen: "2099-01-01"
  in_voorbereiding: "ja"
  wat: "Een cursus is in voorbereiding."
- anker: "eerder"
  vak: "Winter & <i>co</i>"
  opleiding: "Proef"
  soort: "tentamen"
  tentamen: "2099-07-10"
  lesdatum: "2099-07-08"
  begin: "10:00"
  eind: "13:00"
  prijs: "35"
  minimum: "7"
  aanmelden: "https://example.org/eerder"
  een_veld_dat_niemand_kent: "zomaar"
YML

# A: aanmelden_tot. De vroegste is dicht; de volgende is open (sluit later); een
# onleesbare sluitdatum telt als open.
geval dicht <<'YML'
- anker: "dicht"
  vak: "Dicht"
  opleiding: "Proef"
  soort: "tentamen"
  tentamen: "2099-03-04"
  lesdatum: "2099-03-01"
  begin: "14:00"
  eind: "18:00"
  prijs: "35"
  minimum: "7"
  aanmelden: "https://example.org/dicht"
  aanmelden_tot: "2000-01-01 12:00"
- anker: "open"
  vak: "Open"
  opleiding: "Proef"
  soort: "tentamen"
  tentamen: "2099-05-04"
  lesdatum: "2099-05-01"
  begin: "14:00"
  eind: "18:00"
  prijs: "35"
  minimum: "7"
  aanmelden: "https://example.org/open"
  aanmelden_tot: "2099-04-30 23:59"
YML
geval onleesbaar <<'YML'
- anker: "onleesbaar"
  vak: "Onleesbaar"
  opleiding: "Proef"
  soort: "tentamen"
  tentamen: "2099-02-04"
  lesdatum: "2099-02-01"
  begin: "14:00"
  eind: "18:00"
  prijs: "35"
  minimum: "7"
  aanmelden: "https://example.org/onleesbaar"
  aanmelden_tot: "zaterdag"
- anker: "daarna"
  vak: "Daarna"
  opleiding: "Proef"
  soort: "tentamen"
  tentamen: "2099-06-04"
  lesdatum: "2099-06-01"
  begin: "14:00"
  eind: "18:00"
  prijs: "35"
  minimum: "7"
  aanmelden: "https://example.org/daarna"
YML

# A: een cursus (op zijn eerste les, met het merk), en daarna dezelfde cursus met
# het aanmelden dicht: dan de losse tentamenles, die datum en merk erft.
CURSUS='- anker: "herfst"
  vak: "Herfst"
  opleiding: "Proef"
  soort: "hertentamen"
  tentamen: "2099-10-16"
  bevestigd: "DATUMS_PROEF_NOG_KIEZEN"
  aanmelden_tot: "TOT"
  prijs: "169"
  minimum: "7"
  aanmelden: "https://example.org/cursus"
  lessen:
    - datum: "2099-10-04"
      begin: "19:00"
      eind: "22:00"
      onderwerp: "het toetsingsschema"
    - datum: "2099-10-11"
      begin: "14:00"
      eind: "18:00"
      onderwerp: "het proeftentamen"
      tentamenles: "ja"
- anker: "herfst-los"
  vak: "Herfst los"
  opleiding: "Proef"
  soort: "hertentamen"
  tentamen: "2099-10-16"
  tentamenles_van: "herfst"
  prijs: "35"
  minimum: "7"
  aanmelden: "https://example.org/los"'
printf '%s\n' "${CURSUS/TOT/2099-10-01 12:00}" | geval cursus
printf '%s\n' "${CURSUS/TOT/2000-01-01 12:00}" | geval cursus_dicht

# A: niets meer te boeken.
geval leeg <<'YML'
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
- anker: "volgt"
  vak: "Volgt"
  opleiding: "Proef"
  soort: "hertentamen"
  tentamen: "2099-01-22"
  lesdatum: "volgt"
YML

if ! (cd "$P" && quarto render > "$M/bouw.log" 2>&1); then
  echo "  ZAKT  de wegwerpbouw — quarto render zakte"; tail -15 "$M/bouw.log" | sed 's/^/          /'
  exit 1
fi
S="$P/_site"

echo "== A. welke les"
in_bestand "de vroegste op datum, niet de eerste in het bestand" "$S/volgorde.html" 'href="agenda/index.html#eerder"'
niet_in_bestand "niet de eerste in het bestand" "$S/volgorde.html" '#later"'
niet_in_bestand "een les die voorbij is telt niet" "$S/volgorde.html" '#voorbij"'
niet_in_bestand "een les op volgt telt niet" "$S/volgorde.html" '#volgt"'
niet_in_bestand "een blok in voorbereiding telt niet" "$S/volgorde.html" '#klaar"'
in_bestand "aanmelden_tot voorbij: de volgende les" "$S/dicht.html" 'href="agenda/index.html#open"'
niet_in_bestand "aanmelden_tot voorbij: niet de dichte" "$S/dicht.html" '#dicht"'
in_bestand "een onleesbare aanmelden_tot telt als open" "$S/onleesbaar.html" 'href="agenda/index.html#onleesbaar"'
in_bestand "een cursus telt op zijn eerste les, met vanaf" "$S/cursus.html" "Online cursus <a href=\"agenda/index.html#herfst\"><strong>Herfst</strong>, vanaf&nbsp;$(dag 2099-10-04 nbsp) (DATUMS_PROEF_NOG_KIEZEN)&nbsp;›</a>"
in_bestand "cursus dicht: de losse tentamenles, met datum en merk van de cursus" "$S/cursus_dicht.html" "Online tentamenles <a href=\"agenda/index.html#herfst-los\"><strong>Herfst los</strong>, $(dag 2099-10-11 nbsp) (DATUMS_PROEF_NOG_KIEZEN)&nbsp;›</a>"
niet_in_bestand "geen les: geen regel" "$S/leeg.html" 'cc-volgende-les'

echo "== B. de regel zelf"
in_bestand "de dag van de week, uitgerekend; vak en datum zijn de link" "$S/volgorde.html" "Online tentamenles <a href=\"agenda/index.html#eerder\"><strong>Winter &amp; &lt;i&gt;co&lt;/i&gt;</strong>, $(dag 2099-07-08 nbsp)&nbsp;›</a>"
in_bestand "nog een dag van de week" "$S/dicht.html" "<strong>Open</strong>, $(dag 2099-05-01 nbsp)&nbsp;›</a>"
niet_in_bestand "het vak veilig gemaakt (een < wordt geen opmaak)" "$S/volgorde.html" "<i>co</i>"
in_bestand "een regel met de klasse voor de opmaak" "$S/volgorde.html" '<p class="cc-volgende-les">'

echo "== C. zelfde als de agenda"
in_bestand "de kaart met het anker van de regel bestaat" "$S/agenda/volgorde.html" 'id="eerder"'
in_bestand "en draagt dezelfde datum, met jaar" "$S/agenda/volgorde.html" "$(dag 2099-07-08) 2099"
in_bestand "de agenda toont de latere les ook" "$S/agenda/volgorde.html" 'id="later"'
niet_in_bestand "(en de voorbije staat er niet)" "$S/agenda/volgorde.html" 'id="voorbij"'
in_bestand "de kaart van de cursus bestaat" "$S/agenda/cursus.html" 'id="herfst"'

echo "== D. de bedrading"
in_bestand "index.qmd: de listing leest agenda/lessen.yml" "$REPO/index.qmd" "contents: agenda/lessen.yml"
in_bestand "index.qmd: met dit sjabloon" "$REPO/index.qmd" "template: agenda/volgende_les.ejs"
in_bestand "index.qmd: de plek voor de regel" "$REPO/index.qmd" "::: {#volgende-les}"
getoetst=$((getoetst + 1))
if python3 - "$REPO/_quarto-nl.yml" "$REPO/_quarto-en.yml" <<'PY'
import re, sys
nl = open(sys.argv[1], encoding="utf-8").read()
en = open(sys.argv[2], encoding="utf-8").read()
paren = re.findall(r"-\s*href:\s*(\S+)\s*\n\s*text:\s*(.+)", nl)
woorden = [t.strip() for _, t in paren]
i = woorden.index("Tentamenlessen") if "Tentamenlessen" in woorden else -1
ok = (i > 0 and paren[i][0] == "agenda/index.qmd" and woorden[i - 1] == "Oefenboeken"
      and woorden[i + 1] == "Speeltjes" and "agenda/" not in en)
print("menu NL:", " · ".join(woorden))
sys.exit(0 if ok else 1)
PY
then echo "  ok    het menu: Tentamenlessen naar agenda/index.qmd, tussen Oefenboeken en Speeltjes; niet in het Engelse menu"
else echo "  ZAKT  het menu: Tentamenlessen staat er niet, niet op zijn plek, of ook in het Engelse menu"; gezakt=$((gezakt + 1)); fi

echo
echo "$getoetst zaken getoetst, $gezakt gezakt"
[ "$gezakt" = 0 ]
