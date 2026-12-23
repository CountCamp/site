#!/usr/bin/env bash
# ============================================================
# notatiewacht_bedrading_test.sh — hangt de notatiewacht in de persen, in fasen?
#
#   bash _tools/tests/notatiewacht_bedrading_test.sh
#   NAAR_BUITEN=<kreupele kopie> PUBLISH_YML=<…> PROEFDRUK_YML=<…> bash …   # mutatieproef
#   ALLEEN_DE_DRAAD=1 bash …   # zonder deel X (de mutatieproef verminkt alleen de
#                              # draad, niet de wachters; X kost per ronde ~20 s)
#
# Bedraad op 23-12-2026 (spoor notatiewacht_bedraden). De wachter zelf heeft zijn
# eigen toets (notatiewacht_test.sh); deze meet de DRAAD, want een wachter die
# werkt maar nergens hangt, gaat nooit af (akkoord_hek.py stond zes dagen
# nergens bedraad). Wat hij eist, in vijf delen:
#
#   A. naar_buiten.sh: notatie_nakijken leest de werkkopie zonder bytes
#      (--repo --zonder-bytes), blokkerend op --nakijken en --productie (vóór de
#      push), meldend op --lokaal en --proefdruk, en nergens met `|| true`.
#   B. publish.yml: een stap die de wachter op de BOUW draait (geen --repo, geen
#      --zonder-bytes: in de Action is hij de enige die bytes leest), na Render en
#      vóór de publicatie, zonder continue-on-error, if: of `|| true`.
#   C. proefdruk.yml: hetzelfde in de controlestap, vóór het neerzetten.
#   D. ECHT GEPROEFD, met de echte naar_buiten.sh, tekenwacht.py en notatiewacht.py
#      in een nagemaakte repo (de acht andere poorten nagemaakt en groen):
#        - bytes houden --nakijken en --productie tegen, en geven ÉÉN rode poort
#          (de tekenwacht), niet twee;
#        - een dollar laat --nakijken door, met telling en voorbeeld;
#        - met de schakelaar om houdt dezelfde dollar --nakijken en --productie
#          tegen, en laten --lokaal en --proefdruk hem door, hardop;
#        - een notatiewacht die niet kan kijken (afloop 3) houdt tegen.
#   X. GEEN GAT TUSSEN DE TWEE. In naar_buiten.sh leest tekenwacht de bytes, in de
#      Actions de notatiewacht. Dat mag alleen als ze allebei elke gedaante zien:
#      elke bytevorm uit beide toetsen, aan beide wachters gevoerd, moet beide rood
#      maken. Bewust niet meegenomen: een losse sluittag </e2> zonder byte ervoor
#      (tekenwacht_test B8) -- die vangt alleen de tekenwacht, en hij is nooit
#      zonder de rest van zijn teken gezien. En op deze repo: allebei 0 bytes.
#
# Afloop: 0 alles goed, 1 minstens één zaak zakt.
# ============================================================
set -uo pipefail
cd "$(dirname "$0")/../.."
BRON="$(pwd)"
NAAR_BUITEN="${NAAR_BUITEN:-_tools/naar_buiten.sh}"
PUBLISH_YML="${PUBLISH_YML:-.github/workflows/publish.yml}"
PROEFDRUK_YML="${PROEFDRUK_YML:-.github/workflows/proefdruk.yml}"
M="$(mktemp -d)"
trap 'rm -rf "$M"' EXIT
gezakt=0
getoetst=0

ok()   { getoetst=$((getoetst + 1)); echo "  ok    $1"; }
zakt() { getoetst=$((getoetst + 1)); gezakt=$((gezakt + 1)); echo "  ZAKT  $1"; shift; for r in "$@"; do echo "          $r"; done; }

