#!/usr/bin/env bash
# ============================================================
# proefdruk_pr_mutatieproef.sh — ziet proefdruk_pr_test.sh het als
# _tools/proefdruk_pr.sh weer de fout van 23-12-2026 maakt?
#
#   bash _tools/tests/proefdruk_pr_mutatieproef.sh
#
# Bij elke kreupele kopie moet de toets zakken (afloop niet 0):
#   1. elke PR telt als bestaand, ook een gemergde (de oude regel in naar_buiten.sh);
#   2. het nummer komt uit gh pr view <tak> in plaats van uit de open PR's
#      (bij een gemergde PR: het oude, dode nummer);
#   3. een mislukte create wordt stil ingeslikt (geen melding, geen stop). De
#      afloop blijft dan 1, want de lijst van open PR's is leeg; maar de melding
#      noemt de echte oorzaak niet meer, en daarop zakt zaak 5. (Alleen de
#      "exit 1" weghalen is géén fout: dan staat de melding er nog en stopt de
#      lijstcontrole hem alsnog. Die mutatie ontsnapte op 23-12, terecht.);
#   4. zonder open PR na afloop wordt toch een (leeg) nummer genoemd.
# Afloop: 0 elke mutatie gevangen, 1 minstens één ontsnapt of paste niet meer.
# Spoor videopagina, 23-12-2026.
# ============================================================
set -uo pipefail
cd "$(dirname "$0")/../.."
M="$(mktemp -d)"
trap 'rm -rf "$M"' EXIT
ontsnapt=0
gedaan=0

proef() {  # $1 = naam, $2 = oud, $3 = nieuw
  gedaan=$((gedaan + 1))
  if ! python3 - _tools/proefdruk_pr.sh "$M/m$gedaan.sh" "$2" "$3" 2> "$M/kreupel" <<'PY'
import sys
s = open(sys.argv[1], encoding="utf-8").read()
if sys.argv[3] not in s:
    sys.exit("mutatie past niet meer: %r" % sys.argv[3])
open(sys.argv[2], "w", encoding="utf-8").write(s.replace(sys.argv[3], sys.argv[4], 1))
PY
  then echo "  PAST NIET $1 — $(cat "$M/kreupel")"; ontsnapt=$((ontsnapt + 1)); return; fi
  if SCRIPT="$M/m$gedaan.sh" bash _tools/tests/proefdruk_pr_test.sh > "$M/uit" 2>&1; then
    echo "  ONTSNAPT  $1 — de toets bleef groen"; ontsnapt=$((ontsnapt + 1))
  else
    echo "  gevangen  $1 — $(command grep -m1 'ZAKT' "$M/uit" | sed 's/^ *//' | cut -c1-150)"
  fi
}

proef "1 elke PR telt als bestaand" 'if [ "$c" = 0 ] && [ "$staat" = OPEN ]; then' 'if [ "$c" = 0 ]; then'
proef "2 nummer uit gh pr view" \
  "nr=\"\$(gh pr list --head \"\$TAK\" --state open --json number -q '.[0].number' 2>&1)\"" \
  'nr="$(gh pr view "$TAK" --json number -q .number 2>&1)"'
proef "3 mislukte create stil ingeslikt" '    zeg "  FOUT: gh pr create mislukte; er is geen open pull request, dus ook geen proefdruk."
    exit 1' '    :'
proef "4 leeg nummer toch genoemd" "  ''|*[!0-9]*)" "  *[!0-9]*)"

echo
[ "$ontsnapt" = 0 ] && echo "alle $gedaan mutaties gevangen" || echo "$ontsnapt van de $gedaan mutatie(s) ontsnapt"
[ "$ontsnapt" = 0 ]
