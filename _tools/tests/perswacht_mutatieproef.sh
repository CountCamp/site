#!/usr/bin/env bash
# ============================================================
# perswacht_mutatieproef.sh — meet de TOETS, niet de wachter.
#
# `perswacht_test.sh` staat groen. Dat is een bewering, geen bewijs: een toets
# die nooit rood kán worden, staat ook groen. Deze proef maakt de perswacht, de
# pers of naar_buiten.sh telkens op één plek kreupel en eist dat de toets dat
# merkt. Blijft hij groen bij een kreupele wachter, dan is die zaak versiering.
#
#   bash _tools/tests/perswacht_mutatieproef.sh
#
# Zaak 0 is de mutatie die de opdracht vroeg, op ECHTE bestanden: een kopie van
# oefenboeken/ en en/ uit deze repo, waar één persoonlijke regel bijgezet is.
# Die regel en de privélijst die hem vangt zijn verzonnen, en komen uit
# perswacht_test.sh: deze repo is openbaar, dus het echte detail staat hier niet
# (zie de kop van perswacht.py, "Twee patronenlijsten").
# ============================================================
set -uo pipefail
cd "$(dirname "$0")/../.."
M="$(mktemp -d)"
trap 'rm -rf "$M"' EXIT
zorgelijk=0

# De verzonnen regel en het verzonnen patroon, uit de toets gelezen en niet
# overgetikt: lopen ze uit elkaar, dan meet deze proef iets anders dan de toets.
GEHEIM="$(sed -n 's/^GEHEIM="\(.*\)"$/\1/p' _tools/tests/perswacht_test.sh)"
PROEF_PATROON="$(sed -n "s/^PROEF_PATROON='\(.*\)'\$/\1/p" _tools/tests/perswacht_test.sh)"
if [ -z "$GEHEIM" ] || [ -z "$PROEF_PATROON" ]; then
  echo "  MISLUKT    GEHEIM of PROEF_PATROON niet te lezen uit perswacht_test.sh; dit is geen uitslag"
  exit 1
fi
printf '# verzonnen, uit perswacht_test.sh\n%s\t%s\t%s\t%s\n' \
  proefgeheim "$PROEF_PATROON" 2026-12-02 "verzonnen reden" > "$M/prive.tsv"

# ------------------------------------------------------------------
# Zaak 0 — echte bestanden, één persoonlijke regel erbij.
# ------------------------------------------------------------------
echo "mutatie op echte bestanden — een kopie van oefenboeken/ en en/ in /tmp"
git ls-files -z -- oefenboeken en | python3 -c '
import os, shutil, sys
doel = sys.argv[1]
for p in filter(None, sys.stdin.buffer.read().decode().split("\0")):
    os.makedirs(os.path.dirname(os.path.join(doel, p)), exist_ok=True)
    shutil.copy2(p, os.path.join(doel, p))' "$M/echt"

if PERSWACHT_PRIVE="$M/prive.tsv" python3 _tools/perswacht.py --map "$M/echt" > "$M/uit0a" 2>&1; then
  echo "  ok         de onaangeroerde kopie staat groen"
  grep -E 'gelezen:' "$M/uit0a" | sed 's/^/             /'
else
  echo "  MISLUKT    de onaangeroerde kopie staat al rood; dit is geen uitslag"
  sed 's/^/             /' "$M/uit0a"
  zorgelijk=$((zorgelijk + 1))
fi

SLACHTOFFER="$M/echt/en/workbooks/inferential-statistics/common/styles/countcamp.css"
if [ -f "$SLACHTOFFER" ]; then
  printf '/* %s */\n' "$GEHEIM" >> "$SLACHTOFFER"
  echo "             één verzonnen persoonlijke regel achter countcamp.css gezet"
else
  echo "  MISLUKT    $SLACHTOFFER staat niet in de kopie; de mutatie kan niet aanslaan"
  zorgelijk=$((zorgelijk + 1))
fi

if PERSWACHT_PRIVE="$M/prive.tsv" python3 _tools/perswacht.py --map "$M/echt" > "$M/uit0b" 2>&1; then
  echo "  ZORGELIJK  de wachter bleef GROEN terwijl een echte bladzij een persoonlijke regel draagt"
  zorgelijk=$((zorgelijk + 1))
else
  echo "  ok         de wachter wordt rood op een echt stijlblad"
  grep -E 'PERSOONLIJK|countcamp.css' "$M/uit0b" | sed 's/^/             /'
fi
echo ""

# ------------------------------------------------------------------
# Zaken 1.. — kreupel maken en kijken of perswacht_test.sh het merkt.
# ------------------------------------------------------------------
# De perswacht leest zijn lijsten naast zichzelf, dus een kreupele kopie krijgt
# een eigen _tools/ met de twee .tsv's erbij.
mkdir -p "$M/kreupel/_tools"
cp _tools/perswacht_soorten.tsv _tools/perswacht_regels.tsv "$M/kreupel/_tools/"

