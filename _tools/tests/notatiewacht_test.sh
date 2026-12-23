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

zaak() {  # $1 = naam, $2 = verwachte afloopcode, $3 = site-map
  local naam="$1" verwacht="$2" site="$3"
  getoetst=$((getoetst + 1))
  python3 "$GEREEDSCHAP/notatiewacht.py" --site "$site" > "$M/uit" 2>&1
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

# ------------------------------------------------------------------ B --------
echo "B. de wachter bijt"
plant() {  # $1 = naam, $2 = verwachte soort in de uitvoer, stdin = body
  local map="b$getoetst"
  bladzij "$map" index.html
  zaak "$1" 1 "$M/$map"
  in_uitvoer "   ... en noemt het: $2" ": $2: "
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

echo
if [ "$gezakt" -eq 0 ]; then
  # Niet "0 gezakt": dat staat ook in "10 gezakt" (zie de briefing van 18-8).
  echo "notatiewacht_test: $getoetst zaken, alle groen"
  exit 0
fi
echo "notatiewacht_test: $getoetst zaken, $gezakt gezakt"
exit 1
