#!/usr/bin/env bash
# ============================================================
# pers_en_oefenboek.sh — een Engels oefenboek bij het boek (JASP of R) uit het lab
# op de site, in de drie fasen die de wachtrij van het Engelse spoor verwacht.
# ------------------------------------------------------------
#   bash _tools/pers_en_oefenboek.sh <boek> spook      render het Engelse boek in het lab, draai
#                                                      zijn Engelse wachter, zet het met
#                                                      publish_workbook.py onder en/workbooks/<boek>/,
#                                                      zet de taalparen, de taalstukken (beide
#                                                      kanten) en de plank, en bouw en keur de spooksite
#   bash _tools/pers_en_oefenboek.sh <boek> links      de stempels, de tweelingen (taalonderdelen.py
#                                                      los --controleer) en de echte keuring op een
#                                                      verse Nederlandse bouw (publiceer_en.sh --nakijken)
#   bash _tools/pers_en_oefenboek.sh <boek> echt       publiceer_en.sh (de hele gang, afloop 0), dan
#                                                      naar_buiten.sh --nakijken
#   bash _tools/pers_en_oefenboek.sh <boek> rijregels  geen fase: de regels '#: pers_schrijft' die de
#                                                      wachtrij voor dit boek nodig heeft (zie DE RIJ)
#
#   <boek> is jasp of r: in het lab boek/oefenboeken/broertjes/<boek>/en (een eigen
#   Quarto-project), op de site en/workbooks/<boek>/, met de Nederlandse tweelingen onder
#   oefenboeken/broertjes/<boek>/. De fase is het LAATSTE woord, zoals de wachtrij een pers
#   aanroept (wachtrij_en.tsv, kolom pers: '<pers> spook', '<pers> links', '<pers> echt').
#   IN DE RIJ is de pers dus, per boek:
#       jasp (en_jasp_h4 … en_jasp_schil):  bash "$WACHTRIJ_SITE/_tools/pers_en_oefenboek.sh" jasp
#       r    (en_r_h4 … en_r_schil):        bash "$WACHTRIJ_SITE/_tools/pers_en_oefenboek.sh" r
#   Er hoeft geen hoofdstuk bij, anders dan bij pers_en_boek.sh: publish_workbook.py gooit
#   en/workbooks/<boek>/ weg en zet de hele nieuwe render neer, dus elke stap perst alles
#   wat het Engelse boek op dat moment heeft. Met de hand, in de gedeelde checkout van de
#   site, alle drie na elkaar:
#       for f in spook links echt; do bash _tools/pers_en_oefenboek.sh jasp $f || break; done
#
# WELKE SITE, WELK LAB — zoals pers_en_boek.sh
#   site  $WACHTRIJ_SITE, anders $PUBLICATIE_SITE, anders de repo van dit script.
#   lab   $WACHTRIJ_REPO als daar het Engelse boek staat, anders $PERS_LAB, anders een
#         TIJDELIJK LAB: de pers haalt origin/<hoofdtak> op in het gedeelde lab (countcamp_lab
#         naast de site), zet er een eigen schone werkboom van neer, los van elke tak
#         (`git worktree add --detach <tmp> origin/main`, in $TMPDIR, naam
#         pers_en_oefenboek_lab_<boek>_<fase>.*), werkt de hele fase daarin, en haalt hem
#         daarna weg (trap, ook bij rood en bij Ctrl-C). Hij zegt het, met het pad.
#         Waarom: het gedeelde lab heeft ongecommit werk dat niet van deze pers is. Op 5-12-2026
#         stopte de eerste pers erop: toets_en.py (toets 9, naad) telde daar drie ongetrackte
#         bestanden die niet van ons waren (.githooks/post-commit, .githooks/pre-push en een
#         OZP1-pdf) als door dit spoor aangeraakt (zetter pers_eerste). Een ongecommitte
#         Engelse bladzij daar zou publish_workbook.py laten weigeren. Het gedeelde lab zelf blijft zoals
#         het is; alleen zijn origin/<hoofdtak> schuift mee (fetch), en zijn werkboomlijst
#         heeft tijdens de fase één regel meer. Elke fase haalt opnieuw op en zet een eigen
#         werkboom: dat links en echt dezelfde lab-commit zien als spook, meten de stempels
#         (stap 4). Schoof origin/main er tussendoor, dan is links rood met "eerst fase spook".
#         Viel een run om zonder op te ruimen (kill -9), dan blijft zijn werkboom staan: de
#         volgende run noemt hem (LET OP), en weghalen doet een mens met git worktree remove.
#
# AFLOOP (huisafspraak): 0 deze fase is groen · 1 er is een gat (de regels erboven
# zeggen welk) · 2 verkeerd aangeroepen, of iets ontbreekt · 3 kon niet kijken, of
# niet gemeten. Stilte is nooit groen: elke stap zegt wat hij bekeek, met een telling.
#
# FASE SPOOK, stap voor stap
#   0. het lab bevat origin/main (lokaal gemeten, zonder netwerk): anders zet de pers
#      oude bladzijden online. In de rij is dat zo na het op main zetten; met een tijdelijk
#      lab per constructie (zojuist opgehaald, de werkboom staat erop); met PERS_LAB is
#      origin/main zo vers als de laatste fetch, en dat zegt hij.
#   1. quarto render <boek>/en in het lab. Afloop niet 0, of een regel met WARN, ERROR of
#      "Unable to resolve" in de uitvoer: een gat (dezelfde maat als en_bouw.py bouw).
#   2. de Engelse wachter van het boek, zoals zijn LEESMIJ hem draait: jasp
#      `toets_en.py --render --data` (jasp/en/LEESMIJ.md §4), r `toets_en.py --render
#      --draai` (r/en/LEESMIJ.md §5). Rood is een rode pers -- OOK bij BIJ TE WERKEN: een
#      Engelse bladzij waarvan het Nederlands sinds de vertaling veranderde, is voor die
#      wachter een gat (afloop 1), en dan staat de rij stil tot de vertaling bij is.
#      Afloop 0 zonder "geen gaten" als laatste regel telt als niet gemeten (afloop 3).
#   3. publish_workbook.py --section en/workbooks --name <boek>: stempel, teller,
#      perswacht, en de taalstukken voor de rijen die er al zijn. Hij weigert vóór hij
#      iets weggooit als de bron in het lab niet schoon is of niet bij de render hoort.
#   4. de stempels: elke bladzij onder en/workbooks/<boek>/ draagt dezelfde stempel, met
#      als lab-commit de HEAD van dit lab. Fase links en echt meten dat opnieuw: zo weten
#      ze dat fase spook voor precies deze stand van het lab gedraaid heeft.
#   5. de taalparen: per Engelse bladzij met een Nederlandse bladzij op hetzelfde relatieve
#      pad een rij `los` in _tools/taalparen.tsv, als hij er nog niet staat (een tweede
#      ronde zet er niets bij). Nieuwe rijen komen direct onder de laatste van dit boek,
#      of, voor een boek zonder rijen, in een eigen blok onderaan. Een Engelse bladzij
#      zonder Nederlandse tweeling krijgt geen rij; dat zegt hij, met naam. NA de
#      publicatie en niet ervoor: weigert publish_workbook.py, dan blijft de tabel zoals
#      hij was.
#   6. taalonderdelen.py los: knopje, hreflang en (Nederlandse kant) taalbalk op beide
#      kanten van elk nieuw paar.
#   6b. oefenwijzer.py vul: het adres van de wegwijzers in ELK Engels boekhoofdstuk
#      en/book/h<n>.html, want een oefenhoofdstuk dat landt, verandert de beste oefening
#      ("(in Dutch)" wordt Engels). Stopt de pers niet: wat hij niet kan invullen, blijft op
#      zijn vangnet, en de keuring telt het (sinds 5-12-2026, spoor wegwijzer_site).
#   7. de plank (en/workbooks/index.qmd), zie DE PLANK.
#   8. de enige Nederlandse wijziging (zie hieronder), gemeten.
#   9. publiceer_en.sh --alleen-spook: de spooksite gebouwd en gekeurd (en_bouw.py keur:
#      links, stempels, wezen, tweelingen, merken).
#
# WAT HET AANRAAKT. In de site: en/workbooks/<boek>/ (publish_workbook.py),
# _tools/taalparen.tsv (rijen erbij), de Nederlandse tweelingen onder
# oefenboeken/broertjes/<boek>/ (alleen hun taalstukken), en/workbooks/index.qmd (de
# plank), de wegwijzers in en/book/h<n>.html (alleen hun href, hreflang en "(in Dutch)";
# oefenwijzer.py vul), en -- alleen in fase echt, bij afloop 0 -- wat publiceer_en.sh dan schrijft:
# de gegenereerde en/*.html, en/libs/ en _tools/en_manifest.txt. Werkbestanden in
# _site_en_werk/pers_en_oefenboek_<boek>/ (gitignored). In het lab: alleen de render
# (boek/oefenboeken/broertjes/<boek>/en/_site/, en wat de pre-render daar vers kopieert;
# allebei gitignored) -- met een tijdelijk lab gebeurt dat in de tijdelijke werkboom, en in
# het gedeelde lab alleen een fetch van origin/<hoofdtak>. Het commit niet en pusht niet;
# dat doet de rij, of met de hand:
#     git add en _tools/taalparen.tsv oefenboeken/broertjes/<boek> _tools/en_manifest.txt && git commit
#     bash _tools/naar_buiten.sh --productie
#
# DE ENIGE NEDERLANDSE WIJZIGING is het knopje, hreflang en de taalbalk op de Nederlandse
# tweelingen. Gemeten zoals pers_en_boek.sh dat doet: haal uit elk Nederlands bestand dat
# veranderde de stukken die de wachtrij mag weglaten (taalonderdelen.py regels), en er
# staat byte voor byte wat er in de laatste commit stond. Daarbuiten mag alleen
# _tools/taalparen.tsv veranderen, en dan alleen met rijen erbij voor dit boek (en een
# commentaarblok boven een nieuw blok): de oude regels staan er allemaal nog, in dezelfde
# volgorde. En _tools/en_manifest.txt, het product van publiceer_en.sh. Elk ander verschil
# buiten en/ is een gat. Hij zegt er ook bij hoeveel tekens de wachtrij op de zwaarste
# Nederlandse bladzij weglaat: die stopt boven NEGEER_MAX_TEKENS (wachtrij.py, 4096 op
# 5-12-2026), en dat getal staat hier alleen ter vergelijking.
#
# DE RIJ, en wat er in wachtrij_en.tsv bij moet voor hij hier kan landen. De rij laat de
# pers alleen schrijven onder '#: bron_engels site' (en/*, …) en in de precieze bestanden
# van '#: pers_schrijft'. Deze pers schrijft daarbuiten in _tools/taalparen.tsv (dat valt
# onder '#: beschermd site _tools/*') en in de Nederlandse tweelingen. Zonder regels
# stopt de eerste landing op "raakt 1 beschermd(e) bestand(en) … _tools/taalparen.tsv".
# `bash _tools/pers_en_oefenboek.sh <boek> rijregels` rekent die regels uit: taalparen.tsv,
# plus elke Nederlandse bladzij van het boek die een Engelse tweeling kan krijgen (alles
# onder oefenboeken/broertjes/<boek>/ behalve site_libs/ en speeltjes/: de speeltjes van
# het Engelse boek staan op en/toys/, niet in het boek).
#   DE EERSTE PUBLICATIE VAN EEN BOEK komt ook met die regels niet door de rij. Krijgt de
#   voorpagina haar paar, dan zet _tools/taallabel.py (post-render, bij elke bouw) een
#   EN-label bij de kaart van het boek op de Nederlandse plank, oefenboeken/index.html.
#   Dat is een Nederlandse bladzij die verandert, het label staat niet in '#: nl_negeer',
#   en nl_controle stopt de rij (gemeten 5-12-2026 met de echte nl_verschil op twee
#   renders: "1 Nederlands veranderd, oefenboeken/index.html"). taallabel.py zegt dat zelf
#   al (NIET GEDEKT): "Of het label een uitzondering krijgt, beslist Ben." Spook zegt het
#   hardop (LET OP, EERSTE PUBLICATIE). Voor JASP speelt het niet meer: dat label staat er
#   sinds de publicatie met de hand van 28-11. Voor R wel: dat is zijn eerste.
#
# DE PLANK (en/workbooks/index.qmd), drie dingen, alleen als ze nog niet kloppen:
#   a. de Engelse kaart van dit boek, met link en hreflang="en", direct boven de
#      Nederlandse kaart van hetzelfde boek (BEN-notitie onderaan de plank: "WANNEER EEN
#      ENGELS OEFENBOEK LANDT"). JASP heeft hem sinds 28-11; R krijgt hem bij zijn eerste
#      publicatie. De kaart wordt AFGELEID van de Nederlandse eronder: dezelfde kop zonder
#      "(in Dutch)", de link naar <boek>/index.html, en vóór de tekst van de Nederlandse
#      kaart één zin, zoals de JASP-kaart het voordeed. (De opdracht noemde een kaart
#      "The R exercise book [planned]"; die sectie is op 24-11-2026 van de plank gehaald.)
#      Zegt de Nederlandse kaart "the book" -- het boek van de sectie, zoals de R-kaart: "The
#      book's own practice book in **R**" --, dan wordt dat de titel die de sectie linkt
#      (../book/index.qmd: *The Regressive Backbone*). Anders stond er "The English edition of
#      the book below, … The book's own practice book", en noemde "the book" in twee zinnen twee
#      boeken (zetter pers_eerste, 5-12-2026). Linkt de sectie geen titel: een gat.
#   b. de eerste zin van de plank noemt het boek (dezelfde notitie: "zet het in de eerste
#      zin van de inleiding bovenaan erbij"). Voor R: "and [the JASP practice
#      book](jasp/index.html)" wordt "and the [JASP](jasp/index.html) and [R](r/index.html)
#      practice books". Staat die zin er anders, dan is dat een gat met wat er moet.
#   c. "so far for chapters 0 to <n>" op de Engelse kaart: <n> is het hoogste hoofdstuk in
#      de zijbalk van het Engelse boek (en/_quarto.yml, section "Chapter <n> · …"), en
#      wordt bij elke publicatie opnieuw uitgerekend. Zonder dit stond na de landing van
#      H4 op de plank nog "0 to 3". Lopen de hoofdstukken niet aaneen vanaf 0: een gat.
#      Gelezen met _tools/zijbalkregel.py (", ' of zonder aanhalingstekens), en gelegd naast
#      de zijbalk die Quarto bouwde (de voorpagina uit stap 3): verschillen ze, een gat. Tot
#      10-12-2026 alleen "…", en dan was 'Chapter 7 · Ten Times "Not at All"' onzichtbaar.
#      Staat die letterlijke zin niet (meer) op de Engelse kaart, dan is dat ook een gat:
#      dan kan de pers het getal niet bijwerken, en "niets bijgewerkt" met groen liet het
#      stil verouderen. Pas je de woorden aan, pas dan het patroon hier mee aan.
#      Staan alle hoofdstukken van het Nederlands er, dan zegt hij dat "so far" weg kan;
#      dat is een zin, en die zet een mens -- en daarna is een kaart zonder "so far" groen.
#
# WEES? (r/en/LEESMIJ.md §7 punt 5: "niet nagegaan"). Nee, zolang de stempel er is:
# en_bouw.py keurt een bladzij onder en/workbooks/<naam>/ met de stempel van
# publish_workbook.py als bijlage, niet als wees (WERKBOEK_STEMPEL, spoor vb_site2,
# 28-10-2026). Gemeten 5-12-2026 in alle drie de fasen, met R en JASP erop: "verweesd: 0
# Quarto-bladzij(den) onder en/ zonder bron (… 34 uit een oefenboek)" -- 14 TS, 10 JASP,
# 10 R. Met de hand gekopieerd, zonder stempel, is hij wél een wees:
# tests/en_werkboek_lab_test.py C, "de stempel weg van de voorpagina (echt): dan is hij een wees".
#
# WAT DIT NIET DEKT. Of het goed Engels is (Mieke) en of een zin iets anders zegt dan het
# Nederlands: dat zien de wachters van het lab ook niet. De andere wachters die
# jasp/en/LEESMIJ.md §4 noemt (narekenen_en.py, getallen_4_1_en.R, proef_jasp_versie.py,
# taalnaad naad --streng, …): die draait deze pers niet -- de opdracht noemt toets_en.py,
# en de rest is van de zetter en van de poort van het lab. Of de andere plekken die het
# Engelse oefenboek noemen meegaan: die raakt deze pers niet, en sinds 5-12-2026 hoeft dat
# ook niet meer. De drie kaarten op en/book/index.qmd kiest oefenboek_kaart_en.lua bij elke
# bouw (het Engelse boek als het er is), de hoofdstukken krijgen hun adres in stap 6b, en
# en/index.qmd en en/about.qmd noemen geen toestand meer (voorstel oefenboek_wegwijzer,
# §6.1 regel 4). Wat er dan nog naar het Nederlands wijst terwijl het Engels er is, ziet de
# keuring (oefenwijzer.py, R1). INGETROKKEN 5-12-2026: "en/index.qmd zegt 'the JASP practice
# book … is in English for those first chapters too', en en/book/index.qmd wijst bij 'The
# practice books' naar de Nederlandse R- en JASP-kaarten" -- de eerste zin stond daar sinds
# 3-12 al niet meer, de tweede is het filter geworden.
#
# Ontstaan: spoor pers_oefenboek, 5-12-2026. Ben, 5-12: "publiceer per hoofstuk, niet
# wachten tot alles af is." Model: pers_en_boek.sh (en_boekpers, 25-10-2026).
# ============================================================
set -uo pipefail
case ":$PATH:" in *":$HOME/.local/bin:"*) ;; *) PATH="$HOME/.local/bin:$PATH";; esac
export PATH
HIER_REPO="$(cd "$(dirname "$0")/.." && pwd)"

