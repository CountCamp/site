#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""en_bouw.py — de machinekamer onder _tools/publiceer_en.sh.

Elke stap is een los subcommando, zodat publiceer_en.sh ze in de goede
volgorde kan zetten en een toets ze één voor één kan proeven:

    python3 _tools/en_bouw.py bouw --soort echt|spook
        quarto render --profile en[,spook] -> _site_en/

    python3 _tools/en_bouw.py zet --naar <map>
        zet de Engelse bouw uit _site_en/ neer als <map>/en/ (+ en/libs/).
        <map> is _site, _site_spook, of "." (de repo zelf). Schrijft NIETS
        buiten <map>/en/.

    python3 _tools/en_bouw.py keur --site <map> --soort echt|spook
        alle keuringen op een gebouwde site: links, merktekens, tweelingen,
        contactgegevens, verweesde bladzijden, werkbriefjes, de stempel van
        de bijlagen uit het lab (en/book/, zie LAB_STEMPEL; en/workbooks/<naam>/,
        zie WERKBOEK_STEMPEL), en de wegwijzers naar de oefenboeken
        (_tools/oefenwijzer.py, R1-R5; een gat alleen bij een regel die blokkeert).

    python3 _tools/en_bouw.py bronnen
        de nl_bron-stempels in en/*.qmd: bestaat het pad, bestaat de commit,
        en is het Nederlands sindsdien verschoven?

    python3 _tools/en_bouw.py foto --site <map> --uit <bestand>
        een vingerafdruk (sha256 per bestand) van de NEDERLANDSE site: alles
        behalve en/ -- en van sitemap.xml alleen de adressen buiten /en/.
    python3 _tools/en_bouw.py vergelijk <foto-voor> <foto-na>
        afloop 0 als ze byte voor byte gelijk zijn, 1 met de lijst als niet.

    python3 _tools/en_bouw.py gelijk --site <map>
        is <map>/en/ (wat de bouw nakeek) gelijk aan en/ in de repo (wat er
        gecommit wordt)? Zo kan de pers niet iets anders leveren dan er
        gekeurd is.

    python3 _tools/en_bouw.py bewaar --naar <map>
    python3 _tools/en_bouw.py herstel --van <map>
        en/, het manifest en git status vóór een run vastleggen, en bij een
        mislukte run precies zo terugzetten — en nameten dat het klopt.

Afloopcodes, huisafspraak: 0 schoon, 1 er is een gat, 2 verkeerd aangeroepen,
3 kon niet kijken. Stilte betekent nooit "goed": elke keuring meldt hoeveel
hij bekeek, met één voorbeeld, ook als alles klopt.
"""
from __future__ import annotations

import argparse
import hashlib
import html
import json
import os
import re
import shutil
import signal
import subprocess
import sys
import urllib.parse

HIER = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(HIER)
sys.path.insert(0, HIER)
from tellerregel import tellerstand  # noqa: E402
# De tabel en de stukken van de taalwissel lezen we op één plek, zodat keuring,
# filter en wachtrij nooit twee lezingen van dezelfde tabel hebben.
from taalonderdelen import paren, vol_adres, stuk, pas_toe_los, BASIS  # noqa: E402
LIBS_VAN = "site_libs"      # zo noemt Quarto ze in _site_en/
LIBS_NAAR = "en/libs"       # zo staan ze op de site; Quarto negeert site_libs als bijlage
# Engelse bladzijden die NIET onder en/ staan, maar wel bij de Engelse site horen:
# de twee losse Engelse bladzijden die Quarto niet bouwt. Hun links worden net zo
# streng gekeurd, want er wordt vanuit het Engels naar gewezen.
# Tot 3-12-2026 stond hier ook cv-en.html: het Engelse CV, gebouwd door de
# Nederlandse ronde en dus met het Nederlandse menu. Sinds die dag is het
# en/cv.qmd (spoor site_steun_af) en staat er op /cv-en.html een doorstuurder
# (_tools/doorstuurders.py), geen Engelse bladzij.
ENGELS_BUITEN_EN = ["tables/index.html", "speeltjes/solomon-en.html"]
# De werkkopieën van zetters (`claude --worktree`) staan onder .claude/worktrees/,
# elk een volledige kopie van de repo. Geen bron en nooit site: keuring 0 zegt
# het hardop als er toch een in een bouwmap staat, en verder loopt geen keuring
# of vingerafdruk erdoorheen (25-10-2026).
WERKRUIMTE = ".claude"
MANIFEST = os.path.join(REPO, "_tools", "en_manifest.txt")


def zeg(regel: str = "") -> None:
    print(regel, flush=True)


def lees(pad: str) -> str:
    with open(pad, encoding="utf-8", errors="replace") as f:
        return f.read()


def loop(wortel: str):
    """os.walk, maar een map .claude/ gaat hij op geen enkele diepte in. Wie de
    lijst met mappen verder inkort (zoals foto met en/), doet dat op dezelfde lijst."""
    for dp, dn, fs in os.walk(wortel):
        dn[:] = [d for d in dn if d != WERKRUIMTE]
        yield dp, dn, fs


# ---------------------------------------------------- bewaar / herstel ----
# WAAROM. Quarto bouwt een bladzij NAAST zijn bron en verplaatst hem daarna naar
# de uitvoermap. Voor en/about.qmd betekent dat: de gecommitte en/about.html wordt
# overschreven en daarna weggehaald, naar _site_en/en/. Gemeten 25-10-2026:
# na `quarto render --profile en,spook` gaf git status " D en/about.html" en drie
# meer. Tot dan zette stap 4 van publiceer_en.sh ze toevallig terug; viel de run
# eerder om, dan bleven ze weg — en het script beloofde het tegendeel.
# Daarom bewaart de bouw en/ vooraf en zet hem daarna precies terug, en doet
# publiceer_en.sh hetzelfde voor de hele run (met het manifest erbij).
#
# Wat terugzetten betekent: elk bestand dat er bij het bewaren stond, staat er
# weer met dezelfde inhoud (en dezelfde tijd); wat er sindsdien bij kwam, gaat
# weg — dat maakte deze run zelf, want bij het bewaren stond het er niet.
# Een kopie die niet heel is, wordt NIET gebruikt: dan haalt herstel niets weg en
# zet niets terug, en zegt dat (afloop 3). Liever een rommelige repo dan een die
# is "hersteld" vanaf een halve kopie.
BEWAAR_LIJST = "bewaard.json"


def _bestanden(wortel: str) -> dict[str, str]:
    uit = {}
    for dp, _dn, fs in os.walk(wortel):
        for f in fs:
            p = os.path.join(dp, f)
            uit[os.path.relpath(p, wortel)] = p
    return uit


def _sha(p: str) -> str:
    with open(p, "rb") as f:
        return hashlib.sha256(f.read()).hexdigest()


def _git_status() -> list[str] | None:
    r = subprocess.run(["git", "status", "--porcelain=v1", "--untracked-files=all"],
                       cwd=REPO, capture_output=True, text=True)
    return r.stdout.splitlines() if r.returncode == 0 else None


def bewaar(map_: str, met_run: bool) -> dict:
    """Een echte kopie van en/ naar <map_>/en — geen harde link, want Quarto
    schrijft IN het bestand voor hij het verplaatst. Met met_run ook het manifest
    en git status. De lijst (met sha256) wordt als laatste geschreven: zonder
    lijst geen herstel."""
    if os.path.isdir(map_):
        shutil.rmtree(map_)  # onze eigen werkmap onder _site_en_werk/ (gitignored)
    os.makedirs(map_)
    bron = os.path.join(REPO, "en")
    shutil.copytree(bron, os.path.join(map_, "en"), copy_function=shutil.copy2, symlinks=True)
    lijst = {"en": {rel: _sha(p) for rel, p in _bestanden(os.path.join(map_, "en")).items()},
             "manifest": None, "status": None}
    for rel, p in _bestanden(bron).items():   # is de kopie gelijk aan het origineel?
        if lijst["en"].get(rel) != _sha(p):
            raise OSError(f"de kopie van en/{rel} is niet gelijk aan het origineel")
    if met_run:
        if os.path.isfile(MANIFEST):
            shutil.copy2(MANIFEST, os.path.join(map_, "en_manifest.txt"))
            lijst["manifest"] = _sha(os.path.join(map_, "en_manifest.txt"))
        lijst["status"] = _git_status()
    with open(os.path.join(map_, BEWAAR_LIJST), "w", encoding="utf-8") as f:
        json.dump(lijst, f, indent=0, sort_keys=True)
    return lijst


def herstel(map_: str) -> tuple[int, list[str]]:
    """Zet en/ (en, als het bewaard is, het manifest) terug zoals in <map_>, en
    meet na. Geeft (afloop, regels om te zeggen): 0 alles weer zoals het was,
    1 git status verschilt buiten wat hier teruggezet wordt, 3 kon niet."""
    lijst_pad = os.path.join(map_, BEWAAR_LIJST)
    if not os.path.isfile(lijst_pad):
        return 3, [f"FOUT: geen {BEWAAR_LIJST} in {map_} — er is niets bewaard; niets teruggezet, niets weggehaald"]
    lijst = json.load(open(lijst_pad, encoding="utf-8"))
    bewaard, en = os.path.join(map_, "en"), os.path.join(REPO, "en")
    oud = _bestanden(bewaard)
    if {r: _sha(p) for r, p in oud.items()} != lijst["en"]:
        return 3, [f"FOUT: de bewaarde kopie in {map_} is niet heel — niets teruggezet, niets weggehaald"]
    nu = _bestanden(en)
    terug, weg = [], []
    for rel, src in sorted(oud.items()):
        dst = os.path.join(en, rel)
        if rel not in nu or _sha(dst) != lijst["en"][rel]:
            os.makedirs(os.path.dirname(dst), exist_ok=True)
            shutil.copy2(src, dst)
            terug.append("en/" + rel)
    for rel in sorted(set(nu) - set(oud)):
        os.remove(os.path.join(en, rel))
        weg.append("en/" + rel)
    for dp, _dn, _fs in os.walk(en, topdown=False):
        if dp != en and not os.listdir(dp) and not os.path.isdir(os.path.join(bewaard, os.path.relpath(dp, en))):
            os.rmdir(dp)
    if lijst["manifest"] and (not os.path.isfile(MANIFEST) or _sha(MANIFEST) != lijst["manifest"]):
        shutil.copy2(os.path.join(map_, "en_manifest.txt"), MANIFEST)
        terug.append(os.path.relpath(MANIFEST, REPO))
    # de nameting: niet geloven dat het gelukt is, kijken
    na = {r: _sha(p) for r, p in _bestanden(en).items()}
    anders = ["en/" + r for r in sorted(set(lijst["en"]) ^ set(na))] \
        + ["en/" + r for r in sorted(set(na) & set(lijst["en"])) if na[r] != lijst["en"][r]]
    if lijst["manifest"] and _sha(MANIFEST) != lijst["manifest"]:
        anders.append(os.path.relpath(MANIFEST, REPO))
    regels = [f"{len(terug)} teruggezet, {len(weg)} weggehaald (die maakte deze run zelf); "
              f"nagemeten: {len(na)} bestand(en) onder en/"
              + (" en het manifest" if lijst["manifest"] else "") + f", {len(anders)} anders"]
    regels += [f"  teruggezet: {r}" for r in terug[:10]] + [f"  weggehaald: {r}" for r in weg[:10]]
    if anders:
        return 3, regels + [f"FOUT: na het terugzetten nog anders: {r}" for r in anders[:20]]
    if lijst["status"] is not None:
        nu_status = _git_status()
        if nu_status is None:
            return 3, regels + ["FOUT: git status liep vast — kon niet nameten of de rest van de repo ongemoeid bleef"]
        if nu_status != lijst["status"]:
            bij = [s for s in nu_status if s not in lijst["status"]]
            af = [s for s in lijst["status"] if s not in nu_status]
            return 1, regels + ["LET OP: git status is NIET meer zoals vóór de run — buiten en/ en het manifest, "
                                "dus niet door dit herstel terug te zetten (door deze run, of door iemand anders "
                                "die tegelijk in deze map werkte):"] \
                + [f"  nu wel:  {s}" for s in bij[:20]] + [f"  nu niet: {s}" for s in af[:20]]
        regels.append(f"git status gelijk aan vóór de run ({len(nu_status)} regel(s))")
    return 0, regels


def cmd_bewaar(a) -> int:
    try:
        lijst = bewaar(os.path.abspath(a.naar), met_run=True)
    except OSError as e:
        zeg(f"  FOUT: kon de repo niet bewaren ({e}) — dan kan een mislukte run hem ook niet terugzetten")
        return 3
    zeg(f"  bewaard vóór de run: {len(lijst['en'])} bestand(en) onder en/, "
        + ("het manifest, " if lijst["manifest"] else "geen manifest, ")
        + (f"git status ({len(lijst['status'])} regel(s))" if lijst["status"] is not None else "git status: KON NIET KIJKEN")
        + f" -> {os.path.relpath(os.path.abspath(a.naar), REPO)}")
    return 0 if lijst["status"] is not None else 3


def cmd_herstel(a) -> int:
    code, regels = herstel(os.path.abspath(a.van))
    for r in regels:
        zeg("  " + r)
    return code


# ---------------------------------------------------------------- bouw ----
def cmd_bouw(a) -> int:
    profiel = "en" if a.soort == "echt" else "en,spook"
    if shutil.which("quarto") is None:
        zeg("FOUT: quarto staat niet op het pad — kon niet bouwen")
        return 3
    doel = os.path.join(REPO, "_site_en")
    if os.path.isdir(doel):
        shutil.rmtree(doel)  # bouw-uitvoer, staat in .gitignore; altijd vers
    # Quarto verplaatst wat hij naast de bron bouwt (zie bewaar/herstel hierboven):
    # en/ eerst bewaren, en wat er ook gebeurt daarna precies terugzetten.
    voor_bouw = os.path.join(REPO, "_site_en_werk", "en_voor_bouw")
    try:
        bewaar(voor_bouw, met_run=False)
    except OSError as e:
        zeg(f"  FOUT: kon en/ niet bewaren vóór de bouw ({e}) — niet gebouwd, want Quarto zou hem verplaatsen")
        return 3
    zeg(f"  $ quarto render --profile {profiel}   (via _tools/schone_bouw.py: in een kopie zonder .claude/)")
    # Niet ter plaatse: Quarto loopt de hele projectmap af, ook de werkkopieën van
    # andere zetters onder .claude/worktrees/ (22-11-2026, spoor pers_nacht). In de
    # kopie verplaatst Quarto en/*.html daar, niet hier; bewaar/herstel blijft staan
    # als tweede slot.
    try:
        r = subprocess.run([sys.executable, os.path.join(REPO, "_tools", "schone_bouw.py"),
                            "--uit", "_site_en", "--", "render", "--profile", profiel],
                           cwd=REPO, capture_output=True, text=True)
    finally:
        h_code, h_regels = herstel(voor_bouw)
        zeg("  en/ in de repo terug zoals vóór de bouw: " + h_regels[0])
        for regel in h_regels[1:]:
            zeg("  " + regel)
    if h_code != 0:
        zeg("  FOUT: en/ in de repo is niet terug zoals vóór de bouw (zie hierboven)")
        return 3
    log = os.path.join(doel, "_bouwlog.txt")
    os.makedirs(doel, exist_ok=True)
    with open(log, "w", encoding="utf-8") as f:
        f.write(r.stdout + "\n" + r.stderr)
    waarsch = [l for l in (r.stdout + r.stderr).splitlines()
               if re.search(r"WARN|ERROR|Unable to resolve", l)]
    # Een filter dat iets hardop moet zeggen zonder de bouw te laten stoppen, schrijft
    # een regel die met "MELD: " begint (28-11-2026, spoor boek_overzicht_en:
    # _tools/boek_inhoud_en.lua zegt zo wat hij zag, en BIJ TE WERKEN als de tabel in
    # en/book/index.qmd achterloopt). Zonder deze regels stond dat alleen in de log,
    # en die leest niemand: een melding die niemand ziet, is stilte.
    # Gezocht ná het weghalen van Quarto's kleurcodes, niet aan het begin van de regel:
    # Quarto zet de stderr van een filter achter de kleurcode van zijn vorige regel
    # (gemeten: "\x1b[39mMELD: inhoud ..."), en dan miste startswith hem.
    for l in (r.stdout + r.stderr).splitlines():
        m = re.search(r"MELD: (.*)", re.sub(r"\x1b\[[0-9;]*m", "", l))
        if m:
            zeg("  " + m.group(1))
    if r.returncode != 0:
        zeg(f"  FOUT: de Engelse bouw liep vast (afloop {r.returncode}); log: {log}")
        for l in (r.stderr or r.stdout).splitlines()[-15:]:
            zeg("    " + l)
        return 1
    bladz = sorted(os.path.relpath(os.path.join(dp, f), doel)
                   for dp, _d, fs in os.walk(os.path.join(doel, "en")) for f in fs if f.endswith(".html"))
    zeg(f"  gebouwd: {len(bladz)} Engelse bladzijde(n) onder en/ — bv. {bladz[0] if bladz else '(geen)'}")
    if waarsch:
        # Een waarschuwing van Quarto is hier geen ruis: "Invalid 'lang' value '../en'"
        # en "Unable to resolve link target" waren allebei echte fouten met afloop 0.
        zeg(f"  FOUT: Quarto gaf {len(waarsch)} waarschuwing(en); bij afloop 0 is dat precies de stille soort:")
        for l in waarsch[:10]:
            zeg("    " + l)
        return 1
    if not bladz:
        zeg("  FOUT: geen enkele bladzij onder _site_en/en/ — een lege bouw is geen bouw")
        return 1
    return 0


# ----------------------------------------------------------------- zet ----
def gegenereerd_in_repo(wortel: str = REPO) -> list[str]:
    """Welke bestanden onder <wortel>/en/ maakt deze bouw? Elke .html waarvan in
    de REPO een .qmd naast staat, plus alles onder en/libs/. Niets anders: een
    losse Engelse HTML die een later spoor in en/ zet (een speeltje, een
    hoofdstuk), is niet van ons — die blijft staan, in de repo én in een bouwmap.
    <wortel> is de repo of een gebouwde site (_site, _site_spook); de bronnen
    staan altijd in de repo, dus daar wordt gekeken of er een .qmd is."""
    uit = []
    for dp, _d, fs in os.walk(os.path.join(wortel, "en")):
        rel_dp = os.path.relpath(dp, wortel)
        if rel_dp == LIBS_NAAR or rel_dp.startswith(LIBS_NAAR + os.sep):
            uit += [os.path.join(rel_dp, f) for f in fs]
            continue
        for f in fs:
            if f.endswith(".html") and os.path.exists(os.path.join(REPO, rel_dp, f[:-5] + ".qmd")):
                uit.append(os.path.join(rel_dp, f))
    return sorted(uit)


def cmd_zet(a) -> int:
    bron = os.path.join(REPO, "_site_en")
    if not os.path.isdir(os.path.join(bron, "en")):
        zeg("FOUT: _site_en/en/ bestaat niet — eerst `en_bouw.py bouw`")
        return 2
    naar = os.path.abspath(a.naar)
    if not os.path.isdir(naar):
        zeg(f"FOUT: {naar} bestaat niet — eerst de Nederlandse bouw")
        return 2
    in_repo = os.path.samefile(naar, REPO)
    if not in_repo and not os.path.isfile(os.path.join(naar, "index.html")):
        zeg(f"FOUT: {naar} is geen gebouwde site en niet de repo — eerst de Nederlandse bouw")
        return 2
    doel_en = os.path.join(naar, "en")

    # 1. weg wat de vorige keer door deze bouw gemaakt is, en alleen dat — in de
    #    repo en in een bouwmap op dezelfde manier. Eerst werd een bouwmap hier
    #    helemaal geleegd, en dan verdween een losse Engelse bladzij die een later
    #    spoor onder en/ zet (hij komt als bijlage uit de repo) uit de site die
    #    gekeurd werd: zijn links leken dood, of hij werd niet gekeurd.
    oud = gegenereerd_in_repo(naar)
    for rel in oud:
        os.remove(os.path.join(naar, rel))
    libs = os.path.join(naar, LIBS_NAAR)
    if os.path.isdir(libs):
        shutil.rmtree(libs)
    waar = "repo" if in_repo else os.path.relpath(naar, REPO)
    zeg(f"  {waar}: {len(oud)} oude gegenereerde bestanden onder en/ weggehaald "
        f"(bronnen en losse Engelse bladzijden blijven)")

    # 2. de bladzijden, met hun verwijzingen naar site_libs omgezet
    n_bladz = n_refs = 0
    for dp, _d, fs in os.walk(os.path.join(bron, "en")):
        for f in fs:
            src = os.path.join(dp, f)
            rel = os.path.relpath(src, bron)            # en/...
            dst = os.path.join(naar, rel)
            os.makedirs(os.path.dirname(dst), exist_ok=True)
            if f.endswith(".html"):
                s = lees(src)
                # vanaf en/x.html is site_libs "../site_libs/"; vanaf en/a/x.html "../../site_libs/"
                diepte = rel.count("/")                  # en/x.html -> 1
                oud_pref = "../" * diepte + LIBS_VAN + "/"
                nieuw_pref = "../" * (diepte - 1) + "libs/"
                n_refs += s.count(oud_pref)
                s = s.replace(oud_pref, nieuw_pref)
                with open(dst, "w", encoding="utf-8") as g:
                    g.write(s)
                n_bladz += 1
            else:
                shutil.copy2(src, dst)
    # 3. de bibliotheken
    shutil.copytree(os.path.join(bron, LIBS_VAN), os.path.join(naar, LIBS_NAAR))
    n_libs = sum(len(fs) for _dp, _d, fs in os.walk(os.path.join(naar, LIBS_NAAR)))
    zeg(f"  neergezet in {os.path.relpath(naar, REPO) or '.'}/en/: {n_bladz} bladzijde(n), "
        f"{n_refs} verwijzing(en) site_libs → libs, {n_libs} bibliotheekbestand(en)")
    if n_bladz == 0:
        zeg("  FOUT: niets neergezet")
        return 1
    return 0


# ---------------------------------------------------------------- keur ----
REF = re.compile(r'\b(?:href|src)\s*=\s*"([^"]*)"', re.I)
# Een plek in een JavaScript-sjabloon is geen bestand. Waarom (spoor en_pers_jasp,
# 30-11-2026): Quarto's lightbox bij de klikbeelden zet
# querySelector(`a[href="${href}"] img`)  in de bladzij, en REF las dat als een link
# naar het bestand "${href}". Sinds de Nederlandse JASP-pers van 29-11 (f5cdd4f7)
# gaf dat 4 gaten op Nederlandse tweelingen en was elke Engelse pers rood, wat er in
# en/ ook stond. Eerst geprobeerd: de binnenkant van elk <script> overslaan. Gemeten
# op de 84 gekeurde bladzijden verdween dan ook een échte link uit de keuring --
# manuscript/h0 t/m h3 -> woorden.html, die alleen in een script staat. Dus alleen
# wat `${` draagt, en hardop geteld. Hetzelfde staat in publish_workbook.py
# (validate_assets), dat dit bestand niet laadt voor een Nederlands oefenboek.
# Getoetst: _tools/tests/en_links_script_test.py.
SJABLOONPLEK = "${"
CSS_URL = re.compile(r'url\(\s*["\']?([^"\')]+)["\']?\s*\)', re.I)


def los_op(site: str, pagina: str, ref: str) -> tuple[str, str | None]:
    """Waar komt `ref` op `pagina` uit? Geeft (soort, pad-in-site of None).
    soort: extern | anker | lokaal"""
    r = html.unescape(ref.strip())
    if not r or r.startswith("#"):
        return "anker", None
    if r.startswith(("mailto:", "tel:", "javascript:", "data:")):
        return "extern", None
    if r.startswith(BASIS) or r == BASIS.rstrip("/"):
        r = "/" + r[len(BASIS):]           # een vol countcamp.org-adres moet hier bestaan
    elif re.match(r"^[a-z][a-z0-9+.-]*:", r, re.I) or r.startswith("//"):
        return "extern", None
    r = urllib.parse.unquote(r.split("#")[0].split("?")[0])
    if r.startswith("/"):
        doel = r.lstrip("/")
    else:
        doel = os.path.normpath(os.path.join(os.path.dirname(pagina), r))
    if doel == ".":
        doel = ""
    if doel.startswith(".."):
        return "lokaal", "<buiten de site>/" + doel
    # Een map (ook de wortel, "" — https://countcamp.org/) wordt zijn index.html.
    if doel == "" or r.endswith("/") or os.path.isdir(os.path.join(site, doel)):
        doel = os.path.join(doel, "index.html") if doel else "index.html"
    return "lokaal", doel


def engelse_bladzijden(site: str) -> list[str]:
    uit = []
    for dp, _d, fs in loop(os.path.join(site, "en")):
        for f in fs:
            if f.endswith(".html"):
                uit.append(os.path.relpath(os.path.join(dp, f), site))
    return sorted(uit)


def keur_links(site: str, bladzijden: list[str]) -> tuple[list[str], int, str, int]:
    """Geeft (gaten, aantal lokale verwijzingen, voorbeeld van een goede, aantal
    sjabloonplekken die niet meetelden -- zie SJABLOONPLEK)."""
    gaten, n, voorbeeld, sjabloon = [], 0, "", 0
    for p in bladzijden:
        tekst = lees(os.path.join(site, p))
        for ref in sorted(set(REF.findall(tekst))):
            if SJABLOONPLEK in ref:
                sjabloon += 1
                continue
            soort, doel = los_op(site, p, ref)
            if soort != "lokaal":
                continue
            n += 1
            if not os.path.isfile(os.path.join(site, doel)):
                gaten.append(f"{p}  ->  {ref}  (zoekt {doel})")
            elif not voorbeeld:
                voorbeeld = f"{p} -> {ref}"
    # en de css onder en/libs: lettertypes en plaatjes die de stijlbladen laden
    for dp, _d, fs in os.walk(os.path.join(site, LIBS_NAAR)):
        for f in fs:
            if not f.endswith(".css"):
                continue
            css = os.path.relpath(os.path.join(dp, f), site)
            for ref in sorted(set(CSS_URL.findall(lees(os.path.join(site, css))))):
                soort, doel = los_op(site, css, ref)
                if soort != "lokaal":
                    continue
                n += 1
                if not os.path.isfile(os.path.join(site, doel)):
                    gaten.append(f"{css}  ->  url({ref})  (zoekt {doel})")
    return gaten, n, voorbeeld, sjabloon


# ----------------------------------------------------- contactgegevens ----
# Elk mailadres en elke IBAN op een Engelse bladzij staat ook op zijn Nederlandse
# tweeling. Een tikfout in een rekeningnummer is het soort fout dat niemand ziet
# tot het geld nergens aankomt.
#
# IBAN: landcode, twee cijfers, dan groepjes van hooguit vier (de laatste mag
# korter: "… 1306 05"). Een te krappe vorm zou het staartje missen, en een
# tikfout zit net zo goed in het staartje.
IBAN = re.compile(r"\b[A-Z]{2}\d{2}(?: ?[A-Z0-9]{1,4}){2,8}\b")
# ALLEEN WAT EEN BEZOEKER ZIET (28-11-2026, spoor contactwacht_script). Tot die dag
# las de keuring de hele HTML, en in het script van de werknotities-knop in het
# boek staat `a.href = 'mailto:' + ADRES;`. Dat las hij als een mailadres, tot het
# eerste aanhalingsteken: zes regels script en commentaar. Zolang de Engelse en de
# Nederlandse h1 hetzelfde commentaar droegen, stond dat "adres" op beide en kwam
# het door; toen lab 72a83989 dat commentaar veranderde, werd het het enige gat
# in de spooksite van en_bij_boek_h1 — terwijl er geen enkel adres verschilde.
# Daarom gaan script, stijl en HTML-commentaar er vóór het zoeken af, aan de
# Engelse kant. Een adres staat in de tekst of in een href — of als tekenreeks in
# een script, en die leest adressen_in_scripts apart (sinds 30-11-2026).
ONZICHTBAAR = re.compile(r"<(script|style)\b[^>]*>.*?</\1\s*>|<!--.*?-->", re.S | re.I)
# Een mailadres houdt op bij het eerste teken dat er niet in kan staan. Tot
# 28-11-2026 alleen bij " en ?, en dan liep een mailto: buiten een href door tot
# het volgende aanhalingsteken, hoe ver dat ook stond.
MAILTO = re.compile(r"mailto:([^\"'?<>\s]+)")
# MAAR HET ENIGE ADRES IN HET BOEK STAAT IN EEN SCRIPT (30-11-2026, spoor
# contact_adres_wacht). De twijfelknop zet het pas in de browser neer, uit
# `var ADRES = 'vragen@countcamp.org';` in de after-body van het lab — en sinds
# 28-11 las niets dat nog na: een tikfout daarin ging ongezien live. Daarom telt
# in een script één ding wél: een tekenreeks die precies een mailadres is.
# `'mailto:' + ADRES` blijft erbuiten (geen tekenreeks is daar een adres), en
# JavaScript-commentaar ook: wat daar staat, draait niet.
# Gemeten 30-11-2026 over alle 488 bladzijden van de site: precies één zo'n
# tekenreeks, vragen@countcamp.org, op 18 boekbladzijden. Een lossere vorm (alles
# met een @) vond er ook "@@", "@popperjs/core" en een mathjax@3-adres — ruis uit
# de bibliotheken, die per Quarto-versie kan verschillen.
# Een komma waar de punt hoort telt mee: dat is dé tikfout die de vorm breekt (ze
# liggen naast elkaar), en een vorm die hem niet herkent zou hem ook niet nakijken.
JS_STUK = re.compile(r"""/\*.*?\*/|//[^\n]*|'(?:[^'\\\n]|\\.)*'|"(?:[^"\\\n]|\\.)*"|`(?:[^`\\]|\\.)*`""", re.S)
ADRES_LETTERLIJK = re.compile(r"[\w.%+-]+@[\w-]+(?:[.,][\w-]+)*[.,][A-Za-z]{2,}")


