#!/usr/bin/env bash
# ============================================================
# proefdruk_pr.sh — zorg dat er een OPEN pull request is voor een tak, en geef
# zijn nummer. Alleen voor naar_buiten.sh --proefdruk.
#
#   bash _tools/proefdruk_pr.sh <tak>
#
# Op stdout precies één regel: het nummer van de open pull request. Wat er
# gebeurde, gaat naar stderr (dat ziet wie --proefdruk draait). Afloop 0, of 1
# als er na afloop geen open pull request is: dan is er ook geen adres om te
# noemen, en noemt naar_buiten.sh er geen.
#
# WAAROM APART (23-12-2026, spoor videopagina). In naar_buiten.sh stond:
#     if gh pr view "$TAK" >/dev/null 2>&1; then echo "bestaande pull request bijgewerkt."
# gh pr view <tak> vindt óók een gemergde of gesloten pull request van die tak,
# en de >/dev/null 2>&1 gooide precies weg wat dat had laten zien. PR #2 (tak
# worktree-videopagina) was om 21:08 gemergd; de push van ronde 4 om 22:21
# meldde "bestaande pull request bijgewerkt" en het adres
# countcamp.org/pr-preview/pr-2/, maar een push op de tak van een gemergde PR
# start de Action niet (die luistert naar opened/reopened/synchronize van een
# open PR), en de proefdruk van PR #2 was om 21:09 al weggehaald: het adres gaf
# 404. Dat bijt elke vervolgronde op een tak waarvan de vorige ronde gemergd is,
# en zo werkt de drukkerij juist.
# Hier dus: alleen OPEN telt; anders een nieuwe (draft) pull request. En het
# nummer komt uit een lijst van OPEN pull requests, niet uit gh pr view <tak>,
# want bij twee PR's op één tak is niet vast welke die kiest.
# Getoetst door _tools/tests/proefdruk_pr_test.sh (met een nep-gh).
# ============================================================
set -uo pipefail
TAK="${1:?geef een taknaam}"
zeg() { echo "$*" >&2; }

staat="$(gh pr view "$TAK" --json state -q .state 2>&1)"
c=$?
if [ "$c" = 0 ] && [ "$staat" = OPEN ]; then
  zeg "  bestaande pull request bijgewerkt (open)."
else
  if [ "$c" = 0 ]; then
    zeg "  de pull request van $TAK staat op $staat, niet open; een push daarop bouwt geen proefdruk. Ik maak een nieuwe."
  else
    zeg "  nog geen pull request voor $TAK (gh: $staat); ik maak er een."
  fi
  if ! gh pr create --base main --head "$TAK" \
      --title "proefdruk: $TAK" \
      --body "Proefdruk-PR. De Action zet hem neer op /pr-preview/pr-<nummer>/ met noindex en een balk. Niet bedoeld om zomaar te mergen." \
      --draft >&2; then
    zeg "  FOUT: gh pr create mislukte; er is geen open pull request, dus ook geen proefdruk."
    exit 1
  fi
fi

nr="$(gh pr list --head "$TAK" --state open --json number -q '.[0].number' 2>&1)"
case "$nr" in
  ''|*[!0-9]*)
    zeg "  FOUT: na afloop geen open pull request voor $TAK te vinden (gh: ${nr:-niets})."
    exit 1 ;;
esac
echo "$nr"
