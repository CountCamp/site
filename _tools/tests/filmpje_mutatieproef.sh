#!/usr/bin/env bash
# ============================================================
# filmpje_mutatieproef.sh — ziet filmpje_test.sh het als de shortcode of de
# videobladzij kreupel wordt?
#
#   bash _tools/tests/filmpje_mutatieproef.sh
#
# Een toets die altijd groen staat, toetst niets. Hier krijgt de toets kreupele
# kopieën (hoeveel, zegt de laatste regel), en bij elk moet hij zakken (afloop niet 0):
#   1. de kaart linkt weer naar youtube.com (zoals Quarto's eigen {{< video >}});
#   2. de kaart van een nog niet geüpload filmpje draagt het merk zonder
#      _NOG_KIEZEN (dan laat invulwacht de echte bouw door);
#   3. een onleesbaar ID wordt toch een speler (de link komt achter /embed/);
#   4. een filmpje zonder titel wordt toch een speler;
#   5. de titel komt onbewerkt in de kaart (een " breekt hem open);
#   6. het voorplaatje komt weer van i.ytimg.com (dan vraagt elke bezoeker al
#      bij het openen iets aan Google);
#      (de referrerpolicy staat sinds de afspeelkaart in filmpje.js; die
#      bewaakt filmteller_browser_mutatieproef.sh, mutatie 8)
#   7. op de bladzij heet een anker anders (#sd-gezelig): de links uit het boek
#      komen dan bovenaan de bladzij uit;
#   8. op de bladzij staan twee filmpjes onder één kop;
#   9. de wachter noemt het nog niet geüploade filmpje zonder te zeggen waar het
#      ID moet;
#  10. een ingevuld ID wordt toch een kaart (met <ID>_NOG_KIEZEN erin);
#  11. op de bladzij verdwijnt één filmpje onder zijn kop;
#  12. op de bladzij staat het gemiddelde weer bovenaan (de volgorde van vóór
#      Bens "VOOR Iedereen bovenaan", 23-12).
#  13. de omhulling ::::: {.cc-films} valt weg (de bladzij bouwt dan gewoon, en
#      de drie films staan weer groot onder elkaar);
#  14. er staat een losse alinea in de omhulling, vóór de eerste sectie (die
#      wordt dan een kaart zonder kop en zonder film);
#  15. er staat een losse alinea in een sectie, naast ::: {.cc-film-tekst} in
#      plaats van erin (in de browser valt hij dan over de tekst heen);
#  16. de laatste sectie mist haar ::: {.cc-film-tekst} (haar alinea's worden
#      dan elk een eigen deel van de kaart, en vallen over elkaar heen);
#  17. het script van de kaart komt niet mee (dan doet een klik alleen de link
#      volgen, en telt niets);
#  18. de bouw zegt niets meer als een voorplaatje ontbreekt.
# Afloop: 0 elke mutatie gevangen, 1 minstens één bleef groen of paste niet meer.
# Spoor videopagina, 23-12-2026.
# ============================================================
set -uo pipefail
cd "$(dirname "$0")/../.."
M="$(mktemp -d)"
trap 'rm -rf "$M"' EXIT
ontsnapt=0
gedaan=0

kreupel() {  # $1 = bron, $2 = doel, $3 = oud, $4 = nieuw; schrijft $2, of niets als $3 er niet staat
  python3 - "$1" "$2" "$3" "$4" >&2 <<'PY'
import sys
s = open(sys.argv[1], encoding="utf-8").read()
assert sys.argv[3] in s, "mutatie past niet meer: %r" % sys.argv[3]
open(sys.argv[2], "w", encoding="utf-8").write(s.replace(sys.argv[3], sys.argv[4], 1))
PY
}
kreupel_filmpje() {  # $1 = naam, $2 = oud, $3 = nieuw
  if kreupel _tools/filmpje.lua "$M/$1.lua" "$2" "$3"; then echo "$M/$1.lua"; else echo ""; fi
}
kreupel_bladzij() {  # $1 = naam, $2 = oud, $3 = nieuw
  if kreupel videos/index.qmd "$M/$1.qmd" "$2" "$3"; then echo "$M/$1.qmd"; else echo ""; fi
}
kreupel_wacht() {  # $1 = naam, $2 = oud, $3 = nieuw (invulwacht.py leunt op niets anders in _tools)
  if kreupel _tools/invulwacht.py "$M/$1.py" "$2" "$3"; then echo "$M/$1.py"; else echo ""; fi
}

