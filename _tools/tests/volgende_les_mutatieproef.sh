#!/usr/bin/env bash
# ============================================================
# volgende_les_mutatieproef.sh — ziet volgende_les_test.sh het als het sjabloon
# voor de regel op de voorpagina kreupel wordt?
#
#   bash _tools/tests/volgende_les_mutatieproef.sh
#
# Een toets die altijd groen staat, toetst niets. Hier krijgt de toets kreupele
# kopieën van agenda/volgende_les.ejs, en bij elk moet hij zakken (afloop niet 0):
#   1. de eerste les in het bestand in plaats van de vroegste;
#   2. een les die voorbij is, telt gewoon mee;
#   3. aanmelden_tot wordt genegeerd (de regel wijst naar een les die dicht is);
#   4. de losse tentamenles erft het merk van zijn cursus niet;
#   5. de dag van de week staat er vast ("zondag");
#   6. het vak gaat onbewerkt de bladzij op (een < wordt opmaak). Gemeten: met
#      een kale & als proef ontsnapte deze mutatie, want Quarto zet de uitvoer
#      van het sjabloon via een DOM in de bladzij, en die maakt van & zelf &amp;.
# Niet als mutatie: "in voorbereiding telt niet". Zo'n blok heeft geen lesdatum
# en valt dus ook zonder die regel weg; de regel is een tweede slot, en een
# mutatie erop kan geen toets laten zakken.
# Afloop: 0 elke mutatie gevangen, 1 minstens één bleef groen.
# ============================================================
set -uo pipefail
cd "$(dirname "$0")/../.."
M="$(mktemp -d)"
trap 'rm -rf "$M"' EXIT
ontsnapt=0
gedaan=0

kreupel_sjabloon() {  # $1 = naam, $2 = oud, $3 = nieuw
  local f="$M/$1.ejs"
  python3 - agenda/volgende_les.ejs "$f" "$2" "$3" <<'PY'
import sys
s = open(sys.argv[1], encoding="utf-8").read()
assert sys.argv[3] in s, "mutatie past niet meer: %r" % sys.argv[3]
open(sys.argv[2], "w", encoding="utf-8").write(s.replace(sys.argv[3], sys.argv[4], 1))
PY
  echo "$f"
}

proef() {  # $1 = naam, $2.. = env-toewijzingen voor de toets
  local naam="$1"; shift
  gedaan=$((gedaan + 1))
  if env "$@" bash _tools/tests/volgende_les_test.sh > "$M/uit" 2>&1; then
    echo "  ONTSNAPT  $naam — de toets bleef groen"; ontsnapt=$((ontsnapt + 1))
  else
    echo "  gevangen  $naam ($(command grep -c 'ZAKT' "$M/uit") zaak/zaken zakten)"
  fi
}

proef "1 de eerste in het bestand" SJABLOON="$(kreupel_sjabloon m1 '.sort((a, b) => (a.dag < b.dag ? -1 : (a.dag > b.dag ? 1 : 0)))[0]' '[0]')"
proef "2 voorbij telt mee" SJABLOON="$(kreupel_sjabloon m2 'if (!isDatum(dag) || dag < vandaag) return null;' 'if (!isDatum(dag)) return null;')"
proef "3 aanmelden_tot genegeerd" SJABLOON="$(kreupel_sjabloon m3 'if (tot !== "" && vandaag > tot) return null;' '')"
proef "4 merk niet geërfd" SJABLOON="$(kreupel_sjabloon m4 'merk: bevestigdVan(bron) || bevestigdVan(les)' 'merk: bevestigdVan(les)')"
proef "5 altijd zondag" SJABLOON="$(kreupel_sjabloon m5 'DAGEN[new Date(Date.UTC(j, m - 1, d)).getUTCDay()]' 'DAGEN[0]')"
proef "6 vak onbewerkt" SJABLOON="$(kreupel_sjabloon m6 '<strong><%= html(volgende.vak) %></strong>' '<strong><%= volgende.vak %></strong>')"

echo
[ "$ontsnapt" = 0 ] && echo "alle $gedaan mutaties gevangen" || echo "$ontsnapt van de $gedaan mutatie(s) ontsnapt"
[ "$ontsnapt" = 0 ]
