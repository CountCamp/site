#!/usr/bin/env bash
# ============================================================
# invulwacht_mutatieproef.sh — ziet invulwacht_test.sh het als de wachter of het
# sjabloon kreupel wordt?
#
#   bash _tools/tests/invulwacht_mutatieproef.sh
#
# Een toets die altijd groen staat, toetst niets. Hier krijgt de toets kreupele
# kopieën (hoeveel, zegt de laatste regel), en bij elk moet hij zakken (afloop niet 0):
#   1. de wachter zakt nooit, ook niet op een echte bouw (streng altijd uit);
#   2. de wachter zoekt alleen in .html (search.json en .xml vallen weg);
#   3. de wachter noemt een lege uitvoermap schoon (0 in plaats van 3);
#   4. het sjabloon schrijft altijd "zondag", wat de datum ook is;
#   5. het sjabloon zet een onleesbare prijs gewoon op de bladzij.
# Ronde 2 (6-12-2026), de cursus:
#   6. de tentamenles telt mee als "les over de stof";
#   7. de losse tentamenles erft `bevestigd` niet van zijn cursus;
#   8. aanmelden_tot sluit nooit;
#   9. de uren van een cursus staan er overgetikt ("22") in plaats van opgeteld;
#  10. de lengte van een losse les in de JSON-LD staat er vast ("vier uur");
#  11. tentamenles_van wordt genegeerd (de losse les vindt zijn cursus niet);
#  12. het dagdeel is altijd "avond" (ook voor een les die om 14:00 begint).
# Ronde 3 (7-12-2026), in voorbereiding en de knoppen:
#  13. een kaart "in voorbereiding" blijft staan na zijn tentamen;
#  14. de knop "Houd me op de hoogte" krijgt het vak niet in het onderwerp;
#  15. de betaalzin staat weer ONDER de knop Aanmelden.
# Ronde 4 (7-12-2026), aanmelden_tot bij een losse les (8 raakt sindsdien cursus
# en losse les allebei: ze delen de functie sluiting):
#  16. een losse les negeert aanmelden_tot;
#  17. een sluitdag na de proeftentamen- of doorgaan-dag geeft zonder
#      laat_aangemeld geen merk;
#  18. een losse les houdt de knop als het aanmelden dicht is;
#  19. 23:59 wordt niet "tot en met <dag>" maar "tot <dag>, 23:59";
#  20. "Doorgaan of niet" op een losse les krijgt de staart voor wie laat komt niet
#      (de testlezer van ronde 4 haakte daar af);
#  21. de staart komt er ook als het aanmelden vóór die dag al sluit;
#  22. de staart blijft staan als het aanmelden dicht is (boven "is gesloten").
# Ronde 5 (7-12-2026), doorgaat en de wachter op de doorgaan-dag (20 hangt
# sindsdien aan de gedeelde functie doorgaanFeit):
#  23. doorgaat wordt genegeerd;
#  24. een verlopen doorgaan-dag zonder doorgaat geeft geen merk;
#  25. het merk komt er al óp de doorgaan-dag (dan klopt "uiterlijk donderdag" nog);
#  26. bij nee blijft de knop Aanmelden staan;
#  27. bij nee blijft de JSON-LD EventScheduled;
#  28. een nagebootste bouwdag (AGENDA_BOUWDAG) geeft geen merk;
#  29. AGENDA_BOUWDAG wordt genegeerd (dan is vóór/óp/na niet te proeven);
#  30. een cursus negeert doorgaat;
#  31. bij nee blijft de regel Proeftentamen staan;
#  32. de wachter noemt DOORGAAT_NOG_KIEZEN zonder te zeggen wat C moet doen.
#  33. een afgelaste cursus biedt zijn tentamenles nog los aan;
#  34. op een kaart met doorgaat: ja blijft "gaat de les niet door, dan krijg je je
#      geld terug" onder de knop staan.
#  35. een afgelaste losse tentamenles zegt onder "Deze les gaat niet door" nog
#      "los te boeken".
# Afloop: 0 elke mutatie gevangen, 1 minstens één bleef groen of paste niet meer.
# ============================================================
set -uo pipefail
cd "$(dirname "$0")/../.."
M="$(mktemp -d)"
trap 'rm -rf "$M"' EXIT
ontsnapt=0
gedaan=0

kreupel_wacht() {  # $1 = naam, $2 = oud, $3 = nieuw
  local d="$M/$1"; mkdir -p "$d"
  if python3 - _tools/invulwacht.py "$d/invulwacht.py" "$2" "$3" >&2 <<'PY'
import sys
s = open(sys.argv[1], encoding="utf-8").read()
assert sys.argv[3] in s, "mutatie past niet meer: %r" % sys.argv[3]
open(sys.argv[2], "w", encoding="utf-8").write(s.replace(sys.argv[3], sys.argv[4], 1))
PY
  then echo "$d"; else echo ""; fi
}