zeg() { echo "$*"; }
stop() { local c="$1"; shift; echo; echo "NIET GROEN (afloop $c): $*"; exit "$c"; }

[ $# -ge 2 ] || { sed -n '4,30p' "$0" | sed 's/^# \{0,1\}//'; exit 2; }
[ $# -eq 2 ] || stop 2 "precies twee woorden: <boek> <fase> (bv. jasp spook), niet: $*"
BOEK="$1"; FASE="$2"
case "$BOEK" in
  jasp) WACHTER_OPTIES=(--render --data) ;;
  r)    WACHTER_OPTIES=(--render --draai) ;;
  *) stop 2 "het boek is jasp of r, niet '$BOEK'" ;;
esac
case "$FASE" in spook|links|echt|rijregels) ;; *) stop 2 "de fase is het laatste woord: spook, links of echt (of rijregels) — niet '$FASE'" ;; esac

SITE="${WACHTRIJ_SITE:-${PUBLICATIE_SITE:-$HIER_REPO}}"
SITE="$(cd "$SITE" 2>&1 && pwd)" || stop 2 "de site bestaat niet: ${WACHTRIJ_SITE:-${PUBLICATIE_SITE:-$HIER_REPO}}"
for f in publiceer_en.sh publish_workbook.py taalonderdelen.py taalparen.tsv en_bouw.py; do
  [ -f "$SITE/_tools/$f" ] || stop 2 "$SITE is geen site met een Engelse schil (_tools/$f ontbreekt)"
