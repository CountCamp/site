#!/usr/bin/env bash
# ============================================================
# filmpje_test.sh — bijtproef voor _tools/filmpje.lua en de bladzij die het
# gebruikt (videos/index.qmd).
#
#   bash _tools/tests/filmpje_test.sh
#   FILMPJE=<kreupele filmpje.lua> bash _tools/tests/filmpje_test.sh
#   BLADZIJ=<kreupele index.qmd>   bash _tools/tests/filmpje_test.sh
#   INVULWACHT=<kreupele invulwacht.py> bash _tools/tests/filmpje_test.sh
#   VIDEOS=<kreupele kopie van videos/> bash _tools/tests/filmpje_test.sh  (zaak H)
#   Of ze bijten: bash _tools/tests/filmpje_mutatieproef.sh
#
# Spoor videopagina, 23-12-2026. Wat deze toets eist, in een wegwerpbouw:
#
#   A. NOG NIET GEÜPLOAD. {{< filmpje YT_IETS >}} geeft een kaart met
#      YT_IETS_NOG_KIEZEN erin en GEEN iframe; invulwacht --echt zakt erop (1),
#      --spook laat hem door (0) en noemt hem, met de plek waar het ID moet.
#   B. GEÜPLOAD. Een ID van 11 tekens geeft de speler op youtube-nocookie.com
#      (niet youtube.com), met title en referrerpolicy, zonder merk.
#   C. EEN TIKFOUT GEEFT EEN MERK. Een hele link, een te kort ID of een merk in
#      kleine letters: geen speler, wel een kaart met FILMPJE_ONLEESBAAR_NOG_KIEZEN
#      en een waarschuwing in de bouw; geen titel: FILMPJE_TITEL_NOG_KIEZEN.
#      invulwacht --echt zakt erop. (Niet "de bouw stopt": zie filmpje.lua.)
#   D. DE TITEL WORDT VEILIG. Een <, & of " in de titel breekt de iframe niet.
#   E. DE ECHTE BLADZIJ. videos/index.qmd, gebouwd: de drie vaste ankers
#      (#sd-gezellig, #gemiddelde-nerd, #sd-nerd) staan er elk één keer en in
#      die volgorde (Ben, 23-12: "VOOR Iedereen bovenaan lijkt me fijner..."),
#      elk met één filmpje eronder; een merk in de bron geeft zijn
#      kaart, een ingevuld ID een speler met dat ID; zonder merken in de bron
#      staat er nergens _NOG_KIEZEN op de bladzij.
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
#   H. DE ZELF GEHOSTE FILM (24-12-2026, spoor videopagina_sd_muziek). Een film
#      die nog geen YouTube-ID heeft, staat er als gewone <video> in een
#      ```{=html}-blok, in dezelfde omhulling als de speler (E en G tellen hem zo
#      als filmpje). Voor elke <video> op de gebouwde bladzij: preload="none"
#      (anders haalt elke bezoeker de hele film op), een poster, en elk bestand
#      dat hij aanwijst (src van <source>, poster) staat in videos/ in de repo
#      ÉN onder resources: in de kop van de bladzij. Waarom allebei: Quarto zegt
#      niets als zo'n bestand ontbreekt (de bouw eindigt met 0 en de speler
#      blijft zwart), en een poster neemt hij zonder resources: niet mee (gemeten
#      24-12-2026, Quarto 1.9.38). En in dezelfde kaart een creditregel
#      (div.cc-film-credit in .cc-film-tekst): de muziek staat onder CC BY, en
#      die vraagt de naamsvermelding waar de film staat.
#      En elk mp4 is faststart (24-12-2026, spoor videopagina_nerd_muziek): de
#      moov, de inhoudsopgave van het bestand, staat vóór de mdat, de beelden
#      zelf. Staat hij achteraan, dan moet de browser eerst het einde van het
#      bestand ophalen voor hij kan beginnen. Allebei de eerste mp4's hadden hem
#      achteraan, en niets zei het: de bouw niet, de speler ook niet (die doet
#      het gewoon, alleen later).
#
#   E telt de filmpjes in de bron: shortcodes én <video>-blokken, samen drie.
#   (Tot 24-12 telde hij alleen de shortcodes; toen #sd-gezellig zelf gehost
#   werd, waren dat er twee en zakte hij op een bladzij die klopte.)
#
# Afloop: 0 alles goed, 1 minstens één zaak zakt, 3 kon niet bouwen (geen quarto).
# ============================================================
set -uo pipefail
cd "$(dirname "$0")/../.."
REPO="$(pwd)"
FILMPJE="${FILMPJE:-_tools/filmpje.lua}"
BLADZIJ="${BLADZIJ:-videos/index.qmd}"
INVULWACHT="${INVULWACHT:-_tools/invulwacht.py}"
VIDEOS="${VIDEOS:-videos}"
case "$FILMPJE" in /*) ;; *) FILMPJE="$REPO/$FILMPJE" ;; esac
case "$BLADZIJ" in /*) ;; *) BLADZIJ="$REPO/$BLADZIJ" ;; esac
case "$INVULWACHT" in /*) ;; *) INVULWACHT="$REPO/$INVULWACHT" ;; esac
case "$VIDEOS" in /*) ;; *) VIDEOS="$REPO/$VIDEOS" ;; esac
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

echo "== B. geüpload"
bladzij echt '{{< filmpje aBc-12_XyZ9 titel="Proeffilm" >}}'
if bouw echt; then ok "de bladzij met een ID bouwt"; else zakt "de bladzij met een ID bouwt niet"; tail -8 "$M/bouw_echt" | sed 's/^/          /'; fi
H="$P/_site/videos/echt.html"
in_bestand "de speler staat op youtube-nocookie.com" "$H" 'src="https://www.youtube-nocookie.com/embed/aBc-12_XyZ9"'
niet_in_bestand "en niet op youtube.com" "$H" "https://www.youtube.com/embed/"
in_bestand "met een title voor de schermlezer" "$H" 'title="Proeffilm"'
in_bestand "met een referrerpolicy (anders foutcode 153)" "$H" 'referrerpolicy="strict-origin-when-cross-origin"'
in_bestand "in dezelfde omhulling als {{< video >}}" "$H" '<div class="quarto-video ratio ratio-16x9"><iframe'
niet_in_bestand "zonder merk" "$H" "_NOG_KIEZEN"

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
# attribuut weer als < (geldige HTML). Wat telt: één iframe, en zijn title is
# precies de titel, en src klopt nog (een losse " zou de iframe openbreken).
getoetst=$((getoetst + 1))
if python3 - "$P/_site/videos/teken.html" > "$M/teken" 2>&1 <<'PY'
import sys
from html.parser import HTMLParser
class Lees(HTMLParser):
    def __init__(self):
        super().__init__(); self.frames = []
    def handle_starttag(self, tag, attrs):
        if tag == "iframe": self.frames.append(dict(attrs))
l = Lees(); l.feed(open(sys.argv[1], encoding="utf-8").read())
print(l.frames)
f = l.frames
sys.exit(0 if len(f) == 1 and f[0].get("title") == 'Een <b>vette</b> & een "citaat"'
         and f[0].get("src") == "https://www.youtube-nocookie.com/embed/aBc-12_XyZ9" else 1)
PY
then echo "  ok    één iframe, de title is precies de titel, de src klopt"
else echo "  ZAKT  de titel brak de iframe"; sed 's/^/          /' "$M/teken"; gezakt=$((gezakt + 1)); fi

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
    *)    in_bestand "$arg is ingevuld: zijn speler op youtube-nocookie.com" "$H" "src=\"https://www.youtube-nocookie.com/embed/$arg\"" ;;
  esac
done < <(command grep -oE '^\{\{< filmpje [^ ]+' "$BLADZIJ" | sed 's/.* //')
# Plus de zelf gehoste films (zaak H): elk één <video ...> in de bron. Niet in de
# commentaarregels van de kop (die beginnen met #): daar staat het woord ook.
n_video=$(command grep -v '^#' "$BLADZIJ" | command grep -oE '<video[[:space:]>]' | wc -l | tr -d ' ')
if [ "$((n_film + n_video))" = 3 ]; then ok "de bron heeft drie filmpjes ($n_film van YouTube, $n_video zelf gehost)"
else zakt "de bron heeft $((n_film + n_video)) filmpjes ($n_film van YouTube, $n_video zelf gehost), niet 3"; fi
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

echo "== H. de zelf gehoste film"
getoetst=$((getoetst + 1))
# De bestanden worden gezocht in videos/ van de REPO (of $VIDEOS), niet naast
# $BLADZIJ: een kreupele kopie (mutatieproef) staat in een wegwerpmap zonder media/.
if python3 - "$H" "$BLADZIJ" "$VIDEOS" > "$M/zelf" 2>&1 <<'PY'
import os, re, struct, sys
from html.parser import HTMLParser
html_pad, bron_pad, videos = sys.argv[1:4]

def dozen(pad):
    """De dozen (atoms) op het hoogste niveau van een mp4, in volgorde: ftyp, moov, mdat, ..."""
    uit = []
    with open(pad, "rb") as f:
        f.seek(0, 2); eind = f.tell(); plek = 0
        while plek + 8 <= eind:
            f.seek(plek)
            maat, soort = struct.unpack(">I4s", f.read(8))
            if maat == 1:
                maat = struct.unpack(">Q", f.read(8))[0]
            elif maat == 0:
                maat = eind - plek
            if maat < 8:
                uit.append("?"); break
            uit.append(soort.decode("latin-1")); plek += maat
    return uit
LEEG = {"area", "base", "br", "col", "embed", "hr", "img", "input", "link", "meta", "source", "track", "wbr"}
class Lees(HTMLParser):
    def __init__(self):
        super().__init__()
        self.stapel = []      # (tag, klassen, id) van de open elementen
        self.films = []       # per <video>: {sectie, attrs, bronnen, credit}
        self.credit = set()   # id's van secties met een div.cc-film-credit in .cc-film-tekst
    def sectie(self):
        for tag, _, i in reversed(self.stapel):
            if tag == "section":
                return i
        return None
    def handle_starttag(self, tag, attrs):
        a = dict(attrs)
        klassen = (a.get("class") or "").split()
        if tag == "video":
            self.films.append({"sectie": self.sectie(), "attrs": a, "bronnen": []})
        elif tag == "source" and any(t == "video" for t, _, _ in self.stapel):
            self.films[-1]["bronnen"].append(a.get("src") or "")
        if tag == "div" and "cc-film-credit" in klassen and any("cc-film-tekst" in k for _, k, _ in self.stapel):
            self.credit.add(self.sectie())
        if tag not in LEEG:
            self.stapel.append((tag, klassen, a.get("id")))
    def handle_endtag(self, tag):
        if tag in LEEG:
            return
        while self.stapel:
            if self.stapel.pop()[0] == tag:
                break
l = Lees()
l.feed(open(html_pad, encoding="utf-8").read())
bron = open(bron_pad, encoding="utf-8").read()
kop = bron.split("\n---", 1)[0] + "\n" if bron.startswith("---") else ""
m = re.search(r"^resources:\s*\n((?:[ \t]+-[^\n]*\n)+)", kop, re.M)
bijlagen = [r.strip().lstrip("-").strip().strip("\"'") for r in m.group(1).splitlines()] if m else []
print("zelf gehoste films:", len(l.films), "· resources in de kop:", bijlagen or "geen")
fout = []
for f in l.films:
    s = "#%s" % f["sectie"]
    a = f["attrs"]
    if a.get("preload") != "none":
        fout.append(f'{s}: preload is {a.get("preload")!r}, niet "none"')
    if not a.get("poster"):
        fout.append(f"{s}: geen poster")
    if not f["bronnen"]:
        fout.append(f"{s}: geen <source src=...>")
    for pad in f["bronnen"] + ([a["poster"]] if a.get("poster") else []):
        if re.match(r"^[a-z]+:|^/", pad):
            continue       # een adres elders; daar gaat deze toets niet over
        vol = os.path.join(videos, pad)
        if not os.path.isfile(vol):
            fout.append(f"{s}: {pad} staat niet in videos/")
        elif pad.lower().endswith(".mp4"):
            d = dozen(vol)
            if "moov" not in d or "mdat" not in d or d.index("moov") > d.index("mdat"):
                fout.append(f"{s}: {pad} is niet faststart (dozen: {' '.join(d)}); "
                            "maak hem zo: ffmpeg -i X -c copy -movflags +faststart Y")
            else:
                print(f"  {s}: {pad} is faststart ({' '.join(d)})")
        if pad not in bijlagen:
            fout.append(f"{s}: {pad} staat niet onder resources: in de kop")
        print(f"  {s}: {pad}")
    if f["sectie"] not in l.credit:
        fout.append(f"{s}: geen creditregel (div.cc-film-credit in .cc-film-tekst)")
print("\n".join(fout))
sys.exit(1 if fout else 0)
PY
then echo "  ok    elke zelf gehoste film: preload none, een poster, zijn bestanden in videos/ en onder resources:, faststart, en een creditregel"
     sed -n 's/^\(zelf gehoste films:.*\)/          \1/p' "$M/zelf"
else echo "  ZAKT  een zelf gehoste film mist iets (preload, poster, een bestand in videos/ of onder resources:, faststart, of zijn creditregel)"; sed 's/^/          /' "$M/zelf"; gezakt=$((gezakt + 1)); fi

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
