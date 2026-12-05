#!/usr/bin/env bash
# ============================================================
# pers_en_oefenboek_test.sh — draait _tools/pers_en_oefenboek.sh echt, op een
# weggooikloon van de site en een weggooikloon van het lab, en eist wat de pers
# belooft. Niets in deze repo of in het lab verandert: beide kloons staan in de
# tijdelijke map ($TMPDIR) en gaan na afloop weg.
#
#   bash _tools/tests/pers_en_oefenboek_test.sh            jasp, r en mutatie
#   bash _tools/tests/pers_en_oefenboek_test.sh jasp       alleen het JASP-boek
#   bash _tools/tests/pers_en_oefenboek_test.sh r          alleen het R-boek (eerste publicatie)
#   bash _tools/tests/pers_en_oefenboek_test.sh mutatie    alleen de mutaties
#   --houd (of PROEF_HOUD=1)   laat de weggooimappen staan, en zegt waar
#
# DE SITE is deze werkkopie zoals hij NU is: een kloon van HEAD, met elk bestand dat
# git status hier anders of nieuw noemt erover, als één proefcommit in de kloon. Zo
# toetst hij wat er ligt, ook ongecommit. DE STAND VAN HET LAB is origin/main van
# countcamp_lab (naast de gedeelde checkout van de site; anders $PROEF_LAB), zoals die
# in het lab bekend is -- er wordt niets opgehaald.
#
# PER BOEK (jasp, r):
#   1. spook, links, echt: elk afloop 0.
#   2. wat er geschreven is (git status van de kloon), elk pad in een toegestane plek:
#      en/…, _tools/taalparen.tsv, _tools/en_manifest.txt, en Nederlandse bladzijden
#      onder oefenboeken/broertjes/<boek>/ die alleen in hun taalstukken verschillen
#      (nagerekend met taalonderdelen.negeer_regexen, niet met de pers zelf).
#   3. elke Engelse bladzij met een Nederlandse tweeling heeft haar rij in taalparen.tsv,
#      en elke rij van het boek haar Engelse bladzij.
#   4. de plank linkt het boek met hreflang="en", en de kaartzin noemt het hoogste
#      Engelse hoofdstuk (uitgerekend uit de zijbalk in het lab).
#   5. een tweede ronde spook verandert taalparen.tsv en de plank niet meer.
#   6. DE RIJ, met de echte functies van wachtrij.py (als die er is): paden_toets op wat
#      de pers schreef moet ZAKKEN met het rijbestand van nu, en DOOR met de regels van
#      `pers_en_oefenboek.sh <boek> rijregels` erbij; en nl_verschil plus
#      kapotte_verwijzingen op twee renders van de site (vóór en na de pers) moeten 0
#      Nederlandse veranderingen en 0 nieuwe kapotte verwijzingen geven. Zonder wachtrij.py
#      zegt hij "niet gemeten" -- en dat telt als niet groen (afloop 3).
# MUTATIE (op een eigen lab-kloon, één commit erbij):
#   m1. een werknotitie (::: {.werk}) in een Engelse bladzij: de Engelse wachter moet
#       hem vinden, de pers rood worden met afloop 1 OP DE WACHTER, en de site
#       onaangeroerd blijven.
#   m2. een wachter die afloop 0 geeft zonder iets te zeggen: de pers moet weigeren met
#       afloop 3 (stilte is niet groen).
#
# Afloop: 0 alles zoals geëist · 1 iets niet · 3 kon niet kijken (geen lab, geen quarto,
# geen wachtrij.py).
# ============================================================
set -uo pipefail
case ":$PATH:" in *":$HOME/.local/bin:"*) ;; *) PATH="$HOME/.local/bin:$PATH";; esac
export PATH
HIER="$(cd "$(dirname "$0")/../.." && pwd)"
DELEN=()
for a in "$@"; do
  case "$a" in --houd) PROEF_HOUD=1 ;; *) DELEN+=("$a") ;; esac