done
EN_DOEL="en/workbooks/$BOEK"
NL_MAP="oefenboeken/broertjes/$BOEK"
[ -d "$SITE/$NL_MAP" ] || stop 2 "het Nederlandse boek staat niet in de site ($NL_MAP/) — zonder dat zijn er geen tweelingen"

# ------------------------------------------------------------- rijregels ----
# Geen fase en geen lab: alleen de site. Vóór de rest, zodat hij ook werkt waar geen lab is.
if [ "$FASE" = rijregels ]; then
  python3 - "$SITE" "$BOEK" <<'PY'
import os, sys
site, boek = sys.argv[1:3]
nl_map = f"oefenboeken/broertjes/{boek}"
wortel = os.path.join(site, nl_map)
overslaan = ("site_libs", "libs", "speeltjes")
paden = []
for dp, dirs, fs in os.walk(wortel):
    if os.path.samefile(dp, wortel):
        dirs[:] = [d for d in dirs if d not in overslaan]
    dirs.sort()
    for f in sorted(fs):
        if f.endswith(".html"):
            paden.append(os.path.relpath(os.path.join(dp, f), site).replace(os.sep, "/"))
if not paden:
    print(f"# geen enkele .html onder {nl_map}/ — niets uitgerekend", file=sys.stderr)
    sys.exit(3)
print(f"# '#: pers_schrijft' voor _tools/pers_en_oefenboek.sh {boek} — uitgerekend door die pers (rijregels)")
print(f"# uit de site: taalparen.tsv, en de {len(paden)} Nederlandse bladzij(den) onder {nl_map}/ die een")
print(f"# Engelse tweeling kunnen krijgen (zonder {', '.join(d + '/' for d in overslaan)}).")
print("#: pers_schrijft\tsite\t_tools/taalparen.tsv")
for p in paden:
    print(f"#: pers_schrijft\tsite\t{p}")
PY
  exit $?
fi

# ---- tekenset: begin (23-12-2026, spoor notatiewacht_bedraden) ---------------
# Hetzelfde blok als countcamp_lab/boek/publiceer.sh r61-95 (18-12-2026, spoor
# h8_render), om dezelfde reden. Deze pers rendert het Engelse oefenboek in het lab,
# en het R-boek draait R (toets_en.py --render --draai). Een kale ssh of een
# zettershell geeft US-ASCII -- in een zettershell op broodje gemeten op 23-12:
# `locale charmap` gaf US-ASCII -- en quarto geeft die door aan R. R zet dan −, × en
# – als hun bytes op de bladzij (<e2><88><92>0.6) en maakt van é stil 'e; zo ging
# H1 op 17-12 live. De notatiewacht vangt dat achteraf (naar_buiten.sh, de Actions);
# dit voorkomt het. Na de rijregels: die renderen niets, en hun uitvoer gaat de
# wachtrij in. Getoetst door _tools/tests/pers_tekenset_test.sh.
TEKENSET_WAS="$(locale charmap 2>&1)"
if [ "$TEKENSET_WAS" = "UTF-8" ]; then
  echo "tekenset: UTF-8, ongemoeid"
else
  TEKENSET_UTF8=""
  for kandidaat in C.UTF-8 en_US.UTF-8 nl_NL.UTF-8; do
    if [ "$(LC_ALL="$kandidaat" locale charmap 2>&1)" = "UTF-8" ]; then
      TEKENSET_UTF8="$kandidaat"; break
    fi
  done
  if [ -z "$TEKENSET_UTF8" ]; then
    echo "BLIND: de tekenset is $TEKENSET_WAS en er is geen UTF-8-locale te vinden"
    echo "       (geprobeerd: C.UTF-8, en_US.UTF-8, nl_NL.UTF-8). R zou é, − en ×"
    echo "       verminken; er gaat niets de deur uit."
    exit 3
  fi
  # LC_ALL gaat boven LC_CTYPE; staat hij, dan moet hij zelf om.
  if [ -n "${LC_ALL:-}" ]; then
    export LC_ALL="$TEKENSET_UTF8"
    echo "tekenset: $TEKENSET_WAS -> LC_ALL=$TEKENSET_UTF8 gezet door de pers"
  else
    export LC_CTYPE="$TEKENSET_UTF8"
    echo "tekenset: $TEKENSET_WAS -> LC_CTYPE=$TEKENSET_UTF8 gezet door de pers"
  fi
fi
# ---- tekenset: eind -----------------------------------------------------------

