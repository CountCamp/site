#!/usr/bin/env bash
# ============================================================
# oefenboek_kaart_en_test.sh — kiest het Engelse boekoverzicht zelf het adres van
# zijn drie oefenboekkaarten?
#
#   bash _tools/tests/oefenboek_kaart_en_test.sh
#
# WAAROM (5-12-2026, spoor wegwijzer_site). De drie broertjeskaarten op
# en/book/index.qmd waren een kopie van de plank die twee keer achterliep. Nu kiest
# _tools/oefenboek_kaart_en.lua het adres bij elke bouw (zie de kop daarvan). Deze
# toets bewijst dat dat gebeurt: dat een Engels oefenboek dat erbij komt vanzelf de
# kaart wordt, en dat elke manier waarop de kaart zou kunnen liegen hardop gaat.
#
# HOE. Een klein Quarto-project onder _site_en_werk/ (gitignored), met het echte
# filter uit _tools/, en per geval één render.
#
#   1  R en JASP Engels, SPSS alleen Nederlands: R en JASP naar en/workbooks/<b>/ met
#      hreflang="en" en zonder label; SPSS naar de Nederlandse voorpagina met
#      hreflang="nl" en "(in Dutch)" vóór de pijl; de MELD-regel noemt alle drie
#   2  het Engelse R-boek weg: de R-kaart wordt Nederlands, met label
#   3  geen van beide voorpagina's voor SPSS: de kaart blijft op het vangnet (de
#      plank), de bouw meldt het (BIJ TE WERKEN) en stopt NIET
#   4  een onbekend data-oefenboek: blijft staan, wordt gemeld
#   5  een gewone link zonder data-oefenboek: onaangeroerd
#   6  een kaart weg: de bouw meldt welke er mist
#   7  een linktekst zonder slotpijl: het label komt achteraan
#
# Afloop: 0 alles goed, 1 minstens één fout, 3 kon niet kijken.
# ============================================================
set -uo pipefail
case ":$PATH:" in *":$HOME/.local/bin:"*) ;; *) PATH="$HOME/.local/bin:$PATH";; esac
export PATH LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8
REPO="$(cd "$(dirname "$0")/../.." && pwd)"
P="$REPO/_site_en_werk/oefenboek_kaart_proef${OEFENBOEK_KAART_PROEF_ACHTER:-}"
# Standaard het echte filter; de mutatieproef geeft hier een verknoeide kopie.
FILTER="${OEFENBOEK_KAART_LUA:-$REPO/_tools/oefenboek_kaart_en.lua}"
command -v quarto >/dev/null || { echo "KON NIET KIJKEN: quarto staat niet op het pad"; exit 3; }
[ -f "$FILTER" ] || { echo "KON NIET KIJKEN: $FILTER ontbreekt"; exit 3; }

FOUT=0; N=0
uitslag() {  # $1 = 0 goed / anders fout, $2 = wat
  N=$((N + 1))
  if [ "$1" -eq 0 ]; then echo "ok    $2"; else echo "FOUT  $2"; FOUT=$((FOUT + 1)); fi
}
opruimen() { rm -rf "$P"; }
trap opruimen EXIT

voorpagina() { mkdir -p "$(dirname "$P/$1")"; echo '<html><body>voorpagina</body></html>' > "$P/$1"; }

KAARTEN='### [The R practice book →](../workbooks/index.qmd#with-the-book){data-oefenboek="r" hreflang="en"} [R]{.cc-chip}

### [The JASP practice book →](../workbooks/index.qmd#with-the-book){data-oefenboek="jasp" hreflang="en"} [JASP]{.cc-chip}

### [The SPSS practice book →](../workbooks/index.qmd#with-the-book){data-oefenboek="spss" hreflang="en"} [SPSS]{.cc-chip}'

index() {  # $1 = de kaarten
  mkdir -p "$P/en/book"
  printf -- '---\ntitle: proef\nfilters:\n  - ../../_tools/oefenboek_kaart_en.lua\n---\n\n%s\n\nEen [gewone link](../workbooks/index.qmd) blijft.\n' "$1" \
    > "$P/en/book/index.qmd"
}

basis() {
  rm -rf "$P"; mkdir -p "$P/_tools"
  cp "$FILTER" "$P/_tools/oefenboek_kaart_en.lua"
  printf 'project:\n  type: default\n  render:\n    - en/book/index.qmd\n' > "$P/_quarto.yml"
  for b in r jasp spss; do voorpagina "oefenboeken/broertjes/$b/index.html"; done
  voorpagina en/workbooks/r/index.html
  voorpagina en/workbooks/jasp/index.html
  index "$KAARTEN"
}

UIT="$P/en/book/index.html"
bouw() { LOG="$(cd "$P" && quarto render en/book/index.qmd 2>&1)"; AFLOOP=$?; }
# De kop van één kaart, zonder witruimte-verschillen: alles van <a tot </a>.
kaart() { python3 - "$UIT" "$1" <<'PY'
import re, sys
t = open(sys.argv[1], encoding="utf-8").read() if __import__("os").path.isfile(sys.argv[1]) else ""
m = re.search(r'<a\b[^>]*data-oefenboek="%s"[^>]*>.*?</a>' % re.escape(sys.argv[2]), t, re.S)
print(re.sub(r"\s+", " ", m.group(0)) if m else "")
PY
}
heeft() { [[ "$1" == *"$2"* ]]; }
zegt() { printf '%s' "$LOG" | sed 's/\x1b\[[0-9;]*m//g' | grep -qF -- "$1"; }