done
[ ${#DELEN[@]} -gt 0 ] || DELEN=(jasp r mutatie)
GEDEELD="$(dirname "$(git -C "$HIER" rev-parse --path-format=absolute --git-common-dir)")"
LABREPO="${PROEF_LAB:-$(dirname "$GEDEELD")/countcamp_lab}"
RIJ_PY="${PROEF_WACHTRIJ_PY:-$HOME/Ben_OS_brain/drukkerij/wachtrij/wachtrij.py}"
RIJ_TSV="${PROEF_WACHTRIJ_TSV:-$(dirname "$RIJ_PY")/wachtrij_en.tsv}"

command -v quarto >/dev/null || { echo "quarto staat niet op het pad — kon niet kijken"; exit 3; }
[ -d "$LABREPO/.git" ] || { echo "geen lab in $LABREPO — zet PROEF_LAB; kon niet kijken"; exit 3; }
LAB_SHA="$(git -C "$LABREPO" rev-parse --verify --quiet 'origin/main^{commit}')" \
  || { echo "het lab heeft geen origin/main — kon niet kijken"; exit 3; }

# Zonder schuine streep achteraan: $TMPDIR eindigt op macOS op "/", en met "T//pers…"
# leest wachtrij.kapotte_verwijzingen elke link als kapot (hij vergelijkt een
# genormaliseerd doel met de map zoals hij gegeven is; gemeten 5-12-2026: 350 vals).
TMP_BASIS="${TMPDIR:-/tmp}"; TMP_BASIS="${TMP_BASIS%/}"
T="$(mktemp -d "$TMP_BASIS/pers_en_oefenboek_test.XXXXXX")" || exit 3
if [ -n "${PROEF_HOUD:-}" ]; then trap 'echo "weggooimappen blijven staan: $T"' EXIT
else trap 'rm -rf "$T"' EXIT; fi
echo "pers_en_oefenboek_test — site: deze werkkopie ($(git -C "$HIER" rev-parse --short HEAD) + wat er los ligt), lab: origin/main ${LAB_SHA:0:9}"
echo "  weggooimappen in $T"
FOUT=0; BLIND=0
ok()    { echo "  ok      $*"; }
zakt()  { echo "  ZAKT    $*"; FOUT=$((FOUT + 1)); }
blind() { echo "  BLIND   $*"; BLIND=$((BLIND + 1)); }
GIT_PROEF=(-c user.name=proef -c user.email=proef@proef.invalid -c commit.gpgsign=false)

# Een kloon van deze werkkopie zoals hij nu is (zie de kop).
maak_site() {  # $1 = doelmap
  git clone --quiet --shared "$HIER" "$1" || return 3
  git -C "$1" remote set-url origin https://proef.invalid/een-proefkloon-pusht-niet
  local los
  los="$(git -C "$HIER" status --porcelain=v1 -z --untracked-files=all | tr '\0' '\n' | sed -n 's/^.[^D] //p')"
  if [ -n "$los" ]; then
    while IFS= read -r p; do
      [ -n "$p" ] || continue
      mkdir -p "$1/$(dirname "$p")" && cp -p "$HIER/$p" "$1/$p" || return 3
    done <<< "$los"
    git -C "$1" add -A && git -C "$1" "${GIT_PROEF[@]}" commit --quiet -m "proef: wat er in de werkkopie los lag" || return 3
  fi
}
maak_lab() {  # $1 = doelmap
  git clone --quiet --shared --no-checkout "$LABREPO" "$1" || return 3
  git -C "$1" remote set-url origin https://proef.invalid/een-proefkloon-pusht-niet
  git -C "$1" checkout --quiet --detach "$LAB_SHA" || return 3
  git -C "$1" update-ref refs/remotes/origin/main "$LAB_SHA"
}
pers() {  # $1 = site, $2 = lab, $3 = boek, $4 = fase, $5 = logboek
  PUBLICATIE_SITE="$1" PERS_LAB="$2" bash "$1/_tools/pers_en_oefenboek.sh" "$3" "$4" >"$5" 2>&1
}

# ---- 2 t/m 4: wat er geschreven is, de taalparen en de plank ------------------
keur_schrijven() {  # $1 = site, $2 = boek, $3 = lab
  python3 - "$1" "$2" "$3" <<'PY'
import os, re, subprocess, sys
site, boek, lab = sys.argv[1:4]
sys.path.insert(0, os.path.join(site, "_tools"))
import taalonderdelen as TO
en_map, nl_map = f"en/workbooks/{boek}", f"oefenboeken/broertjes/{boek}"
st = subprocess.run(["git", "-C", site, "status", "--porcelain=v1", "-z", "--untracked-files=all"],
                    capture_output=True, text=True, check=True).stdout
paden = sorted(e[3:] for e in st.split("\0") if len(e) > 3)
fout = []
def head(p):
    r = subprocess.run(["git", "-C", site, "show", f"HEAD:{p}"], capture_output=True, text=True)
    return r.stdout if r.returncode == 0 else None
def zonder(t):
    for _n, rx in TO.negeer_regexen():
        t = re.sub(rx, "", t)
    return t
soort = {"en": 0, "nl": 0, "tabel": 0, "manifest": 0}
for p in paden:
    if p.startswith("en/"):
        soort["en"] += 1
    elif p == "_tools/en_manifest.txt":
        soort["manifest"] += 1
    elif p == "_tools/taalparen.tsv":
        soort["tabel"] += 1
    elif p.startswith(nl_map + "/") and p.endswith(".html"):
        soort["nl"] += 1
        oud = head(p)
        if oud is None:
            fout.append(f"{p}: een nieuwe Nederlandse bladzij")
        elif zonder(open(os.path.join(site, p), encoding="utf-8").read()) != zonder(oud):
            fout.append(f"{p}: verschilt in meer dan de taalstukken")
    else:
        fout.append(f"{p}: buiten de plekken van deze pers")
voorbeeld = next((p for p in paden if p.startswith(nl_map + "/")), paden[0] if paden else "-")
print(f"  geschreven: {len(paden)} pad(en) — en/ {soort['en']}, Nederlandse tweelingen {soort['nl']}, "
      f"taalparen.tsv {soort['tabel']}, manifest {soort['manifest']}; bv. {voorbeeld}")
# 3. de taalparen
tabel = TO.paren()
rijen = {(p["nl"], p["en"]) for p in tabel if p["en"].startswith(en_map + "/")}
en = [os.path.relpath(os.path.join(dp, f), site).replace(os.sep, "/")
      for dp, dirs, fs in os.walk(os.path.join(site, en_map))
      for f in fs if f.endswith(".html") and "/libs/" not in "/" + os.path.relpath(dp, site) + "/"]
met = [e for e in en if os.path.isfile(os.path.join(site, nl_map + e[len(en_map):]))]
mist = [e for e in met if (nl_map + e[len(en_map):], e) not in rijen]
wees = [e for _n, e in rijen if not os.path.isfile(os.path.join(site, e))]
print(f"  taalparen: {len(en)} Engelse bladzij(den), {len(met)} met een Nederlandse tweeling, {len(rijen)} rij(en) "
      f"voor dit boek; {len(mist)} zonder rij, {len(wees)} rij(en) zonder bladzij")
fout += [f"{e}: heeft een Nederlandse tweeling maar geen rij in taalparen.tsv" for e in mist]
fout += [f"{e}: staat in taalparen.tsv maar niet in de site" for e in wees]
# 4. de plank
plank = re.sub(r"<!--.*?-->", "", open(os.path.join(site, "en/workbooks/index.qmd"), encoding="utf-8").read(), flags=re.S)
kaart = re.search(r"^### \[[^\]]*\]\(" + re.escape(boek) + r"/index\.html\)\{hreflang=\"en\"\}.*\n(.*)$", plank, re.M)
yml = [r for r in open(os.path.join(lab, f"boek/oefenboeken/broertjes/{boek}/en/_quarto.yml"), encoding="utf-8")
       .read().splitlines() if not r.lstrip().startswith("#")]
hoogste = max(int(m) for r in yml for m in re.findall(r'section:\s*"Chapter (\d+) ·', r))
if not kaart:
    fout.append(f"en/workbooks/index.qmd: geen kaart met een link naar {boek}/index.html en hreflang=\"en\"")
else:
    zin = re.search(r"so far for chapters 0 to (\d+)", kaart.group(1))
    print(f"  plank: kaart met link naar {boek}/index.html; kaartzin noemt hoofdstuk {zin.group(1) if zin else '-'}, "
          f"de zijbalk in het lab {hoogste}")
    if not zin or int(zin.group(1)) != hoogste:
        fout.append(f"en/workbooks/index.qmd: de kaartzin noemt niet hoofdstuk {hoogste}: {kaart.group(1)[:100]}")
intro = next((r for r in plank.splitlines() if "are in English." in r), "")
if f"]({boek}/index.html)" not in intro:
    fout.append(f"en/workbooks/index.qmd: de eerste zin noemt {boek}/index.html niet: {intro[:120]}")
gebouwd = os.path.join(site, "en/workbooks/index.html")
if f'href="{boek}/index.html"' not in open(gebouwd, encoding="utf-8").read():
    fout.append(f"en/workbooks/index.html (gebouwd door publiceer_en.sh): geen link naar {boek}/index.html")
for f in fout:
    print("    - " + f)
sys.exit(1 if fout else 0)
PY
}

# ---- 6: de rij, met de echte functies van wachtrij.py ----------------------------
keur_rij() {  # $1 = site (na de pers, ongecommit), $2 = boek, $3 = werkmap
  local site="$1" boek="$2" w="$3"
  if [ ! -f "$RIJ_PY" ] || [ ! -f "$RIJ_TSV" ]; then
    blind "de rij: $RIJ_PY of $RIJ_TSV niet gevonden — niet gemeten"; return
  fi
  bash "$site/_tools/pers_en_oefenboek.sh" "$boek" rijregels > "$w/rijregels.txt" || { zakt "rijregels gaf afloop $?"; return; }
  python3 - "$RIJ_PY" "$RIJ_TSV" "$site" "$w" "$boek" <<'PY'
import copy, importlib.util, os, subprocess, sys, tempfile
rij_py, rij_tsv, site, w, boek = sys.argv[1:6]
spec = importlib.util.spec_from_file_location("wachtrij", rij_py)
W = importlib.util.module_from_spec(spec)
spec.loader.exec_module(W)
instel, _stappen = W.lees_rij(rij_tsv)
v = W.vuil(site)
geschreven = sorted(v)
def toets(inst, wat):
    try:
        vrij = W.paden_toets(inst, inst["site"], geschreven, wat, pers=v)
        return True, f"door ({len(vrij)} pad(en) via pers_schrijft, bv. {vrij[0] if vrij else '-'})"
    except W.Stop as e:
        return False, str(e)[:240]
nu_door, nu = toets(instel, "de pers (rijbestand van nu)")
erbij = [r.split("\t")[2] for r in open(os.path.join(w, "rijregels.txt"), encoding="utf-8").read().splitlines()
         if r.startswith("#: pers_schrijft\tsite\t")]
met = copy.deepcopy(instel)
met["pers_schrijft"].setdefault(met["site"], []).extend(erbij)
met_door, metr = toets(met, "de pers (met de rijregels)")
# Zakken hoort alleen als de pers buiten en/ schreef: een rij in taalparen.tsv of een
# Nederlandse tweeling. Herpubliceert hij een boek dat al gekoppeld is, dan niet.
buiten = [p for p in geschreven if p == "_tools/taalparen.tsv" or p.startswith(f"oefenboeken/broertjes/{boek}/")]
print(f"  rij, paden_toets op {len(geschreven)} geschreven pad(en), {len(buiten)} daarvan taalparen.tsv of een "
      f"Nederlandse tweeling (dan hoort het rijbestand van nu te zakken)" + (f", bv. {buiten[0]}" if buiten else ""))
print(f"    rijbestand van nu: {'DOOR' if nu_door else 'ZAKT'} — {nu}")
print(f"    met de {len(erbij)} rijregels erbij: {'DOOR' if met_door else 'ZAKT'} — {metr}")
# De Nederlandse toets: twee renders, vóór (HEAD van de kloon) en ná (HEAD + wat de pers schreef).
subprocess.run(["git", "-C", site, "add", "-A"], check=True)
subprocess.run(["git", "-C", site, "-c", "user.name=proef", "-c", "user.email=proef@proef.invalid",
                "-c", "commit.gpgsign=false", "commit", "--quiet", "-m", "proef: wat de pers schreef"], check=True)
mappen = {}
for kant, commit in (("voor", "HEAD~1"), ("na", "HEAD")):
    d = os.path.join(w, "render_" + kant)
    subprocess.run(["git", "clone", "--quiet", "--shared", "--no-checkout", site, d], check=True)
    subprocess.run(["git", "-C", d, "checkout", "--quiet", "--detach", commit], check=True)
    env = {k: x for k, x in os.environ.items() if k != "QUARTO_PROFILE"}
    r = subprocess.run(instel["render"], shell=True, cwd=d, env=env, capture_output=True, text=True)
    if r.returncode != 0:
        print(f"    render {kant}: afloop {r.returncode} — {(r.stderr or r.stdout).strip().splitlines()[-1:]}")
        sys.exit(3)
    mappen[kant] = os.path.join(d, instel["uitvoer"])
try:
    verschil, n_weg = W.nl_verschil(mappen["voor"], mappen["na"], instel)
    nl_fout = ""
except W.Stop as e:
    verschil, n_weg, nl_fout = [], 0, str(e)
kapot = sorted(W.kapotte_verwijzingen(mappen["na"]) - W.kapotte_verwijzingen(mappen["voor"]))
n_voor, n_na = len(W.bestanden(mappen["voor"])), len(W.bestanden(mappen["na"]))
# Eén Nederlandse verandering hoort erbij, en alleen bij een eerste publicatie: kreeg de
# voorpagina van het boek in deze ronde haar paar, dan zet taallabel.py een EN-label op de
# Nederlandse plank (zie de kop van de pers, DE EERSTE PUBLICATIE VAN EEN BOEK).
rij_index = f"oefenboeken/broertjes/{boek}/index.html\ten/workbooks/{boek}/index.html\tlos"
oude_tabel = subprocess.run(["git", "-C", site, "show", "HEAD~1:_tools/taalparen.tsv"],
                            capture_output=True, text=True, check=True).stdout.splitlines()
eerste = rij_index not in oude_tabel
verwacht = [("oefenboeken/index.html", "anders")] if eerste else []
print(f"    nl_verschil: {n_voor} bestanden vóór, {n_na} na, {len(verschil)} Nederlands veranderd, "
      f"{n_weg} keer iets weggelaten volgens nl_negeer" + (f" — STOP: {nl_fout[:200]}" if nl_fout else "")
      + (f" — {', '.join(f'{p} ({s})' for p, s in verschil[:3])}" if verschil else ""))
if eerste:
    print(f"    VERWACHT bij deze eerste publicatie van {boek}: precies oefenboeken/index.html (het EN-label van "
          f"taallabel.py). Daarop houdt de rij hem tegen; deze publicatie landt met de hand, of Ben beslist "
          f"over een uitzondering in nl_negeer.")
print(f"    kapotte_verwijzingen: {len(kapot)} nieuw" + (f" — bv. {kapot[0]}" if kapot else ""))
ok = (nu_door == (not buiten)) and met_door and verschil == verwacht and not nl_fout and not kapot
sys.exit(0 if ok else 1)
PY
  case $? in
    0) ok "de rij: het rijbestand van nu zakt precies als de pers buiten en/ schreef, met de rijregels gaat hij door; Nederlands anders: alleen wat verwacht is (hierboven), 0 nieuwe kapotte links" ;;
    3) blind "de rij: een render liep vast — niet gemeten" ;;
    *) zakt "de rij: zie de regels hierboven (verwacht: nu ZAKT als de pers buiten en/ schreef, met rijregels DOOR, alleen het verwachte Nederlands, 0 kapot)" ;;
  esac
}

