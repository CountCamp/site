#!/usr/bin/env bash
# Schermafdrukken voor spoor site_stil (3-12-2026), uit de gebouwde _site/
# (na _tools/publiceer_en.sh, afloop 0). De voorpagina op 390 px, in stukken van
# 1800 px; alleen het stuk met de steunregel blijft in de repo (zie LEESBLAD.md).
set -uo pipefail
cd "$(dirname "$0")/.." || exit 3
uit=_proefdruk_site_stil
for bladzij in index.html en/index.html en/about.html; do
  naam="$(echo "$bladzij" | tr '/' '_' | sed 's/\.html$//')"
  echo "== $bladzij op 390 px"
  python3 _tools/kiek.py "$bladzij" "$uit/${naam}_390.png" --breed 390 --wortel _site --stuk 1800 2>&1 | tail -2
done