is_lab() { [ -f "$1/boek/oefenboeken/broertjes/$BOEK/en/_quarto.yml" ] && [ -f "$1/boek/oefenboeken/broertjes/$BOEK/en/_tools/toets_en.py" ]; }
# Zonder WACHTRIJ_REPO (met het Engelse boek erin) en zonder PERS_LAB: een eigen tijdelijke,
# schone werkboom van het gedeelde lab, op origin/<hoofdtak> zoals die NU is (zie WELK LAB).
GEDEELD=""; TIJDELIJK=""; LAB_WAAROM=""
ruim_lab_op() {
  [ -n "$TIJDELIJK" ] || return 0
  local uit
  if uit="$(git -C "$GEDEELD" worktree remove --force "$TIJDELIJK" 2>&1)"; then
    zeg "  tijdelijk lab opgeruimd: $TIJDELIJK (git worktree remove)"
  elif [ -d "$TIJDELIJK" ] && [ -z "$(ls -A "$TIJDELIJK")" ] && rmdir "$TIJDELIJK"; then
    zeg "  tijdelijk lab opgeruimd: $TIJDELIJK (lege map; de werkboom kwam er nooit)"
  else
    zeg "  LET OP: tijdelijk lab NIET opgeruimd: $TIJDELIJK — ${uit:0:200}"
    zeg "  ruim op met: git -C $GEDEELD worktree remove --force $TIJDELIJK"
  fi
}
if [ -n "${WACHTRIJ_REPO:-}" ] && is_lab "$WACHTRIJ_REPO"; then LAB="$WACHTRIJ_REPO"; LAB_WAAROM="WACHTRIJ_REPO"
elif [ -n "${PERS_LAB:-}" ]; then LAB="$PERS_LAB"; LAB_WAAROM="PERS_LAB"
else
  GEDEELD="$(dirname "$SITE")/countcamp_lab"
  uit="$(git -C "$GEDEELD" rev-parse --git-dir 2>&1)" \
    || stop 2 "het gedeelde lab $GEDEELD is geen git-repo (${uit:0:200}) — zet PERS_LAB"
  hoofd="$(git -C "$GEDEELD" symbolic-ref --quiet --short refs/remotes/origin/HEAD 2>&1)" && hoofd="${hoofd#origin/}" || hoofd=main
  uit="$(git -C "$GEDEELD" fetch --quiet origin "+refs/heads/$hoofd:refs/remotes/origin/$hoofd" 2>&1)" \
    || stop 3 "origin/$hoofd ophalen in het gedeelde lab $GEDEELD lukte niet — kon niet kijken wat er op origin/$hoofd staat: ${uit:0:300}"
  kop="$(git -C "$GEDEELD" rev-parse --verify --quiet "refs/remotes/origin/$hoofd^{commit}")" \
    || stop 3 "het gedeelde lab $GEDEELD heeft na het ophalen geen origin/$hoofd"
  # Andere tijdelijke labs van deze pers: een run die nu loopt (de andere fase of het andere
  # boek), of een die omviel voor hij kon opruimen. Niet weghalen -- alleen zeggen.
  achter=""; achter_fout=""
  if lijst="$(git -C "$GEDEELD" worktree list --porcelain 2>&1)"; then
    achter="$(printf '%s\n' "$lijst" | sed -n 's/^worktree \(.*\/pers_en_oefenboek_lab_[^/]*\)$/\1/p')"
  else
    achter_fout="${lijst:0:150}"
  fi
  TMP_BASIS="${TMPDIR:-/tmp}"; TMP_BASIS="${TMP_BASIS%/}"
  trap ruim_lab_op EXIT
  trap 'exit 129' HUP; trap 'exit 130' INT; trap 'exit 143' TERM
  TIJDELIJK="$(mktemp -d "$TMP_BASIS/pers_en_oefenboek_lab_${BOEK}_${FASE}.XXXXXX")" \
    || stop 3 "geen tijdelijke map te maken in $TMP_BASIS"
  uit="$(git -C "$GEDEELD" worktree add --quiet --detach "$TIJDELIJK" "$kop" 2>&1)" \
    || stop 3 "de tijdelijke werkboom van het gedeelde lab kwam er niet (git worktree add): ${uit:0:300}"
  LAB="$TIJDELIJK"
  LAB_WAAROM="tijdelijke schone werkboom van $GEDEELD op origin/$hoofd, zojuist opgehaald; weg na deze fase"
fi
is_lab "$LAB" || stop 2 "geen Engels $BOEK-oefenboek gevonden in $LAB (boek/oefenboeken/broertjes/$BOEK/en/_quarto.yml en _tools/toets_en.py) — zet PERS_LAB"
LAB="$(cd "$LAB" && pwd)"
BOEKMAP="$LAB/boek/oefenboeken/broertjes/$BOEK/en"
RENDER="$BOEKMAP/_site"
LAB_KOP="$(git -C "$LAB" rev-parse HEAD 2>&1)" || stop 3 "git kent de kop van het lab niet: $LAB_KOP"
IN_RIJ=nee; [ -n "${WACHTRIJ_FASE:-}" ] && IN_RIJ=ja
WERK="$SITE/_site_en_werk/pers_en_oefenboek_$BOEK"
mkdir -p "$WERK" || stop 3 "de werkmap $WERK kon niet gemaakt worden"

zeg "== pers_en_oefenboek.sh $BOEK $FASE"
zeg "  site: $SITE"
zeg "  lab:  $LAB  (kop ${LAB_KOP:0:12})$( [ "$IN_RIJ" = ja ] && echo "   (in de wachtrij, stap ${WACHTRIJ_STAP:-?})")"
zeg "        via $LAB_WAAROM"
if [ -n "$TIJDELIJK" ]; then
  zeg "  tijdelijk lab: $TIJDELIJK"
  zeg "        het gedeelde lab zelf ($GEDEELD) blijft zoals het is, met wat er ongecommit in ligt;"
  zeg "        alleen zijn origin/$hoofd is bijgewerkt (git fetch) en zijn werkboomlijst heeft deze fase één regel meer"
  if [ -n "$achter" ]; then
    zeg "  LET OP: nog $(printf '%s\n' "$achter" | wc -l | tr -d ' ') ander(e) tijdelijk(e) lab(s) van deze pers in de werkboomlijst — een run die nu loopt, of een die omviel voor hij kon opruimen:"
    printf '%s\n' "$achter" | sed 's/^/        /'
  fi
  [ -z "$achter_fout" ] || zeg "  NIET GEKEKEN of er andere tijdelijke labs van deze pers staan (git worktree list: $achter_fout)"
fi
zeg "  boek: boek/oefenboeken/broertjes/$BOEK/en  ->  $EN_DOEL/   (Nederlands: $NL_MAP/)"

# ---- de stempels: alle bladzijden van dit oefenboek, van deze lab-commit ------
keur_stempels() {
  python3 - "$SITE" "$BOEK" "$LAB_KOP" <<'PY'
import os, re, sys
site, boek, kop = sys.argv[1:4]
sys.path.insert(0, os.path.join(site, "_tools"))
import en_bouw
doel = f"en/workbooks/{boek}"
wortel = os.path.join(site, doel)
if not os.path.isdir(wortel):
    print(f"  {doel}/: staat niet in de site"); sys.exit(1)
bladz = sorted(os.path.relpath(os.path.join(dp, f), site).replace(os.sep, "/")
               for dp, _d, fs in os.walk(wortel) for f in fs if f.endswith(".html"))
if not bladz:
    print(f"  {doel}/: geen enkele .html"); sys.exit(1)
fout, stempels = [], {}
for p in bladz:
    t = open(os.path.join(site, p), encoding="utf-8", errors="replace").read()
    ja, reden = en_bouw.uit_een_werkboek(p, t)
    if not ja:
        fout.append(reden or f"{p}: draagt geen stempel van publish_workbook.py"); continue
    stempels.setdefault(t.rstrip().rsplit("\n", 1)[-1].strip(), []).append(p)
if len(stempels) > 1:
    fout.append(f"{len(stempels)} verschillende stempels in {doel}/ — twee publicaties door elkaar")
for regel, wie in stempels.items():
    c = re.search(r"lab-commit=([0-9a-f]{40})", regel).group(1)
    if c != kop:
        fout.append(f"{wie[0]} (en {len(wie) - 1} andere): lab-commit {c[:12]}…, de kop van het lab is {kop[:12]}… — "
                    f"deze bladzijden zijn niet van deze stand van het lab (eerst fase spook)")
regel = next(iter(stempels)) if stempels else ""
geleverd = re.search(r"geleverd=(\S+)", regel).group(1) if regel else "?"
print(f"  {len(bladz)} bladzij(den) onder {doel}/, {sum(map(len, stempels.values()))} met de stempel van "
      f"publish_workbook.py; {len(stempels)} verschillende stempel(s), de kop van het lab is {kop[:12]}…, "
      f"geleverd {geleverd} — bv. {bladz[0]}")
for f in fout:
    print("    - " + f)
sys.exit(1 if fout else 0)
PY
}

