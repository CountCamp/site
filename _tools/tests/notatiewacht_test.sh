#!/usr/bin/env bash
# ============================================================
# notatiewacht_test.sh — bijtproef voor _tools/notatiewacht.py.
#
#   bash _tools/tests/notatiewacht_test.sh
#   GEREEDSCHAP=<kreupele kopie van _tools> bash _tools/tests/notatiewacht_test.sh   # mutatieproef
#
# Ben, 23-12-2026: "Er moet even goed gescanned worden, wat er mis gaat soms met
# notatie". Wat deze toets eist, in vijf delen:
#
#   A. SCHOON BLIJFT SCHOON. Een bladzij vol dingen die op kapotte notatie lijken
#      maar het niet zijn: bytes en $p$ in een <script>, een streepje in TeX (dat
#      tekent MathJax als minteken), NA en 2.2e-16 in R-uitvoer, <dd> in een
#      codevoorbeeld, twee bedragen ($5 of $10), invulstreepjes, 5 * 3. Plus twee
#      echte bladzijden uit deze repo: en/book/h1.html (MathJax) en
#      oefenboeken/ozp1/woordenlijst.html (MathML).
#   B. DE WACHTER BIJT, op elke soort en in elke gedaante die op 23-12 live stond:
#      bytes in TeX, in een tabelcel met ingeslikte leidende byte, als <U+2212> in
#      R-uitvoer, en een é die helemaal verdween (<c3><a9>); $…$ in een title en in
#      tekst; *…* in een aria-label, een alt en tekst; en diep in een boekmap.
#   C. BLIND IS 3, NOOIT 0. Geen map, nul .html, een bestand dat geen UTF-8 is.
#   D. MELDEN BLOKKEERT NIET. Streepje, p = 0.03, e-notatie en NA in een tabel:
#      afloop 0, maar wel geteld in de uitvoer.
#   E. HET ECHTE GEVAL. manuscript/h1.html zoals hij op 17-12 live ging (commit
#      7e0e1cd6, de levering in een kale tekenset): rood, met bytes.
#   S. DE SCHAKELAAR (23-12-2026, spoor notatiewacht_bedraden). Dollar en sterretjes
#      blokkeren alleen als DOLLAR_EN_STERRETJES_BLOKKEREN op True staat; bytes altijd.
#      Bewezen door dezelfde dollar in een kopie met de schakelaar omgezet: de afloop
#      draait om. Een schakelaar die geen True of False is: afloop 3. En de schakelaar
#      blijft één regel, zodat C hem met een commit van één regel omzet.
#   R. --repo leest de werkkopie zoals tekenwacht.py hem leest: niet _site/, _logs/,
#      .claude/. Z. --zonder-bytes telt geen bytes (in naar_buiten.sh doet
#      tekenwacht.py dat) en verder alles.
# Wat de soorten dollar en sterretjes in A-E moeten geven, leest deze toets uit de
# schakelaarregel zelf -- niet uit wat de wachter daarvan maakt, anders keurt een
# kreupele afleiding zichzelf goed.
#
# Afloop: 0 alles goed, 1 minstens één zaak zakt.
# ============================================================
set -uo pipefail
cd "$(dirname "$0")/../.."
REPO="$(pwd)"
GEREEDSCHAP="${GEREEDSCHAP:-_tools}"
M="$(mktemp -d)"
trap 'rm -rf "$M"' EXIT
gezakt=0
getoetst=0
WACHT_OPTIES=()   # extra schakelaars voor `zaak`, per deel gezet

zaak() {  # $1 = naam, $2 = verwachte afloopcode, $3 = site-map
  local naam="$1" verwacht="$2" site="$3" plek
  getoetst=$((getoetst + 1))
  plek=(--site "$site"); [ "$site" = --repo ] && plek=(--repo)
  python3 "${WACHTER:-$GEREEDSCHAP/notatiewacht.py}" "${plek[@]}" ${WACHT_OPTIES[@]+"${WACHT_OPTIES[@]}"} > "$M/uit" 2>&1
  local echt=$?
  if [ "$echt" = "$verwacht" ]; then
    echo "  ok    $naam (afloopcode $echt)"
  else
    echo "  ZAKT  $naam — verwacht afloopcode $verwacht, kreeg $echt"
    sed 's/^/          /' "$M/uit" | tail -20
    gezakt=$((gezakt + 1))
  fi
}