# Een python-oordeel over een bestand: drukt "ok" of de reden af.
oordeel() {  # $1 = naam, $2 = bestand, stdin = python (s = de tekst van het bestand)
  local naam="$1" uit
  uit="$(python3 -c "
import re, sys
try:
    s = open(sys.argv[1], encoding='utf-8').read()
except OSError as e:
    print('niet te lezen: %s' % e); sys.exit()
$(cat)
" "$2" 2>&1)"
  if [ "$uit" = ok ]; then ok "$naam"; else zakt "$naam" "$uit"; fi
}

# ------------------------------------------------------------------ A --------
echo "A. naar_buiten.sh"
oordeel "A1 notatie_nakijken draait de wachter op de werkkopie, zonder bytes, en houdt tegen" "$NAAR_BUITEN" <<'PY'
f = s.split("notatie_nakijken() {", 1)[-1].split("\n}\n", 1)[0] if "notatie_nakijken() {" in s else ""
fout = []
if not re.search(r'notatiewacht\.py" --repo --zonder-bytes \| sed', f):
    fout.append("er is geen functie notatie_nakijken die notatiewacht.py --repo --zonder-bytes draait")
if 'if [ "$streng" = blokkerend ]; then return 1; fi' not in f:
    fout.append("notatie_nakijken houdt nooit tegen")
if 'if [ "$code" -eq 0 ]; then return 0; fi' not in f:
    fout.append("notatie_nakijken laat iets anders dan afloop 0 als groen door")
print("; ".join(fout) or "ok")
PY
oordeel "A2 --nakijken en --productie blokkerend (vóór de push), --lokaal en --proefdruk meldend, nergens || true" "$NAAR_BUITEN" <<'PY'
def tak(naam):
    m = re.search(r"^%s\)\n(.*?)^  ;;" % re.escape(naam), s, re.S | re.M)
    return m.group(1) if m else ""
fout = []
if not re.search(r"^\s*notatie_nakijken\s+blokkerend \|\| code=1\s*$", tak("--nakijken"), re.M):
    fout.append("--nakijken roept hem niet blokkerend aan (|| code=1)")
prod = tak("--productie")
a, b = prod.find("notatie_nakijken blokkerend"), prod.find("doe git push origin main")
if a < 0 or b < 0 or a > b or "exit 1" not in prod[a:prod.find("\n", a)]:
    fout.append("--productie houdt niet tegen vóór de push (wacht op %d, push op %d)" % (a, b))
for t in ("--lokaal", "--proefdruk"):
    if not re.search(r"^\s*notatie_nakijken melden\s*$", tak(t), re.M):
        fout.append("%s roept hem niet (meldend) aan" % t)
if re.search(r"notatie_nakijken[^\n]*\|\| *true", s):
    fout.append("ergens staat notatie_nakijken met || true: dan houdt hij nooit tegen")
print("; ".join(fout) or "ok")
PY

# ------------------------------------------------------------------ B --------
echo "B. publish.yml"
oordeel "B1 een stap Notatiewacht op de bouw, na Render, vóór de publicatie, en rood houdt tegen" "$PUBLISH_YML" <<'PY'
stappen = re.split(r"^      - name: ", s, flags=re.M)[1:]
namen = [st.split("\n", 1)[0].strip() for st in stappen]
wacht = [i for i, st in enumerate(stappen) if re.search(r"^\s+run: python3 _tools/notatiewacht\.py\s*$", st, re.M)]
render = [i for i, st in enumerate(stappen) if re.search(r"^\s+run: quarto render\s*$", st, re.M)]
publ = [i for i, st in enumerate(stappen) if "quarto-actions/publish" in st]
if not wacht:
    print("geen stap draait precies 'python3 _tools/notatiewacht.py' (op de bouw, met bytes)")
elif not render or not publ:
    print("geen Render- of publicatiestap gevonden -- kan de volgorde niet toetsen: %s" % namen)
elif not render[0] < wacht[0] < publ[0]:
    print("volgorde klopt niet: %s" % namen)
elif "continue-on-error" in stappen[wacht[0]] or re.search(r"^\s+if:", stappen[wacht[0]], re.M):
    print("de stap %s heeft continue-on-error of een if: -- dan houdt hij misschien niets tegen" % namen[wacht[0]])