kreupel_sjabloon() {  # $1 = naam, $2 = oud, $3 = nieuw
  local f="$M/$1.ejs"
  if python3 - agenda/agenda.ejs "$f" "$2" "$3" >&2 <<'PY'
import sys
s = open(sys.argv[1], encoding="utf-8").read()
assert sys.argv[3] in s, "mutatie past niet meer: %r" % sys.argv[3]
open(sys.argv[2], "w", encoding="utf-8").write(s.replace(sys.argv[3], sys.argv[4], 1))
PY
  then echo "$f"; else echo ""; fi
}

proef() {  # $1 = naam, $2.. = env-toewijzingen voor de toets
  local naam="$1"; shift
  gedaan=$((gedaan + 1))
  # Past de mutatie niet meer (haar ankertekst is weg), dan is er niets geproefd.
  # Tot ronde 5 telde dat als "gevangen": de toets zakte op een sjabloon dat niet
  # bestond. Zo glipte mutatie 18 erdoor toen haar anker in ronde 5 verhuisde.
  local a
  for a in "$@"; do
    if [ -z "${a#*=}" ]; then
      echo "  PAST NIET $naam — de mutatie vindt haar ankertekst niet meer"; ontsnapt=$((ontsnapt + 1)); return
    fi
  done
  if env "$@" bash _tools/tests/invulwacht_test.sh > "$M/uit" 2>&1; then
    echo "  ONTSNAPT  $naam — de toets bleef groen"; ontsnapt=$((ontsnapt + 1))
  else
    echo "  gevangen  $naam ($(command grep -c 'ZAKT' "$M/uit") zaak/zaken zakten)"
  fi
}