def adressen_in_scripts(t: str) -> list[str]:
    """Elke tekenreeks in een <script> die precies een mailadres is. JS_STUK loopt
    het script van links naar rechts af: wat het eerst begint, commentaar of
    tekenreeks, wint — zo telt een // in 'https://…' niet als commentaar, en een
    adres tussen /* */ niet als tekenreeks."""
    uit = []
    for m in ONZICHTBAAR.finditer(t):
        if (m.group(1) or "").lower() != "script":
            continue
        for stuk in JS_STUK.finditer(m.group(0)[m.group(0).index(">") + 1:]):
            s = stuk.group(0)
            if s[0] in "'\"`" and ADRES_LETTERLIJK.fullmatch(s[1:-1]):
                uit.append(s[1:-1])
    return uit


def heel_in(ding: str, tekst: str) -> bool:
    """Staat `ding` in `tekst` als geheel, en niet als stukje van een langer adres
    of nummer? Tot 28-11-2026 een gewone `in`, en dan kwam "vragen@countcamp.or"
    door omdat het een stukje is van "vragen@countcamp.org"."""
    return re.search(r"(?<![\w.+%-])" + re.escape(ding) + r"(?![\w-]|\.\w)", tekst) is not None


def keur_contact(t_en: str, t_nl: str) -> tuple[list[tuple[str, str]], list[tuple[str, str]], int]:
    """Eén tweeling: ([(soort, wat) nagelopen], [(soort, wat) dat niet op de
    Nederlandse staat], hoeveel keer "mailto:" in script/stijl/commentaar is
    overgeslagen).

    De Engelse kant: alleen wat een bezoeker ziet, plus de mailadressen die een
    script als tekenreeks draagt (adressen_in_scripts). De Nederlandse kant blijft heel
    (op de data:-adressen na): die is de maat, en een adres dat daar alleen in een
    script staat, bestaat wel. Wat de Nederlandse kant daar extra draagt, kan een
    Engels adres niet goedpraten zolang het als geheel moet staan (heel_in)."""
    # NIET in data:-adressen zoeken (25-10-2026, spoor en_boekpers). Een bladzij uit
    # het lab sluit zijn figuren en lettertypes in als base64 (embed-resources), en
    # daarin vond dit patroon op en/book/h0.html vijf "rekeningnummers", alle vijf in
    # een data:-adres. Drie kwamen door omdat hetzelfde lettertype ook in de
    # Nederlandse h0 zit; "ZJ11OT" en "JP38UR0" zaten in de Engelse figuur en
    # werden twee gaten die er niet waren. Een rekeningnummer staat in de tekst.
    zonder_data = lambda t: re.sub(r"data:[^\"')\s]*", "", t)  # noqa: E731
    weg = "".join(m.group(0) for m in ONZICHTBAAR.finditer(t_en))
    zichtbaar = zonder_data(ONZICHTBAAR.sub(" ", t_en))
    t_nl = zonder_data(t_nl)
    nagelopen, fout = [], []
    for soort, gevonden in (("mailadres", MAILTO.findall(zichtbaar)),
                            ("mailadres in script", adressen_in_scripts(t_en)),
                            ("rekeningnummer", IBAN.findall(zichtbaar))):
        for ding in sorted(set(gevonden)):
            nagelopen.append((soort, ding))
            if not heel_in(ding, t_nl):
                fout.append((soort, ding))
    return nagelopen, fout, weg.count("mailto:")


