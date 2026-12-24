#!/usr/bin/env bash
# ============================================================
# filmpje_mutatieproef.sh — ziet filmpje_test.sh het als de shortcode of de
# videobladzij kreupel wordt?
#
#   bash _tools/tests/filmpje_mutatieproef.sh
#
# Een toets die altijd groen staat, toetst niets. Hier krijgt de toets kreupele
# kopieën (hoeveel, zegt de laatste regel), en bij elk moet hij zakken (afloop niet 0):
#   1. de speler staat weer op youtube.com (zoals Quarto's eigen {{< video >}});
#   2. de kaart van een nog niet geüpload filmpje draagt het merk zonder
#      _NOG_KIEZEN (dan laat invulwacht de echte bouw door);
#   3. een onleesbaar ID wordt toch een speler (de link komt achter /embed/);
#   4. een filmpje zonder titel wordt toch een speler;
#   5. de titel komt onbewerkt in de iframe (een " breekt hem open);
#   6. de referrerpolicy valt weg;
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
#      dan elk een eigen deel van de kaart, en vallen over elkaar heen).
#  17-20 (24-12-2026, spoor videopagina_sd_muziek), de zelf gehoste film:
#  17. de poster staat niet meer onder resources: (Quarto neemt hem dan niet
#      mee, en de speler is zwart tot je afspeelt);
#  18. de film wijst een mp4 aan dat er niet staat (de bouw zegt niets);
#  19. preload="none" wordt "auto" (elke bezoeker haalt de hele film op);
#  20. de creditregel valt weg (de licenties van piano en cello vragen hem).
#  21 (24-12-2026, spoor videopagina_nerd_muziek):
#  21. een mp4 is niet faststart (de moov staat achter de mdat): de browser moet
#      dan eerst het einde van het bestand ophalen voor hij kan beginnen.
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
proef "1 speler op youtube.com" FILMPJE="$(kreupel_filmpje m1 '<iframe data-external="1" src="https://www.youtube-nocookie.com/embed/' '<iframe data-external="1" src="https://www.youtube.com/embed/')"
proef "2 merk zonder _NOG_KIEZEN" FILMPJE="$(kreupel_filmpje m2 'id .. "_NOG_KIEZEN"' 'id')"
proef "3 onleesbaar ID wordt een speler" FILMPJE="$(kreupel_filmpje m3 'if not (#id == 11 and id:match("^[A-Za-z0-9_-]+$")) then' 'if false then')"
proef "4 geen titel wordt een speler" FILMPJE="$(kreupel_filmpje m4 'if titel == "" then' 'if false then')"
proef "5 titel onbewerkt" FILMPJE="$(kreupel_filmpje m5 "' title=\"' .. html_veilig(titel) .. '\"" "' title=\"' .. titel .. '\"")"
proef "6 geen referrerpolicy" FILMPJE="$(kreupel_filmpje m6 ' referrerpolicy="strict-origin-when-cross-origin"' '')"
proef "7 anker anders" BLADZIJ="$(kreupel_bladzij m7 '{#sd-gezellig}' '{#sd-gezelig}')"
# 8 en 11 hangen aan de kop, niet aan een ID of merk: dat verandert per ronde
# (zo paste 8 niet meer toen de ID's erin kwamen, 23-12). Ze hangen aan
# #gemiddelde-nerd, de enige kaart die sinds 24-12 nog een {{< filmpje >}} heeft;
# tot dan hingen ze aan #sd-nerd, en die werd een zelf gehoste film.
proef "8 twee filmpjes onder één kop" BLADZIJ="$(kreupel_bladzij m8 '{#gemiddelde-nerd}