proef "1 wachter zakt nooit" GEREEDSCHAP="$(kreupel_wacht m1 'streng = profiel != "spook"' 'streng = False')"
proef "2 alleen .html" GEREEDSCHAP="$(kreupel_wacht m2 'SOORTEN = (".html", ".json", ".xml")' 'SOORTEN = (".html",)')"
proef "3 leeg heet schoon" GEREEDSCHAP="$(kreupel_wacht m3 'if gelezen == 0:' 'if False:')"
proef "4 altijd zondag" SJABLOON="$(kreupel_sjabloon m4 'DAGEN[new Date(Date.UTC(j, m - 1, d)).getUTCDay()]' 'DAGEN[0]')"
proef "5 onleesbaar gaat door" SJABLOON="$(kreupel_sjabloon m5 'return naam.toUpperCase() + "_ONLEESBAAR_NOG_KIEZEN";' 'return s;')"
proef "6 tentamenles telt als stof" SJABLOON="$(kreupel_sjabloon m6 'const stof = lessen.filter((s) => !s.tentamenles);' 'const stof = lessen;')"
proef "7 bevestigd niet geërfd" SJABLOON="$(kreupel_sjabloon m7 'const bevestigd = bevestigdVan(van ? van.cursus : les) || bevestigdVan(les);' 'const bevestigd = bevestigdVan(les);')"
proef "8 aanmelden sluit nooit" SJABLOON="$(kreupel_sjabloon m8 'const dicht = dag !== "" && vandaag > dag;' 'const dicht = false;')"
proef "9 uren overgetikt" SJABLOON="$(kreupel_sjabloon m9 '" In totaal " + uren(totaal) + " uur."' '" In totaal 22 uur."')"
proef "10 les altijd vier uur" SJABLOON="$(kreupel_sjabloon m10 'telwoord(duur / 60)' '"vier"')"
proef "11 tentamenles_van genegeerd" SJABLOON="$(kreupel_sjabloon m11 'return t.length === 1 ? { cursus: cursus, les: t[0] } : null;' 'return null;')"
proef "12 altijd avond" SJABLOON="$(kreupel_sjabloon m12 '(u < 12 ? "ochtend" : (u < 18 ? "middag" : "avond"))' '"avond"')"
proef "13 in voorbereiding blijft staan" SJABLOON="$(kreupel_sjabloon m13 'if (isJa(les.in_voorbereiding)) return tekst(les.tentamen);' '')"
proef "14 mailknop zonder vak" SJABLOON="$(kreupel_sjabloon m14 'if (!/^mailto:\S*[?&]subject=/i.test(maillijst) || v === "") return maillijst;' 'return maillijst;')"
proef "15 betaalzin onder de knop" SJABLOON="$(kreupel_sjabloon m15 $'<p class="cc-les-betalen"><%= html(besloten ? zonderGeldTerug(betalen) : betalen) %></p>\n<p class="cc-les-knop"><a class="cc-knop" href="<%= html(aanmelden) %>">Aanmelden</a></p>' $'<p class="cc-les-knop"><a class="cc-knop" href="<%= html(aanmelden) %>">Aanmelden</a></p>\n<p class="cc-les-betalen"><%= html(besloten ? zonderGeldTerug(betalen) : betalen) %></p>')"
proef "16 losse les negeert aanmelden_tot" SJABLOON="$(kreupel_sjabloon m16 'const sluit = sluiting(les, false);' 'const sluit = null;')"
proef "17 late aanmelding zonder merk" SJABLOON="$(kreupel_sjabloon m17 'return sluit && sluit.dag > dag ? "; LAAT_AANGEMELD_NOG_KIEZEN" : "";' 'return "";')"
proef "18 losse les dicht, knop blijft" SJABLOON="$(kreupel_sjabloon m18 '<% } else if (sluit && sluit.dicht) { %>' '<% } else if (false) { %>')"
proef "19 23:59 met uur" SJABLOON="$(kreupel_sjabloon m19 'uur === "23:59" ?' 'false ?')"
proef "20 doorgaan zonder staart" SJABLOON="$(kreupel_sjabloon m20 '(verlopen ? "; DOORGAAT_NOG_KIEZEN" : laatStaart(les, doorgaan, sluit, "hoor je het"))' '(verlopen ? "; DOORGAAT_NOG_KIEZEN" : "")')"
proef "21 staart ook als het eerder sluit" SJABLOON="$(kreupel_sjabloon m21 'return later ? "; meld je je later aan, dan " + wat + " meteen" : "";' 'return "; meld je je later aan, dan " + wat + " meteen";')"
proef "22 staart op een dichte kaart" SJABLOON="$(kreupel_sjabloon m22 'if (!isDatum(dag) || (sluit && sluit.dicht)) return "";' 'if (!isDatum(dag)) return "";')"
proef "23 doorgaat genegeerd" SJABLOON="$(kreupel_sjabloon m23 'if (s === "" || /^(ja|nee)$/i.test(s)) return s.toLowerCase();' 'return "";')"
proef "24 geen wachter op een verlopen doorgaan-dag" SJABLOON="$(kreupel_sjabloon m24 'const verlopen = isDatum(doorgaan) && vandaag > doorgaan;' 'const verlopen = false;')"
proef "25 wachter bijt al óp de dag" SJABLOON="$(kreupel_sjabloon m25 'const verlopen = isDatum(doorgaan) && vandaag > doorgaan;' 'const verlopen = isDatum(doorgaan) && vandaag >= doorgaan;')"
proef "26 nee houdt de knop" SJABLOON="$(kreupel_sjabloon m26 $'<% if (afgelast) { %>\n<% } else if (sluit && sluit.dicht) { %>' $'<% if (false) { %>\n<% } else if (sluit && sluit.dicht) { %>')"
proef "27 nee blijft EventScheduled" SJABLOON="$(kreupel_sjabloon m27 $'"endDate": lesdatum + "T" + eind + ":00" + zone(lesdatum, eind),\n    "eventStatus": afgelast ?' $'"endDate": lesdatum + "T" + eind + ":00" + zone(lesdatum, eind),\n    "eventStatus": false ?')"
proef "28 nagebootste bouwdag zonder merk" SJABLOON="$(kreupel_sjabloon m28 'const bouwdagMerk = bouwdag === "" ? "" :' 'const bouwdagMerk = true ? "" :')"
proef "29 AGENDA_BOUWDAG genegeerd" SJABLOON="$(kreupel_sjabloon m29 'const vandaag = isDatum(bouwdag) ? bouwdag :' 'const vandaag = false ? bouwdag :')"
proef "30 cursus negeert doorgaat" SJABLOON="$(kreupel_sjabloon m30 'const feit = doorgaanFeit(les, doorgaan, sluit, "cursus");' 'const feit = doorgaan === "" ? null : { dt: "Doorgaan of niet", dd: "hoor je uiterlijk " + datum(doorgaan) };')"
proef "31 nee laat de regel Proeftentamen staan" SJABLOON="$(kreupel_sjabloon m31 '<% if (proef !== "" && !afgelast) { %>' '<% if (proef !== "") { %>')"
proef "32 wachter zonder uitleg bij DOORGAAT_NOG_KIEZEN" GEREEDSCHAP="$(kreupel_wacht m32 '        if m in UITLEG:' '        if False:')"
proef "33 afgelaste cursus biedt los aan" SJABLOON="$(kreupel_sjabloon m33 '<% if (los && !afgelast) { %>' '<% if (los) { %>')"
proef "34 ja-kaart houdt de hele betaalzin" SJABLOON="$(kreupel_sjabloon m34 'return m ? m[1] + "." : zin;' 'return zin;')"
proef "35 afgelaste losse tentamenles blijft los te boeken" SJABLOON="$(kreupel_sjabloon m35 '<% if (van && !afgelast) { %>' '<% if (van) { %>')"

echo
[ "$ontsnapt" = 0 ] && echo "alle $gedaan mutaties gevangen" || echo "$ontsnapt van de $gedaan mutatie(s) ontsnapt"
[ "$ontsnapt" = 0 ]