# ------------------------------------------------ bijlagen uit het lab ----
# De Engelse boekbladzijden worden in countcamp_lab gedrukt (boek/publiceer.sh
# --en) en komen hier als BIJLAGE onder en/book/, precies zoals de Nederlandse
# onder manuscript/: een kant-en-klare html, met de bezoekersteller erin en zonder
# bron in deze repo. Voorgesteld door spoor en_h0 (countcamp_lab/boek/en/
# VOORSTEL_site_en_bouw.patch), met de hand overgezet door spoor en_boekpers
# (25-10-2026), want deze code was sindsdien veranderd.
#
# Herkenbaar aan de stempel die alleen de pers van het lab zet, als laatste regel
# (pub_stempel_zet in boek/_tools/publicatie/_gemeenschappelijk.sh):
#     <!-- countcamp-publicatie H0 bron-hash=<sha256> geleverd=2026-10-25T05:12:00 -->
# Zo'n bladzij is geen wees (zijn bron staat in het lab). Links, taal, tweelingen
# en werkbriefjes: gewoon gekeurd. Zijn merken ook: tot 14-11-2026 kreeg hij in de
# spooksite die van de echte site ("zoals hij live komt", met teller), sindsdien
# die van een proefdruk, zoals elke bladzij -- zie keuring 2 in cmd_keur.
#
# STRENG, met opzet. Een stempel is een bewering, en deze keuring kan de bron niet
# zien. Wat hij wel kan zien, eist hij allemaal:
#   * de bladzij staat direct onder en/book/ -- alleen daar zet de lab-pers iets neer;
#   * na de laatste </html> staan alleen stempelregels, en ervóór geen enkele;
#   * elke stempelregel heeft precies de vorm hierboven: 64 hextekens en een tijd;
#   * de laatste is van déze bladzij: H0 hoort bij h0.html, dankwoord bij dankwoord.html.
# Wie iets draagt dat op een stempel lijkt en niet klopt, is een GAT -- geen
# gewone bladzij. Anders zou een halve stempel op de echte site alleen de
# wees-keuring missen, en verder overal doorkomen. Of de hash ook bij de bron in
# het lab hoort, ziet pas wie het lab erbij heeft: dat rekent
# _tools/pers_en_boek.sh na, met pub_bron_hash van het lab zelf.
# Gemeten 25-10-2026 op de veertien gestempelde Nederlandse boekbladzijden onder
# manuscript/: elk precies één stempel, na </html>, en geen ervóór.
LAB_MAP = "en/book"
LAB_MERK = "countcamp-publicatie"
LAB_STEMPEL = re.compile(r"<!-- countcamp-publicatie (?P<naam>[A-Za-z0-9_]+) bron-hash=[0-9a-f]{64} "
                         r"geleverd=\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d -->")


