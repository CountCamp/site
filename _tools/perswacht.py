#!/usr/bin/env python3
"""
perswacht.py — wat er naar de site gaat, mag geen intern bestand en geen
persoonlijke regel zijn.

Waarom dit bestaat
------------------
Op 23-11-2026 stonden er 44 interne bestanden op countcamp.org: R-hulpjes,
generatorscripts (maak_*.R, maak_links.py, maak_zip.sh), een Lua-filter, TeX en
een README, in vier oefenboeken. Twee soorten regels daarin hoorden niet op een
openbare site: een absoluut pad met de accountnaam erin, en een persoonlijke
regel. publish_workbook.py meldde "Compleet en gevalideerd" en naar_buiten.sh
--nakijken "Alle poorten staan groen" — niemand keek ernaar. (Opgeruimd in
commit 17f88b2; de OZP 1-pers a4f8eb0 die hetzelfde zou doen, is nooit geduwd.)

Ze kwamen er niet via Quarto: de gerenderde _site/ van een oefenboek bevat ze
niet. De pers zelf zette ze erbij (stap 2b van publish_workbook.py, "bron-_common
méékopiëren"), en via een wegwijzer in het lab kreeg het Engelse TS-oefenboek zo
de complete _common/ van OZP 1.

Twee toetsen, één plek
----------------------
  1. SOORT — onder oefenboeken/<naam>/ en en/workbooks/<naam>/ alleen de
     bestandssoorten uit _tools/perswacht_soorten.tsv.
  2. REGEL — geen enkel tekstbestand onder oefenboeken/ en en/ bevat een regel
     uit _tools/perswacht_regels.tsv of uit de privélijst. Tekst = er staat geen
     nulbyte in.

publish_workbook.py gebruikt (1) om te kiezen wat hij kopieert en (2) om te
weigeren; naar_buiten.sh --nakijken en --productie draaien dit script over de
bijgehouden bestanden. De patronen en de lijst staan alleen in de lijsten
hieronder, en alleen dit script leest ze.

Twee patronenlijsten
--------------------
Deze repo is openbaar. Een patroon dat een persoonlijke regel tegenhoudt, zegt
zelf al wat die regel is; in een openbare lijst gezet, staat het detail dat niet
naar buiten mag er alsnog -- in de lijst, in de toets en in de commitberichten.
Daarom:
  * _tools/perswacht_regels.tsv  — openbaar: alleen patronen die niets over
    iemand zeggen (een thuispad met een accountnaam).
  * de privélijst                — ~/Ben_OS_brain/tools/perswacht_prive.tsv, of
    het pad in PERSWACHT_PRIVE. Het brein gaat nooit naar GitHub. Zelfde vier
    kolommen.
Ontbreekt de privélijst, of noemt hij niets, dan kijkt de wachter niet (3): met
alleen de openbare helft gekeken is geen schone uitslag.
Een privépatroon heet in elke uitvoer "privé r<n>" (regel n van de privélijst),
nooit met zijn naam, patroon of reden: een naam als "<iemand>_<wat>" in een log
of een commitbericht lekt hetzelfde als de regel zelf.

Gebruik
-------
    python3 _tools/perswacht.py                 # bijgehouden bestanden van deze repo
    python3 _tools/perswacht.py --commit <rev>  # de boom van een commit (toets)
    python3 _tools/perswacht.py --map <site>    # een map op schijf, als siteroot
    python3 _tools/perswacht.py --meet          # de meting achter de soortenlijst

Afloop: 0 schoon, 1 er gaat iets de deur uit dat niet mag, 3 kon niet kijken
(geen lijst -- ook geen privélijst --, geen bestanden, git liep vast, of een
bijgehouden bestand was niet te lezen -- een wegwijzer, een submodule). Stilte
is nooit groen: wie niets las, of niet alles, zegt dat met 3. Rood gaat voor: wat gevonden is, is gevonden.
--alles noemt elke vondst; zonder kapt hij elke lijst na 40 af.

De uitvoer noemt pad, regelnummer en patroon, maar NIET de regel zelf: een
persoonlijke regel die in een log of een rapport belandt, is opnieuw gelekt.

WAT HIJ NIET DEKT
  * de inhoud van een .zip, .pdf of ander binair bestand (wel de soort);
  * een persoonlijke regel in een andere taal of andere woorden dan het patroon
    kent: zonder echt geval geen patroon (zie de lat in perswacht_regels.tsv);
  * wat al in de geschiedenis van de openbare repo staat: 17f88b2^ is geduwd.
"""