{{< filmpje ' '{#gemiddelde-nerd}

{{< filmpje YT_EXTRA titel="x" >}}

{{< filmpje ')"
proef "9 wachter zonder plek voor het ID" INVULWACHT="$(kreupel_wacht m9 'in videos/index.qmd.")' 'in de bron.")')"
# Een ingevuld ID wordt toch een kaart. Het merk is dan <ID>_NOG_KIEZEN, met
# kleine letters erin: dat ziet invulwacht niet (hij zoekt hoofdletters), dus
# alleen de toets op de bladzij zelf kan dit vangen.
proef "10 ingevuld ID wordt een kaart" FILMPJE="$(kreupel_filmpje m10 'if id:match("^YT_[A-Z0-9_]+$") and #id ~= 11 then' 'if #id == 11 then')"
proef "11 een filmpje kwijt uit de bron" BLADZIJ="$(kreupel_bladzij m11 '{#gemiddelde-nerd}

{{< filmpje ' '{#gemiddelde-nerd}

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
# De omhulling heeft drie dubbele punten, of vier als er een creditregel in staat
# (een zelf gehoste film, sinds 24-12): het slot heeft er dan net zoveel.
kreupel_zonder_tekstomhulling() {
  python3 - videos/index.qmd "$M/m16.qmd" >&2 <<'PY' && echo "$M/m16.qmd" || echo ""
import re, sys
s = open(sys.argv[1], encoding="utf-8").read()
m = list(re.finditer(r"^(:{3,4}) \{\.cc-film-tekst\}\n", s, re.M))[-1]
dicht = "\n%s\n\n:::::\n" % m.group(1)
b = s.index(dicht, m.end())
open(sys.argv[2], "w", encoding="utf-8").write(s[:m.start()] + s[m.end():b] + "\n\n:::::\n" + s[b + len(dicht):])
PY
}
proef "16 de laatste sectie zonder tekstomhulling" BLADZIJ="$(kreupel_zonder_tekstomhulling)"
proef "17 de poster niet onder resources:" BLADZIJ="$(kreupel_bladzij m17 '
  - media/sd_gezellig_nl_poster.jpg
' '
')"
# In de speler én onder resources: hernoemd, zodat alleen "staat niet in videos/"
# hem kan vangen.
kreupel_mp4_weg() {
  python3 - videos/index.qmd "$M/m18.qmd" >&2 <<'PY' && echo "$M/m18.qmd" || echo ""
import sys
s = open(sys.argv[1], encoding="utf-8").read()
oud = "media/sd_gezellig_nl.mp4"
assert s.count('src="%s"' % oud) == 1 and s.count("  - %s\n" % oud) == 1, "mutatie past niet meer: %s" % oud
open(sys.argv[2], "w", encoding="utf-8").write(s.replace(oud, "media/sd_gezellig_nl_bestaat_niet.mp4"))
PY
}
proef "18 een mp4 dat er niet staat" BLADZIJ="$(kreupel_mp4_weg)"
proef "19 preload auto" BLADZIJ="$(kreupel_bladzij m19 '<video controls preload="none"' '<video controls preload="auto"')"
kreupel_zonder_credit() {
  python3 - videos/index.qmd "$M/m20.qmd" >&2 <<'PY' && echo "$M/m20.qmd" || echo ""
import sys
s = open(sys.argv[1], encoding="utf-8").read()
a = s.index("::: {.cc-film-credit}\n")
b = s.index("\n:::\n", a) + len("\n:::\n")
open(sys.argv[2], "w", encoding="utf-8").write(s[:a] + s[b:])
PY
}
proef "20 de creditregel weg" BLADZIJ="$(kreupel_zonder_credit)"
# Een kopie van videos/media/ met wegwijzers naar de echte bestanden, behalve
# het nerd-mp4: dat wordt een nepbestand van 32 bytes met de dozen in de oude
# volgorde (ftyp, mdat, moov). De toets leest alleen die volgorde, dus meer
# hoeft niet; een echt mp4 omzetten kost 26 MB in een wegwerpmap.
kreupel_niet_faststart() {
  python3 - videos "$M/v21" >&2 <<'PY' && echo "$M/v21" || echo ""
import os, struct, sys
bron, doel = sys.argv[1:3]
naam = "sd_nerd_nl.mp4"
assert os.path.isfile(os.path.join(bron, "media", naam)), "mutatie past niet meer: %s" % naam
os.makedirs(os.path.join(doel, "media"))
for f in os.listdir(os.path.join(bron, "media")):
    if f != naam:
        os.symlink(os.path.abspath(os.path.join(bron, "media", f)), os.path.join(doel, "media", f))
doos = lambda soort, maat: struct.pack(">I4s", maat, soort) + b"\0" * (maat - 8)
open(os.path.join(doel, "media", naam), "wb").write(doos(b"ftyp", 16) + doos(b"mdat", 8) + doos(b"moov", 8))
PY
}
proef "21 een mp4 dat niet faststart is" VIDEOS="$(kreupel_niet_faststart)"

echo
[ "$ontsnapt" = 0 ] && echo "alle $gedaan mutaties gevangen" || echo "$ontsnapt van de $gedaan mutatie(s) ontsnapt"
[ "$ontsnapt" = 0 ]
