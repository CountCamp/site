#!/usr/bin/env bash
# ============================================================
# tekenwacht_test.sh — bijtproef voor _tools/tekenwacht.py en zijn bedrading.
#
#   bash _tools/tests/tekenwacht_test.sh
#   GEREEDSCHAP=<map met een kreupele tekenwacht.py> bash _tools/tests/tekenwacht_test.sh
#   NAAR_BUITEN=<kreupele naar_buiten.sh> bash _tools/tests/tekenwacht_test.sh
#
# Wat de wachter moet vangen (23-12-2026, spoor manuscript_minteken): de boekpers
# renderde op 17-12 in een kale tekenset, en R zette <e2><88><92>0.6 op de site waar
# −0.6 hoort. Wat deze toets eist, in vier delen:
#
#   A. SCHOON IS SCHOON. De echte repo; echte tekens (− × – ² ≤ ’ é), de HTML-tag
#      <dd> (ook ge-escaped, in een codevoorbeeld), minified JavaScript met <16>,
#      gewone apostroffen (zo'n, auto's, o'clock) en 'e' in JavaScript, en een
#      kapotte bladzij in bouwuitvoer of werkruimte (_site/, _logs/, .claude/):
#      afloop 0.
#   B. HIJ BIJT, op elke gedaante die op de site stond: het ge-escapete minteken in
#      een formule, de rauwe <e2>-tag die de browser inslikt, het maalteken, de
#      <U+2212>-vorm (ge-escaped en rauw), een bladzij diep in een submap, de
#      stille vervanging 'e'en uit H3, en de echte h1.html van site-commit
#      7e0e1cd6. Afloop 1, en hij noemt de bladzij en het teken dat er had moeten
#      staan.
#   C. HIJ ZEGT NIET "SCHOON" ALS HIJ NIET KEEK. Een map die niet bestaat, een map
#      zonder .html, een bladzij die niet te lezen is: afloop 3, nooit 0.
#   D. DE BEDRADING. naar_buiten.sh roept hem blokkerend aan op --nakijken en
#      --productie (vóór de push) en meldend op --lokaal en --proefdruk.
#
# Afloop: 0 alles goed, 1 minstens één zaak zakt.
# ============================================================
set -uo pipefail
cd "$(dirname "$0")/../.."
GEREEDSCHAP="${GEREEDSCHAP:-_tools}"
NAAR_BUITEN="${NAAR_BUITEN:-_tools/naar_buiten.sh}"
M="$(mktemp -d)"
trap 'chmod -R u+r "$M" 2>/dev/null; rm -rf "$M"' EXIT
gezakt=0
getoetst=0

zaak() {  # $1 = naam, $2 = verwachte afloopcode, $3.. = commando
  local naam="$1" verwacht="$2"; shift 2
  getoetst=$((getoetst + 1))
  "$@" > "$M/uit" 2>&1
  local echt=$?
  if [ "$echt" = "$verwacht" ]; then
    echo "  ok    $naam (afloopcode $echt)"
  else
    echo "  ZAKT  $naam — verwacht afloopcode $verwacht, kreeg $echt"
    sed 's/^/          /' "$M/uit" | tail -12
    gezakt=$((gezakt + 1))
  fi
}

in_uitvoer() {  # $1 = naam, $2 = tekst die in de laatste `zaak`-uitvoer moet staan
  getoetst=$((getoetst + 1))
  if command grep -qF -- "$2" "$M/uit"; then
    echo "  ok    $1"
  else
    echo "  ZAKT  $1 — '$2' staat niet in de uitvoer"
    sed 's/^/          /' "$M/uit" | tail -10
    gezakt=$((gezakt + 1))
  fi
}

wacht() { python3 "$GEREEDSCHAP/tekenwacht.py" --wortel "$1"; }