def lab_doelnaam(naam: str) -> str:
    """De bladzij bij een stempelnaam: H0 -> h0.html, dankwoord -> dankwoord.html.
    Dezelfde regel als pub_doelnaam in het lab."""
    return (naam.lower() if re.fullmatch(r"H\d{1,2}", naam) else naam) + ".html"


def uit_het_lab(p: str, tekst: str) -> tuple[bool, str]:
    """Is <p> (sitepad) een bijlage uit het lab? (True, "") als de stempel klopt;
    (False, "") als er geen stempel is -- dan is het een gewone bladzij; en
    (False, reden) als er iets staat dat op een stempel lijkt en niet klopt."""
    if LAB_MERK not in tekst:
        return False, ""
    wat = f"{p}: draagt een stempel van de lab-pers"
    if os.path.dirname(p) != LAB_MAP:
        return False, f"{wat}, maar staat niet direct onder {LAB_MAP}/ — alleen daar zet de lab-pers bladzijden neer"
    eind = tekst.rfind("</html>")
    regels = [r.strip() for r in tekst[eind + len("</html>"):].splitlines() if r.strip()] if eind >= 0 else []
    if eind < 0 or not regels or LAB_MERK in tekst[:eind]:
        return False, f"{wat} die niet (alleen) na de laatste </html> staat, waar de pers hem zet"
    for r in regels:
        if not LAB_STEMPEL.fullmatch(r):
            return False, f"{wat} die niet de vorm van de pers heeft (64 hextekens, een tijd): {r[:100]}"
    naam = LAB_STEMPEL.fullmatch(regels[-1]).group("naam")
    if lab_doelnaam(naam) != os.path.basename(p):
        return False, f"{wat} voor {naam}, en die hoort bij {LAB_MAP}/{lab_doelnaam(naam)}"
    return True, ""


# ------------------------------------------- kopieën uit de speelkist ----
# De Engelse speeltjes (spoor en_speeltjes, 25-10-2026) komen net als het boek uit het
# lab: _tools/bouw_speelkist.py kopieert countcamp_lab/boek/04_speeltjes/<naam>_en.html
# naar en/toys/, kant-en-klaar en mét de bezoekersteller, zoals de Nederlandse
# speeltjes in speeltjes/ staan. Zo'n bladzij gaat als bijlage mee (en/** in
# _quarto-nl.yml). Tot 14-11-2026 kreeg hij daarom in de spooksite de merken van
# de echte site ("zoals hij live komt"): zonder die uitzondering weigerde de
# spooksite elk Engels speeltje ("proefdruk met bezoekersteller"; gemeten in een
# kloon, 25-10-2026). Sinds 14-11 haalt de bouw die teller in een proefdruk zelf
# weg en zet hij er balk en noindex op (_tools/teller_zetten.py), en wordt het
# speeltje gekeurd als elke andere proefdrukbladzij. De herkomst hieronder beslist
# alleen nog dat het geen wees is.
# STRENG op twee dingen: de bladzij staat direct onder en/toys/ en is niet door
# Quarto gebouwd, en hij draagt de herkomst die _vertaal_speeltjes_en.py in het lab
# zet: <meta name="nl_bron" content="boek/04_speeltjes/<naam>.html@<commit>">.
# Een losse bladzij onder en/toys/ zonder die herkomst is een GAT, geen speeltje.
KIST_MAP = "en/toys"
KIST_HERKOMST = re.compile(r'<meta name="nl_bron" content="boek/04_speeltjes/[A-Za-z0-9_]+\.html@[0-9a-f]{7,40}">')


def uit_de_kist(p: str, tekst: str) -> tuple[bool, str]:
    """(True, "") voor een speeltje uit het lab onder en/toys/; (False, "") voor elke
    andere bladzij; (False, reden) voor een losse bladzij daar zonder herkomst."""
    if os.path.dirname(p) != KIST_MAP or 'name="generator" content="quarto' in tekst:
        return False, ""
    if not KIST_HERKOMST.search(tekst):
        return False, (f"{p}: een losse bladzij in de Engelse speelkist zonder herkomst uit het lab "
                       f"(<meta name=\"nl_bron\" content=\"boek/04_speeltjes/…\">) — zo zet "
                       f"_tools/bouw_speelkist.py er geen neer")
    return True, ""