# ---- de taalparen: een rij per Engelse bladzij met een Nederlandse tweeling ------
zet_taalparen() {
  python3 - "$SITE" "$BOEK" "$(date '+%-d-%-m-%Y')" <<'PY'
import os, sys
site, boek, vandaag = sys.argv[1:4]
sys.path.insert(0, os.path.join(site, "_tools"))
import taalonderdelen as TO
en_map, nl_map = f"en/workbooks/{boek}", f"oefenboeken/broertjes/{boek}"
try:
    tabel = TO.paren()
except SystemExit as e:
    print(f"  {e}\n  taalparen.tsv is niet te lezen — niets veranderd"); sys.exit(3)
wortel = os.path.join(site, en_map)
en = []
for dp, dirs, fs in os.walk(wortel):
    if os.path.samefile(dp, wortel):
        dirs[:] = [d for d in dirs if d not in ("libs", "common")]
    dirs.sort()
    en += [os.path.relpath(os.path.join(dp, f), site).replace(os.sep, "/") for f in sorted(fs) if f.endswith(".html")]
if not en:
    print(f"  geen enkele Engelse bladzij onder {en_map}/ — niets om te koppelen"); sys.exit(1)
per_en = {p["en"]: p for p in tabel}
per_nl = {p["nl"]: p for p in tabel}
nieuw, al, zonder, fout = [], [], [], []
for e in en:
    n = nl_map + e[len(en_map):]
    if not os.path.isfile(os.path.join(site, n)):
        zonder.append(e); continue
    p = per_en.get(e) or per_nl.get(n)
    if p is None:
        nieuw.append((n, e))
    elif (p["nl"], p["en"], p["wissel"]) == (n, e, "los"):
        al.append(e)
    else:
        fout.append(f"{n} ↔ {e}: de tabel heeft al {p['nl']} ↔ {p['en']} ({p['wissel']})")
print(f"  {len(en)} Engelse bladzij(den) onder {en_map}/: {len(al)} met hun rij al in taalparen.tsv, "
      f"{len(nieuw)} erbij, {len(zonder)} zonder Nederlandse bladzij op hetzelfde pad, {len(fout)} in de weg")
for n, e in nieuw:
    print(f"    + {n}\t{e}\tlos")
for e in zonder:
    print(f"    geen tweeling (geen rij): {e} — {nl_map + e[len(en_map):]} bestaat niet")
for f in fout:
    print(f"    - IN DE WEG: {f}")
if fout:
    sys.exit(1)
if not nieuw:
    sys.exit(0)
if any(n == f"{nl_map}/index.html" for n, _e in nieuw):
    print(f"  LET OP, EERSTE PUBLICATIE: de voorpagina krijgt haar paar, en dan zet taallabel.py bij de volgende bouw een "
          f"EN-label op de Nederlandse plank (oefenboeken/index.html, bij de kaart van dit boek). De wachtrij laat dat niet "
          f"door: het label staat niet in '#: nl_negeer' (taallabel.py, NIET GEDEKT). Land deze publicatie met de hand, of "
          f"laat Ben beslissen over een uitzondering; volgende publicaties van dit boek raken de plank niet meer.")
regels = open(TO.PAREN, encoding="utf-8").read().splitlines()
laatste = None
for i, r in enumerate(regels):
    v = r.split("\t")
    if not r.lstrip().startswith("#") and len(v) >= 2 and v[1].strip().startswith(en_map + "/"):
        laatste = i
erbij = [f"{n}\t{e}\tlos" for n, e in nieuw]
if laatste is not None:
    regels[laatste + 1:laatste + 1] = erbij
    waar = f"onder de laatste rij van dit boek (regel {laatste + 1})"
else:
    kop = [f"# Het Engelse {boek.upper()}-oefenboek (_tools/pers_en_oefenboek.sh {boek}, {vandaag}): elke",
           f"# bladzij die het lab in boek/oefenboeken/broertjes/{boek}/en/ bouwt, met de Nederlandse bladzij op",
           f"# hetzelfde relatieve pad onder {nl_map}/. Beide kanten kant-en-klaar uit het lab, dus `los`.",
           f"# Deze rijen zet de pers zelf, uitgerekend uit wat hij in {en_map}/ neerzet; niet met de hand bijhouden."]
    regels += kop + erbij
    waar = "in een nieuw blok onderaan"
open(TO.PAREN, "w", encoding="utf-8").write("\n".join(regels) + "\n")
try:
    TO.paren()
except SystemExit as e:
    print(f"  na het bijzetten is taalparen.tsv niet meer te lezen: {e}"); sys.exit(1)
print(f"  {len(nieuw)} rij(en) in _tools/taalparen.tsv gezet, {waar}")
PY
}