# Een nagemaakte wortel met één schone bladzij; $2 (optioneel) komt in de body.
nep() {  # $1 = naam, $2 = extra body -> pad
  local r="$M/$1"
  mkdir -p "$r/manuscript"
  printf '<html><body><p>Voor Anna: \\(1.0 - 1.6 = −0.6\\), 2 × 3, 0–100, r² ≤ 1, Anna’s één.</p>\n<dl><dt>a</dt><dd>b</dd></dl>\n%s\n</body></html>\n' "${2:-}" > "$r/manuscript/h1.html"
  echo "$r"
}

echo "== A. schoon is schoon"
zaak "A0 de echte repo" 0 wacht .
R="$(nep schoon)"
zaak "A1 echte tekens en een <dd>-tag" 0 wacht "$R"
in_uitvoer "A1 en hij zegt hoeveel hij las" "1 bladzijden gelezen, geen bytenotatie"
R="$(nep code '<pre><code>&lt;dl&gt;&lt;dd&gt;uitleg&lt;/dd&gt;&lt;/dl&gt;</code></pre>')"
zaak "A2 een ge-escapete <dd> in een codevoorbeeld" 0 wacht "$R"
R="$(nep js '<script>var i=n>>>16&65535;return a*h+(i*h+a*u<<16>>>0)|0</script>')"
zaak "A3 minified JavaScript met <16>" 0 wacht "$R"
R="$(nep buiten)"
for sub in _site/manuscript _site_en _logs .claude/worktrees/x .quarto; do
  mkdir -p "$R/$sub"
  printf '<p>&lt;e2&gt;&lt;88&gt;&lt;92&gt;0.6</p>\n' > "$R/$sub/kapot.html"
done
zaak "A4 kapotte bladzijden alleen in bouwuitvoer en werkruimte" 0 wacht "$R"
R="$(nep apostrof "<p>zo&#39;n auto's, 's avonds, y'all, it's five o'clock, rock'n'roll, m'n z'n d'r</p><script>var t=\"l'eau d'ici\"; k='e'+'en';</script>")"
zaak "A5 gewone apostroffen, en l'eau in JavaScript" 0 wacht "$R"

echo "== B. hij bijt"
R="$(nep formule '<p><span class="math inline">\(1.0 - 1.6 = &lt;e2&gt;&lt;88&gt;&lt;92&gt;0.6\)</span></p>')"
zaak "B1 ge-escaped minteken in een formule (zo zag Ben het)" 1 wacht "$R"
in_uitvoer "B1 en hij noemt de bladzij en het teken" "manuscript/h1.html: 1 plek(ken) — 1× − (U+2212)"
R="$(nep rauw '<p>Links tellen de afwijkingen op tot <e2>&lt;88&gt;&lt;92&gt;110, rechts tot +110.</e2></p>')"
zaak "B2 rauwe <e2>-tag die de browser inslikt" 1 wacht "$R"
in_uitvoer "B2 en hij leest het teken toch" "1× − (U+2212)"
R="$(nep streep '<th>glans (0<e2>&lt;80&gt;&lt;93&gt;100)</e2></th>')"
zaak "B3 gedachtestreepje in een tabelkop" 1 wacht "$R"
in_uitvoer "B3 en hij leest het teken" "1× – (U+2013)"
R="$(nep maal '<p>daar staat &lt;c3&gt;&lt;97&gt;2 bij de stip</p>')"
zaak "B4 maalteken (<c3><97>)" 1 wacht "$R"
in_uitvoer "B4 en hij leest het teken" "1× × (U+00D7)"
R="$(nep u_esc '<p>&lt;U+2212&gt;0.6</p>')"
zaak "B5 <U+2212> ge-escaped" 1 wacht "$R"
R="$(nep u_rauw '<td><U+2154></td>')"
zaak "B6 <U+2154> rauw" 1 wacht "$R"
R="$(nep diep)"; mkdir -p "$R/en/book/deel"
printf '<p>&lt;e2&gt;&lt;88&gt;&lt;92&gt;1</p>\n' > "$R/en/book/deel/x.html"
zaak "B7 een kapotte bladzij diep in een submap" 1 wacht "$R"
in_uitvoer "B7 en hij noemt het pad" "en/book/deel/x.html"
R="$(nep sluit '<p>tekst</e2></p>')"
zaak "B8 alleen een losse sluittag </e2>" 1 wacht "$R"
R="$(nep vervangen '<p>bij groen en bordeaux afgerond op &#39;e&#39;en cijfer achter de punt</p>')"
zaak "B10 stille vervanging: 'e'en waar één hoort (H3, 17-12)" 1 wacht "$R"
in_uitvoer "B10 en hij noemt het" "stille vervanging"
R="$M/echt"; mkdir -p "$R/manuscript"
if git show 7e0e1cd6:manuscript/h1.html > "$R/manuscript/h1.html" 2>"$M/git_fout"; then
  zaak "B9 de echte h1.html van site-commit 7e0e1cd6 (17-12-2026)" 1 wacht "$R"
  in_uitvoer "B9 en hij telt de 23 plekken" "manuscript/h1.html: 23 plek(ken)"