elif re.search(r"notatiewacht\.py[^\n]*(\|\||--repo|--zonder-bytes)", s):
    print("ergens draait de wachter met || , --repo of --zonder-bytes: in de Action is hij de enige die de bouw en de bytes leest")
else:
    print("ok")
PY

# ------------------------------------------------------------------ C --------
echo "C. proefdruk.yml"
oordeel "C1 de controlestap draait de wachter op de bouw, met set -e, vóór het neerzetten" "$PROEFDRUK_YML" <<'PY'
blok = s.split("- name: Controleren", 1)[1].split("      - name:", 1)[0] if "- name: Controleren" in s else ""
w, n = s.find("python3 _tools/notatiewacht.py"), s.find("- name: Neerzetten")
r = s.find("run: quarto render")
if not re.search(r"^\s+python3 _tools/notatiewacht\.py\s*$", blok, re.M):
    print("de controlestap draait niet precies 'python3 _tools/notatiewacht.py'")
elif "set -e" not in blok:
    print("de controlestap heeft geen set -e: een rode wachter houdt dan niets tegen")
elif not (0 <= r < w < n):
    print("volgorde klopt niet: render op %d, wachter op %d, neerzetten op %d" % (r, w, n))
elif re.search(r"notatiewacht\.py[^\n]*(\|\||--repo|--zonder-bytes)", s):
    print("de wachter draait met || , --repo of --zonder-bytes")
else:
    print("ok")
PY