from __future__ import annotations
import argparse, collections, html, os, re, subprocess, sys
import urllib.parse
from dataclasses import dataclass, field

HIER = os.path.dirname(os.path.abspath(__file__))
SITE_ROOT = os.path.dirname(HIER)
SOORTEN_TSV = os.path.join(HIER, "perswacht_soorten.tsv")
REGELS_TSV = os.path.join(HIER, "perswacht_regels.tsv")
# Met ~ en niet uitgeschreven: een uitgeschreven thuispad noemt de accountnaam,
# en dat is precies het eerste patroon in perswacht_regels.tsv.
PRIVE_STANDAARD = "~/Ben_OS_brain/tools/perswacht_prive.tsv"


def prive_pad() -> str:
    """De privélijst: PERSWACHT_PRIVE als die gezet is (de toetsen geven zo een
    verzonnen lijst mee), anders die in het brein."""
    return os.path.expanduser(os.environ.get("PERSWACHT_PRIVE") or PRIVE_STANDAARD)


def toon_pad(pad: str) -> str:
    """Een pad om te laten zien: vanaf de site als het daarin staat, anders met ~
    voor de thuismap -- zo komt er geen accountnaam in een log."""
    pad = os.path.abspath(pad)
    if pad.startswith(SITE_ROOT + os.sep):
        return os.path.relpath(pad, SITE_ROOT)
    thuis = os.path.expanduser("~")
    return "~" + pad[len(thuis):] if pad.startswith(thuis + os.sep) else pad

# Waar de wachter kijkt, en waar een pers boeken neerzet.
MAPPEN = ("oefenboeken", "en")
BOEKMAPPEN = ("oefenboeken", "en/workbooks")


class LijstFout(Exception):
    """Een lijst is er niet, is leeg, of heeft een regel die niet te lezen is."""


@dataclass
class Regel:
    naam: str          # bij een privéregel "privé r<n>", nooit de naam uit de lijst
    delen: list
    datum: str
    waarom: str        # bij een privéregel leeg: de reden blijft in de privélijst
    prive: bool = False

    def raak(self, regel: str) -> bool:
        return all(d.search(regel) for d in self.delen)


@dataclass
class Uitslag:
    tekst: int = 0                     # tekstbestanden gelezen
    binair: int = 0                    # niet als tekst gelezen (nulbyte)
    in_boek: int = 0                   # bestanden onder een boekmap (soorttoets)
    persoonlijk: list = field(default_factory=list)   # (sitepad, regelnr, regelnaam)
    vreemd: list = field(default_factory=list)        # (sitepad, soort)
    niet_gelezen: list = field(default_factory=list)  # (sitepad, reden)

    @property
    def rood(self) -> bool:
        return bool(self.persoonlijk or self.vreemd)


def _tsv(pad: str, kolommen: int) -> list[tuple[int, list[str]]]:
    if not os.path.isfile(pad):
        raise LijstFout(f"{toon_pad(pad)} bestaat niet")
    uit = []
    with open(pad, encoding="utf-8") as h:
        for nr, r in enumerate(h, 1):
            r = r.rstrip("\n")
            if not r.strip() or r.lstrip().startswith("#"):
                continue
            delen = r.split("\t")
            if len(delen) != kolommen or not all(d.strip() for d in delen):
                raise LijstFout(f"{os.path.basename(pad)} regel {nr}: verwacht {kolommen} gevulde kolommen "
                                f"met een tab ertussen, kreeg {len(delen)}")
            uit.append((nr, delen))
    if not uit:
        raise LijstFout(f"{os.path.basename(pad)} noemt niets — een lege lijst laat alles door of niets, "
                        f"en geen van beide is een uitslag")
    return uit