# ------------------------------------------- oefenboeken uit het lab ----
# Een Engels oefenboek wordt in het lab gerenderd (bv. mvda_werkboek/en/, eigen
# Quarto-project) en komt hier als BIJLAGE onder en/workbooks/<naam>/, net als de
# Nederlandse onder oefenboeken/<naam>/: python3 _tools/publish_workbook.py --src
# <lab>/…/en/_site --section en/workbooks --name <naam>. Dat zijn door Quarto
# gebouwde bladzijden zonder .qmd in deze repo, en tot 28-10-2026 keurde de
# wees-keuring hieronder ze daarom af, met het advies "haal hem weg of zet de bron
# terug" -- terwijl de bron in het lab staat en het adres en/workbooks/mvda/ al
# besloten was (spoor vb_site, Verrassing 1; _quarto-en.yml noemde die plek toen al
# "een kant-en-klare bijlage").
#
# Herkenbaar aan de stempel die publish_workbook.py als laatste regel zet, alleen
# onder en/workbooks/ (spoor vb_site2, 28-10-2026):
#     <!-- countcamp-oefenboek mvda lab-commit=<40 hextekens> geleverd=2026-10-28T16:40:00 -->
# De stempel noemt het oefenboek en de commit van het lab waaruit het gerenderd is.
# publish_workbook.py zet hem alleen als de bron in het lab op die commit schoon was
# (ook wat de render via een wegwijzer leest, zoals en/_common -> ../_common) en geen
# bijgehouden bestand van de bron nieuwer is dan de render (zie lab_bron daar).
# Het pad in het lab staat er met opzet NIET in: dat begint met uni_leiden/, en de
# oefenboeken zijn neutraal (besluit 12-10-2026). Gemeten 28-10-2026: in geen van de
# 429 .html van de repo, wél al in het commentaar van vier .css-bestanden
# (oefenboeken/broertjes/{jasp,r,spss}/werkboek.css, oefenboeken/ggz_vs/werkboek.css)
# -- een vondst, geen reden om het er in elke bladzij bij te zetten.
# Zo'n bladzij is geen wees. Links, taal, tweelingen en werkbriefjes: gewoon
# gekeurd. Zijn merken ook: tot 14-11-2026 kreeg hij in de spooksite die van de
# echte site (met teller), sindsdien die van een proefdruk, zoals elke bladzij --
# zie keuring 2 in cmd_keur.
#
# STRENG, op dezelfde manier als LAB_STEMPEL:
#   * de bladzij staat IN een oefenboek: en/workbooks/<naam>/…, op elke diepte daaronder;
#   * na de laatste </html> staat precies één stempelregel, en ervóór geen enkele --
#     publish_workbook.py gooit de doelmap eerst weg, dus twee stempels zijn twee
#     publicaties door elkaar;
#   * de stempelregel heeft precies de vorm hierboven;
#   * de naam in de stempel is de map waar de bladzij in staat;
#   * alle bladzijden van één oefenboek dragen dezelfde stempel (zelfde commit, zelfde
#     tijd) -- anders staan er twee publicaties door elkaar, ook als elke bladzij op
#     zich klopt.
# Wie iets draagt dat op zo'n stempel lijkt en niet klopt, is een GAT.
# Wat dit NIET dekt: of die commit in het lab bestaat (na een rebase staat hij op geen
# tak meer) en dit oefenboek oplevert. Dat kan alleen wie het lab erbij heeft; deze
# keuring draait ook waar dat niet zo is.
WERKBOEK_MAP = "en/workbooks"
WERKBOEK_MERK = "countcamp-oefenboek"
WERKBOEK_STEMPEL = re.compile(r"<!-- countcamp-oefenboek (?P<naam>[a-z0-9_-]+) lab-commit=[0-9a-f]{40} "
                              r"geleverd=\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d -->")


def uit_een_werkboek(p: str, tekst: str) -> tuple[bool, str]:
    """Is <p> (sitepad) een bladzij van een oefenboek uit het lab? (True, "") als de
    stempel klopt; (False, "") zonder stempel -- dan is het een gewone bladzij; en
    (False, reden) als er iets staat dat op die stempel lijkt en niet klopt."""
    if WERKBOEK_MERK not in tekst:
        return False, ""
    wat = f"{p}: draagt de stempel van een oefenboek uit het lab"
    delen = p.split("/")
    if len(delen) < 4 or "/".join(delen[:2]) != WERKBOEK_MAP:
        return False, (f"{wat}, maar staat niet in een oefenboek onder {WERKBOEK_MAP}/<naam>/ — "
                       f"alleen daar zet publish_workbook.py hem neer")
    eind = tekst.rfind("</html>")
    regels = [r.strip() for r in tekst[eind + len("</html>"):].splitlines() if r.strip()] if eind >= 0 else []
    if eind < 0 or not regels or WERKBOEK_MERK in tekst[:eind]:
        return False, f"{wat} die niet (alleen) na de laatste </html> staat, waar publish_workbook.py hem zet"
    if len(regels) != 1 or not WERKBOEK_STEMPEL.fullmatch(regels[0]):
        return False, (f"{wat} die niet precies één regel in de vorm van publish_workbook.py is "
                       f"(naam, 40 hextekens, een tijd): {' | '.join(regels)[:120]}")
    naam = WERKBOEK_STEMPEL.fullmatch(regels[0]).group("naam")
    if naam != delen[2]:
        return False, f"{wat} voor {naam}, en die hoort in {WERKBOEK_MAP}/{naam}/"
    return True, ""


def merken(tekst: str) -> dict:
    return {
        "noindex": bool(re.search(r'name="robots"\s+content="noindex', tekst)),
        "balk": "spookbalk" in tekst,
        "teller": tellerstand(tekst),
    }