# ------------------------------------------------------------------ D --------
echo "D. echt geproefd: naar_buiten.sh in een nagemaakte repo"
nep_repo() {  # $1 = naam -> een git-repo op main met origin, de echte wachters, de rest nagemaakt
  local r="$M/$1" o="$M/$1.git"
  mkdir -p "$r/_tools" "$r/manuscript"
  cp "$NAAR_BUITEN" "$r/_tools/naar_buiten.sh"
  cp "$BRON/_tools/tekenwacht.py" "$BRON/_tools/notatiewacht.py" "$BRON/_tools/notatieregel.py" "$r/_tools/"
  # De acht andere poorten nagemaakt en groen: elk heeft zijn eigen toets, en deze
  # meet alleen de notatie. (controleer_tellers.py is de tellerwachter.)
  local w
  for w in plankwacht controleer_tellers doorstuurders variabelenwacht namenwacht perswacht oefenwijzer; do
    printf 'print("%s - nagemaakt, alles in orde")\n' "$w" > "$r/_tools/$w.py"
  done
  printf 'print("  losse bladzijden: 0 nagelopen, 0 gat(en) - nagemaakt")\n' > "$r/_tools/taalonderdelen.py"
  printf '__pycache__/\n' > "$r/.gitignore"
  printf '<!DOCTYPE html>\n<html><head><meta charset="utf-8"><title>h1</title></head><body>\n<p>Voor Anna: \\(1.0 - 1.6 = −0.6\\), 2 × 3.</p>\n</body></html>\n' \
    > "$r/manuscript/h1.html"
  git -C "$r" init -q -b main
  git -C "$r" -c user.name=toets -c user.email=toets@example.org add -A
  git -C "$r" -c user.name=toets -c user.email=toets@example.org commit -qm basis
  git init -q --bare "$o"
  git -C "$r" remote add origin "$o"
  git -C "$r" push -q origin main
  echo "$r"
}
plant() {  # $1 = repo, $2 = soort (schoon|bytes|dollar) -- in een nieuwe commit, één vóór op origin
  local body
  case "$2" in
    schoon) body='<p>Een gewone zin, met −0.6 en <em>p</em> = .003.</p>' ;;
    bytes)  body='<p>Voor Anna: <span class="math inline">\(1.0 - 1.6 = &lt;e2&gt;&lt;88&gt;&lt;92&gt;0.6\)</span></p>' ;;
    dollar) body='<div class="opgave callout" title="Vraag 0.4.c — Een $p$ opzoeken in de $F$-tabel"><p>x</p></div>' ;;
  esac
  printf '<!DOCTYPE html>\n<html><head><meta charset="utf-8"><title>h2</title></head><body>\n%s\n</body></html>\n' "$body" \
    > "$1/manuscript/h2.html"
  git -C "$1" -c user.name=toets -c user.email=toets@example.org add -A
  git -C "$1" -c user.name=toets -c user.email=toets@example.org commit -qm "plant $2" --allow-empty
}
schakelaar_om() {  # $1 = repo: DOLLAR_EN_STERRETJES_BLOKKEREN = True, gecommit
  python3 - "$1/_tools/notatiewacht.py" <<'PY' || return 1
import re, sys
s = open(sys.argv[1], encoding="utf-8").read()
n, k = re.subn(r"^DOLLAR_EN_STERRETJES_BLOKKEREN = False$", "DOLLAR_EN_STERRETJES_BLOKKEREN = True", s, flags=re.M)
if k != 1:
    sys.exit("schakelaarregel %d keer gevonden, niet 1" % k)
open(sys.argv[1], "w", encoding="utf-8").write(n)
PY
  git -C "$1" -c user.name=toets -c user.email=toets@example.org commit -qam "schakelaar om"
}
draai() {  # $1 = naam, $2 = verwachte afloop, $3 = repo, $4.. = schakelaars voor naar_buiten.sh
  local naam="$1" verwacht="$2" r="$3"; shift 3
  (cd "$r" && bash _tools/naar_buiten.sh "$@") > "$M/uit" 2>&1
  local echt=$?
  if [ "$echt" = "$verwacht" ]; then ok "$naam (afloopcode $echt)"
  else zakt "$naam — verwacht afloopcode $verwacht, kreeg $echt"; sed 's/^/          /' "$M/uit" | tail -25; fi
}
telt() {  # $1 = naam, $2 = hoe vaak, $3 = vaste tekst in de laatste uitvoer
  local n; n="$(command grep -cF -- "$3" "$M/uit")"
  if [ "$n" = "$2" ]; then ok "$1"; else zakt "$1 — '$3' staat er $n keer, niet $2"; fi
}
telt_re() {  # $1 = naam, $2 = hoe vaak, $3 = uitgebreide regex
  local n; n="$(command grep -cE -- "$3" "$M/uit")"
  if [ "$n" = "$2" ]; then ok "$1"; else zakt "$1 — /$3/ staat er $n keer, niet $2"; fi
}
ROOD_TEKEN="Er staan bytes waar een teken hoort"
ROOD_NOTATIE="Er staat kapotte notatie in wat een lezer ziet"
LOS_PROEF="(op een proefweg houdt dit je niet tegen -- op --productie wel)"

R="$(nep_repo repo_uit)"
plant "$R" schoon
draai "D1 schoon: --nakijken groen" 0 "$R" --nakijken
telt  "D1a en de notatiewacht las de werkkopie" 1 "bladzijden gelezen: 2 in 1 vakken"
plant "$R" bytes
draai "D2 bytes: --nakijken HOUDT TEGEN" 1 "$R" --nakijken
telt  "D2a met één rode poort: de tekenwacht" 1 "$ROOD_TEKEN"
telt  "D2b en niet ook de notatiewacht (geen dubbel rood)" 0 "$ROOD_NOTATIE"
telt  "D2c die zegt dat hij de bytes overlaat" 1 "bytes: niet meegeteld (--zonder-bytes)"
draai "D3 bytes: --productie HOUDT TEGEN, vóór de push" 1 "$R" --productie --droogloop
telt  "D3a met 'Niet geleverd'" 1 "Niet geleverd."
telt  "D3b en er werd niet geduwd" 0 "git push origin main"
draai "D4 bytes: --lokaal laat door, hardop" 0 "$R" --lokaal --droogloop
telt  "D4a en zegt het" 1 "$ROOD_TEKEN"
plant "$R" dollar
draai "D5 dollar, schakelaar uit: --nakijken groen" 0 "$R" --nakijken
telt_re "D5a met de telling: 2 dollars op 1 bladzij, meldend" 1 '^ +dollar +2 +1 +TeX tussen dollars.*<-- meldt nog \(schakelaar uit\)$'
telt_re "D5b en één voorbeeld, met de plek" 1 '^ +manuscript +2 +bv\. manuscript/h2\.html:[0-9]+ \[attr title\] .*»\$p\$«'
telt  "D5c en zegt dat het nog meldt" 1 "MELDT NOG -- 2 keer dollar of sterretjes in zicht, op 1 bladzijden"
draai "D6 dollar, schakelaar uit: --productie gaat door tot de push" 0 "$R" --productie --droogloop
telt  "D6a tot de push" 1 "[droogloop] git push origin main"