# ---- de plank: kaart, eerste zin, en het hoogste hoofdstuk op de kaart ----------
zet_plank() {
  python3 - "$SITE" "$BOEK" "$BOEKMAP" "$(date '+%-d-%-m-%Y')" <<'PY'
import os, re, sys
site, boek, boekmap, vandaag = sys.argv[1:5]
sys.path.insert(0, os.path.join(site, "_tools"))
import zijbalkregel as Z
PLANK = "en/workbooks/index.qmd"
pad = os.path.join(site, PLANK)
oud = open(pad, encoding="utf-8").read()
fout, gedaan = [], []

# Uit de YAML, met ", ' of zonder aanhalingstekens (zijbalkregel.py). Tot 10-12-2026 alleen
# "…": 'Chapter 7 · Ten Times "Not at All"' was onzichtbaar, en en_jasp_h7 zette groen
# "0 to 6" op de plank terwijl H7 online stond (spoor plank_quotes).
en_h = Z.hoofdstukken_yml(os.path.join(boekmap, "_quarto.yml"), "Chapter ")
nl_h = Z.hoofdstukken_yml(os.path.join(os.path.dirname(boekmap), "_quarto.yml"), "H")
print(f"  hoofdstukken in de zijbalk: Engels {len(en_h)} ({', '.join(map(str, en_h)) or 'geen'}), "
      f"Nederlands {len(nl_h)} (0–{max(nl_h) if nl_h else '?'})")
# En naast wat Quarto van dezelfde YAML bouwde: de voorpagina die stap 3 net neerzette. Quarto
# ontleedt de YAML echt; zijn ze het oneens, dan leest de pers de zijbalk verkeerd, en dan
# zou het getal op de plank stil verkeerd zijn -- zoals bij en_jasp_h7. Alleen Engels: het
# Nederlandse boek op de site is niet uit deze render, en mag achter het lab lopen.
gebouwd = Z.hoofdstukken_gebouwd(site, boek, "en")
if gebouwd is None:
    print(f"    - {Z.voorpagina(boek, 'en')} staat er niet — kon de zijbalk niet naast Quarto's leggen"); sys.exit(3)
if gebouwd != en_h:
    print(f"    - de zijbalk in _quarto.yml geeft Engels {en_h}, de gebouwde zijbalk van {Z.voorpagina(boek, 'en')} "
          f"{gebouwd}: de pers leest de YAML anders dan Quarto (zie WAT DIT NIET DEKT in _tools/zijbalkregel.py) — "
          f"het getal op de plank zou dan niet kloppen"); sys.exit(1)
print(f"  gebouwde zijbalk ({Z.voorpagina(boek, 'en')}): dezelfde {len(gebouwd)} hoofdstukken")
if not en_h or en_h != list(range(max(en_h) + 1)):
    print(f"    - de Engelse hoofdstukken lopen niet aaneen vanaf 0 ({en_h}) — 'so far for chapters 0 to n' "
          f"klopt dan niet; zet de kaartzin met de hand"); sys.exit(1)
hoogste = max(en_h)

def zonder_commentaar(t):
    # Commentaar wordt spaties (regelovergangen blijven), zodat posities en regels blijven kloppen.
    return re.sub(r"<!--.*?-->", lambda m: re.sub(r"[^\n]", " ", m.group(0)), t, flags=re.S)

t = oud
regels = t.split("\n")
schoon = zonder_commentaar(t).split("\n")
eigen = re.compile(r"^### \[[^\]]*\]\(" + re.escape(boek) + r"/index\.html\)\{hreflang=\"en\"\}")
nl_kop = re.compile(r"^### \[([^\]]*) \(in Dutch\)( →)?\]\(\.\./\.\./oefenboeken/broertjes/" + re.escape(boek)
                    + r"/index\.html\)\{hreflang=\"nl\"\}(.*)$")
i_eigen = next((i for i, r in enumerate(schoon) if eigen.match(r)), None)
# a. de kaart
if i_eigen is None:
    i_nl = next((i for i, r in enumerate(schoon) if nl_kop.match(r)), None)
    if i_nl is None:
        print(f"    - {PLANK}: geen Engelse kaart voor {boek}, en ook geen Nederlandse kaart om hem van af te leiden "
              f"(### [… (in Dutch) →](../../oefenboeken/broertjes/{boek}/index.html){{hreflang=\"nl\"}})"); sys.exit(1)
    m = nl_kop.match(schoon[i_nl])
    tekst = schoon[i_nl + 1].strip()
    i_blok = next((i for i in range(i_nl, -1, -1) if re.match(r"^::: \{\.cc-boek[^}]*\}\s*$", schoon[i])), None)
    if i_blok is None or not tekst or tekst.startswith(":::"):
        print(f"    - {PLANK}: de Nederlandse kaart van {boek} (regel {i_nl + 1}) heeft niet de vorm "
              f"'::: {{.cc-boek}}' / kop / één regel tekst; zet de Engelse kaart met de hand"); sys.exit(1)
    # "the book" in de tekst van een kaart onder "With the book" is het boek van die sectie (de
    # R-kaart: "The book's own practice book in **R**"). Na de eerste zin "The English edition of
    # the book below" betekent hetzelfde woord dan twee dingen; daarom wordt het de titel die de
    # sectie zelf linkt (../book/index.qmd), gezocht tussen de kop van de sectie en de kaart.
    vervangen = ""
    if re.search(r"\b[Tt]he book\b", tekst):
        i_sectie = next((i for i in range(i_nl, -1, -1) if schoon[i].startswith("## ")), 0)
        titel = next((mm.group(1) for i in range(i_sectie, i_nl)
                      for mm in [re.search(r"\[(\*[^\]]+\*)\]\(\.\./book/index\.qmd\)", schoon[i])] if mm), None)
        if titel is None:
            print(f"    - {PLANK}: de Nederlandse kaart van {boek} zegt \"the book\", en de sectie erboven (regel "
                  f"{i_sectie + 1}) linkt geen titel naar ../book/index.qmd om dat door te vervangen; na \"The English "
                  f"edition of the book below\" zou \"the book\" twee dingen zijn — zet de Engelse kaart met de hand"); sys.exit(1)
        vervangen = f"; \"the book\" in de tekst van de Nederlandse kaart werd {titel}"
        tekst = re.sub(r"\b[Tt]he book\b", titel, tekst)
    blok = [schoon[i_blok].rstrip(),
            f"<!-- BEN (pers_oefenboek, {vandaag}): de kaart van het Engelse oefenboek, gezet door",
            f"     _tools/pers_en_oefenboek.sh {boek} bij zijn eerste publicatie, volgens de notitie onderaan deze",
            "     plank (\"WANNEER EEN ENGELS OEFENBOEK LANDT\") en op het model van de JASP-kaart: de kop van de",
            "     Nederlandse kaart eronder zonder \"(in Dutch)\", en één zin vóór haar tekst. Die zin is van de",
            "     zetter, niet van Ben; het getal erin rekent de pers bij elke publicatie uit de zijbalk van het",
            f"     Engelse boek (lab boek/oefenboeken/broertjes/{boek}/en/_quarto.yml) -- niet met de hand bijwerken.",
            "     Zegt de Nederlandse kaart \"the book\" (het boek van deze sectie), dan staat hier de titel die de",
            "     sectie linkt: na \"the book below\" (de kaart eronder) zou hetzelfde woord twee boeken noemen",
            "     (zetter pers_eerste, 5-12-2026). -->"]
    kaart_kop = f"### [{m.group(1)}{m.group(2) or ''}]({boek}/index.html){{hreflang=\"en\"}}{m.group(3)}"
    kaart_tekst = f"The English edition of the book below, so far for chapters 0 to {hoogste}. {tekst}"
    blok += [kaart_kop, kaart_tekst, ":::", ""]
    regels[i_blok:i_blok] = blok
    gedaan.append(f"kaart gezet boven de Nederlandse kaart (regel {i_blok + 1}): {kaart_kop}")
    gedaan.append(f"kaarttekst: {kaart_tekst}{vervangen}")
    t = "\n".join(regels)
    regels = t.split("\n")
    schoon = zonder_commentaar(t).split("\n")
    i_eigen = next(i for i, r in enumerate(schoon) if eigen.match(r))
else:
    print(f"  kaart: staat er (regel {i_eigen + 1}): {regels[i_eigen].strip()[:100]}")
# c. het hoogste hoofdstuk op de kaart
kaart = regels[i_eigen + 1]
zin = re.search(r"so far for chapters 0 to (\d+)", kaart)
alles = bool(nl_h) and set(nl_h) <= set(en_h)
if not zin and alles and "so far" not in kaart:
    print(f"  kaartzin: geen 'so far' meer, en alle {len(nl_h)} hoofdstukken van het Nederlands staan er in het Engels — klopt")
elif not zin:
    # Dit patroon is het enige wat de pers bijwerkt. Past de kaart er niet meer op (iemand
    # herschreef de zin), dan zou het getal stil blijven staan op wat het was: rood, niet groen.
    fout.append(f"{PLANK} regel {i_eigen + 2}: de Engelse kaart van {boek} zegt niet 'so far for chapters 0 to <n>', "
                f"het enige wat deze pers kan bijwerken (het hoogste Engelse hoofdstuk is nu {hoogste}) — zet die "
                f"woorden terug, of pas het patroon in de pers aan: {kaart.strip()[:140]}")
elif int(zin.group(1)) == hoogste:
    print(f"  kaartzin: 'so far for chapters 0 to {hoogste}' klopt")
else:
    regels[i_eigen + 1] = kaart[:zin.start(1)] + str(hoogste) + kaart[zin.end(1):]
    gedaan.append(f"kaartzin: 'so far for chapters 0 to {zin.group(1)}' werd '… 0 to {hoogste}'")
    t = "\n".join(regels)
    schoon = zonder_commentaar(t).split("\n")
if alles and zin:
    print(f"  LET OP: alle {len(nl_h)} hoofdstukken van het Nederlands staan er in het Engels; 'so far' op de kaart "
          f"kan weg — dat is een zin, en die zet een mens")
# b. de eerste zin
i_in = next((i for i, r in enumerate(schoon) if "are in English." in r and not r.startswith("#")), None)
if i_in is None:
    fout.append(f"{PLANK}: geen inleiding met 'are in English.' gevonden — zet het boek met de hand in de eerste zin")
elif f"]({boek}/index.html)" in schoon[i_in]:
    print(f"  inleiding: noemt het boek al (regel {i_in + 1})")
else:
    regels = t.split("\n")
    van = "and [the JASP practice book](jasp/index.html), under *With the book*, are in English."
    naar = "and the [JASP](jasp/index.html) and [R](r/index.html) practice books, under *With the book*, are in English."
    if boek == "r" and van in regels[i_in]:
        regels[i_in] = regels[i_in].replace(van, naar)
        t = "\n".join(regels)
        gedaan.append(f"inleiding (regel {i_in + 1}): '{van[:45]}…' werd '{naar[:60]}…'")
    else:
        fout.append(f"{PLANK} regel {i_in + 1}: de eerste zin noemt {boek}/index.html niet, en heeft niet de vorm "
                    f"die deze pers kent — zet het boek er met de hand in (notitie onderaan de plank)")
for g in gedaan:
    print("  " + g)
for f in fout:
    print("    - " + f)
if t != oud:
    open(pad, "w", encoding="utf-8").write(t)
    print(f"  {PLANK}: {len(gedaan)} wijziging(en) geschreven")
elif not fout:
    print(f"  {PLANK}: klopte al, niets geschreven")
sys.exit(1 if fout else 0)
PY
}

