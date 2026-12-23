#!/usr/bin/env bash
# ============================================================
# notatiewacht_mutatieproef.sh — meet de TOETS, niet de wachter.
#
#   bash _tools/tests/notatiewacht_mutatieproef.sh
#
# `notatiewacht_test.sh` groen is een bewering: een toets die nooit rood kán
# worden, staat ook groen. Hier wordt telkens één plek in de ontleder of de
# wachter kreupel gemaakt (in een kopie van _tools/), en de toets moet dat
# merken. Blijft hij groen, dan was die plek versiering.
# Afloop: 0 elke mutatie opgemerkt, 1 minstens één versiering of mislukte mutatie.
# ============================================================
set -uo pipefail
cd "$(dirname "$0")/../.."
M="$(mktemp -d)"
trap 'rm -rf "$M"' EXIT
zorgelijk=0

mutatie() {  # $1 = naam, $2 = bestand in _tools/, $3 = oud, $4 = nieuw
  local naam="$1" bestand="$2"
  rm -rf "$M/kreupel"; mkdir -p "$M/kreupel"
  # tekenwacht.py hoort erbij sinds 23-12-2026 (notatiewacht_bedraden): de wachter
  # importeert er zijn VERVANGING en bladzijden() uit. Zonder hem gaf elke kopie
  # afloop 3, en dan "merkte" de toets elke mutatie op om de verkeerde reden.
  cp _tools/notatieregel.py _tools/notatiewacht.py _tools/tekenwacht.py "$M/kreupel/"
  python3 - "$M/kreupel/$bestand" "$3" "$4" <<'PY'
import sys
pad, oud, nieuw = sys.argv[1:4]
s = open(pad, encoding="utf-8").read()
if s.count(oud) != 1:
    sys.exit("mutatie niet toepasbaar: %r staat er %d keer in" % (oud, s.count(oud)))
open(pad, "w", encoding="utf-8").write(s.replace(oud, nieuw))
PY
  if [ $? -ne 0 ]; then
    echo "  MISLUKT    $naam -- de mutatie paste niet meer op de code"
    zorgelijk=$((zorgelijk + 1)); return
  fi
  if GEREEDSCHAP="$M/kreupel" bash _tools/tests/notatiewacht_test.sh > "$M/uit" 2>&1; then
    echo "  VERSIERING $naam -- de toets bleef groen"
    zorgelijk=$((zorgelijk + 1))
  else
    echo "  opgemerkt  $naam -- $(command grep -c '^  ZAKT' "$M/uit") zaak/zaken zakten, bv.:"
    command grep -m1 '^  ZAKT' "$M/uit" | sed 's/^  ZAKT  /               /'
  fi
}

echo "nulmeting: het echte gereedschap"
if bash _tools/tests/notatiewacht_test.sh > "$M/uit" 2>&1; then
  echo "  ok         $(tail -1 "$M/uit")"
else
  echo "  MISLUKT    de toets staat al rood met het echte gereedschap; dit is geen uitslag"
  tail -8 "$M/uit"; exit 1
fi

echo "mutaties"
mutatie "bytes in tekst niet meer gezien" notatiewacht.py \
  "BYTE_TEKST = re.compile(r'(?:<[c-fC-F]" "BYTE_TEKST = re.compile(r'(?!)(?:<[c-fC-F]"
mutatie "ingeslikte bytes in de bron niet meer gezocht" notatiewacht.py \
  "BYTE_RAUW = re.compile(r'<[c-fC-F]" "BYTE_RAUW = re.compile(r'(?!)<[c-fC-F]"
mutatie "bytes-patroon te ruim (elke hex, dus ook <dd>)" notatiewacht.py \
  "(?:<[89abAB][0-9a-fA-F]>)+|<U" "(?:<[0-9a-fA-F]{2}>)+|<U"
mutatie "script niet meer overgeslagen" notatieregel.py \
  "OVERSLAAN = {'script', 'style', " "OVERSLAAN = {'style', "
mutatie "code niet meer op bytes gelezen" notatiewacht.py \
  "ALLES = {'proza', 'tabel', 'code', " "ALLES = {'proza', 'tabel', "