R="$(nep_repo repo_aan)"
if schakelaar_om "$R" > "$M/om_fout" 2>&1; then
  plant "$R" dollar
  draai "D7 dollar, schakelaar AAN: --nakijken HOUDT TEGEN" 1 "$R" --nakijken
  telt  "D7a met één rode poort: de notatiewacht" 1 "$ROOD_NOTATIE"
  telt  "D7b en niet de tekenwacht" 0 "$ROOD_TEKEN"
  draai "D8 dollar, schakelaar AAN: --productie HOUDT TEGEN, vóór de push" 1 "$R" --productie --droogloop
  telt  "D8a en er werd niet geduwd" 0 "git push origin main"
  # Zonder "|| { …; exit 1; }" stopt set -e de pers ook, maar zwijgend: wie de
  # uitvoer leest, moet zien dat er niet geleverd is.
  telt  "D8b met 'Niet geleverd'" 1 "Niet geleverd."
  draai "D9 dollar, schakelaar AAN: --lokaal laat door, hardop" 0 "$R" --lokaal --droogloop
  telt  "D9a en zegt het" 1 "$LOS_PROEF"
  git -C "$R" switch -q -c proef
  draai "D10 dollar, schakelaar AAN: --proefdruk laat door, hardop" 0 "$R" --proefdruk --droogloop
  telt  "D10a en zegt het" 1 "$LOS_PROEF"
  git -C "$R" switch -q main
  plant "$R" bytes
  draai "D11 bytes, schakelaar AAN: --nakijken HOUDT TEGEN" 1 "$R" --nakijken
  telt  "D11a nog steeds met één rode poort" 1 "$ROOD_TEKEN"
  telt  "D11b en niet ook de notatiewacht" 0 "$ROOD_NOTATIE"
else
  zakt "D7-D11 kon de schakelaar in de nagemaakte repo niet omzetten" "$(cat "$M/om_fout")"
fi

R="$(nep_repo repo_blind)"
printf 'import sys; print("KON NIET KIJKEN -- nagemaakt"); sys.exit(3)\n' > "$R/_tools/notatiewacht.py"
draai "D12 een notatiewacht die niet kan kijken: --nakijken HOUDT TEGEN" 1 "$R" --nakijken
telt  "D12a en noemt het blind" 1 "De notatiewacht kon niet kijken"
rm -f "$R/_tools/notatiewacht.py"
draai "D13 geen notatiewacht: --nakijken HOUDT TEGEN" 1 "$R" --nakijken
telt  "D13a en zegt dat het ONGEMETEN is" 1 "De notatiewacht zelf liep vast"

# ------------------------------------------------------------------ X --------
if [ -n "${ALLEEN_DE_DRAAD:-}" ]; then
  echo "X. overgeslagen (ALLEEN_DE_DRAAD) -- dit is geen volledige uitslag"