# ---- de enige Nederlandse wijziging: de taalstukken, en rijen in taalparen.tsv ----
# Gemeten op git status (ongetrackt meegeteld), zoals keur_nederlands in pers_en_boek.sh.
keur_nederlands() {
  python3 - "$SITE" "$BOEK" <<'PY'
import os, re, subprocess, sys
site, boek = sys.argv[1:3]
sys.path.insert(0, os.path.join(site, "_tools"))
import taalonderdelen as TO
en_map, nl_map = f"en/workbooks/{boek}", f"oefenboeken/broertjes/{boek}"
r = subprocess.run(["git", "-C", site, "status", "--porcelain=v1", "-z", "--untracked-files=all"],
                   capture_output=True, text=True)
if r.returncode != 0:
    print(f"  Nederlands: git status liep vast — kon niet kijken: {r.stderr.strip()[:200]}"); sys.exit(3)
paden = [e[3:] for e in r.stdout.split("\0") if len(e) > 3]
nl = sorted(p for p in paden if not (p == "en" or p.startswith("en/") or p == "_tools/en_manifest.txt"))
try:
    tweeling = {p["nl"] for p in TO.paren() if p["wissel"] == "los" and p["nl"].startswith(nl_map + "/")
                and p["en"].startswith(en_map + "/")}
except SystemExit as e:
    print(f"  Nederlands: taalparen.tsv is niet te lezen — kon niet kijken: {e}"); sys.exit(3)
regexen = [rx for _n, rx in TO.negeer_regexen()]
def zonder(t):
    weg = 0
    for rx in regexen:
        weg += sum(len(m.group(0)) for m in re.finditer(rx, t))
        t = re.sub(rx, "", t)
    return t, weg
def head(p):
    o = subprocess.run(["git", "-C", site, "show", f"HEAD:{p}"], capture_output=True, text=True)
    return o.stdout if o.returncode == 0 else None
fout, zwaarst, n_rijen = [], (0, ""), 0
for p in nl:
    oud = head(p)
    if p == "_tools/taalparen.tsv":
        if oud is None:
            fout.append(f"{p}: staat niet in HEAD"); continue
        a, b = oud.splitlines(), open(os.path.join(site, p), encoding="utf-8").read().splitlines()
        rij = re.compile(re.escape(nl_map) + r"/(\S+\.html)\t" + re.escape(en_map) + r"/(\S+\.html)\tlos")
        i, erbij_fout = 0, []
        for regel in b:
            if i < len(a) and regel == a[i]:
                i += 1; continue
            m = rij.fullmatch(regel)
            if m and m.group(1) == m.group(2):
                n_rijen += 1
            elif not (regel.startswith("#") or not regel.strip()):
                erbij_fout.append(regel)
        if i != len(a):
            fout.append(f"{p}: een regel die in HEAD stond, is weg of veranderd (regel {i + 1}: {a[i][:80]!r})")
        for regel in erbij_fout:
            fout.append(f"{p}: een regel erbij die geen rij voor dit boek is: {regel[:100]!r}")
        continue
    if p not in tweeling:
        fout.append(f"{p}: veranderde buiten en/, en deze pers raakt daar alleen de Nederlandse tweelingen van {boek} "
                    f"en rijen in _tools/taalparen.tsv (ligt er ander werk in deze checkout? draai de pers op een schone)")
        continue
    if oud is None:
        fout.append(f"{p}: staat niet in HEAD — een nieuwe Nederlandse bladzij maakt deze pers nooit"); continue
    nu = open(os.path.join(site, p), encoding="utf-8").read()
    (a, weg), (b, _w) = zonder(nu), zonder(oud)
    if a != b:
        fout.append(f"{p}: verschilt van HEAD in meer dan de taalstukken (knopje, hreflang, taalbalk)")
    zwaarst = max(zwaarst, (weg, p))
print(f"  Nederlands: {len(nl)} bestand(en) buiten en/ veranderd, {len(fout)} meer dan toegestaan"
      + (f" — bv. {nl[0]}" if nl else "")
      + (f"; {n_rijen} rij(en) erbij in _tools/taalparen.tsv" if "_tools/taalparen.tsv" in nl else ""))
if zwaarst[1]:
    print(f"  zwaarste Nederlandse bladzij voor de wachtrij: {zwaarst[1]}, {zwaarst[0]} tekens taalstukken "
          f"(de rij stopt boven NEGEER_MAX_TEKENS, 4096 in wachtrij.py op 5-12-2026)")
for f in fout:
    print("    - " + f)
sys.exit(1 if fout else 0)
PY
}