proef_boek() {  # $1 = jasp | r
  local boek="$1" w="$T/$1"
  echo; echo "== $boek: spook, links, echt op een kloon van de site, lab origin/main ${LAB_SHA:0:9}"
  mkdir -p "$w"
  maak_site "$w/site" || { blind "$boek: de kloon van de site lukte niet"; return; }
  maak_lab "$w/lab" || { blind "$boek: de kloon van het lab lukte niet"; return; }
  local f code
  for f in spook links echt; do
    local t0=$SECONDS
    pers "$w/site" "$w/lab" "$boek" "$f" "$w/$f.log"; code=$?
    if [ "$code" -eq 0 ]; then
      ok "fase $f: afloop 0 in $((SECONDS - t0)) s — $(grep -m1 '^FASE ' "$w/$f.log")"
    else
      zakt "fase $f: afloop $code in $((SECONDS - t0)) s — $(grep -m1 'NIET GROEN' "$w/$f.log")"
      tail -25 "$w/$f.log" | sed 's/^/          /'
      return
    fi
  done
  # Wat de spook-fase zelf telde, als voorbeeld bij de uitslag.
  sed -nE '/^  [0-9]+ Engelse bladzij\(den\) onder|rij\(en\) in _tools\/taalparen|^  kaart|^  kaartzin|^  inleiding|zwaarste Nederlandse|^  stempel:|^  taalstukken:|LET OP, EERSTE/p' "$w/spook.log" | cut -c1-260 | sed 's/^/        /'
  keur_schrijven "$w/site" "$boek" "$w/lab" && ok "wat er geschreven is, de taalparen en de plank" || zakt "wat er geschreven is, de taalparen of de plank (zie hierboven)"
  # 5. een tweede ronde: geen rij en geen plankwijziging meer erbij.
  cp "$w/site/_tools/taalparen.tsv" "$w/taalparen.na1"; cp "$w/site/en/workbooks/index.qmd" "$w/plank.na1"
  pers "$w/site" "$w/lab" "$boek" spook "$w/spook2.log"; code=$?
  if [ "$code" -ne 0 ]; then
    zakt "tweede ronde spook: afloop $code — $(grep -m1 'NIET GROEN' "$w/spook2.log")"
  elif cmp -s "$w/taalparen.na1" "$w/site/_tools/taalparen.tsv" && cmp -s "$w/plank.na1" "$w/site/en/workbooks/index.qmd"; then
    ok "tweede ronde spook: afloop 0, taalparen.tsv en de plank byte voor byte gelijk — $(grep -m1 'Engelse bladzij(den) onder' "$w/spook2.log" | sed 's/^ *//')"
  else
    zakt "tweede ronde spook veranderde taalparen.tsv of de plank nog (niet idempotent)"
  fi
  keur_rij "$w/site" "$boek" "$w"
}