def soorten(pad: str = SOORTEN_TSV) -> dict[str, str]:
    """{".html": waarom, ..., "OFL.txt": waarom} — de toegelaten extensies, in kleine
    letters, en de bestandsnamen die er precies zo mogen staan.
    Een naam in plaats van een soort sinds 2-12-2026: de licentie van het
    wiskundelettertype (OFL.txt) moet met het lettertype mee, en heel .txt
    toelaten zou elk losse notitiebestand ook doorlaten."""
    uit = {}
    for nr, (ext, _datum, waarom) in _tsv(pad, 3):
        if not (re.fullmatch(r"\.[a-z0-9]+", ext) or re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9_-]*\.[a-z0-9]+", ext)):
            raise LijstFout(f"{os.path.basename(pad)} regel {nr}: {ext!r} is geen extensie als .html "
                            f"en geen bestandsnaam als OFL.txt")
        uit[ext] = waarom
    return uit


def _patronen(pad: str, prive: bool) -> list[Regel]:
    uit = []
    for nr, (naam, patroon, datum, waarom) in _tsv(pad, 4):
        if prive:
            naam, waarom = f"privé r{nr}", ""
        try:
            delen = [re.compile(p) for p in patroon.split(" && ")]
        except re.error as e:
            raise LijstFout(f"{os.path.basename(pad)} regel {nr} ({naam}): geen geldige regex ({e})")
        uit.append(Regel(naam, delen, datum, waarom, prive))
    return uit


def regels(pad: str = REGELS_TSV) -> list[Regel]:
    """De openbare patronen en die uit de privélijst (prive_pad()). Zonder
    privélijst geen patronen: dan zou de wachter op de helft kijken en groen zeggen."""
    openbaar = _patronen(pad, prive=False)
    try:
        verborgen = _patronen(prive_pad(), prive=True)
    except LijstFout as e:
        raise LijstFout(f"de PRIVÉLIJST is niet te gebruiken: {e}. Daarin staan de patronen die zelf al "
                        f"zeggen wat ze tegenhouden; zonder die lijst is maar de openbare helft gekeken. "
                        f"Komt hij niet met de brein-sync mee, wijs hem dan aan met PERSWACHT_PRIVE=<pad>")
    return openbaar + verborgen


def soort(pad: str) -> str:
    return os.path.splitext(pad)[1].lower()


def toegelaten(pad: str, toe: dict[str, str]) -> bool:
    return soort(pad) in toe or os.path.basename(pad) in toe


def in_een_boek(sitepad: str) -> bool:
    """Staat dit pad IN een oefenboek (oefenboeken/<naam>/… of en/workbooks/<naam>/…)?
    Wat er direct onder oefenboeken/ en en/workbooks/ staat (index.qmd, vorm.js) is
    de site zelf, geen pers."""
    p = sitepad.replace(os.sep, "/")
    for m in BOEKMAPPEN:
        if p.startswith(m + "/") and "/" in p[len(m) + 1:]:
            return True
    return False


def raak_in(tekst: str, rs: list[Regel]) -> list[tuple[int, str]]:
    """[(regelnummer, naam van het patroon)] voor elke regel die een patroon raakt.
    Eerst over de hele tekst (lineair), pas dan per regel: een bladzij van
    megabytes waarin een deel niet eens voorkomt, hoeft niet regel voor regel."""
    kans = [r for r in rs if all(d.search(tekst) for d in r.delen)]
    if not kans:
        return []
    uit = []
    for nr, regel in enumerate(tekst.split("\n"), 1):
        for r in kans:
            if r.raak(regel):
                uit.append((nr, r.naam))
    return uit


def keur(items, toe: dict[str, str], rs: list[Regel], uitslag: Uitslag | None = None) -> Uitslag:
    """items: (sitepad, data) met data als bytes, of None voor wat niet te lezen was
    (dan staat de reden als derde element erbij)."""
    u = uitslag or Uitslag()
    for item in items:
        sitepad, data = item[0], item[1]
        if in_een_boek(sitepad):
            u.in_boek += 1
            if not toegelaten(sitepad, toe):
                u.vreemd.append((sitepad, soort(sitepad) or "(geen extensie)"))
        if data is None:
            u.niet_gelezen.append((sitepad, item[2] if len(item) > 2 else "niet te lezen"))
            continue
        if b"\0" in data:
            u.binair += 1
            continue
        u.tekst += 1
        for nr, naam in raak_in(data.decode("utf-8", errors="replace"), rs):
            u.persoonlijk.append((sitepad, nr, naam))
    return u


