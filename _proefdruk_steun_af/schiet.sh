#!/usr/bin/env bash
# Schermafdrukken voor spoor site_steun_af (3-12-2026), uit de gebouwde _site/
# (na _tools/publiceer_en.sh, afloop 0). Lange bladzijden in stukken van 1800 px:
# het laatste stuk is de onderkant. cv-en.html is de doorstuurder: Chrome volgt
# hem, dus die afdruk hoort en/cv.html te tonen.
set -uo pipefail
cd "$(dirname "$0")/.." || exit 3
uit=_proefdruk_steun_af
for breed in 390 1300; do
  for bladzij in oefenboeken/index.html en/workbooks/index.html steun.html en/support.html \
                 manuscript/index.html en/book/index.html en/cv.html cv-en.html; do
    naam="$(echo "$bladzij" | tr '/' '_' | sed 's/\.html$//')"
    echo "== $bladzij op $breed px"
    python3 _tools/kiek.py "$bladzij" "$uit/${naam}_${breed}.png" --breed "$breed" --wortel _site --stuk 1800 2>&1 | tail -2
  done
done