in_uitvoer() {  # $1 = naam, $2 = tekst die in de laatste `zaak`-uitvoer moet staan
  getoetst=$((getoetst + 1))
  if command grep -qF -- "$2" "$M/uit"; then
    echo "  ok    $1"
  else
    echo "  ZAKT  $1 — '$2' staat niet in de uitvoer"
    gezakt=$((gezakt + 1))
  fi
}

bladzij() {  # $1 = map, $2 = relatief pad, stdin = <body>-inhoud
  mkdir -p "$(dirname "$M/$1/$2")"
  {
    printf '<!DOCTYPE html>\n<html><head><meta charset="utf-8"><title>proef</title>\n'
    printf '<script src="https://cdn.jsdelivr.net/npm/mathjax@3/es5/tex-chtml-full.js"></script>\n'
    printf '</head><body>\n'
    cat
    printf '\n</body></html>\n'
  } > "$M/$1/$2"
}

# De schakelaar, gelezen uit zijn eigen regel (zie de kop: niet uit BLOKKEREND).
SCHAKELAAR_REGELS="$(command grep -c -E '^DOLLAR_EN_STERRETJES_BLOKKEREN = (True|False)$' "$GEREEDSCHAP/notatiewacht.py")"
SCHAKELAAR="$(command grep -m1 -E '^DOLLAR_EN_STERRETJES_BLOKKEREN = ' "$GEREEDSCHAP/notatiewacht.py" | sed 's/^[^=]*= *//')"
if [ "$SCHAKELAAR" = True ]; then GEFASEERD_AFLOOP=1; else GEFASEERD_AFLOOP=0; fi

# ------------------------------------------------------------------ A --------
echo "A. schoon blijft schoon"
bladzij schoon index.html <<'HTML'
<script>if (isNaN(x)) { s = "<e2><88><92>"; t = "$p$ en *M*"; u = 'NA'; }</script>
<style>.a::after { content: "$x$ *y*"; }</style>
<p>Voor Anna: <span class="math inline">\(1.0 - 1.6 = -0.6\)</span>, en <span class="math inline">\(p\)</span>.</p>
<div class="cell-output"><pre><code>p-value &lt; 2.2e-16
[1] NA NaN -Inf
&lt;dd&gt;&lt;de&gt;&lt;fe&gt;</code></pre></div>
<p>Het kost $5 of $10. Vul in: ____ en __________. En 5 * 3 = 15.</p>
<p><em>t</em>(9) = −4.06, <em>p</em> = .003.</p>
<div class="callout" title="Vraag 1 — De p-waarde"><p>Kader.</p></div>
<img src="a.png" alt="Twee hopen op een lijn, van −3 tot +3">
HTML
mkdir -p "$M/schoon/en/book" "$M/schoon/oefenboeken/ozp1"
cp "$REPO/en/book/h1.html" "$M/schoon/en/book/h1.html"
cp "$REPO/oefenboeken/ozp1/woordenlijst.html" "$M/schoon/oefenboeken/ozp1/woordenlijst.html"
zaak "A1 lijkt-op-maar-is-niet + twee echte bladzijden" 0 "$M/schoon"
in_uitvoer "A2 hij las alle drie" "bladzijden gelezen: 3"
# Afloop 0 alleen is sinds de schakelaar (23-12-2026) niet genoeg: met de schakelaar
# uit geeft een valse dollar ook 0. De mutatieproef vond dat meteen ("twee bedragen
# gelden als TeX" bleef groen). Dus: nul vondsten van de drie kapotte soorten.
getoetst=$((getoetst + 1))
if command grep -qE '^  (bytes|dollar|sterretjes) per vak' "$M/uit"; then
  echo "  ZAKT  A3 en hij vond niets kapots -- maar wel: $(command grep -E '^  (bytes|dollar|sterretjes) per vak' "$M/uit" | tr -s ' ' | tr '\n' ';')"
  gezakt=$((gezakt + 1))
else
  echo "  ok    A3 en hij vond niets kapots (geen bytes, dollar of sterretjes, ook niet meldend)"
fi