# ---- waar de bestanden vandaan komen -------------------------------------

def _git(repo: str, *args: str, invoer: bytes | None = None) -> subprocess.CompletedProcess:
    return subprocess.run(["git", "-C", repo, *args], capture_output=True, input=invoer)


def uit_werkkopie(repo: str, mappen=MAPPEN):
    """De bijgehouden bestanden onder `mappen`, zoals ze nu op schijf staan."""
    r = _git(repo, "ls-files", "-s", "-z", "--", *mappen)
    if r.returncode != 0:
        raise LijstFout(f"git ls-files in {repo} liep vast: {r.stderr.decode(errors='replace').strip()[:160]}")
    for regel in filter(None, r.stdout.decode("utf-8", errors="surrogateescape").split("\0")):
        kop, pad = regel.split("\t", 1)
        if kop.startswith("120000"):
            yield pad, None, "wegwijzer (symlink) — de inhoud staat elders"
            continue
        if kop.startswith("160000"):
            yield pad, None, "submodule"
            continue
        try:
            with open(os.path.join(repo, pad), "rb") as h:
                yield pad, h.read()
        except OSError as e:
            yield pad, None, f"niet te openen ({e.strerror})"


def uit_commit(repo: str, rev: str, mappen=MAPPEN):
    """De bestanden onder `mappen` in de boom van commit `rev`, rechtstreeks uit git."""
    r = _git(repo, "ls-tree", "-r", "-z", rev, "--", *mappen)
    if r.returncode != 0:
        raise LijstFout(f"git ls-tree {rev} liep vast: {r.stderr.decode(errors='replace').strip()[:160]}")
    rijen = []
    for regel in filter(None, r.stdout.decode("utf-8", errors="surrogateescape").split("\0")):
        kop, pad = regel.split("\t", 1)
        modus, typ, sha = kop.split()
        rijen.append((modus, typ, sha, pad))
    blobs = [x for x in rijen if x[1] == "blob" and x[0] != "120000"]
    b = _git(repo, "cat-file", "--batch", invoer="".join(s + "\n" for _m, _t, s, _p in blobs).encode())
    if b.returncode != 0:
        raise LijstFout(f"git cat-file in {repo} liep vast: {b.stderr.decode(errors='replace').strip()[:160]}")
    data, i = b.stdout, 0
    for modus, typ, sha, pad in rijen:
        if (modus, typ) == ("120000", "blob"):
            yield pad, None, "wegwijzer (symlink) — de inhoud staat elders"
            continue
        if typ != "blob":
            yield pad, None, typ
            continue
        eind = data.index(b"\n", i)
        lengte = int(data[i:eind].split()[2])
        yield pad, data[eind + 1:eind + 1 + lengte]
        i = eind + 1 + lengte + 1


def uit_map(wortel: str, mappen=MAPPEN):
    """Alle bestanden onder <wortel>/<map> op schijf, met het pad vanaf <wortel>."""
    for m in mappen:
        top = os.path.join(wortel, m)
        for root, dirs, files in os.walk(top):
            dirs.sort()
            for fn in sorted(files):
                f = os.path.join(root, fn)
                pad = os.path.relpath(f, wortel).replace(os.sep, "/")
                try:
                    with open(f, "rb") as h:
                        yield pad, h.read()
                except OSError as e:
                    yield pad, None, f"niet te openen ({e.strerror})"


# ---- de meting achter de soortenlijst ------------------------------------

_REF_HTML = re.compile(r'(?:href|src|data)="([^"]+)"')
_REF_CSS = re.compile(r'url\(\s*["\']?([^"\')]+)["\']?\s*\)')