def cmd_keur(a) -> int:
    site = os.path.abspath(a.site)
    if not os.path.isfile(os.path.join(site, "index.html")):
        zeg(f"FOUT: {site} is geen gebouwde site (geen index.html) — kon niet kijken")
        return 3
    gaten: list[str] = []
    en_bladz = engelse_bladzijden(site)
    tabel = paren()
    nl_tweelingen = [p["nl"] for p in tabel]
    buiten = [p for p in ENGELS_BUITEN_EN if os.path.isfile(os.path.join(site, p))]
    for p in ENGELS_BUITEN_EN:
        if p not in buiten:
            gaten.append(f"Engelse bladzij buiten en/ ontbreekt: {p}")
    zeg(f"  bekeken: {len(en_bladz)} bladzijde(n) onder en/, {len(buiten)} Engelse daarbuiten, "
        f"{len(nl_tweelingen)} Nederlandse met tweeling")
    if not en_bladz:
        gaten.append("geen enkele Engelse bladzij onder en/")

    # 0. werkruimte: een werkkopie van een zetter (.claude/) hoort nooit in een
    #    site. Eén gat per map, met een voorbeeld, en verder loopt geen keuring
    #    erdoorheen. Op 25-10-2026 kwam hij er via de bijlage-globs in, en toen
    #    leek het op dertien losse taalbalkfouten in bladzijden die niet van deze
    #    site waren — de echte oorzaak stond nergens.
    werk = []
    for dp, dn, _fs in os.walk(site):
        if WERKRUIMTE in dn:
            w = os.path.join(dp, WERKRUIMTE)
            inhoud = sorted(os.path.relpath(os.path.join(a, f), site) for a, _b, fs in os.walk(w) for f in fs)
            werk.append(f"werkruimte in de site: {os.path.relpath(w, site)}/ met {len(inhoud)} bestand(en)"
                        + (f", bv. {inhoud[0]}" if inhoud else "")
                        + ' — werkkopieën van zetters horen in geen enkele bouw (_quarto-nl.yml: "!.claude/**")')
            dn.remove(WERKRUIMTE)
    zeg(f"  werkruimte: {len(werk)} map(pen) {WERKRUIMTE}/ in de site"
        + (f" — {werk[0].split(': ', 1)[1].split(' —')[0]}" if werk else " (moet 0)"))
    gaten += werk

    # 1. links — elke href en src
    te_keuren = sorted(set(en_bladz + buiten + [p for p in nl_tweelingen if os.path.isfile(os.path.join(site, p))]))
    lgaten, n, vb, sjabloon = keur_links(site, te_keuren)
    zeg(f"  links: {n} lokale verwijzing(en) op {len(te_keuren)} bladzijde(n) + en/libs-css, "
        f"{len(lgaten)} komen nergens uit" + (f" — bv. {vb}" if vb else ""))
    if sjabloon:
        zeg(f"    {sjabloon} keer een plek in een JavaScript-sjabloon ({SJABLOONPLEK}…) niet meegeteld: "
            f"geen bestand (Quarto's lightbox: a[href=\"${{href}}\"])")
    gaten += lgaten

    # 1b. bijlagen uit het lab (zie LAB_STEMPEL): welke bladzijden onder en/book/
    #     komen kant-en-klaar uit de pers van het lab, en draagt iemand een stempel
    #     die niet klopt?
    lab, fout_st = [], []
    for p in en_bladz:
        ja, reden = uit_het_lab(p, lees(os.path.join(site, p)))
        if ja:
            lab.append(p)
        elif reden:
            fout_st.append(reden)
    zeg(f"  uit het lab: {len(lab)} bladzij(den) met de stempel van de lab-pers, {len(fout_st)} met een stempel "
        f"die niet klopt" + (f" — bv. {lab[0]}" if lab else f" (gezocht onder {LAB_MAP}/)"))
    gaten += fout_st
    #     De zijbalk van een lab-bladzij noemt zijn hoofdstukken in JavaScript
    #     ({ f: "h0.html", ... } in de lijst CH, uit het lab: boek/en/_maak_afterbody_en.py),
    #     en de linkkeuring hieronder leest alleen href= en src=. Een zijbalk die naar
    #     een hoofdstuk wijst dat hier (nog) niet staat — het lab heeft H1_en.qmd al,
    #     de site h1.html nog niet — zou dus zonder één gat live gaan (gemeten
    #     25-10-2026 op en/book/h0.html: nul statische links naar een ander hoofdstuk).
    #     Geen enkele regel in de lijst is óók een gat: dan kan niemand het nakijken.
    fout_zb, n_zb = [], 0
    for p in lab:
        doelen = re.findall(r'\{\s*f:\s*"([^"]+)"', lees(os.path.join(site, p)))
        n_zb += len(doelen)
        if not doelen:
            fout_zb.append(f"{p}: de zijbalk noemt geen enkel hoofdstuk ({{ f: \"…\" }}) — niet na te kijken; "
                           f"veranderde de zijbalk in het lab (boek/en/_maak_afterbody_en.py)?")
        for f in doelen:
            if not os.path.isfile(os.path.join(site, os.path.dirname(p), f)):
                fout_zb.append(f"{p}: de zijbalk wijst naar {f}, en die staat niet in {LAB_MAP}/ — "
                               f"pers dat hoofdstuk mee, of pers dit opnieuw zonder")
    if lab:
        zeg(f"  zijbalk uit het lab: {n_zb} hoofdstukverwijzing(en) op {len(lab)} bladzij(den), "
            f"{len(fout_zb)} fout")
    gaten += fout_zb

    # 1b2. oefenboeken uit het lab (zie WERKBOEK_STEMPEL): welke bladzijden onder
    #      en/workbooks/<naam>/ zette publish_workbook.py neer, en draagt iemand een
    #      stempel die niet klopt?
    werkboek, fout_wb, per_boek = [], [], {}
    for p in en_bladz:
        if p in lab:
            continue
        tekst = lees(os.path.join(site, p))
        ja, reden = uit_een_werkboek(p, tekst)
        if ja:
            werkboek.append(p)
            per_boek.setdefault(p.split("/")[2], {}).setdefault(tekst.rstrip().rsplit("\n", 1)[-1].strip(), []).append(p)
        elif reden:
            fout_wb.append(reden)
    for naam, stempels in sorted(per_boek.items()):
        if len(stempels) > 1:
            vb = [f"{v[0]} ({k.split(' lab-commit=')[1][:7]}…, {k.split('geleverd=')[1][:19]})"
                  for k, v in sorted(stempels.items())][:2]
            fout_wb.append(f"{WERKBOEK_MAP}/{naam}/: {len(stempels)} verschillende stempels — twee publicaties "
                           f"door elkaar, bv. {' en '.join(vb)}; publiceer het oefenboek opnieuw, in zijn geheel")
    zeg(f"  uit een oefenboek: {len(werkboek)} bladzij(den) met de stempel van publish_workbook.py, "
        f"{len(fout_wb)} met een stempel die niet klopt"
        + (f" — bv. {werkboek[0]}" if werkboek else f" (gezocht onder {WERKBOEK_MAP}/<naam>/)"))
    gaten += fout_wb

    # 1c. kopieën uit de speelkist (zie KIST_HERKOMST): de Engelse speeltjes onder en/toys/.
    kist, fout_k = [], []
    for p in en_bladz:
        if p in lab or p in werkboek:
            continue
        ja, reden = uit_de_kist(p, lees(os.path.join(site, p)))
        if ja:
            kist.append(p)
        elif reden:
            fout_k.append(reden)
    zeg(f"  uit de speelkist: {len(kist)} speeltje(s) uit het lab onder {KIST_MAP}/, {len(fout_k)} zonder herkomst"
        + (f" — bv. {kist[0]}" if kist else ""))
    gaten += fout_k

    # 2. merktekens: is een proefdruk een proefdruk en de echte site de echte?
    # Op de Engelse bladzijden onder en/ — die maakt deze bouw. De rest maakt de
    # Nederlandse ronde, en daar kijkt naar_buiten.sh naar.
    # ELKE bladzij, ook een bijlage uit het lab, de speelkist of een oefenboek
    # (14-11-2026, spoor teller2). Tot die dag kregen die drie in de spooksite de
    # merken van de echte site -- teller, geen noindex, geen balk -- omdat ze daar
    # "staan zoals ze live komen". Dat was een beschrijving van het lek, geen
    # keuze: het spookprofiel bereikte alleen wat Quarto zelf rendert, dus elke
    # bijlage telde in een proefdruk gewoon mee (14-11: 224 van de 243 bladzijden
    # in _site_spook). Nu haalt de bouw zelf in een proefdruk elke teller weg en zet
    # balk en noindex op elke bladzij (_tools/teller_zetten.py, post-render), en
    # deze keuring eist dat dan ook. De stempel (LAB_STEMPEL, KIST_HERKOMST,
    # WERKBOEK_STEMPEL) beslist nog steeds of een bladzij een wees is, maar niet
    # meer welke merken hij draagt.
    fout_merk = []
    for p in en_bladz:
        m = merken(lees(os.path.join(site, p)))
        if a.soort == "echt":
            if m["noindex"]: fout_merk.append(f"{p}: draagt noindex op de echte site")
            if m["balk"]: fout_merk.append(f"{p}: draagt de proefdrukbalk op de echte site")
            if m["teller"] != "geteld": fout_merk.append(f"{p}: bezoekersteller {m['teller']} op de echte site")
        else:
            if not m["noindex"]: fout_merk.append(f"{p}: proefdruk zonder noindex")
            if not m["balk"]: fout_merk.append(f"{p}: proefdruk zonder balk")
            if m["teller"] != "geen": fout_merk.append(f"{p}: proefdruk met bezoekersteller ({m['teller']})")
    bijlagen = len(lab) + len(kist) + len(werkboek)
    zeg(f"  merktekens ({a.soort}): {len(en_bladz)} bladzijde(n), {len(fout_merk)} fout"
        + (f"; daarvan {bijlagen} bijlage(n) uit het lab, de speelkist of een oefenboek, net zo gekeurd"
           f" — bv. {(lab + kist + werkboek)[0]}" if bijlagen else ""))
    gaten += fout_merk

    # 3. taal: <html lang> op elke Engelse bladzij
    fout_lang = []
    for p in en_bladz + buiten:
        m = re.search(r'<html[^>]*\blang="([^"]*)"', lees(os.path.join(site, p)))
        if not m or not m.group(1).startswith("en"):
            fout_lang.append(f"{p}: <html lang=\"{m.group(1) if m else '?'}\">")
    zeg(f"  taal: {len(en_bladz) + len(buiten)} Engelse bladzijde(n), {len(fout_lang)} zonder lang=\"en…\"")
    gaten += fout_lang

    # 4. tweelingen: beide kanten bestaan, dragen dezelfde hreflang-set, en het knopje wijst naar de ander
    fout_tw = []
    for p in tabel:
        for kant, ander in (("nl", "en"), ("en", "nl")):
            pad = os.path.join(site, p[kant])
            if not os.path.isfile(pad):
                fout_tw.append(f"tweeling {p['nl']} ↔ {p['en']}: {p[kant]} bestaat niet")
                continue
            t = lees(pad)
            verwacht = {("nl", vol_adres(p["nl"])), ("en", vol_adres(p["en"])), ("x-default", vol_adres(p["nl"]))}
            gevonden = set(re.findall(r'<link rel="alternate" hreflang="([^"]+)" href="([^"]+)"', t))
            if gevonden != verwacht:
                fout_tw.append(f"{p[kant]}: hreflang {sorted(gevonden)} in plaats van {sorted(verwacht)}")
            if p["wissel"] in ("auto", "los"):
                knop = re.search(r'<nav class="taalwissel[^"]*"[^>]*>.*?</nav>', t, re.S)
                if not knop:
                    fout_tw.append(f"{p[kant]}: geen taalknopje")
                else:
                    hrefs = re.findall(r'href="([^"]+)"', knop.group(0))
                    doelen = [los_op(site, p[kant], h)[1] for h in hrefs]
                    if doelen != [p[ander]]:
                        fout_tw.append(f"{p[kant]}: taalknopje wijst naar {doelen}, verwacht [{p[ander]}]")
    zeg(f"  tweelingen: {len(tabel)} paar uit taalparen.tsv, {len(fout_tw)} fout"
        + (f" — bv. {tabel[0]['nl']} ↔ {tabel[0]['en']}" if tabel else ""))
    gaten += fout_tw

    # 4b. de taalbalk (24-10-2026): op ELKE Nederlandse bladzij met een tweeling
    #     precies één keer, en op geen enkele andere bladzij van de site — ook niet
    #     op een Engelse. Waarom dat tweede: de wachtrij laat de balk, het knopje en
    #     hreflang op elke Nederlandse bladzij weg voor ze vergelijkt (nl_negeer); ze
    #     ziet dus niet of ze op een bladzij ZONDER tweeling verschijnen. Dat kan
    #     alleen hier, waar de tabel bekend is. Op elke .html van de site.
    balk = stuk("balk.html")
    merken_taal = ("/* taalbalk:", 'class="taalwissel', 'rel="alternate" hreflang=')
    nl_kant = {p["nl"] for p in tabel}
    in_tabel = nl_kant | {p["en"] for p in tabel}
    fout_b, n_b, n_html = [], 0, 0
    for dp, _d, fs in loop(site):
        for f in fs:
            if not f.endswith(".html"):
                continue
            rel = os.path.relpath(os.path.join(dp, f), site)
            if rel.startswith(LIBS_NAAR + os.sep):
                continue
            n_html += 1
            t = lees(os.path.join(dp, f))
            k = t.count(balk)
            if rel in nl_kant:
                n_b += k == 1
                if k != 1:
                    fout_b.append(f"{rel}: Nederlandse tweeling met de taalbalk {k} keer (hoort 1)"
                                  + (" — een ANDERE versie van de balk?" if k == 0 and "/* taalbalk:" in t else ""))
            elif k or "/* taalbalk:" in t:
                fout_b.append(f"{rel}: draagt de taalbalk maar is geen Nederlandse bladzij met tweeling")
            elif rel not in in_tabel and not rel.startswith("en" + os.sep):
                gevonden = [m for m in merken_taal if m in t]
                if gevonden:
                    fout_b.append(f"{rel}: geen tweeling in taalparen.tsv, maar draagt {gevonden[0]!r}")
    zeg(f"  taalbalk: {n_html} .html-bladzijde(n) nagelopen, {n_b} van de {len(nl_kant)} Nederlandse tweelingen "
        f"dragen hem, {len(fout_b)} fout" + (f" — bv. {sorted(nl_kant)[0]}" if nl_kant else ""))
    gaten += fout_b

    # 4c. de losse bladzijden (tabellen/, tables/, solomon) staan in de site zoals
    #     taalonderdelen.py ze maakt — anders draagt de kopie uit het lab haar
    #     knopje niet, of een oude versie van de balk.
    fout_l, n_l = [], 0
    for p in tabel:
        if p["wissel"] not in ("los", "los-eigen"):
            continue
        n_l += 1
        for kant in ("nl", "en"):
            pad = os.path.join(site, p[kant])
            if os.path.isfile(pad) and pas_toe_los(lees(pad), p[kant]) != lees(pad):
                fout_l.append(f"{p[kant]}: de taalstukken staan er niet (goed) in — python3 _tools/taalonderdelen.py los")
    zeg(f"  losse tweelingen: {n_l} paar, {len(fout_l)} fout")
    gaten += fout_l

    # 5. contactgegevens (zie keur_contact): wat een bezoeker op de Engelse bladzij
    #    ziet, en de mailadressen die een script als tekenreeks draagt, als geheel
    #    terug te vinden op de Nederlandse tweeling.
    fout_c, n_c, n_s, n_weg, vb_c = [], 0, 0, 0, ""
    for p in tabel:
        en_p, nl_p = os.path.join(site, p["en"]), os.path.join(site, p["nl"])
        if not (os.path.isfile(en_p) and os.path.isfile(nl_p)):
            continue
        nagelopen, fout, weg = keur_contact(lees(en_p), lees(nl_p))
        n_c, n_weg = n_c + len(nagelopen), n_weg + weg
        n_s += sum(soort == "mailadres in script" for soort, _ding in nagelopen)
        goed = [f"{soort} {ding}" for soort, ding in nagelopen if (soort, ding) not in fout]
        if goed and not vb_c:
            vb_c = f"{p['en']}: {goed[0]}"
        fout_c += [f"{p['en']}: {soort} {ding} staat niet op {p['nl']}" for soort, ding in fout]
    zeg(f"  contactgegevens: {n_c} mailadres(sen)/IBAN(s) nagelopen tegen de Nederlandse tweeling "
        f"(waarvan {n_s} als tekenreeks in een script), {len(fout_c)} wijken af"
        + (f" — bv. {vb_c}" if vb_c else "")
        + f"; {n_weg} keer mailto: in een script, stijlblok of commentaar niet meegeteld (ziet geen bezoeker)")
    gaten += fout_c

    # 6. werkbriefjes: geen MIEKE:/BEN:-regel op de echte of de proef-site
    #    "BEN" gevolgd door ":", witruimte of "(" — tot 25-10-2026 alleen "BEN:", en dan
    #    gingen "<!-- BEN (spoor, datum): ..." de site op terwijl hier 0 stond.
    fout_w = [p for p in en_bladz if re.search(r"<!--\s*(MIEKE|BEN[:\s(]|Vertaling van)", lees(os.path.join(site, p)))]
    zeg(f"  werkbriefjes: {len(en_bladz)} bladzijde(n), {len(fout_w)} met een MIEKE-/BEN-notitie in de HTML")
    gaten += [f"{p}: werkbriefje in de gepubliceerde HTML" for p in fout_w]

    # 6b. de Nederlandse zoekindex: het knopje mag er niet in. Gemeten 24-10-2026:
    #     stond het als eerste blok, dan werd de zoektekst van index.html "NL·EN"
    #     in plaats van de tagline. taalwissel.lua zet het daarom ná het eerste
    #     blok; deze keuring merkt het als dat ooit niet meer lukt.
    zj = os.path.join(site, "search.json")
    if os.path.isfile(zj):
        try:
            idx = json.load(open(zj, encoding="utf-8"))
        except ValueError:
            idx = None
            gaten.append("search.json is geen leesbare JSON — kon de zoekindex niet nakijken")
        if idx is not None:
            lek = sorted({d.get("href", "?") for d in idx if re.search(r"NL\s*·\s*EN", d.get("text", ""))})
            zeg(f"  zoekindex: {len(idx)} item(s) in search.json, {len(lek)} met het taalknopje erin"
                + (f" — bv. {lek[0]}" if lek else ""))
            gaten += [f"search.json: het taalknopje staat in de zoektekst van {h}" for h in lek]
    else:
        zeg("  zoekindex: geen search.json in deze site — niet nagekeken")

    # 7. verweesd: een door Quarto gebouwde bladzij onder en/ zonder bron. Die
    #    haalt dit script niet zelf weg (huisregel 9: weghalen is niet aan een
    #    zetter); hij weigert en zegt welke het is.
    #    Een bijlage uit het lab heeft zijn bron daar, niet hier: een boekbladzij
    #    (LAB_STEMPEL) en een oefenboekbladzij (WERKBOEK_STEMPEL).
    wees = []
    for p in en_bladz:
        if p.startswith(LIBS_NAAR + "/") or p in lab or p in werkboek:
            continue
        t = lees(os.path.join(site, p))
        if 'name="generator" content="quarto' in t and not os.path.isfile(os.path.join(REPO, p[:-5] + ".qmd")):
            wees.append(f"{p}: gebouwd door Quarto, maar {p[:-5]}.qmd bestaat niet meer — haal hem weg of zet de bron terug"
                        # In een oefenboekmap is er nog een derde mogelijkheid, en die is
                        # daar de waarschijnlijkste: met de hand gekopieerd in plaats van
                        # gepubliceerd. Het oude advies blijft staan; dit komt erbij.
                        + (f" (of, als het een oefenboek uit het lab is: publiceer het met "
                           f"_tools/publish_workbook.py --section {WERKBOEK_MAP}, die zet de stempel)"
                           if p.startswith(WERKBOEK_MAP + "/") and p.count("/") >= 3 else ""))
    uit_lab = len(lab) + len(werkboek)
    zeg(f"  verweesd: {len(wees)} Quarto-bladzij(den) onder en/ zonder bron"
        + (f" ({uit_lab} uit het lab niet meegeteld: {len(lab)} uit het boek, {len(werkboek)} uit een oefenboek; "
           f"hun bron staat daar)" if uit_lab else ""))
    gaten += wees

    # 8. wegwijzers naar de oefenboeken (5-12-2026, spoor wegwijzer_site; Ben: "1 t/m 7
    #    allemaal Ja!" op het voorstel oefenboek_wegwijzer). _tools/oefenwijzer.py draait
    #    de vijf regels R1-R5 op deze gebouwde site. Een regel die waarschuwt, zegt zijn
    #    zakkers en is geen gat; een regel die blokkeert (_tools/oefenwijzer_regels.tsv)
    #    wel. Eerst waarschuwen, per regel blokkeren zodra hij op nul staat (voorstel
    #    §6.3, punt 9): anders hield deze keuring elke Engelse stap tegen tot het lab
    #    zijn wegwijzers heeft gezet. Loopt de wachter vast, dan is dat een gat: wat hij
    #    had moeten nakijken, is dan niet nagekeken.
    try:
        import oefenwijzer
        ow_regels, ow_gaten = oefenwijzer.keur(site)
    except Exception as e:  # noqa: BLE001 -- een wachter die vastloopt is een gat, geen stilte
        ow_regels = []
        ow_gaten = [f"oefenwijzer: de wachter liep vast ({type(e).__name__}: {e}) — de wegwijzers naar de "
                    f"oefenboeken zijn NIET nagekeken"]
    zeg("  wegwijzers naar de oefenboeken (oefenwijzer.py, R1-R5):")
    for r in ow_regels:
        zeg("    " + r)
    gaten += ow_gaten

    zeg()
    if gaten:
        zeg(f"  {len(gaten)} GAT(EN):")
        for g in gaten:
            zeg("    - " + g)
        return 1
    zeg("  geen gaten")
    return 0


