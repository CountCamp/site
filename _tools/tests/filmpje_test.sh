#!/usr/bin/env bash
# ============================================================
# filmpje_test.sh — bijtproef voor _tools/filmpje.lua en de bladzij die het
# gebruikt (videos/index.qmd).
#
#   bash _tools/tests/filmpje_test.sh
#   FILMPJE=<kreupele filmpje.lua> bash _tools/tests/filmpje_test.sh
#   BLADZIJ=<kreupele index.qmd>   bash _tools/tests/filmpje_test.sh
#   INVULWACHT=<kreupele invulwacht.py> bash _tools/tests/filmpje_test.sh
#   Of ze bijten: bash _tools/tests/filmpje_mutatieproef.sh
#
# Spoor videopagina, 23-12-2026. Wat deze toets eist, in een wegwerpbouw:
#
#   A. NOG NIET GEÜPLOAD. {{< filmpje YT_IETS >}} geeft een kaart met
#      YT_IETS_NOG_KIEZEN erin en GEEN iframe; invulwacht --echt zakt erop (1),
#      --spook laat hem door (0) en noemt hem, met de plek waar het ID moet.
#   B. GEÜPLOAD. Een ID van 11 tekens geeft een AFSPEELKAART (opdracht
#      goatcounter, 23-12-2026): een link naar youtube-nocookie.com (niet
#      youtube.com) met het voorplaatje uit de repo (plaatjes/<ID>.jpg, niets
#      van i.ytimg.com), een aria-label, en het script filmpje.js op de
#      bladzij; GEEN iframe vóór een klik, geen merk. Ontbreekt het plaatje,
#      dan zegt de bouw dat. Wat er na de klik gebeurt (de speler, de telling):
#      dat meet _tools/tests/filmteller_browser_test.py in Chrome.
#   C. EEN TIKFOUT GEEFT EEN MERK. Een hele link, een te kort ID of een merk in
#      kleine letters: geen speler, wel een kaart met FILMPJE_ONLEESBAAR_NOG_KIEZEN
#      en een waarschuwing in de bouw; geen titel: FILMPJE_TITEL_NOG_KIEZEN.
#      invulwacht --echt zakt erop. (Niet "de bouw stopt": zie filmpje.lua.)
#   D. DE TITEL WORDT VEILIG. Een <, & of " in de titel breekt de kaart niet:
#      data-titel en aria-label dragen precies de titel.
#   E. DE ECHTE BLADZIJ. videos/index.qmd, gebouwd: de drie vaste ankers
#      (#sd-gezellig, #gemiddelde-nerd, #sd-nerd) staan er elk één keer en in
#      die volgorde (Ben, 23-12: "VOOR Iedereen bovenaan lijkt me fijner..."),
#      elk met één filmpje eronder; een merk in de bron geeft zijn
#      kaart, een ingevuld ID een afspeelkaart met dat ID; zonder merken in de
#      bron staat er nergens _NOG_KIEZEN op de bladzij.
#   F. HET MENU. _quarto-nl.yml: "Video's" naar videos/index.qmd, direct na
#      Speeltjes. _quarto-en.yml noemt videos/ niet.
#   G. DE KAARTEN (ronde 4 en 5, 23-12-2026). Op de gebouwde bladzij staat
#      precies één <div class="cc-films">, en daarin staan direct de drie
#      secties, in de volgorde van E, en verder niets: styles.css maakt van
#      elke sectie een kaart. En elke sectie bestaat uit precies drie delen,
#      in die volgorde: de kop (h2), het filmpje (div.quarto-video) en de tekst
#      (div.cc-film-tekst). Elke kaart is een subgrid met drie rijen; een vierde
#      deel, zoals een losse alinea naast de tekst, krijgt geen rij en valt in
#      de browser over de tekst heen (gemeten 23-12-2026: 600 px). Of de kaarten
#      er in een browser ook zo uitzien: dat meet
#      _tools/tests/filmkaarten_browser_test.py.
#   H. DE VOORPLAATJES. Elk ingevuld ID in de bron heeft videos/plaatjes/<ID>.jpg
#      in de repo, en dat is echt een JPEG (_tools/filmplaatjes.py haalt ze).
#
# Afloop: 0 alles goed, 1 minstens één zaak zakt, 3 kon niet bouwen (geen quarto).
# ============================================================
set -uo pipefail
cd "$(dirname "$0")/../.."
REPO="$(pwd)"
FILMPJE="${FILMPJE:-_tools/filmpje.lua}"
BLADZIJ="${BLADZIJ:-videos/index.qmd}"
INVULWACHT="${INVULWACHT:-_tools/invulwacht.py}"
case "$FILMPJE" in /*) ;; *) FILMPJE="$REPO/$FILMPJE" ;; esac
case "$BLADZIJ" in /*) ;; *) BLADZIJ="$REPO/$BLADZIJ" ;; esac
case "$INVULWACHT" in /*) ;; *) INVULWACHT="$REPO/$INVULWACHT" ;; esac
M="$(mktemp -d)"
trap 'rm -rf "$M"' EXIT
gezakt=0
getoetst=0

if ! command -v quarto >/dev/null 2>&1; then
  echo "  KON NIET BOUWEN — quarto staat niet op het pad"; exit 3
fi

ok()   { getoetst=$((getoetst + 1)); echo "  ok    $1"; }
zakt() { getoetst=$((getoetst + 1)); echo "  ZAKT  $1"; gezakt=$((gezakt + 1)); }

in_bestand() {  # $1 = naam, $2 = bestand, $3 = tekst die erin moet staan
  if [ -f "$2" ] && command grep -qF -- "$3" "$2"; then ok "$1"
  else zakt "$1 — '$3' staat niet in $(basename "$2")"; fi
}
niet_in_bestand() {  # $1 = naam, $2 = bestand, $3 = tekst die er NIET in mag staan
  if [ ! -f "$2" ]; then zakt "$1 — $(basename "$2") is niet gebouwd"
  elif command grep -qF -- "$3" "$2"; then zakt "$1 — '$3' staat in $(basename "$2")"
  else ok "$1"; fi
}

# Een wegwerpproject met dezelfde indeling als de site: _tools/filmpje.lua, en
# de bladzij in videos/, die hem aanzet met ../_tools/filmpje.lua.
P="$M/proef"
mkdir -p "$P/_tools" "$P/videos"
cp "$FILMPJE" "$P/_tools/filmpje.lua"
cp "$REPO/_tools/filmpje.js" "$P/_tools/filmpje.js"
printf 'project:\n  type: website\n  render:\n    - "*.qmd"\nwebsite:\n  title: proef\nlang: nl\n' > "$P/_quarto.yml"
printf -- '---\ntitle: thuis\n---\nhoi\n' > "$P/index.qmd"

bladzij() {  # $1 = naam (zonder .qmd), $2 = de shortcode-regel
  printf -- '---\ntitle: proef\nshortcodes:\n  - ../_tools/filmpje.lua\n---\n\n## Kop {#kop}\n\n%s\n\nTekst eronder.\n' "$2" > "$P/videos/$1.qmd"
}
bouw() {  # $1 = naam; afloopcode van quarto render, uitvoer in $M/bouw_$1
  (cd "$P" && quarto render "videos/$1.qmd" > "$M/bouw_$1" 2>&1)
}

echo "== A. nog niet geüpload"
bladzij wacht '{{< filmpje YT_PROEF_FILM titel="Proeffilm" >}}'
if bouw wacht; then ok "de bladzij met een merk bouwt"; else zakt "de bladzij met een merk bouwt niet"; tail -8 "$M/bouw_wacht" | sed 's/^/          /'; fi
H="$P/_site/videos/wacht.html"
in_bestand "de kaart draagt het merk YT_PROEF_FILM_NOG_KIEZEN" "$H" "YT_PROEF_FILM_NOG_KIEZEN"
in_bestand "de kaart zegt het in gewone taal" "$H" "Dit filmpje staat hier nog niet."
in_bestand "de kaart is even groot als een speler (ratio-16x9)" "$H" 'class="quarto-video ratio ratio-16x9 cc-filmpje-wacht"'
niet_in_bestand "geen speler zolang het merk er staat" "$H" "<iframe"
getoetst=$((getoetst + 1))
env -u QUARTO_PROJECT_OUTPUT_DIR QUARTO_PROFILE=echt python3 -B "$INVULWACHT" --site "$P/_site" > "$M/wacht_echt" 2>&1
c=$?
if [ "$c" = 1 ]; then echo "  ok    invulwacht --echt zakt op het merk (afloopcode 1)"
else echo "  ZAKT  invulwacht --echt zou moeten zakken, kreeg $c"; sed 's/^/          /' "$M/wacht_echt"; gezakt=$((gezakt + 1)); fi
in_bestand "en zegt waar het ID moet" "$M/wacht_echt" "in videos/index.qmd"
getoetst=$((getoetst + 1))
env -u QUARTO_PROJECT_OUTPUT_DIR QUARTO_PROFILE=spook,nl python3 -B "$INVULWACHT" --site "$P/_site" > "$M/wacht_spook" 2>&1
c=$?
if [ "$c" = 0 ]; then echo "  ok    invulwacht op een proefdruk laat hem door (afloopcode 0)"
else echo "  ZAKT  invulwacht op een proefdruk zou 0 moeten geven, kreeg $c"; gezakt=$((gezakt + 1)); fi
in_bestand "en noemt hem toch" "$M/wacht_spook" "videos/wacht.html: YT_PROEF_FILM_NOG_KIEZEN"

echo "== B. geüpload: een afspeelkaart"
mkdir -p "$P/videos/plaatjes"
printf 'proefplaatje' > "$P/videos/plaatjes/aBc-12_XyZ9.jpg"
bladzij echt '{{< filmpje aBc-12_XyZ9 titel="Proeffilm" >}}'
if bouw echt; then ok "de bladzij met een ID bouwt"; else zakt "de bladzij met een ID bouwt niet"; tail -8 "$M/bouw_echt" | sed 's/^/          /'; fi
H="$P/_site/videos/echt.html"
in_bestand "een afspeelkaart met het ID en de titel" "$H" '<div class="quarto-video ratio ratio-16x9 cc-filmpje" data-filmpje="aBc-12_XyZ9" data-titel="Proeffilm">'
in_bestand "de kaart is een link naar youtube-nocookie.com" "$H" 'href="https://www.youtube-nocookie.com/embed/aBc-12_XyZ9"'
niet_in_bestand "en niets op youtube.com" "$H" "https://www.youtube.com/"
niet_in_bestand "geen speler vóór een klik" "$H" "<iframe"
in_bestand "het voorplaatje uit de repo" "$H" 'src="plaatjes/aBc-12_XyZ9.jpg"'
niet_in_bestand "niets van i.ytimg.com" "$H" "ytimg.com"
in_bestand "met een label voor de schermlezer" "$H" 'aria-label="Afspelen: Proeffilm"'
in_bestand "het script van de kaart staat op de bladzij" "$H" 'quarto-contrib/cc-filmpje-1/filmpje.js'
if [ -f "$P/_site/site_libs/quarto-contrib/cc-filmpje-1/filmpje.js" ]; then ok "en het script is meegekomen"
else zakt "het script filmpje.js staat niet in de gebouwde site"; fi
niet_in_bestand "zonder merk" "$H" "_NOG_KIEZEN"
niet_in_bestand "geen klacht over het plaatje (het staat er)" "$M/bouw_echt" "voorplaatje"
bladzij geenplaatje '{{< filmpje zZz-12_XyZ9 titel="Proeffilm" >}}'
bouw geenplaatje
in_bestand "zonder plaatje zegt de bouw het, en hoe je het haalt" "$M/bouw_geenplaatje" "voorplaatje plaatjes/zZz-12_XyZ9.jpg voor zZz-12_XyZ9 ontbreekt"

echo "== C. een tikfout geeft een merk, nooit een kapotte speler"
# Niet "de bouw stopt": error() in een shortcode is in Quarto niet fataal (zie de
# kop van filmpje.lua). Wat wel houdt: een merk, waar invulwacht --echt op zakt.
tikfout() {  # $1 = naam, $2 = shortcode-regel, $3 = verwacht merk, $4 = wat de WARN moet noemen
  bladzij "$1" "$2"
  bouw "$1"
  local h="$P/_site/videos/$1.html"
  niet_in_bestand "$1: geen speler" "$h" "<iframe"
  in_bestand "$1: een kaart met $3" "$h" "$3"
  in_bestand "$1: de waarschuwing van Quarto zegt het" "$M/bouw_$1" "$4"
}
tikfout link  '{{< filmpje https://youtu.be/aBc-12_XyZ9 titel="Proeffilm" >}}' FILMPJE_ONLEESBAAR_NOG_KIEZEN "is geen YouTube-ID"
tikfout kort  '{{< filmpje aBc-12 titel="Proeffilm" >}}'                       FILMPJE_ONLEESBAAR_NOG_KIEZEN "is geen YouTube-ID"
tikfout klein '{{< filmpje yt_sd_gezellig titel="Proeffilm" >}}'               FILMPJE_ONLEESBAAR_NOG_KIEZEN "is geen YouTube-ID"
tikfout zonder '{{< filmpje aBc-12_XyZ9 >}}'                                   FILMPJE_TITEL_NOG_KIEZEN      "heeft geen titel"
getoetst=$((getoetst + 1))
env -u QUARTO_PROJECT_OUTPUT_DIR QUARTO_PROFILE=echt python3 -B "$INVULWACHT" --site "$P/_site" > "$M/wacht_tik" 2>&1
c=$?
if [ "$c" = 1 ]; then echo "  ok    invulwacht --echt zakt op de tikfouten (afloopcode 1)"
else echo "  ZAKT  invulwacht --echt zou op de tikfouten moeten zakken, kreeg $c"; gezakt=$((gezakt + 1)); fi
in_bestand "en legt FILMPJE_ONLEESBAAR uit" "$M/wacht_tik" "FILMPJE_ONLEESBAAR_NOG_KIEZEN: op videos/index.qmd"
niet_in_bestand "zonder de woorden WARN of ERROR (en_bouw.py leest die als fout)" "$M/wacht_tik" "WARN"

echo "== D. de titel wordt veilig"
bladzij teken "{{< filmpje aBc-12_XyZ9 titel='Een <b>vette</b> & een \"citaat\"' >}}"
if bouw teken; then ok "een titel met <, & en \" bouwt"; else zakt "een titel met <, & en \" bouwt niet"; tail -8 "$M/bouw_teken" | sed 's/^/          /'; fi
# Gelezen met een echte HTML-lezer, niet met grep: na de bouw staat een < in een
# attribuut weer als < (geldige HTML). Wat telt: één kaart, data-titel en
# aria-label dragen precies de titel, en het ID en de link kloppen nog (een losse
# " zou de kaart openbreken).
getoetst=$((getoetst + 1))
if python3 - "$P/_site/videos/teken.html" > "$M/teken" 2>&1 <<'PY'
import sys
from html.parser import HTMLParser
class Lees(HTMLParser):
    def __init__(self):
        super().__init__(); self.vakken = []; self.links = []
    def handle_starttag(self, tag, attrs):
        a = dict(attrs)
        if tag == "div" and "cc-filmpje" in (a.get("class") or "").split(): self.vakken.append(a)
        if tag == "a" and "cc-filmpje-start" in (a.get("class") or "").split(): self.links.append(a)
l = Lees(); l.feed(open(sys.argv[1], encoding="utf-8").read())
print(l.vakken, l.links)
t = 'Een <b>vette</b> & een "citaat"'
v, k = l.vakken, l.links
sys.exit(0 if len(v) == 1 and len(k) == 1 and v[0].get("data-titel") == t
         and v[0].get("data-filmpje") == "aBc-12_XyZ9" and k[0].get("aria-label") == "Afspelen: " + t
         and k[0].get("href") == "https://www.youtube-nocookie.com/embed/aBc-12_XyZ9" else 1)
PY
then echo "  ok    één kaart, data-titel en aria-label dragen precies de titel, het ID en de link kloppen"
else echo "  ZAKT  de titel brak de kaart"; sed 's/^/          /' "$M/teken"; gezakt=$((gezakt + 1)); fi

echo "== E. de echte bladzij"
cp "$BLADZIJ" "$P/videos/index.qmd"
if (cd "$P" && quarto render videos/index.qmd > "$M/bouw_index" 2>&1); then ok "videos/index.qmd bouwt"
else zakt "videos/index.qmd bouwt niet"; tail -8 "$M/bouw_index" | sed 's/^/          /'; fi
getoetst=$((getoetst + 1))
if python3 - "$P/_site/videos/index.html" > "$M/ankers" 2>&1 <<'PY'
import re, sys
html = open(sys.argv[1], encoding="utf-8").read()
# Quarto zet het id op de <section> om de kop heen, en op de <h2> een
# data-anchor-id met dezelfde naam. Alleen een echt id telt: niet voorafgegaan
# door een letter of een streepje.
ankers = ["sd-gezellig", "gemiddelde-nerd", "sd-nerd"]
fout = []
plekken = []
for a in ankers:
    vorm = r'(?<![\w-])id="%s"' % re.escape(a)
    n = len(re.findall(vorm, html))
    if n != 1:
        fout.append(f"#{a} staat er {n} keer")
    m = re.search(vorm, html)
    plekken.append(m.start() if m else -1)
if plekken != sorted(plekken):
    fout.append(f"de volgorde klopt niet: {plekken}")
# Elk anker heeft precies één filmpje (speler of kaart) vóór het volgende anker.
grenzen = plekken + [len(html)]
for i, a in enumerate(ankers):
    stuk = html[grenzen[i]:grenzen[i + 1]] if grenzen[i] >= 0 else ""
    n = stuk.count('class="quarto-video ratio ratio-16x9')
    if n != 1:
        fout.append(f"onder #{a} staan {n} filmpjes")
print("ankers:", ", ".join(f"#{a}@{p}" for a, p in zip(ankers, plekken)))
print("\n".join(fout))
sys.exit(1 if fout else 0)
PY
then echo "  ok    de drie vaste ankers staan er elk één keer, in volgorde, met elk één filmpje"
else echo "  ZAKT  de ankers of de filmpjes eronder kloppen niet"; sed 's/^/          /' "$M/ankers"; gezakt=$((gezakt + 1)); fi
H="$P/_site/videos/index.html"
# Per filmpje in de bron: een merk geeft zijn kaart, een ingevuld ID zijn speler
# met dát ID. Staat er geen merk meer, dan ook nergens _NOG_KIEZEN op de bladzij.
n_film=0
while read -r arg; do
  n_film=$((n_film + 1))
  case "$arg" in
    YT_*) in_bestand "zolang $arg er staat: zijn kaart" "$H" "${arg}_NOG_KIEZEN" ;;
    *)    in_bestand "$arg is ingevuld: zijn afspeelkaart, naar youtube-nocookie.com" "$H" "data-filmpje=\"$arg\"" ;;
  esac
done < <(command grep -oE '^\{\{< filmpje [^ ]+' "$BLADZIJ" | sed 's/.* //')
if [ "$n_film" = 3 ]; then ok "de bron heeft drie filmpjes"; else zakt "de bron heeft $n_film filmpjes, niet 3"; fi
if ! command grep -qE '^\{\{< filmpje YT_' "$BLADZIJ"; then
  niet_in_bestand "geen merk meer in de bron, dus geen merk op de bladzij" "$H" "_NOG_KIEZEN"
fi

echo "== G. de kaarten"
getoetst=$((getoetst + 1))
# Gelezen met een echte HTML-lezer: wat telt zijn de DIRECTE kinderen van de
# omhulling, en dat ziet grep niet.
if python3 - "$H" > "$M/kaarten" 2>&1 <<'PY'
import sys
from html.parser import HTMLParser
LEEG = {"area", "base", "br", "col", "embed", "hr", "img", "input", "link", "meta", "source", "track", "wbr"}
class Lees(HTMLParser):
    def __init__(self):
        super().__init__()
        self.diepte = 0          # diepte binnen de omhulling (0 = erbuiten)
        self.omhullingen = 0
        self.kinderen = []       # (tag, id) van de directe kinderen
        self.delen = {}          # id van een sectie -> (tag, eerste klasse) van haar directe kinderen
    def sectie(self):
        return self.kinderen[-1][1] if self.kinderen and self.kinderen[-1][0] == "section" else None
    def handle_starttag(self, tag, attrs):
        a = dict(attrs)
        if self.diepte == 0:
            if tag == "div" and "cc-films" in (a.get("class") or "").split():
                self.omhullingen += 1
                self.diepte = 1
            return
        if self.diepte == 1:
            self.kinderen.append((tag, a.get("id")))
            if tag == "section":
                self.delen[a.get("id")] = []
        elif self.diepte == 2 and self.sectie() is not None:
            klassen = (a.get("class") or "").split()
            self.delen[self.sectie()].append((tag, klassen[0] if klassen else ""))
        if tag not in LEEG:
            self.diepte += 1
    def handle_endtag(self, tag):
        if self.diepte > 0 and tag not in LEEG:
            self.diepte -= 1
    def handle_data(self, data):
        if self.diepte == 1 and data.strip():
            self.kinderen.append(("tekst", data.strip()[:40]))
        elif self.diepte == 2 and data.strip() and self.sectie() is not None:
            self.delen[self.sectie()].append(("tekst", data.strip()[:40]))
l = Lees()
l.feed(open(sys.argv[1], encoding="utf-8").read())
verwacht = [("section", "sd-gezellig"), ("section", "gemiddelde-nerd"), ("section", "sd-nerd")]
drie = [("h2", "anchored"), ("div", "quarto-video"), ("div", "cc-film-tekst")]
print("omhullingen:", l.omhullingen, "· directe kinderen:", l.kinderen)
fout = [i for i, d in l.delen.items() if d != drie]
for i in fout:
    print(f"#{i} bestaat uit {l.delen[i]}, niet uit {drie}")
sys.exit(0 if l.omhullingen == 1 and l.kinderen == verwacht and not fout else 1)
PY
then echo "  ok    één omhulling cc-films, met direct de drie secties erin, in volgorde, en verder niets; elke sectie is kop, filmpje, tekst"
else echo "  ZAKT  de omhulling cc-films klopt niet (weg, dubbel, of andere kinderen dan de drie secties), of een sectie is niet precies kop, filmpje, .cc-film-tekst"; sed 's/^/          /' "$M/kaarten"; gezakt=$((gezakt + 1)); fi

echo "== H. de voorplaatjes"
while read -r arg; do
  case "$arg" in YT_*) continue ;; esac
  getoetst=$((getoetst + 1))
  pl="$REPO/videos/plaatjes/$arg.jpg"
  if [ -f "$pl" ] && [ "$(head -c 2 "$pl" | od -An -tx1 | tr -d ' ')" = "ffd8" ]; then
    echo "  ok    $arg heeft zijn voorplaatje in videos/plaatjes/ (een JPEG)"
  else
    echo "  ZAKT  $arg heeft geen voorplaatje in videos/plaatjes/ (haal het met: python3 _tools/filmplaatjes.py)"; gezakt=$((gezakt + 1))
  fi
done < <(command grep -oE '^\{\{< filmpje [^ ]+' "$BLADZIJ" | sed 's/.* //')

echo "== F. het menu"
getoetst=$((getoetst + 1))
if python3 - "$REPO/_quarto-nl.yml" "$REPO/_quarto-en.yml" > "$M/menu" 2>&1 <<'PY'
import re, sys
nl = open(sys.argv[1], encoding="utf-8").read()
en = open(sys.argv[2], encoding="utf-8").read()
paren = re.findall(r"-\s*href:\s*(\S+)\s*\n\s*text:\s*(.+)", nl)
woorden = [t.strip() for _, t in paren]
print("menu NL:", " · ".join(woorden))
i = woorden.index("Video's") if "Video's" in woorden else -1
ok = (i > 0 and paren[i][0] == "videos/index.qmd" and woorden[i - 1] == "Speeltjes"
      and "videos/" not in en)
sys.exit(0 if ok else 1)
PY
then echo "  ok    het menu: Video's naar videos/index.qmd, direct na Speeltjes; niet in het Engelse menu"
else echo "  ZAKT  het menu: Video's staat er niet, niet op zijn plek, of ook in het Engelse menu"; sed 's/^/          /' "$M/menu"; gezakt=$((gezakt + 1)); fi

echo
echo "$getoetst zaken getoetst, $gezakt gezakt"
[ "$gezakt" = 0 ]