def verwijzingen(pad: str, tekst: str) -> set[str]:
    """De lokale bestanden die een .html (href/src) of .css (url()) aanwijst, als
    pad vanaf dezelfde wortel als `pad`. Externe adressen en ankers tellen niet."""
    e = soort(pad)
    refs = _REF_HTML.findall(tekst) if e == ".html" else _REF_CSS.findall(tekst) if e == ".css" else []
    uit = set()
    for r in refs:
        if r.startswith(("http://", "https://", "#", "mailto:", "data:", "//", "javascript:")):
            continue
        c = urllib.parse.unquote(html.unescape(r.split("#")[0].split("?")[0]))
        if not c or c.startswith("/"):
            continue
        uit.add(os.path.normpath(os.path.join(os.path.dirname(pad), c)).replace(os.sep, "/"))
    return uit


def meet(repo: str, toe: dict[str, str], rs: list[Regel]) -> int:
    alles = [x for x in uit_werkkopie(repo) if x[1] is not None]
    boek = {p: d for p, d in alles if in_een_boek(p)}
    aangewezen = set()
    for p, d in boek.items():
        if b"\0" not in d:
            aangewezen |= verwijzingen(p, d.decode("utf-8", errors="replace"))
        if p.endswith("search.json"):
            aangewezen.add(p)  # quarto-search.js laadt hem; geen href die dat zegt
    tel = collections.Counter(soort(p) or "(geen)" for p in boek)
    print(f"perswacht --meet — {len(boek)} bijgehouden bestanden in een oefenboek "
          f"(onder {', '.join(m + '/<naam>/' for m in BOEKMAPPEN)})")
    print(f"  {'soort':8s} {'staat er':>8s} {'aangewezen':>10s}  toegelaten  bv.")
    for e, n in tel.most_common():
        a = sum(1 for p in boek if (soort(p) or "(geen)") == e and p in aangewezen)
        bv = next(p for p in sorted(boek) if (soort(p) or "(geen)") == e)
        if e in toe:
            mag = "ja"
        elif all(toegelaten(p, toe) for p in boek if (soort(p) or "(geen)") == e):
            mag = "op naam"  # elk bestand van deze soort staat met zijn naam in de lijst
        else:
            mag = "NEE"
        print(f"  {e:8s} {n:8d} {a:10d}  {mag:10s}  {bv}")
    namen = {os.path.basename(p) for p in boek}
    niet_live = sorted(k for k in toe if k not in (tel if k.startswith(".") else namen))
    print(f"  toegelaten maar vandaag niet live: {', '.join(niet_live) or '(geen)'}")
    print("  'aangewezen' = een bladzij (href/src) of stijlblad (url()) wijst hem aan, of het is search.json.")
    print(f"\nde patronen, per deel geteld over {len(alles)} bijgehouden bestanden onder "
          f"{', '.join(m + '/' for m in MAPPEN)}:")
    for r in rs:
        per_deel = [0] * len(r.delen)
        samen = 0
        for _p, d in alles:
            if b"\0" in d:
                continue
            for regel in d.decode("utf-8", errors="replace").split("\n"):
                raak = [bool(x.search(regel)) for x in r.delen]
                for i, j in enumerate(raak):
                    per_deel[i] += j
                samen += all(raak)
        # Van een privépatroon alleen de telling per deel: het patroon zelf zegt wat het tegenhoudt.
        delen = ", ".join(f"{f'deel {i}' if r.prive else repr(x.pattern)}: {n}"
                          for i, (x, n) in enumerate(zip(r.delen, per_deel), 1))
        print(f"  {r.naam}: {samen} regel(s) raak op alle delen samen" + (f" (los: {delen})" if len(r.delen) > 1 else ""))
    return 0


# ---- uitvoer ---------------------------------------------------------------