mutatie "TeX in een math-span niet meer bewaard" notatieregel.py \
  "                    self.l.stukken.append(Stuk(self._mathspan_regel, 'tex'," \
  "                    if False: self.l.stukken.append(Stuk(self._mathspan_regel, 'tex',"
mutatie "attributen niet meer gelezen" notatieregel.py \
  "ZICHTBARE_ATTR = ('alt', 'title', 'aria-label')" "ZICHTBARE_ATTR = ()"
mutatie "twee bedragen gelden als TeX" notatiewacht.py \
  "                if binnen.strip() and not twee_bedragen:" "                if binnen.strip():"
mutatie "sterretjes niet meer gezocht" notatiewacht.py \
  "STERRETJES = re.compile(r'(?<![" "STERRETJES = re.compile(r'(?!)(?<!["
mutatie "wachter keurt niets af" notatiewacht.py \
  "    if blok:
        print('\nFOUT" "    if False:
        print('\nFOUT"
mutatie "lege map telt als schoon" notatiewacht.py \
  "    if n_html == 0 and not onleesbaar:" "    if False:"
mutatie "onleesbaar bestand stil overgeslagen" notatiewacht.py \
  "            with open(pad, encoding='utf-8', errors='strict') as h:" \
  "            with open(pad, encoding='utf-8', errors='replace') as h:"
mutatie "melden gaat blokkeren (streepje)" notatiewacht.py \
  "NOG_MELDEND = tuple(s for s in KAPOT if s not in BLOKKEREND)" \
  "BLOKKEREND = BLOKKEREND + ('streepje',)
NOG_MELDEND = tuple(s for s in KAPOT if s not in BLOKKEREND)"
mutatie "wachter loopt niet in submappen" notatiewacht.py \
  "        dn[:] = sorted(d for d in dn if d not in OVERSLAAN)" "        dn[:] = []"
# Sinds 23-12-2026 (spoor notatiewacht_bedraden): de schakelaar, --repo, --zonder-bytes
# en de stille vervanging uit tekenwacht.py.
mutatie "schakelaar genegeerd: dollar en sterretjes blokkeren altijd" notatiewacht.py \
  "BLOKKEREND = tuple(s for s in KAPOT if s not in GEFASEERD or DOLLAR_EN_STERRETJES_BLOKKEREN is True)" \
  "BLOKKEREND = KAPOT"
mutatie "schakelaar genegeerd: dollar en sterretjes blokkeren nooit" notatiewacht.py \
  "BLOKKEREND = tuple(s for s in KAPOT if s not in GEFASEERD or DOLLAR_EN_STERRETJES_BLOKKEREN is True)" \
  "BLOKKEREND = ('bytes',)"
mutatie "een tikfout in de schakelaar telt als uit" notatiewacht.py \
  "    if type(DOLLAR_EN_STERRETJES_BLOKKEREN) is not bool:" "    if False:"
mutatie "bytes wachten ook op de schakelaar" notatiewacht.py \
  "GEFASEERD = ('dollar', 'sterretjes')" "GEFASEERD = ('bytes', 'dollar', 'sterretjes')"
mutatie "stille vervanging ('e'en) niet meer gezocht" notatiewacht.py \
  "            for m in VERVANGING.finditer(s.tekst):" "            for m in VERVANGING.finditer(''):"
mutatie "--zonder-bytes doet niets" notatiewacht.py \
  "            if soort == 'bytes' and args.zonder_bytes:
                continue" "            pass"
mutatie "--zonder-bytes laat alles weg" notatiewacht.py \
  "            if soort == 'bytes' and args.zonder_bytes:" "            if args.zonder_bytes:"
mutatie "--repo leest ook _site/ en _logs/" notatiewacht.py \
  "        wortel, paden = REPO, werkkopie_bladzijden(REPO)" "        wortel, paden = REPO, site_bladzijden(REPO)"

echo
if [ "$zorgelijk" -eq 0 ]; then
  echo "mutatieproef: elke mutatie opgemerkt"
  exit 0
fi
echo "mutatieproef: $zorgelijk mutatie(s) versiering of mislukt"
exit 1