# Eerst de toets ongemuteerd. Staat die al rood, dan "merkt" hij elke mutatie op,
# en dan zegt geen enkele "ok" hieronder iets. Zo ging het bijna op 2-12-2026: na
# de merge met main stond de perswacht rood op main zelf (OFL.txt, .jasp, een
# persoonlijke regel in een stijlblad), en elke mutatie zou opgemerkt heten.
if bash _tools/tests/perswacht_test.sh > "$M/uit_nul" 2>&1; then
  echo "  ok         de toets staat ongemuteerd groen ($(tail -1 "$M/uit_nul"))"
else
  echo "  MISLUKT    de toets staat ongemuteerd al rood; geen mutatie hieronder is een uitslag"
  grep '  ZAKT' "$M/uit_nul" | head -5 | sed 's/^/             /'
  zorgelijk=$((zorgelijk + 1))
fi

proef() {  # $1 = naam, $2 = wachter|pers|poort, $3 = 'oud|||nieuw'
  local naam="$1" welk="$2" mut="$3" bron dst
  case "$welk" in
    wachter) bron=_tools/perswacht.py;        dst="$M/kreupel/_tools/perswacht.py" ;;
    pers)    bron=_tools/publish_workbook.py; dst="$M/kreupel/_tools/publish_workbook.py" ;;
    poort)   bron=_tools/naar_buiten.sh;      dst="$M/kreupel/_tools/naar_buiten.sh" ;;
  esac
  cp "$bron" "$dst"
  # Een mutatie die niet aanslaat mag niet als uitslag tellen -- dan meet de
  # proef zichzelf in plaats van de wachter.
  if ! python3 - "$dst" "$mut" <<'PY'
import sys
pad, oud_nieuw = sys.argv[1], sys.argv[2]
oud, nieuw = oud_nieuw.split("|||")
s = open(pad, encoding="utf-8").read()
if oud not in s:
    sys.exit("mutatie niet gevonden: %r" % oud)
open(pad, "w", encoding="utf-8").write(s.replace(oud, nieuw, 1))
PY
  then
    echo "  MISLUKT    $naam -- de mutatie sloeg niet aan; dit is geen uitslag"
    zorgelijk=$((zorgelijk + 1))
    return
  fi
  local w=_tools/perswacht.py p=_tools/publish_workbook.py n=_tools/naar_buiten.sh
  [ "$welk" = wachter ] && w="$dst"
  [ "$welk" = pers ]    && p="$dst"
  [ "$welk" = poort ]   && n="$dst"
  if PERSWACHT="$w" POORT="$p" NAAR_BUITEN="$n" bash _tools/tests/perswacht_test.sh > "$M/uit" 2>&1; then
    echo "  ZORGELIJK  $naam -- de toets bleef GROEN terwijl de code kreupel is"
    zorgelijk=$((zorgelijk + 1))
  else
    echo "  ok         $naam -- $(grep -c '  ZAKT' "$M/uit") zaak/zaken gezakt, bv. $(grep -m1 '  ZAKT' "$M/uit" | sed 's/^ *ZAKT *//' | cut -c1-90)"
  fi
  # Ook een kreupele wachter mag de toets de regel niet in zijn log laten zetten:
  # zo'n log belandt in een rapport, en het rapport in de openbare repo.
  if [ -n "$GEHEIM" ] && grep -qF -e "$GEHEIM" "$M/uit"; then
    echo "  ZORGELIJK  $naam -- de uitvoer van de toets bevat de persoonlijke regel zelf"
    zorgelijk=$((zorgelijk + 1))
  fi
  rm -f "$dst"
}

echo "mutatieproef -- maakt de wachter kreupel en kijkt of de toets dat merkt"
proef "een soort buiten de lijst telt voortaan als toegelaten" wachter \
      'if not toegelaten(sitepad, toe):|||if False:'
proef "niets staat nog in een oefenboek"                     wachter \
      'if p.startswith(m + "/") and "/" in p[len(m) + 1:]:|||if False:'
proef "één deel van een patroon is genoeg"                    wachter \
      'return all(d.search(regel) for d in self.delen)|||return any(d.search(regel) for d in self.delen)'
proef "de delen van een patroon worden niet meer gesplitst"   wachter \
      'delen = [re.compile(p) for p in patroon.split(" && ")]|||delen = [re.compile(patroon)]'
proef "de voorselectie laat niets meer door"                  wachter \
      'kans = [r for r in rs if all(d.search(tekst) for d in r.delen)]|||kans = []'
proef "alles heet voortaan binair"                            wachter \
      'if b"\0" in data:|||if True:'
proef "niets gelezen telt als schoon"                         wachter \
      'if u.tekst == 0:|||if False:'
proef "een niet gelezen bestand telt als schoon"              wachter \
      'if u.niet_gelezen:|||if False:'