def meld(u: Uitslag, bron: str, toe: dict[str, str], rs: list[Regel], uit=print, grens: int | None = 40) -> int:
    """Zeg wat er gevonden is en geef de afloopcode. `grens` kapt elke lijst af (None: alles)."""
    g = len(u.vreemd) + len(u.persoonlijk) + len(u.niet_gelezen) if grens is None else grens
    n_prive = sum(r.prive for r in rs)
    uit(f"perswacht — {bron}")
    uit(f"  gelezen: {u.tekst} tekstbestand(en), {u.binair} binair (alleen de soort getoetst), "
        f"{len(u.niet_gelezen)} niet te lezen; {u.in_boek} in een oefenboek op soort getoetst "
        f"({sum(k.startswith('.') for k in toe)} soorten en {sum(not k.startswith('.') for k in toe)} "
        f"losse bestandsnaam of -namen toegelaten, {len(rs) - n_prive} openbare en {n_prive} "
        f"privé patronen, die uit {toon_pad(prive_pad())})")
    for p, reden in u.niet_gelezen[:g]:
        uit(f"    NIET GELEZEN: {p} — {reden}")
    if u.vreemd:
        per = collections.Counter(s for _p, s in u.vreemd)
        uit(f"  NIET TOEGELATEN: {len(u.vreemd)} bestand(en) van een soort die een oefenboek niet nodig heeft "
            f"({', '.join(f'{s} {n}' for s, n in per.most_common())}):")
        for p, _s in u.vreemd[:g]:
            uit(f"    - {p}")
        if len(u.vreemd) > g:
            uit(f"    … en nog {len(u.vreemd) - g} (--alles toont ze)")
    if u.persoonlijk:
        per = collections.Counter(n for _p, _r, n in u.persoonlijk)
        uit(f"  PERSOONLIJK: {len(u.persoonlijk)} regel(s) die niet de deur uit mogen "
            f"({', '.join(f'{n} {k}' for n, k in per.most_common())}); de regels zelf staan hier bewust niet:")
        for p, r, n in u.persoonlijk[:g]:
            uit(f"    - {p}:{r}  [{n}]")
        if len(u.persoonlijk) > g:
            uit(f"    … en nog {len(u.persoonlijk) - g} (--alles toont ze)")
    if u.tekst == 0:
        uit("  NIETS GELEZEN — geen enkel tekstbestand. Dat is geen schone uitslag maar een blinde.")
        return 3
    if u.rood:
        uit(f"  Dit mag niet naar de site. Patronen: _tools/perswacht_regels.tsv, en 'privé r<n>' is regel n "
            f"van {toon_pad(prive_pad())}; soorten: _tools/perswacht_soorten.tsv.")
        return 1
    if u.niet_gelezen:
        uit(f"  NIET VOLLEDIG — {len(u.niet_gelezen)} bijgehouden bestand(en) niet gelezen (hierboven); wat daarin staat, "
            f"is niet gezien. Geen schone uitslag.")
        return 3
    uit("  schoon: geen bestand van een vreemde soort in een oefenboek, geen persoonlijke regel.")
    return 0


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--site", default=SITE_ROOT, help="de repo (standaard: de map boven _tools/)")
    g = ap.add_mutually_exclusive_group()
    g.add_argument("--commit", help="toets de boom van deze commit in plaats van de werkkopie")
    g.add_argument("--map", help="toets een map op schijf als siteroot (alle bestanden, ook onbijgehouden)")
    g.add_argument("--meet", action="store_true", help="de meting achter perswacht_soorten.tsv")
    ap.add_argument("--alles", action="store_true", help="elke vondst noemen, niet na 40 afkappen")
    a = ap.parse_args()
    try:
        toe, rs = soorten(), regels()
        if a.meet:
            return meet(a.site, toe, rs)
        if a.commit:
            bron, items = f"commit {a.commit} ({', '.join(m + '/' for m in MAPPEN)})", uit_commit(a.site, a.commit)
        elif a.map:
            bron, items = f"map {a.map} ({', '.join(m + '/' for m in MAPPEN)})", uit_map(a.map)
        else:
            bron, items = (f"bijgehouden bestanden in {', '.join(m + '/' for m in MAPPEN)}", uit_werkkopie(a.site))
        u = keur(items, toe, rs)
    except LijstFout as e:
        print(f"perswacht — KON NIET KIJKEN: {e}")
        return 3
    return meld(u, bron, toe, rs, grens=None if a.alles else 40)


if __name__ == "__main__":
    sys.exit(main())