proef_mutatie() {
  local w="$T/mutatie" code
  echo; echo "== mutatie: maak de Engelse wachter rood, en kijk of de pers rood wordt"
  mkdir -p "$w"
  maak_site "$w/site" || { blind "mutatie: de kloon van de site lukte niet"; return; }
  # m1: een werknotitie in een Engelse bladzij, gecommit (zodat alleen de wachter hem kan zien)
  maak_lab "$w/lab1" || { blind "mutatie: de kloon van het lab lukte niet"; return; }
  local blz="$w/lab1/boek/oefenboeken/broertjes/jasp/en/20_blokken/blok_residuen.md"
  printf '\n::: {.werk}\nWERKNOTITIE VAN DE MUTATIEPROEF -- hoort nooit in het Engels\n:::\n' >> "$blz"
  git -C "$w/lab1" "${GIT_PROEF[@]}" commit --quiet -am "mutatieproef: werknotitie in het Engels"
  git -C "$w/lab1" update-ref refs/remotes/origin/main HEAD
  local voor; voor="$(git -C "$w/site" status --porcelain --untracked-files=all | wc -l | tr -d ' ')"
  pers "$w/site" "$w/lab1" jasp spook "$w/m1.log"; code=$?
  local na; na="$(git -C "$w/site" status --porcelain --untracked-files=all | wc -l | tr -d ' ')"
  local waarom; waarom="$(grep -m1 'NIET GROEN' "$w/m1.log")"
  if [ "$code" -eq 1 ] && [[ "$waarom" == *"Engelse wachter"* ]] && [ "$na" = "$voor" ]; then
    ok "m1 werknotitie in blok_residuen.md: pers afloop 1 op de wachter, site onaangeroerd ($na pad(en) in git status) — $waarom"
    sed -n '/(de laatste regels van de wachter:)/,$p' "$w/m1.log" | grep -m2 'werknotitie' | cut -c1-160 | sed 's/^/          /'
  else
    zakt "m1 werknotitie: verwacht afloop 1 op de wachter en een schone site; kreeg afloop $code, site $voor -> $na pad(en): $waarom"
    tail -15 "$w/m1.log" | sed 's/^/          /'
  fi
  # m2: een wachter die afloop 0 geeft en niets zegt
  maak_lab "$w/lab2" || { blind "mutatie: de kloon van het lab lukte niet"; return; }
  printf 'import sys\nsys.exit(0)\n' > "$w/lab2/boek/oefenboeken/broertjes/jasp/en/_tools/toets_en.py"
  git -C "$w/lab2" "${GIT_PROEF[@]}" commit --quiet -am "mutatieproef: een stille wachter"
  git -C "$w/lab2" update-ref refs/remotes/origin/main HEAD
  pers "$w/site" "$w/lab2" jasp spook "$w/m2.log"; code=$?
  waarom="$(grep -m1 'NIET GROEN' "$w/m2.log")"
  if [ "$code" -eq 3 ] && [[ "$waarom" == *"geen gaten"* ]]; then
    ok "m2 stille wachter (afloop 0, geen woord): pers afloop 3 — $waarom"
  else
    zakt "m2 stille wachter: verwacht afloop 3 ('geen gaten' ontbreekt); kreeg afloop $code: $waarom"
  fi
}

for d in "${DELEN[@]}"; do
  case "$d" in
    jasp|r) proef_boek "$d" ;;
    mutatie) proef_mutatie ;;
    *) echo "onbekend deel: $d (jasp, r, mutatie)"; exit 2 ;;
  esac
done

echo
if [ "$FOUT" -gt 0 ]; then echo "pers_en_oefenboek_test: $FOUT ding(en) niet zoals geëist"; exit 1; fi
if [ "$BLIND" -gt 0 ]; then echo "pers_en_oefenboek_test: $BLIND ding(en) niet gemeten — niet groen"; exit 3; fi
echo "pers_en_oefenboek_test: alles zoals geëist (${DELEN[*]})"
exit 0