# ------------------------------------------------------------------ 1 ----
basis; bouw
uitslag "$AFLOOP" "1 de basis bouwt (afloop $AFLOOP)"
[ "$AFLOOP" -eq 0 ] || printf '%s\n' "$LOG" | tail -8 | sed 's/^/      /'
R="$(kaart r)"; J="$(kaart jasp)"; S="$(kaart spss)"
uitslag "$(heeft "$R" 'href="../workbooks/r/index.html"' && heeft "$R" 'hreflang="en"' && ! heeft "$R" 'in Dutch' && echo 0 || echo 1)" \
  "1 R: naar en/workbooks/r/, hreflang=\"en\", zonder label   [$R]"
uitslag "$(heeft "$J" 'href="../workbooks/jasp/index.html"' && heeft "$J" 'hreflang="en"' && ! heeft "$J" 'in Dutch' && echo 0 || echo 1)" \
  "1 JASP: naar en/workbooks/jasp/, hreflang=\"en\", zonder label"
uitslag "$(heeft "$S" 'href="../../oefenboeken/broertjes/spss/index.html"' && heeft "$S" 'hreflang="nl"' && echo 0 || echo 1)" \
  "1 SPSS: naar de Nederlandse voorpagina, hreflang=\"nl\"   [$S]"
uitslag "$(heeft "$S" 'The SPSS practice book <span class="cc-oefen-nl">(in Dutch)</span> →</a>' && echo 0 || echo 1)" \
  "1 SPSS: \"(in Dutch)\" in de titel, als span, vóór de pijl"
uitslag "$(heeft "$S" 'hreflang="en"' && echo 1 || echo 0)" "1 SPSS: geen hreflang=\"en\" meer naast het Nederlandse"
uitslag "$(zegt 'MELD: oefenboekkaarten oefenboek_kaart_en.lua: R → en/workbooks/r/ (Engels), JASP → en/workbooks/jasp/ (Engels), SPSS → oefenboeken/broertjes/spss/ (in Dutch)' && echo 0 || echo 1)" \
  "1 de MELD-regel zegt wat hij koos, voor alle drie"
uitslag "$(zegt 'BIJ TE WERKEN' && echo 1 || echo 0)" "1 geen BIJ TE WERKEN als alles een doel heeft"
uitslag "$(grep -q 'href="../workbooks/index.qmd"\|href="../workbooks/index.html"' "$UIT" && echo 0 || echo 1)" \
  "5 de gewone link zonder data-oefenboek is onaangeroerd"

# ------------------------------------------------------------------ 2 ----
basis; rm -f "$P/en/workbooks/r/index.html"; bouw
R="$(kaart r)"
uitslag "$(heeft "$R" 'href="../../oefenboeken/broertjes/r/index.html"' && heeft "$R" 'hreflang="nl"' && heeft "$R" '<span class="cc-oefen-nl">(in Dutch)</span> →' && echo 0 || echo 1)" \
  "2 zonder Engels R-boek wordt de R-kaart Nederlands, met label   [$R]"

# ------------------------------------------------------------------ 3 ----
basis; rm -f "$P/oefenboeken/broertjes/spss/index.html"; bouw
S="$(kaart spss)"
uitslag "$AFLOOP" "3 zonder enige SPSS-voorpagina bouwt hij toch (afloop $AFLOOP)"
uitslag "$(heeft "$S" 'href="../workbooks/index' && heeft "$S" 'hreflang="en"' && ! heeft "$S" 'in Dutch' && echo 0 || echo 1)" \
  "3 ... de SPSS-kaart blijft op het vangnet, de Engelse plank   [$S]"
uitslag "$(zegt 'BIJ TE WERKEN: oefenboek_kaart_en.lua: SPSS blijft op het vangnet' && echo 0 || echo 1)" \
  "3 ... en de bouw zegt het (BIJ TE WERKEN)"

# ------------------------------------------------------------------ 4 ----
basis; index "$KAARTEN

### [Something else →](../workbooks/index.qmd){data-oefenboek=\"stata\"}"; bouw
uitslag "$(zegt 'data-oefenboek="stata" kent dit filter niet' && echo 0 || echo 1)" "4 een onbekend data-oefenboek wordt gemeld"
uitslag "$(heeft "$(kaart stata)" 'href="../workbooks/index' && echo 0 || echo 1)" "4 ... en blijft staan zoals hij stond"

# ------------------------------------------------------------------ 6 ----
basis; index "$(printf '%s' "$KAARTEN" | sed '/data-oefenboek="spss"/d')"; bouw
uitslag "$(zegt 'geen kaart met data-oefenboek="spss"' && echo 0 || echo 1)" "6 een ontbrekende kaart wordt gemeld"

# ------------------------------------------------------------------ 7 ----
basis; index '### [SPSS](../workbooks/index.qmd#with-the-book){data-oefenboek="spss" hreflang="en"}'; bouw
S="$(kaart spss)"
uitslag "$(heeft "$S" '>SPSS <span class="cc-oefen-nl">(in Dutch)</span></a>' && echo 0 || echo 1)" \
  "7 zonder slotpijl komt het label achteraan   [$S]"

echo
echo "$((N - FOUT)) ok, $FOUT fout, van $N"
[ "$FOUT" -eq 0 ] && exit 0 || exit 1