# ------------------------------------------------------------- bronnen ----
def cmd_bronnen(a) -> int:
    """nl_bron: <pad>@<commit> in de kop van elke en/*.qmd."""
    fout, verschoven, n = [], [], 0
    bronnen = sorted(os.path.join(dp, f) for dp, _d, fs in os.walk(os.path.join(REPO, "en"))
                     for f in fs if f.endswith(".qmd"))
    for q in bronnen:
        rel = os.path.relpath(q, REPO)
        kop = lees(q).split("\n---", 1)[0]
        m = re.search(r"^nl_bron:\s*(\S+)@([0-9a-f]{7,40})\s*$", kop, re.M)
        if not m:
            fout.append(f"{rel}: geen nl_bron: <pad>@<commit> in de kop")
            continue
        n += 1
        pad, c = m.group(1), m.group(2)
        if not os.path.isfile(os.path.join(REPO, pad)):
            fout.append(f"{rel}: nl_bron {pad} bestaat niet")
            continue
        r = subprocess.run(["git", "cat-file", "-e", f"{c}^{{commit}}"], cwd=REPO, capture_output=True)
        if r.returncode != 0:
            fout.append(f"{rel}: nl_bron-commit {c} bestaat niet in deze repo")
            continue
        # Bestaan is niet genoeg (14-11-2026, plank_vakken). Na een rebase -- en
        # `bord.sh klaar` zet main onder elk spoor -- staat de commit waarnaar een
        # spoor zijn eigen vertaling stempelde, niet meer op de tak. Hier bestaat
        # hij nog (het object blijft liggen), in een verse kloon niet: daar gaf de
        # regel hierboven pas FOUT, op een moment dat niemand het verband nog zag.
        r = subprocess.run(["git", "merge-base", "--is-ancestor", c, "HEAD"], cwd=REPO, capture_output=True)
        if r.returncode == 1:
            nu = subprocess.run(["git", "log", "-1", "--format=%h", "--", pad], cwd=REPO,
                                capture_output=True, text=True).stdout.strip()
            fout.append(f"{rel}: nl_bron-commit {c} staat niet in de geschiedenis van HEAD (verweesd, "
                        f"bv. door een rebase); in een verse kloon bestaat hij niet. De laatste commit "
                        f"op {pad} is nu {nu or '?'} -- stempel daarop als de vertaling daarbij hoort")
            continue
        if r.returncode != 0:
            fout.append(f"{rel}: git merge-base op nl_bron-commit {c} liep vast -- kon niet kijken")
            continue
        r = subprocess.run(["git", "log", "--format=%h %ad %s", "--date=short", f"{c}..HEAD", "--", pad],
                           cwd=REPO, capture_output=True, text=True)
        if r.returncode != 0:
            fout.append(f"{rel}: git log op {pad} liep vast — kon niet kijken")
            continue
        if r.stdout.strip():
            regels = r.stdout.strip().splitlines()
            verschoven.append(f"{rel}: {pad} veranderde {len(regels)} keer na {c} — laatste: {regels[0]}")
    zeg(f"  nl_bron: {len(bronnen)} Engelse bron(nen), {n} met stempel, {len(fout)} fout, "
        f"{len(verschoven)} waarvan het Nederlands sindsdien bewoog")
    for f in fout:
        zeg("    FOUT: " + f)
    for v in verschoven:
        # Geen weigering: een vertaling van gisteren is beter dan geen. Wel hardop,
        # want de lezer van de Engelse bladzij leest dan iets wat het Nederlands niet meer zegt.
        zeg("    BIJ TE WERKEN: " + v)
    na_manifest()
    return 1 if fout else 0


# Naast zijn eigen .qmd bepaalt dit bestand elke Engelse bladzij die Quarto bouwt:
# het menu en de voet staan erin. Verandert het na het manifest, dan loopt elke
# gecommitte en/*.html achter, net als bij een eigen .qmd.
NA_MANIFEST_OOK = ["_quarto-en.yml"]