proef() {  # $1 = naam, $2.. = env-toewijzingen voor de toets
  local naam="$1"; shift
  gedaan=$((gedaan + 1))
  local a
  for a in "$@"; do
    if [ -z "${a#*=}" ]; then
      echo "  PAST NIET $naam — de mutatie vindt haar ankertekst niet meer"; ontsnapt=$((ontsnapt + 1)); return
    fi
  done
  if env "$@" bash _tools/tests/filmpje_test.sh > "$M/uit" 2>&1; then
    echo "  ONTSNAPT  $naam — de toets bleef groen"; ontsnapt=$((ontsnapt + 1))
  else
    echo "  gevangen  $naam — $(command grep -m1 'ZAKT' "$M/uit" | sed 's/^ *//')"
  fi
}

# Met <iframe ervoor: de eerste youtube-nocookie.com in filmpje.lua staat in zijn
# kop (de meting van 23-12), en een mutatie daar raakt de code niet. Zo
# ontsnapte deze in de eerste ronde.
proef "1 kaart naar youtube.com" FILMPJE="$(kreupel_filmpje m1 '<a class="cc-filmpje-start" href="https://www.youtube-nocookie.com/embed/' '<a class="cc-filmpje-start" href="https://www.youtube.com/embed/')"
proef "2 merk zonder _NOG_KIEZEN" FILMPJE="$(kreupel_filmpje m2 'id .. "_NOG_KIEZEN"' 'id')"
proef "3 onleesbaar ID wordt een speler" FILMPJE="$(kreupel_filmpje m3 'if not (#id == 11 and id:match("^[A-Za-z0-9_-]+$")) then' 'if false then')"
proef "4 geen titel wordt een speler" FILMPJE="$(kreupel_filmpje m4 'if titel == "" then' 'if false then')"
proef "5 titel onbewerkt" FILMPJE="$(kreupel_filmpje m5 'local t = html_veilig(titel)' 'local t = titel')"
proef "6 voorplaatje van i.ytimg.com" FILMPJE="$(kreupel_filmpje m6 'plaatje = "plaatjes/" .. id .. ".jpg"' 'plaatje = "https://i.ytimg.com/vi/" .. id .. "/hqdefault.jpg"')"
proef "7 anker anders" BLADZIJ="$(kreupel_bladzij m7 '{#sd-gezellig}' '{#sd-gezelig}')"
# 8 en 11 hangen aan de kop, niet aan een ID of merk: dat verandert per ronde
# (zo paste 8 niet meer toen de ID's erin kwamen, 23-12).
proef "8 twee filmpjes onder één kop" BLADZIJ="$(kreupel_bladzij m8 '{#sd-nerd}