# ------------------------------------------------------------------ B --------
echo "B. de wachter bijt"
plant() {  # $1 = naam, $2 = verwachte soort in de uitvoer, stdin = body
  local map="b$getoetst" verwacht=1
  [ "$2" = bytes ] || verwacht="$GEFASEERD_AFLOOP"   # dollar en sterretjes: volgens de schakelaar
  bladzij "$map" index.html
  zaak "$1" "$verwacht" "$M/$map"
  in_uitvoer "   ... en telt het: $2" "  $2 per vak"
  if [ "$verwacht" = 1 ]; then
    in_uitvoer "   ... en noemt het, als blokkerend" ": $2: "
  else
    in_uitvoer "   ... en zegt dat het nog alleen meldt" "MELDT NOG"
  fi
}
plant "B1 bytes ge-escaped in TeX (H1 r3443)" bytes <<'HTML'
<p>Voor Anna: <span class="math inline">\(1.0 - 1.6 = &lt;e2&gt;&lt;88&gt;&lt;92&gt;0.6\)</span>.</p>
HTML
plant "B2 bytes rauw in een tabelcel, leidende byte ingeslikt (H1 r3257)" bytes <<'HTML'
<table><tr><td>glans (0<e2><80><93>100)</td><td><e2><88><92>110</td></tr></table>
HTML
plant "B3 <U+2212> rauw in R-uitvoer (de browser slikt hem in: 0.6 waar −0.6 staat)" bytes <<'HTML'
<pre><code>[1] <U+2212>0.6</code></pre>
HTML
# De gewone vorm: knitr zet R-uitvoer ge-escaped in de bladzij, dus alleen wie de
# tekst van een codeblok leest ziet hem (de mutatieproef vond dat B3 dit niet dekte).
plant "B3b bytes ge-escaped in R-uitvoer" bytes <<'HTML'
<div class="cell-output"><pre><code>[1] &lt;e2&gt;&lt;88&gt;&lt;92&gt;0.6</code></pre></div>
HTML
plant "B4 een é die helemaal verdwijnt (<c3><a9>)" bytes <<'HTML'
<p>afgerond op <c3><a9>n cijfer</p>
HTML
# Het patroon komt uit tekenwacht.py (zie BYTES in de kop van de wachter): in de
# Actions draait tekenwacht niet, dus moet deze hem zien.
plant "B4b de stille vervanging 'e'en waar één hoort (H3, 17-12)" bytes <<'HTML'
<p>bij groen en bordeaux afgerond op &#39;e&#39;en cijfer achter de punt</p>
HTML
plant "B5 \$…\$ in de title van een kader (MVDA 0.4.c)" dollar <<'HTML'
<div class="opgave callout" title="Vraag 0.4.c — Een $p$ opzoeken in de $F$-tabel"><p>x</p></div>
HTML
plant "B6 \$…\$ in lopende tekst" dollar <<'HTML'
<p>Bij $\alpha = .05$ verwerp je.</p>
HTML
plant "B7 *…* in een aria-label (GGZ-VS bladerknop)" sterretjes <<'HTML'
<a href="b.html" class="pagination-link" aria-label="De *p*-waarde"><span>De <em>p</em>-waarde</span></a>
HTML
plant "B8 *…* in een alt (en/book H3)" sterretjes <<'HTML'
<img src="a.png" alt="strokes up *and* down, in balance">
HTML
plant "B9 **…** in tekst" sterretjes <<'HTML'
<p>Dit is **belangrijk** om te weten.</p>
HTML
mkdir -p "$M/diep/oefenboeken/x/20_blokken"
bladzij diep oefenboeken/x/20_blokken/a.html <<'HTML'
<p>Anna: <span class="math inline">\(&lt;e2&gt;&lt;88&gt;&lt;92&gt;0.6\)</span></p>
HTML
zaak "B10 diep in een boekmap" 1 "$M/diep"
in_uitvoer "   ... met het pad erbij" "oefenboeken/x/20_blokken/a.html:"

# ------------------------------------------------------------------ C --------
echo "C. blind is 3, nooit 0"
zaak "C1 map bestaat niet" 3 "$M/bestaat_niet"
mkdir -p "$M/leeg/sub"; printf 'x' > "$M/leeg/sub/a.txt"
zaak "C2 nul .html" 3 "$M/leeg"
mkdir -p "$M/kapot"; printf '<p>caf\xe9</p>' > "$M/kapot/a.html"
zaak "C3 alleen een bestand dat geen UTF-8 is" 3 "$M/kapot"
cp "$M/schoon/index.html" "$M/kapot/b.html"
zaak "C4 een onleesbaar bestand naast een schoon" 3 "$M/kapot"
in_uitvoer "   ... en noemt het" "NIET TE LEZEN"