proef "de regel zelf komt in de uitvoer"                      wachter \
      'uit.append((nr, r.naam))|||uit.append((nr, r.naam + "] " + regel + " ["))'
proef "een lege lijst laat alles door"                        wachter \
      'if not uit:|||if False:'
proef "de privélijst wordt niet gelezen"                      wachter \
      'verborgen = _patronen(prive_pad(), prive=True)|||verborgen = []'
proef "een onbruikbare privélijst telt als leeg"              wachter \
      'raise LijstFout(f"de PRIVÉLIJST|||return openbaar; (f"de PRIVÉLIJST'
proef "PERSWACHT_PRIVE wordt genegeerd"                       wachter \
      'os.environ.get("PERSWACHT_PRIVE") or PRIVE_STANDAARD|||PRIVE_STANDAARD'
proef "een privéregel heet in de uitvoer naar zijn naam"      wachter \
      'naam, waarom = f"privé r{nr}", ""|||pass'
proef "--meet toont het privépatroon"                         wachter \
      "f'deel {i}' if r.prive else repr(x.pattern)|||repr(x.pattern)"
proef "een naam in de soortenlijst telt niet meer"            wachter \
      'return soort(pad) in toe or os.path.basename(pad) in toe|||return soort(pad) in toe'
proef "een naam in de soortenlijst laat de hele soort door"   wachter \
      'return soort(pad) in toe or os.path.basename(pad) in toe|||return soort(pad) in toe or soort(pad) in {os.path.splitext(k)[1] for k in toe}'
proef "de soortenlijst neemt elke regel aan"                  wachter \
      're.fullmatch(r"[A-Za-z0-9][A-Za-z0-9_-]*\.[a-z0-9]+", ext)|||True'
proef "de pers kopieert alles uit de render"                  pers \
      'if not os.path.isdir(p) and not mag(n):|||if False:'
proef "de pers kopieert alles uit de bron-_common"            pers \
      'if not mag(fn):|||if False:'
proef "de pers weigert niet op een persoonlijke regel"        pers \
      'if code_pw != 0 or verwezen:|||if verwezen:'
proef "de pers ziet geen verwijzing naar wat hij weglaat"     pers \
      'verwezen = wijst_naar(bouw, {p for p, _h in weg}, perswacht.verwijzingen)|||verwezen = []'
proef "de pers noemt niet wat hij weglaat"                    pers \
      'log(f"    NIET MEE: {sectie}/{p}  ({herkomst})")|||pass'
proef "de pers draait zonder perswacht door"                  pers \
      'return 3
    sectie = os.path.relpath(dst, SITE_ROOT)|||pass
    sectie = os.path.relpath(dst, SITE_ROOT)'
proef "de pers gooit het oude boek weg vóór de keuring"       pers \
      '    try:
        bouw = os.path.join(bouwplaats, "boek")|||    if os.path.exists(dst) and not args.dry_run:
        shutil.rmtree(dst)
    try:
        bouw = os.path.join(bouwplaats, "boek")'
proef "de pers ruimt zijn bouwplaats niet op"                 pers \
      'shutil.rmtree(bouwplaats, ignore_errors=True)|||pass'
proef "--nakijken roept de perswacht meldend aan"             poort \
      'perswacht_nakijken   blokkerend || code=1|||perswacht_nakijken   melden || code=1'
proef "--productie roept de perswacht niet aan"               poort \
      'perswacht_nakijken blokkerend   || { echo "  Niet geleverd."; exit 1; }|||true'
proef "--productie gaat door als de perswacht rood is"        poort \
      'perswacht_nakijken blokkerend   || { echo "  Niet geleverd."; exit 1; }|||perswacht_nakijken blokkerend   || { echo "  Niet geleverd."; }'
proef "--proefdruk gaat door als de perswacht rood is"        poort \
      'perswacht_nakijken blokkerend --commit "$TAK" || { echo "STOP: een proefdruk staat op internet; dit gaat er niet heen."; exit 1; }|||perswacht_nakijken blokkerend --commit "$TAK" || { echo "STOP: een proefdruk staat op internet; dit gaat er niet heen."; }'
proef "--proefdruk leest de werkkopie, niet de tak"           poort \
      'perswacht_nakijken blokkerend --commit "$TAK"|||perswacht_nakijken blokkerend'
proef "de poort laat een blinde perswacht door"               poort \
      '    3) echo "  De perswacht kon niet kijken. Dat is geen schone uitslag maar"|||    3) return 0; echo "  De perswacht kon niet kijken. Dat is geen schone uitslag maar"'

echo ""
if [ "$zorgelijk" = "0" ]; then
  echo "elke mutatie werd opgemerkt; de toets meet echt iets."
  exit 0
fi
echo "$zorgelijk mutatie(s) bleven onopgemerkt of sloegen niet aan -- naar kijken."
exit 1