case "$FASE" in
# ------------------------------------------------------------------ spook ----
spook)
  zeg; zeg "-- 0. het lab bevat origin/main (lokaal gemeten, zonder netwerk)"
  hoofd="$(git -C "$LAB" symbolic-ref --quiet --short refs/remotes/origin/HEAD 2>&1)" && hoofd="${hoofd#origin/}" || hoofd=main
  if ! git -C "$LAB" rev-parse --verify --quiet "origin/$hoofd^{commit}" >/dev/null; then
    [ "$IN_RIJ" = ja ] && stop 3 "het lab heeft geen origin/$hoofd — kon niet meten of deze werkkopie bij is"
    zeg "  NIET GEMETEN: het lab heeft geen origin/$hoofd (buiten de rij: verder, maar dit is geen bewijs dat het lab bij is)"
  elif git -C "$LAB" merge-base --is-ancestor "origin/$hoofd" HEAD; then
    if [ -n "$TIJDELIJK" ]; then vers=" — zojuist opgehaald; de tijdelijke werkboom staat erop"
    elif [ "$IN_RIJ" = ja ]; then vers=""
    else vers=" — zo vers als de laatste fetch in dit lab"; fi
    zeg "  HEAD ($(git -C "$LAB" rev-parse --short HEAD)) bevat origin/$hoofd ($(git -C "$LAB" rev-parse --short "origin/$hoofd"))$vers"
  else
    stop 1 "de werkkopie van het lab bevat origin/$hoofd niet: hij loopt achter, en dan zet de pers oude bladzijden online"
  fi

  zeg; zeg "-- 1. render: quarto render boek/oefenboeken/broertjes/$BOEK/en"
  # Zonder QUARTO_PROFILE: een profiel van de site (spook, echt) hoort niet in de render
  # van een lab-project, en de rij zet hem niet voor de pers vast.
  rc=0; env -u QUARTO_PROFILE quarto render "$BOEKMAP" >"$WERK/render.log" 2>&1 || rc=$?
  if [ "$rc" -ne 0 ]; then
    tail -15 "$WERK/render.log" | sed 's/^/    /'
    stop 1 "de render liep vast (afloop $rc); log: $WERK/render.log"
  fi
  n_waarsch="$(grep -cE 'WARN|ERROR|Unable to resolve' "$WERK/render.log")"
  n_bladz="$(find "$RENDER" -name '*.html' -not -path '*/site_libs/*' | wc -l | tr -d ' ')"
  zeg "  $n_bladz bladzij(den) in boek/oefenboeken/broertjes/$BOEK/en/_site/, $n_waarsch waarschuwing(en) van Quarto"
  if [ "$n_waarsch" -ne 0 ]; then
    grep -E 'WARN|ERROR|Unable to resolve' "$WERK/render.log" | head -10 | sed 's/^/    /'
    stop 1 "Quarto gaf $n_waarsch waarschuwing(en); bij afloop 0 is dat precies de stille soort (log: $WERK/render.log)"
  fi
  [ "$n_bladz" -gt 0 ] || stop 1 "de render gaf geen enkele bladzij"

  zeg; zeg "-- 2. de Engelse wachter: toets_en.py ${WACHTER_OPTIES[*]}"
  rc=0; python3 "$BOEKMAP/_tools/toets_en.py" "${WACHTER_OPTIES[@]}" >"$WERK/wachter.log" 2>&1 || rc=$?
  # De samenvatting: de eerste regel, de regels over data, naad en draaien, elke
  # BIJ TE WERKEN, en de laatste regel ("geen gaten" of de gaten). Alles: $WERK/wachter.log.
  head -1 "$WERK/wachter.log" | cut -c1-200 | sed 's/^/  /'
  sed -nE '/^  (data|naad|draai):|BIJ TE WERKEN/p' "$WERK/wachter.log" | cut -c1-220 | sed 's/^/  /'
  tail -1 "$WERK/wachter.log" | cut -c1-200 | sed 's/^/  /'
  if [ "$rc" -ne 0 ]; then
    zeg "  (de laatste regels van de wachter:)"
    tail -25 "$WERK/wachter.log" | cut -c1-220 | sed 's/^/    /'
    [ "$rc" -eq 3 ] || rc=1
    stop "$rc" "de Engelse wachter van het $BOEK-oefenboek staat rood (afloop $rc); log: $WERK/wachter.log"
  fi
  # Afloop 0 is een bewering; de wachter zegt het ook in woorden ("geen gaten" als
  # laatste regel, beide toets_en.py's). Zonder die regel heeft hij niets gezegd, en
  # stilte is niet groen -- zoals de rij 'POORT GROEN' eist naast afloop 0.
  [ "$(tail -1 "$WERK/wachter.log" | sed 's/^ *//')" = "geen gaten" ] \
    || stop 3 "de Engelse wachter gaf afloop 0 maar eindigde niet op 'geen gaten' — niet gemeten (log: $WERK/wachter.log)"

  zeg; zeg "-- 3. publish_workbook.py --section en/workbooks --name $BOEK"
  rc=0; python3 "$SITE/_tools/publish_workbook.py" --src "$RENDER" --section en/workbooks --name "$BOEK" 2>&1 | sed 's/^/  /' || rc=$?
  [ "$rc" -eq 0 ] || stop "$rc" "publish_workbook.py gaf afloop $rc (zie hierboven)"

  zeg; zeg "-- 4. de stempels: van publish_workbook.py, en van deze kop van het lab"
  rc=0; keur_stempels || rc=$?
  [ "$rc" -eq 0 ] || stop "$rc" "niet elke bladzij onder $EN_DOEL/ draagt de stempel van deze stand van het lab"

  zeg; zeg "-- 5. de taalparen: _tools/taalparen.tsv"
  rc=0; zet_taalparen || rc=$?
  [ "$rc" -eq 0 ] || stop "$rc" "de taalparen konden niet gezet worden (zie hierboven)"

  zeg; zeg "-- 6. de taalstukken in beide kanten: taalonderdelen.py los"
  # Elke bladzij die al in orde was, laat hij weg ('sed /…/d', geen 'grep -v': die geeft
  # met pipefail afloop 1 als er niets overblijft, en dan zou een schone tabel rood zijn).
  rc=0; python3 "$SITE/_tools/taalonderdelen.py" los 2>&1 | sed '/: in orde$/d; s/^/  /' || rc=$?
  [ "$rc" -eq 0 ] || stop "$( [ "$rc" -eq 3 ] && echo 3 || echo 1)" "taalonderdelen.py los gaf afloop $rc"
  zeg; zeg "-- 6b. de wegwijzers in de Engelse hoofdstukken: oefenwijzer.py vul"
  # Een Engels oefenhoofdstuk dat landt, verandert de beste oefening van een boekhoofdstuk
  # (de Nederlandse "(in Dutch)" wordt de Engelse). Daarom alle Engelse hoofdstukken opnieuw.
  rc=0; python3 "$SITE/_tools/oefenwijzer.py" vul --site "$SITE" 2>&1 | sed 's/^/  /' || rc=$?
  [ "$rc" -eq 0 ] || zeg "  LET OP: oefenwijzer.py vul gaf afloop $rc (zie hierboven). Wat hij niet kon invullen, blijft
  op zijn vangnet (de Engelse plank); de pers gaat door, en de keuring telt het (R4 in oefenwijzer.py wacht)."

  zeg; zeg "-- 7. de plank: en/workbooks/index.qmd"
  rc=0; zet_plank || rc=$?
  [ "$rc" -eq 0 ] || stop "$rc" "de plank klopt niet bij het oefenboek (zie hierboven)"

  zeg; zeg "-- 8. Nederlands: alleen de taalstukken op de tweelingen, en rijen in taalparen.tsv"
  rc=0; keur_nederlands || rc=$?
  [ "$rc" -eq 0 ] || stop "$rc" "er veranderde meer Nederlands dan de taalstukken"

  zeg; zeg "-- 9. de spooksite: publiceer_en.sh --alleen-spook"
  rc=0; bash "$SITE/_tools/publiceer_en.sh" --alleen-spook || rc=$?
  [ "$rc" -eq 0 ] || stop "$rc" "de spooksite heeft gaten, of kon niet gebouwd worden (zie hierboven)"
  ;;
# ------------------------------------------------------------------ links ----
links)
  zeg; zeg "-- de bladzijden staan er, met de stempel van deze stand van het lab"
  rc=0; keur_stempels || rc=$?
  [ "$rc" -eq 0 ] || stop "$rc" "niet alle bladzijden staan er als bladzij uit dit lab — eerst fase spook"
  zeg; zeg "-- de tweelingen: taalonderdelen.py los --controleer"
  rc=0; python3 "$SITE/_tools/taalonderdelen.py" los --controleer 2>&1 | sed '/: in orde$/d; s/^/  /' || rc=$?
  [ "$rc" -eq 0 ] || stop "$( [ "$rc" -eq 3 ] && echo 3 || echo 1)" "een tweeling mist zijn taalstukken, of er is een wees (zie hierboven)"
  zeg; zeg "-- de wegwijzers in de Engelse hoofdstukken: oefenwijzer.py vul --controleer (schrijft niets)"
  rc=0; python3 "$SITE/_tools/oefenwijzer.py" vul --site "$SITE" --controleer 2>&1 | sed 's/^/  /' || rc=$?
  [ "$rc" -eq 0 ] || zeg "  LET OP: oefenwijzer.py vul --controleer gaf afloop $rc (zie hierboven): een wegwijzer staat niet
  op zijn beste oefening. Dat houdt deze fase niet tegen; de keuring hieronder telt het (R4)."
  zeg; zeg "-- de echte keuring op een verse Nederlandse bouw: publiceer_en.sh --nakijken"
  rc=0; bash "$SITE/_tools/publiceer_en.sh" --nakijken || rc=$?
  [ "$rc" -eq 0 ] || stop "$rc" "de keuring vond gaten (zie hierboven)"
  ;;
# ------------------------------------------------------------------- echt ----
echt)
  zeg; zeg "-- de bladzijden staan er, met de stempel van deze stand van het lab"
  rc=0; keur_stempels || rc=$?
  [ "$rc" -eq 0 ] || stop "$rc" "niet alle bladzijden staan er als bladzij uit dit lab — eerst fase spook"
  rc=0; keur_nederlands || rc=$?
  [ "$rc" -eq 0 ] || stop "$rc" "er veranderde meer Nederlands dan de taalstukken"
  zeg; zeg "-- de hele gang: publiceer_en.sh"
  [ "$IN_RIJ" = ja ] && export EN_BRON="${EN_BRON:-wachtrij_en}"
  rc=0; bash "$SITE/_tools/publiceer_en.sh" || rc=$?
  [ "$rc" -eq 0 ] || stop "$rc" "publiceer_en.sh gaf afloop $rc (zie hierboven)"
  zeg; zeg "-- de poort van de site: naar_buiten.sh --nakijken"
  rc=0; bash "$SITE/_tools/naar_buiten.sh" --nakijken || rc=$?
  [ "$rc" -eq 0 ] || stop "$rc" "de poort van de site staat rood (zie hierboven)"
  zeg; zeg "-- wat er nu in de site klaarstaat (git status), per map geteld:"
  git -C "$SITE" status --porcelain --untracked-files=all | sed 's/^...//' \
    | awk -F/ '{ if ($1=="en" && $2=="workbooks") k=$1"/"$2"/"$3; else if ($1=="oefenboeken") k=$1"/"$2"/"$3; else k=$0; n[k]++ } END { for (k in n) printf "  %5d  %s\n", n[k], k }' | sort -k2
  ;;
esac
zeg; zeg "FASE $FASE GROEN voor het $BOEK-oefenboek."
exit 0