# ------------------------------------------------------------------ D --------
echo "D. melden blokkeert niet"
bladzij meld index.html <<'HTML'
<p>De score is -0.6 en <em>p</em> = 0.03, of 1.2e-05.</p>
<table><tr><td>NA</td><td>-1.000</td></tr></table>
HTML
zaak "D1 streepje, p = 0.03, e-notatie, NA: afloop 0" 0 "$M/meld"
in_uitvoer "   ... maar streepje geteld" "streepje per vak"
in_uitvoer "   ... en p_nul geteld" "p_nul per vak"
in_uitvoer "   ... en enot geteld" "enot per vak"
in_uitvoer "   ... en na geteld" "na per vak"

# ------------------------------------------------------------------ E --------
echo "E. het echte geval"
mkdir -p "$M/echt/manuscript"
if git -C "$REPO" show 7e0e1cd6:manuscript/h1.html > "$M/echt/manuscript/h1.html" 2>"$M/git_fout"; then
  zaak "E1 manuscript/h1.html van 7e0e1cd6 (17-12, kale tekenset)" 1 "$M/echt"
  in_uitvoer "   ... met de zin die Ben zag" "1.0 - 1.6 = »<e2><88><92>«0.6"
else
  getoetst=$((getoetst + 1)); gezakt=$((gezakt + 1))
  echo "  ZAKT  E1 kon 7e0e1cd6:manuscript/h1.html niet ophalen: $(cat "$M/git_fout")"
fi

# ------------------------------------------------------------------ S --------
echo "S. de schakelaar"
getoetst=$((getoetst + 1))
if [ "$SCHAKELAAR_REGELS" = 1 ]; then
  echo "  ok    S0 de schakelaar is één regel: DOLLAR_EN_STERRETJES_BLOKKEREN = $SCHAKELAAR"
else
  echo "  ZAKT  S0 'DOLLAR_EN_STERRETJES_BLOKKEREN = True|False' staat er $SCHAKELAAR_REGELS keer als eigen regel, niet 1"
  gezakt=$((gezakt + 1))
fi
# Een kopie van het gereedschap met alleen die ene regel anders.
kopie_met() {  # $1 = map, $2 = wat er achter "DOLLAR_EN_STERRETJES_BLOKKEREN = " komt
  mkdir -p "$1"
  cp "$GEREEDSCHAP/notatiewacht.py" "$GEREEDSCHAP/notatieregel.py" "$GEREEDSCHAP/tekenwacht.py" "$1/"
  python3 - "$1/notatiewacht.py" "$2" <<'PY'
import re, sys
pad, waarde = sys.argv[1:3]
s = open(pad, encoding="utf-8").read()
n, k = re.subn(r"^DOLLAR_EN_STERRETJES_BLOKKEREN = .*$", "DOLLAR_EN_STERRETJES_BLOKKEREN = " + waarde, s, flags=re.M)
if k != 1:
    sys.exit("schakelaarregel %d keer gevonden, niet 1" % k)
open(pad, "w", encoding="utf-8").write(n)
PY
}
if [ "$SCHAKELAAR" = True ]; then ANDER=False; ANDER_AFLOOP=0; else ANDER=True; ANDER_AFLOOP=1; fi
OM="$M/omgezet"
if kopie_met "$OM" "$ANDER" 2>"$M/kopie_fout"; then
  bladzij s_dollar index.html <<'HTML'
<div class="opgave callout" title="Vraag 0.4.c — Een $p$ opzoeken in de $F$-tabel"><p>x</p></div>
HTML
  bladzij s_ster index.html <<'HTML'
<a href="b.html" class="pagination-link" aria-label="De *p*-waarde"><span>De <em>p</em>-waarde</span></a>
HTML
  bladzij s_bytes index.html <<'HTML'
<p>Voor Anna: <span class="math inline">\(1.0 - 1.6 = &lt;e2&gt;&lt;88&gt;&lt;92&gt;0.6\)</span>.</p>
HTML
  zaak "S1 een dollar, schakelaar zoals hij staat ($SCHAKELAAR)" "$GEFASEERD_AFLOOP" "$M/s_dollar"
  WACHTER="$OM/notatiewacht.py"
  zaak "S2 dezelfde dollar, schakelaar om ($ANDER): de afloop draait om" "$ANDER_AFLOOP" "$M/s_dollar"
  zaak "S3 sterretjes, schakelaar om ($ANDER)" "$ANDER_AFLOOP" "$M/s_ster"
  zaak "S4 bytes, schakelaar om ($ANDER): blokkeren nog steeds" 1 "$M/s_bytes"
  unset WACHTER
  zaak "S5 bytes, schakelaar zoals hij staat ($SCHAKELAAR): blokkeren" 1 "$M/s_bytes"
  in_uitvoer "   ... en de schakelaar staat in de uitvoer" "schakelaar: DOLLAR_EN_STERRETJES_BLOKKEREN = $SCHAKELAAR"
