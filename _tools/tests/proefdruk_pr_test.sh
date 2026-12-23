#!/usr/bin/env bash
# ============================================================
# proefdruk_pr_test.sh — toetst _tools/proefdruk_pr.sh met een nep-gh: wordt er
# een nieuwe pull request gemaakt als de oude niet meer open is, en noemt hij
# nooit een nummer dat er niet is?
#
#   bash _tools/tests/proefdruk_pr_test.sh
#   SCRIPT=<kreupele proefdruk_pr.sh> bash _tools/tests/proefdruk_pr_test.sh
#   Of hij bijt: bash _tools/tests/proefdruk_pr_mutatieproef.sh
#
# De nep-gh doet wat de echte doet voor de drie aanroepen die het script doet
# (gh pr view <tak> --json state, gh pr create, gh pr list --state open), en
# schrijft elke aanroep op. Raakt geen GitHub.
#   1. geen PR           -> create, nummer uit de lijst van open PR's
#   2. PR gemergd        -> create (de fout van 23-12-2026: PR #2)
#   3. PR gesloten       -> create
#   4. PR open           -> geen create, wel zijn nummer
#   5. create mislukt    -> afloop 1, geen nummer
#   6. na create geen open PR te vinden -> afloop 1, geen nummer
# Afloop: 0 alles goed, 1 minstens één zaak zakt.
# Spoor videopagina, 23-12-2026.
# ============================================================
set -uo pipefail
cd "$(dirname "$0")/../.."
SCRIPT="${SCRIPT:-_tools/proefdruk_pr.sh}"
case "$SCRIPT" in /*) ;; *) SCRIPT="$(pwd)/$SCRIPT" ;; esac
M="$(mktemp -d)"
trap 'rm -rf "$M"' EXIT
mkdir -p "$M/bin"
cat > "$M/bin/gh" <<'NEP'
#!/usr/bin/env bash
# nep-gh. Stand uit de omgeving: NEP_STAAT (GEEN | OPEN | MERGED | CLOSED),
# NEP_CREATE (ok | mislukt), NEP_LIJST (het nummer dat gh pr list geeft, of leeg).
echo "gh $*" >> "$NEP_LOG"
case "$1 $2" in
  "pr view")
    if [ "$NEP_STAAT" = GEEN ]; then echo "no pull requests found for branch \"$3\"" >&2; exit 1; fi
    # Zoals de echte: gh pr view <tak> geeft de oude PR, ook als die gemergd is.
    case " $* " in *" number "*) echo 2 ;; *) echo "$NEP_STAAT" ;; esac ;;
  "pr create")
    [ "$NEP_CREATE" = ok ] || { echo "pull request create failed" >&2; exit 1; }
    echo "https://github.com/CountCamp/site/pull/7"; echo 7 > "$NEP_LOG.gemaakt" ;;
  "pr list")
    if [ -f "$NEP_LOG.gemaakt" ]; then cat "$NEP_LOG.gemaakt"; else printf '%s\n' "$NEP_LIJST"; fi ;;
  *) echo "nep-gh kent '$*' niet" >&2; exit 2 ;;
esac
NEP
chmod +x "$M/bin/gh"

gezakt=0
getoetst=0
zaak() {  # $1 = naam, $2 = staat, $3 = create, $4 = lijst, $5 = verwachte afloop, $6 = verwacht nummer (of leeg), $7 = create verwacht (ja|nee)
          # en eventueel $8 = tekst die in de melding (stderr) moet staan: wie het moet oplossen, moet weten waaraan het lag
  getoetst=$((getoetst + 1))
  local log="$M/log_$getoetst"
  : > "$log"; rm -f "$log.gemaakt"
  local uit c
  uit="$(PATH="$M/bin:$PATH" NEP_LOG="$log" NEP_STAAT="$2" NEP_CREATE="$3" NEP_LIJST="$4" \
         bash "$SCRIPT" worktree-proef 2> "$M/fout_$getoetst")"
  c=$?
  local gemaakt=nee
  command grep -q '^gh pr create' "$log" && gemaakt=ja
  local melding=ja
  if [ $# -ge 8 ] && ! command grep -qF -- "$8" "$M/fout_$getoetst"; then melding="nee (mist: '$8')"; fi
  if [ "$c" = "$5" ] && [ "$uit" = "$6" ] && [ "$gemaakt" = "$7" ] && [ "$melding" = ja ]; then
    echo "  ok    $1 (afloop $c, nummer '${uit}', create $gemaakt)"
  else
    echo "  ZAKT  $1 — kreeg afloop $c, nummer '${uit}', create $gemaakt, melding $melding; verwacht $5, '$6', $7"
    sed 's/^/          /' "$M/fout_$getoetst" "$log"
    gezakt=$((gezakt + 1))
  fi
}

zaak "1 geen PR: een nieuwe"                       GEEN   ok      ""  0 7  ja
zaak "2 PR gemergd: een nieuwe (PR #2, 23-12)"     MERGED ok      "" 0 7  ja
zaak "3 PR gesloten: een nieuwe"                   CLOSED ok      "" 0 7  ja
zaak "4 PR open: bijwerken, zijn nummer"           OPEN   ok      5  0 5  nee
zaak "5 create mislukt: geen nummer, en zegt waarom" MERGED mislukt "" 1 "" ja "gh pr create mislukte"
zaak "6 na afloop geen open PR: geen nummer"       OPEN   ok      "" 1 "" nee

echo
echo "$getoetst zaken getoetst, $gezakt gezakt"
[ "$gezakt" = 0 ]