{{< filmpje ' '{#sd-nerd}

{{< filmpje YT_EXTRA titel="x" >}}

{{< filmpje ')"
proef "9 wachter zonder plek voor het ID" INVULWACHT="$(kreupel_wacht m9 'in videos/index.qmd.")' 'in de bron.")')"
# Een ingevuld ID wordt toch een kaart. Het merk is dan <ID>_NOG_KIEZEN, met
# kleine letters erin: dat ziet invulwacht niet (hij zoekt hoofdletters), dus
# alleen de toets op de bladzij zelf kan dit vangen.
proef "10 ingevuld ID wordt een kaart" FILMPJE="$(kreupel_filmpje m10 'if id:match("^YT_[A-Z0-9_]+$") and #id ~= 11 then' 'if #id == 11 then')"
proef "11 een filmpje kwijt uit de bron" BLADZIJ="$(kreupel_bladzij m11 '{#sd-nerd}

{{< filmpje ' '{#sd-nerd}

Geen filmpje: ')"
# De oude volgorde: de sectie van het gewone filmpje (van zijn kop tot de kop van
# het gemiddelde) achter de sectie van het gemiddelde zetten.
kreupel_volgorde() {
  python3 - videos/index.qmd "$M/m12.qmd" >&2 <<'PY' && echo "$M/m12.qmd" || echo ""
import re, sys
s = open(sys.argv[1], encoding="utf-8").read()
a = s.index("\n## De standaardafwijking: van gokfout")
b = s.index("\n## Het gemiddelde, voor wiskundenerdjes")
c = s.index("\n## De standaardafwijking, voor wiskundenerdjes")
assert a < b < c, "mutatie past niet meer: de volgorde is al anders"
open(sys.argv[2], "w", encoding="utf-8").write(s[:a] + s[b:c] + s[a:b] + s[c:])
PY
}
proef "12 het gemiddelde weer bovenaan" BLADZIJ="$(kreupel_volgorde)"
# Beide regels van de omhulling weg (alleen de opening weg laat een losse
# ::::: achter, en dat is een andere fout).
kreupel_zonder_omhulling() {
  python3 - videos/index.qmd "$M/m13.qmd" >&2 <<'PY' && echo "$M/m13.qmd" || echo ""
import sys
s = open(sys.argv[1], encoding="utf-8").read()
assert s.count("\n::::: {.cc-films}\n") == 1 and s.count("\n:::::\n") == 1, "mutatie past niet meer: de omhulling ziet er anders uit"
open(sys.argv[2], "w", encoding="utf-8").write(s.replace("\n::::: {.cc-films}\n", "\n", 1).replace("\n:::::\n", "\n", 1))
PY
}
proef "13 de omhulling weg" BLADZIJ="$(kreupel_zonder_omhulling)"
proef "14 een losse alinea in de omhulling" BLADZIJ="$(kreupel_bladzij m14 '::::: {.cc-films}
' '::::: {.cc-films}

Een losse alinea.
')"
proef "15 een losse alinea naast de tekst" BLADZIJ="$(kreupel_bladzij m15 ':::

## Het gemiddelde, voor wiskundenerdjes' ':::

Een losse alinea.

## Het gemiddelde, voor wiskundenerdjes')"
kreupel_zonder_tekstomhulling() {
  python3 - videos/index.qmd "$M/m16.qmd" >&2 <<'PY' && echo "$M/m16.qmd" || echo ""
import sys
s = open(sys.argv[1], encoding="utf-8").read()
open_ = "::: {.cc-film-tekst}\n"
dicht = "\n:::\n\n:::::\n"
a = s.rindex(open_)
b = s.index(dicht, a)
open(sys.argv[2], "w", encoding="utf-8").write(s[:a] + s[a + len(open_):b] + "\n\n:::::\n" + s[b + len(dicht):])
PY
}
proef "16 de laatste sectie zonder tekstomhulling" BLADZIJ="$(kreupel_zonder_tekstomhulling)"
proef "17 het script komt niet mee" FILMPJE="$(kreupel_filmpje m17 'quarto.doc.add_html_dependency({' 'local _weg = ({')"
proef "18 geen klacht over een ontbrekend plaatje" FILMPJE="$(kreupel_filmpje m18 'if f then f:close() else' 'if true then if f then f:close() end else')"

echo
[ "$ontsnapt" = 0 ] && echo "alle $gedaan mutaties gevangen" || echo "$ontsnapt van de $gedaan mutatie(s) ontsnapt"
[ "$ontsnapt" = 0 ]