else
  getoetst=$((getoetst + 1)); gezakt=$((gezakt + 1))
  echo "  ZAKT  S1-S5 kon de schakelaar in een kopie niet omzetten: $(cat "$M/kopie_fout")"
fi
if kopie_met "$M/tikfout" "'False'" 2>"$M/kopie_fout"; then
  WACHTER="$M/tikfout/notatiewacht.py"
  zaak "S6 een schakelaar die geen True of False is ('False', een tekst): kon niet kijken" 3 "$M/s_dollar"
  unset WACHTER
  in_uitvoer "   ... en zegt waarom" "alleen True of False betekent iets"
else
  getoetst=$((getoetst + 1)); gezakt=$((gezakt + 1))
  echo "  ZAKT  S6 kon de tikfout niet zetten: $(cat "$M/kopie_fout")"
fi

# ------------------------------------------------------------------ R --------
# Een nagemaakte werkkopie: het gereedschap in _tools/, één bladzij in manuscript/,
# en kapotte bladzijden alleen waar tekenwacht.py niet kijkt.
echo "R. --repo leest de werkkopie zoals tekenwacht.py"
RP="$M/repo"
mkdir -p "$RP/_tools"
cp "$GEREEDSCHAP/notatiewacht.py" "$GEREEDSCHAP/notatieregel.py" "$GEREEDSCHAP/tekenwacht.py" "$RP/_tools/"
bladzij repo manuscript/h1.html <<'HTML'
<p>Voor Anna: <span class="math inline">\(1.0 - 1.6 = -0.6\)</span>.</p>
HTML
for sub in _site/manuscript _site_en _logs .claude/worktrees/x .quarto; do
  bladzij "repo/$sub" kapot.html <<'HTML'
<p>&lt;e2&gt;&lt;88&gt;&lt;92&gt;0.6 en $p$ en *M*</p>
HTML
done
WACHTER="$RP/_tools/notatiewacht.py"
zaak "R1 kapot alleen in _site/, _logs/, .claude/, .quarto/: niet gelezen" 0 --repo
in_uitvoer "   ... en hij las precies de ene bladzij" "bladzijden gelezen: 1 in 1 vakken"
bladzij repo manuscript/h2.html <<'HTML'
<p>Anna: <span class="math inline">\(&lt;e2&gt;&lt;88&gt;&lt;92&gt;0.6\)</span></p>
HTML
zaak "R2 bytes in de werkkopie zelf: rood" 1 --repo
in_uitvoer "   ... met het pad erbij" "manuscript/h2.html:"
rm -f "$RP/_tools/tekenwacht.py"
zaak "R3 zonder tekenwacht.py: kon niet kijken, niet 'schoon'" 3 --repo
in_uitvoer "   ... en zegt wat er ontbreekt" "tekenwacht.py laat zich niet laden"
unset WACHTER

# ------------------------------------------------------------------ Z --------
echo "Z. --zonder-bytes"
WACHT_OPTIES=(--zonder-bytes)
zaak "Z1 bytes, met --zonder-bytes: niet meegeteld" 0 "$M/s_bytes"
in_uitvoer "   ... en zegt dat hardop" "niet meegeteld (--zonder-bytes)"
# Alleen de bytes vallen weg: met de schakelaar aan houdt een dollar nog tegen.
if [ "$SCHAKELAAR" = True ]; then WACHTER="$GEREEDSCHAP/notatiewacht.py"; else WACHTER="$OM/notatiewacht.py"; fi
zaak "Z2 een dollar, schakelaar aan, met --zonder-bytes: nog steeds rood" 1 "$M/s_dollar"
unset WACHTER
WACHT_OPTIES=()

echo
if [ "$gezakt" -eq 0 ]; then
  # Niet "0 gezakt": dat staat ook in "10 gezakt" (zie de briefing van 18-8).
  echo "notatiewacht_test: $getoetst zaken, alle groen"
  exit 0
fi
echo "notatiewacht_test: $getoetst zaken, $gezakt gezakt"
exit 1