else
  getoetst=$((getoetst + 1)); gezakt=$((gezakt + 1))
  echo "  ZAKT  B9 kon 7e0e1cd6:manuscript/h1.html niet lezen: $(cat "$M/git_fout")"
fi

echo "== C. niet gekeken is niet schoon"
zaak "C1 een map die niet bestaat" 3 wacht "$M/bestaat_niet"
mkdir -p "$M/leeg/sub"; printf 'geen html\n' > "$M/leeg/sub/a.txt"
zaak "C2 een map zonder .html" 3 wacht "$M/leeg"
R="$(nep slot)"; printf '<p>x</p>\n' > "$R/manuscript/h2.html"; chmod 000 "$R/manuscript/h2.html"
if [ -r "$R/manuscript/h2.html" ]; then
  echo "  (C3 niet te toetsen: dit account leest een bestand met rechten 000 toch)"
else
  zaak "C3 een bladzij die niet te lezen is" 3 wacht "$R"
fi

echo "== D. de bedrading in naar_buiten.sh"
getoetst=$((getoetst + 1))
if python3 - "$NAAR_BUITEN" > "$M/uit" 2>&1 <<'PY'
import re, sys
s = open(sys.argv[1], encoding="utf-8").read()
def tak(naam):
    m = re.search(r"^%s\)\n(.*?)^  ;;" % re.escape(naam), s, re.S | re.M)
    return m.group(1) if m else ""
fout = []
f = s.split("tekens_nakijken() {", 1)[-1].split("\n}\n", 1)[0] if "tekens_nakijken() {" in s else ""
if 'tekenwacht.py"' not in f:
    fout.append("er is geen functie tekens_nakijken die tekenwacht.py draait")
if 'if [ "$streng" = blokkerend ]; then return 1; fi' not in f:
    fout.append("tekens_nakijken houdt nooit tegen")
if 'if [ "$code" -eq 0 ]; then return 0; fi' not in f:
    fout.append("tekens_nakijken laat iets anders dan afloop 0 als groen door")
if not re.search(r"^\s*tekens_nakijken\s+blokkerend \|\| code=1\s*$", tak("--nakijken"), re.M):
    fout.append("--nakijken roept hem niet blokkerend aan")
prod = tak("--productie")
a, b = prod.find("tekens_nakijken blokkerend"), prod.find("doe git push origin main")
if a < 0 or b < 0 or a > b or "exit 1" not in prod[a:prod.find("\n", a)]:
    fout.append("--productie houdt niet tegen vóór de push (wacht op %d, push op %d)" % (a, b))
for t in ("--lokaal", "--proefdruk"):
    if not re.search(r"^\s*tekens_nakijken melden\s*$", tak(t), re.M):
        fout.append("%s roept hem niet (meldend) aan" % t)
sys.exit("; ".join(fout) if fout else 0)
PY
then
  echo "  ok    D1 naar_buiten.sh: --nakijken en --productie blokkerend (vóór de push), --lokaal en --proefdruk meldend"
else
  echo "  ZAKT  D1 naar_buiten.sh: $(cat "$M/uit")"
  gezakt=$((gezakt + 1))
fi

echo
echo "$getoetst zaken, $gezakt gezakt"
[ "$gezakt" -eq 0 ]