else
echo "X. geen gat tussen de twee bytewachters"
vorm() {  # $1 = naam, $2 = body: beide wachters moeten rood zijn
  local d="$M/x$getoetst" t n
  mkdir -p "$d/manuscript"
  printf '<!DOCTYPE html>\n<html><head><meta charset="utf-8"><title>x</title></head><body>\n%s\n</body></html>\n' "$2" \
    > "$d/manuscript/h1.html"
  python3 "$BRON/_tools/tekenwacht.py" --wortel "$d" > "$M/x_t" 2>&1; t=$?
  python3 "$BRON/_tools/notatiewacht.py" --site "$d" > "$M/x_n" 2>&1; n=$?
  if [ "$t" = 1 ] && [ "$n" = 1 ]; then ok "$1 (tekenwacht 1, notatiewacht 1)"
  else zakt "$1 — tekenwacht $t, notatiewacht $n; allebei 1 verwacht" "$(tail -3 "$M/x_t")" "$(tail -3 "$M/x_n")"; fi
}
vorm "X1 ge-escaped minteken in een formule (H1)" '<p><span class="math inline">\(1.0 - 1.6 = &lt;e2&gt;&lt;88&gt;&lt;92&gt;0.6\)</span></p>'
vorm "X2 rauwe <e2> met ge-escapete rest"         '<p>tot <e2>&lt;88&gt;&lt;92&gt;110, rechts tot +110.</e2></p>'
vorm "X3 gedachtestreepje in een tabelkop"        '<table><tr><th>glans (0<e2>&lt;80&gt;&lt;93&gt;100)</e2></th></tr></table>'
vorm "X4 maalteken ge-escaped (<c3><97>)"         '<p>daar staat &lt;c3&gt;&lt;97&gt;2 bij de stip</p>'
vorm "X5 <U+2212> ge-escaped"                     '<p>&lt;U+2212&gt;0.6</p>'
vorm "X6 <U+2154> rauw in een cel"                '<table><tr><td><U+2154></td></tr></table>'
vorm "X7 alle drie de bytes rauw in een cel"      '<table><tr><td>glans (0<e2><80><93>100)</td></tr></table>'
vorm "X8 <U+2212> rauw in R-uitvoer"              '<pre><code>[1] <U+2212>0.6</code></pre>'
vorm "X9 bytes ge-escaped in R-uitvoer"           '<div class="cell-output"><pre><code>[1] &lt;e2&gt;&lt;88&gt;&lt;92&gt;0.6</code></pre></div>'
vorm "X10 een é die helemaal verdwijnt (<c3><a9>)" '<p>afgerond op <c3><a9>n cijfer</p>'
vorm "X11 de stille vervanging 'e'en"             '<p>afgerond op &#39;e&#39;en cijfer achter de punt</p>'
# En op deze repo: allebei nul. De afloop van de notatiewacht zegt dat niet (dollars
# kunnen hem rood maken zodra de schakelaar om staat), zijn bytesregel wel.
python3 "$BRON/_tools/tekenwacht.py" > "$M/x_t" 2>&1; t=$?
python3 "$BRON/_tools/notatiewacht.py" --repo > "$M/x_n" 2>&1
if [ "$t" = 0 ] && command grep -qE '^  bytes +0 +0 ' "$M/x_n" \
   && command grep -qE 'bladzijden gelezen: [1-9][0-9]* in' "$M/x_n"; then
  ok "X0 op deze repo allebei 0 bytes ($(command grep -oE '[0-9]+ bladzijden gelezen' "$M/x_t"); notatiewacht: $(command grep -oE 'bladzijden gelezen: [0-9]+' "$M/x_n"))"
else
  zakt "X0 op deze repo niet allebei 0 bytes (tekenwacht afloop $t)" "$(tail -2 "$M/x_t")" "$(command grep -E '^  bytes ' "$M/x_n")"
fi
fi

echo
if [ "$gezakt" -eq 0 ]; then
  # Niet "0 gezakt": dat staat ook in "10 gezakt" (zie de briefing van 18-8).
  echo "notatiewacht_bedrading_test: $getoetst zaken, alle groen"
  exit 0
fi
echo "notatiewacht_bedrading_test: $getoetst zaken, $gezakt gezakt"
exit 1