def na_manifest(manifest: str = MANIFEST) -> list[str]:
    """Is een Engelse bron veranderd NA de bouw die het manifest beschrijft?

    WAAROM (14-11-2026). De pers van die dag (bd2ff08) veranderde en/index.qmd en
    bouwde en/index.html niet opnieuw. Live stond een zin die de bron al kwijt
    was, een dag lang, en `publiceer_en.sh --nakijken` zei "in orde": die keurt
    de HTML die er staat, niet of die nog bij zijn bron hoort. Het manifest wist
    het wel -- bron_commit=0c3a896, en de .qmd veranderde daarna.

    Vergeleken op INHOUD (git diff tegen bron_commit, de werkkopie meegerekend),
    niet op de klok: een checkout zet elke bestandstijd op nu. Alleen een
    waarschuwing, zoals BIJ TE WERKEN: wat er in en/ staat, is wel gekeurd, het
    is alleen ouder dan zijn bron. Een volle run van publiceer_en.sh bouwt het
    opnieuw. Een commentaar dat alleen een MIEKE-notitie verandert, laat hem ook
    afgaan -- de HTML verandert dan niet, maar dat zie je pas na het bouwen.
    """
    rel_m = os.path.relpath(manifest, REPO)
    dekt_niet = ("dekt niet: _quarto.yml, styles.css, taalparen.tsv, taalwissel en de bijlagen uit het lab "
                 "(en/book/, en/toys/, en/workbooks/<naam>/) -- die kunnen een Engelse bladzij ook veranderen")
    if not os.path.isfile(manifest):
        zeg(f"  na het manifest: KON NIET KIJKEN -- {rel_m} bestaat niet, dus niet na te gaan of en/ bij zijn bronnen hoort")
        return []
    kop = lees(manifest)
    m = re.search(r"bron_commit=([0-9a-f]{7,40}) bron_schoon=(ja|nee)", kop)
    if not m:
        zeg(f"  na het manifest: KON NIET KIJKEN -- {rel_m} noemt geen bron_commit")
        return []
    c, schoon = m.groups()
    if subprocess.run(["git", "cat-file", "-e", f"{c}^{{commit}}"], cwd=REPO, capture_output=True).returncode != 0:
        zeg(f"  na het manifest: KON NIET KIJKEN -- bron_commit {c} bestaat niet in deze repo (ondiepe kloon?)")
        return []
    bronnen = sorted(os.path.relpath(os.path.join(dp, f), REPO)
                     for dp, _d, fs in os.walk(os.path.join(REPO, "en")) for f in fs if f.endswith(".qmd"))
    achter = []
    for rel in bronnen + [p for p in NA_MANIFEST_OOK if os.path.isfile(os.path.join(REPO, p))]:
        wat = f"{rel[:-4]}.html" if rel.endswith(".qmd") else "elke Quarto-bladzij onder en/ (menu en voet)"
        if subprocess.run(["git", "cat-file", "-e", f"{c}:{rel}"], cwd=REPO, capture_output=True).returncode != 0:
            achter.append(f"{wat}: {rel} is nieuw sinds het manifest ({c}) en is nog nooit gekeurd gebouwd")
            continue
        r = subprocess.run(["git", "diff", "--quiet", c, "--", rel], cwd=REPO, capture_output=True)
        if r.returncode == 0:
            continue
        if r.returncode != 1:
            achter.append(f"{wat}: git diff {c} -- {rel} liep vast -- kon niet kijken")
            continue
        log = subprocess.run(["git", "log", "--format=%h %ad %s", "--date=short", f"{c}..HEAD", "--", rel],
                             cwd=REPO, capture_output=True, text=True).stdout.strip().splitlines()
        hoe = (f"{len(log)} keer gecommit na {c}, laatst: {log[0][:90]}" if log
               else f"ongecommit veranderd sinds {c}")
        achter.append(f"{wat}: gebouwd van {rel}@{c} (het manifest), en {rel} veranderde daarna -- {hoe}")
    zeg(f"  na het manifest: {len(bronnen)} Engelse bron(nen) en {', '.join(NA_MANIFEST_OOK)} vergeleken met "
        f"bron_commit={c}, {len(achter)} veranderd sinds die bouw")
    if subprocess.run(["git", "merge-base", "--is-ancestor", c, "HEAD"], cwd=REPO,
                      capture_output=True).returncode == 1:
        zeg(f"    LET OP: bron_commit {c} staat niet in de geschiedenis van HEAD (een rebase sinds de bouw?). "
            f"Vergeleken is op inhoud, en dat klopt zolang die commit hier bestaat; een verse kloon kan niet "
            f"kijken. Een nieuwe run van publiceer_en.sh zet het manifest op de tak.")
    if schoon == "nee":
        zeg(f"    LET OP: het manifest zegt bron_schoon=nee -- die bouw had ongecommit werk, dus {c} is niet "
            f"precies wat er gebouwd werd; de vergelijking kan vals alarm geven of iets missen")
    for a in achter:
        zeg("    ACHTER OP ZIJN BRON: " + a)
    if achter:
        zeg("    -> bash _tools/publiceer_en.sh bouwt ze opnieuw. Geen weigering: wat er in en/ staat, is gekeurd, "
            "alleen ouder dan zijn bron.")
    zeg(f"    ({dekt_niet})")
    return achter


# ---------------------------------------------------- foto / vergelijk ----
def cmd_foto(a) -> int:
    # Hier en niet bovenaan: alleen foto heeft hem nodig, en twee toetsen
    # (en_na_manifest_test.sh, en_werkboek_lab_test.py) zetten en_bouw.py los neer
    # met alleen tellerregel.py en taalonderdelen.py ernaast.
    from sitemapregel import sitemap_zonder_engels
    site = os.path.abspath(a.site)
    if not os.path.isfile(os.path.join(site, "index.html")):
        zeg(f"FOUT: {site} is geen gebouwde site — kon niet kijken")
        return 3
    m = {}
    # zonder .claude/: een werkkopie van een ander spoor kan tussen voor en na
    # veranderen, en keuring 0 houdt hem al tegen
    for dp, dn, fs in loop(site):
        rel_dp = os.path.relpath(dp, site)
        if rel_dp == "en" or rel_dp.startswith("en" + os.sep):
            dn[:] = []
            continue
        for f in fs:
            p = os.path.join(dp, f)
            with open(p, "rb") as g:
                inhoud = g.read()
            # sitemap.xml noemt ook de Engelse bladzijden (sinds 24-11-2026, spoor
            # sitemap_canoniek: _tools/sitemap_zetten.py schrijft hem uit de hele
            # gebouwde site). Een Engelse bladzij erbij is geen Nederlands bestand
            # dat veranderde, dus hier telt alleen het Nederlandse deel van de lijst.
            if rel_dp == "." and f == "sitemap.xml":
                inhoud = sitemap_zonder_engels(inhoud.decode("utf-8", "replace")).encode("utf-8")
            m[os.path.relpath(p, site)] = hashlib.sha256(inhoud).hexdigest()
    with open(a.uit, "w", encoding="utf-8") as f:
        json.dump(m, f, indent=0, sort_keys=True)
    zeg(f"  foto: {len(m)} Nederlandse bestanden (alles behalve en/) -> {os.path.relpath(a.uit, REPO)}")
    return 0 if m else 3


def cmd_vergelijk(a) -> int:
    A, B = json.load(open(a.voor)), json.load(open(a.na))
    weg = sorted(set(A) - set(B))
    bij = sorted(set(B) - set(A))
    anders = sorted(k for k in set(A) & set(B) if A[k] != B[k])
    zeg(f"  nederlands ongemoeid: voor {len(A)}, na {len(B)} bestanden — "
        f"{len(weg)} weg, {len(bij)} bij, {len(anders)} anders")
    for k in weg[:20]: zeg(f"    weg:    {k}")
    for k in bij[:20]: zeg(f"    bij:    {k}")
    for k in anders[:20]: zeg(f"    anders: {k}")
    return 1 if (weg or bij or anders) else 0


def cmd_gelijk(a) -> int:
    site = os.path.abspath(a.site)
    ongelijk, n = [], 0
    for rel in gegenereerd_in_repo():
        n += 1
        x, y = os.path.join(REPO, rel), os.path.join(site, rel)
        if not os.path.isfile(y):
            ongelijk.append(f"{rel}: staat in de repo maar niet in {os.path.relpath(site, REPO)}")
            continue
        with open(x, "rb") as f1, open(y, "rb") as f2:
            if f1.read() != f2.read():
                ongelijk.append(f"{rel}: repo en {os.path.relpath(site, REPO)} verschillen")
    for p in engelse_bladzijden(site):
        if not os.path.isfile(os.path.join(REPO, p)):
            ongelijk.append(f"{p}: gekeurd in {os.path.relpath(site, REPO)}, maar staat niet in de repo")
    zeg(f"  gekeurd = geleverd: {n} gegenereerde bestanden in en/ vergeleken met {os.path.relpath(site, REPO)}/en, {len(ongelijk)} verschil(len)")
    for o in ongelijk[:20]:
        zeg("    " + o)
    return 1 if (ongelijk or n == 0) else 0


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest="cmd", required=True)
    b = sub.add_parser("bouw"); b.add_argument("--soort", choices=["echt", "spook"], required=True)
    z = sub.add_parser("zet"); z.add_argument("--naar", required=True)
    k = sub.add_parser("keur"); k.add_argument("--site", required=True); k.add_argument("--soort", choices=["echt", "spook"], required=True)
    sub.add_parser("bronnen")
    f = sub.add_parser("foto"); f.add_argument("--site", required=True); f.add_argument("--uit", required=True)
    v = sub.add_parser("vergelijk"); v.add_argument("voor"); v.add_argument("na")
    g = sub.add_parser("gelijk"); g.add_argument("--site", required=True)
    bw = sub.add_parser("bewaar"); bw.add_argument("--naar", required=True)
    hs = sub.add_parser("herstel"); hs.add_argument("--van", required=True)
    a = ap.parse_args()
    # Afgeschoten (TERM, HUP) wordt een gewone afloop, zodat `finally` in de bouw
    # en/ nog terugzet. Zonder dit stopt Python meteen en blijft en/ weg.
    for sig in (signal.SIGTERM, signal.SIGHUP):
        signal.signal(sig, lambda nr, _f: sys.exit(128 + nr))
    return {"bouw": cmd_bouw, "zet": cmd_zet, "keur": cmd_keur, "bronnen": cmd_bronnen,
            "foto": cmd_foto, "vergelijk": cmd_vergelijk, "gelijk": cmd_gelijk,
            "bewaar": cmd_bewaar, "herstel": cmd_herstel}[a.cmd](a)


if __name__ == "__main__":
    sys.exit(main())
