#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""deelplaatjeregel.py — één plek die weet welk plaatje er boven een gedeelde
link staat, en hoe dat in een bladzij hoort.

Het deelplaatje is het plaatje dat WhatsApp, Facebook en LinkedIn boven een link
zetten (`og:image`, van het Open Graph-protocol), en X/Twitter als grote kaart
(`twitter:card` = `summary_large_image`). Twee scripts moeten er hetzelfde over
weten, net als bij de canonical (zie sitemapregel.py):

  1. `sitemap_zetten.py`  — de bouwstap: zet het blok in elke echte bladzij
  2. `sitemapwacht.py`    — de wachter: leest de gebouwde site na, met een
                            HTML-ontleder en niet met de knipregels hieronder

Waarom dit bestaat
------------------
Vóór deze regel had geen van de 432 bladzijden een `og:image`, terwijl
`open-graph: true` in _quarto.yml stond: wie dat bestand las, dacht dat het
geregeld was. Een gedeelde link kreeg daardoor een titel en een regel tekst,
zonder plaatje.

Waarom in de bouwstap en niet in `_quarto.yml` (`open-graph: image:`)
--------------------------------------------------------------------
Dezelfde reden als bij de canonical. Een instelling in `_quarto.yml` bereikt
alleen de bladzijden die Quarto zelf rendert: 35 van de 399 echte bladzijden
droegen toen deze regel ontstond een `og:title`, de rest (het boek, de oefenboeken, de
speeltjes, de handleiding) komt als bijlage uit het lab. Die zouden pas een
plaatje krijgen als elke pers in het lab het meeneemt. De bouwstap leest de
GEBOUWDE site en bereikt ze allemaal; er verandert niets in het lab. En naast
deze stap zou `open-graph: image:` een tweede bron van plaatjes zijn: daarom
weigert de bouwstap een bladzij die al een ander `og:image` draagt (zie
`met_plaatje`), zoals hij een canonical naar een andere bladzij weigert.

Wat Meta eist (documentatie over WhatsApp-voorbeelden):
een volledig adres, kleiner dan 600 KB, minstens 300 px breed, niet breder dan
4 : 1, en geen svg. Gangbaar is 1200 × 630. Wij houden 300 KB aan: boven die
maat toont WhatsApp volgens verschillende handleidingen soms geen plaatje.

Waarom vooraan in <head>: een crawler leest niet de hele bladzij. Het blok komt
op dezelfde plek als de canonical (tellerregel.kopplek: direct na
<meta charset>), dus vóór de ingebakken css en scripts van een hoofdstuk van
2 MB. Quarto's eigen `og:title` stond bij het meten pas rond byte 4000 tot 10.000.
"""
from __future__ import annotations
import os
import re
import struct

from sitemapregel import SITE_URL

# ---------------------------------------------------------------- de keuze --
# Welk van de ontwerpen er live staat. Een ander ontwerp kiezen is deze ene regel
# veranderen; het adres van het plaatje verandert dan mee, en dat is met opzet:
# WhatsApp en Facebook bewaren een plaatje bij zijn adres, en een nieuw plaatje op
# een oud adres zien ze pas weken later.
KEUZE = 'verdelingen'

# De ontwerpen. De plaatjes maakt _tools/deelplaatje/maak.py, en die schrijft in
# images/deelplaatje/MANIFEST.tsv met welke tekst van de thuispagina elk plaatje
# gemaakt is. Per ontwerp staat hier:
#   tekst  welke regels van de thuispagina erop staan, in die volgorde (maak.py
#          tekent precies deze, en weigert als zijn ontwerp er andere toont)
#   nl/en  wat de figuur laat zien, voor de alt-tekst. Een {naam} is een telling
#          uit de data: maak.py rekent hem uit en zet hem in het manifest
#          (kolom getallen), en `alt` schrijft hem hier voluit in.
# De alt-tekst is die regels uit het manifest plus de beschrijving (zie `alt`):
# zo zegt hij altijd wat er op DIT plaatje staat, ook als de thuispagina of de
# data later verandert en het plaatje nog niet opnieuw gemaakt is.
# Waarom de tellingen uitgerekend worden: de eerste versie zei "twaalf stippen,
# elk met een blauw streepje", en twee van de twaalf diamantjes liggen precies op
# het gemiddelde en hebben er geen.
ONTWERPEN: dict[str, dict] = {
    'streepjes': {
        'tekst': ('naam', 'ondertitel', 'auteur'),
        'nl': 'Daaronder {n} stippen op ruitjespapier: {af} met een blauw streepje naar de '
              'stippellijn van hun gemiddelde, {op} er precies op.',
        # "stroke" en niet "line": de woordenlijst (§A streepje) houdt de gokfout en de
        # gemiddelde-lijn uit elkaar, zoals het Engelse H1.
        # "at their mean": "their" zoals het Nederlandse "hun", "at" omdat het Engels
        # een lijn zo plaatst
        'en': 'Below, {n} dots on squared paper: {af} with a blue stroke to the dashed line at '
              'their mean, {op} sitting right on it.',
        # ligt geen enkele stip op het gemiddelde, dan zou er "nul er precies op" staan;
        # dan deze zin
        'als': {'op=0': {
            'nl': 'Daaronder {n} stippen op ruitjespapier, elk met een blauw streepje naar de '
                  'stippellijn van hun gemiddelde.',
            'en': 'Below, {n} dots on squared paper, each with a blue stroke to the dashed line at '
                  'their mean.'}},
    },
    'verdelingen': {
        'tekst': ('naam', 'ondertitel', 'auteur'),
        # "op dezelfde horizontale schaal" en niet "elk over dezelfde lijn": het plaatje
        # heeft drie grondlijnen naast elkaar, elk van -2 tot 102; de hoogte is per
        # paneel eigen, dus "dezelfde schaal" zonder meer zou te veel zeggen.
        # "rond hetzelfde midden" vooraan: achteraan hing het alleen aan de smalle
        # klokkromme, en dan vraagt de luisteraar "hetzelfde als wat?".
        # Alle drie staan rond het gemiddelde van de twaalf.
        'nl': 'Daaronder drie verdelingen naast elkaar, op dezelfde horizontale schaal en rond '
              'hetzelfde midden: een brede klokkromme, een histogram van {n} waarden en een '
              'smalle klokkromme.',
        'en': 'Below, three distributions side by side, on the same horizontal scale and around '
              'the same centre: a wide bell curve, a histogram of {n} values and a narrow bell '
              'curve.',
    },
    'pinguins': {
        'tekst': ('naam', 'ondertitel', 'auteur', 'telregel'),
        # "Dat alles": de zin volgt op de tekst van het kaartje, en zonder terugwijzing
        # hoorde een schermlezer "Tel met me mee, op een wit kaartje"
        'nl': 'Dat alles op een wit kaartje, midden in een puntenwolk van pinguïns: {soorten} '
              'soorten, elk met een eigen kleur en vorm (rondjes, driehoekjes, vierkantjes).',
        'en': 'All of this on a white card, in the middle of a scatterplot of penguins: '
              '{soorten} species, each with its own colour and shape (circles, triangles, '
              'squares).',
    },
}

# Tellingen voluit, zoals in lopende tekst (twaalf, niet 12).
_WOORD = {
    'nl': ('nul één twee drie vier vijf zes zeven acht negen tien elf twaalf dertien veertien '
           'vijftien zestien zeventien achttien negentien twintig').split(),
    'en': ('zero one two three four five six seven eight nine ten eleven twelve thirteen '
           'fourteen fifteen sixteen seventeen eighteen nineteen twenty').split(),
}

MAP = 'images/deelplaatje'
MANIFEST = MAP + '/MANIFEST.tsv'
TALEN = ('nl', 'en')
BREED, HOOG = 1200, 630          # wat we maken; de bouwstap MEET het bestand
GRENS_BYTES = 300 * 1024         # onze grens; Meta's harde grens is 600 KB


def pad(taal: str, ontwerp: str = KEUZE) -> str:
    """Het plaatje in de repo en in de gebouwde site: images/deelplaatje/<ontwerp>_<taal>.png"""
    if taal not in TALEN:
        raise ValueError('onbekende taal %r' % taal)
    return '%s/%s_%s.png' % (MAP, ontwerp, taal)


def adres(taal: str, ontwerp: str = KEUZE) -> str:
    """Het volledige adres, zoals het in og:image komt."""
    return SITE_URL + '/' + pad(taal, ontwerp)


def manifest(repo: str) -> dict[str, dict[str, str]]:
    """MANIFEST.tsv: bestand -> de rij (bytes, breed, hoog, en de tekst erop).
    Leeg als er geen manifest is."""
    p = os.path.join(repo, MANIFEST)
    if not os.path.isfile(p):
        return {}
    kop, uit = None, {}
    with open(p, encoding='utf-8') as f:
        for r in f:
            r = r.rstrip('\n')
            if not r or r.startswith('#'):
                continue
            velden = r.split('\t')
            if kop is None:
                kop = velden
                continue
            uit[velden[0]] = dict(zip(kop, velden))
    return uit


def alt(taal_: str, repo: str, ontwerp: str = KEUZE) -> str:
    """De alt-tekst: de regels van de thuispagina zoals ze op het plaatje staan
    (uit het manifest), dan wat de figuur laat zien. ValueError als het manifest
    dat plaatje niet kent."""
    rij = manifest(repo).get(pad(taal_, ontwerp))
    if rij is None:
        raise ValueError('%s kent %s niet -- draai _tools/deelplaatje/maak.py'
                         % (MANIFEST, pad(taal_, ontwerp)))
    delen = []
    for veld in ONTWERPEN[ontwerp]['tekst']:
        t = rij.get(veld, '').replace('*', '').strip()
        if not t:
            raise ValueError('%s: geen %s bij %s' % (MANIFEST, veld, pad(taal_, ontwerp)))
        delen.append(t if t[-1] in '.?!' else t + '.')
    tal, sjabloon = {}, ONTWERPEN[ontwerp][taal_]
    for paar in filter(None, rij.get('getallen', '').split(';')):
        naam, waarde = paar.split('=')
        n = int(waarde)
        tal[naam] = _WOORD[taal_][n] if n < len(_WOORD[taal_]) else str(n)
        anders = ONTWERPEN[ontwerp].get('als', {}).get('%s=%d' % (naam, n))
        if anders:
            sjabloon = anders[taal_]
    try:
        figuur = sjabloon.format(**tal)
    except KeyError as e:
        raise ValueError('%s: geen telling %s bij %s -- draai _tools/deelplaatje/maak.py'
                         % (MANIFEST, e, pad(taal_, ontwerp)))
    return ' '.join(delen + [figuur])


def png_maat(bestand: str) -> tuple[int, int]:
    """(breedte, hoogte) uit de kop van een png — gemeten, niet overgetikt.
    ValueError als het geen png is."""
    with open(bestand, 'rb') as f:
        kop = f.read(24)
    if len(kop) < 24 or kop[:8] != b'\x89PNG\r\n\x1a\n' or kop[12:16] != b'IHDR':
        raise ValueError('%s is geen png' % bestand)
    return struct.unpack('>II', kop[16:24])


_LANG = re.compile(r'<html\b[^>]*?\blang\s*=\s*["\']?([A-Za-z-]*)', re.I)


def taal(tekst: str, rel: str) -> str:
    """`en` of `nl`: wat zegt <html lang>? Een bladzij zonder lang (de oude
    handleiding, gebouwd met bookdown: 9 stuks bij het meten) valt terug op haar
    pad: onder en/ Engels, anders Nederlands."""
    m = _LANG.search(tekst)
    if m and m.group(1):
        return 'en' if m.group(1).lower().startswith('en') else 'nl'
    return 'en' if rel.replace(os.sep, '/').startswith('en/') else 'nl'


def _attr(s: str) -> str:
    return s.replace('&', '&amp;').replace('"', '&quot;').replace('<', '&lt;').replace('>', '&gt;')


def blok(taal_: str, breed: int, hoog: int, alt: str, ontwerp: str = KEUZE) -> str:
    """De regels die in <head> komen, in deze volgorde. `breed` en `hoog` komen
    uit png_maat, niet uit BREED/HOOG."""
    url = adres(taal_, ontwerp)
    regels = [
        ('property', 'og:image', url),
        ('property', 'og:image:type', 'image/png'),
        ('property', 'og:image:width', str(breed)),
        ('property', 'og:image:height', str(hoog)),
        ('property', 'og:image:alt', alt),
        ('name', 'twitter:card', 'summary_large_image'),
        ('name', 'twitter:image', url),
        ('name', 'twitter:image:alt', alt),
    ]
    return ''.join('<meta %s="%s" content="%s">\n' % (k, n, _attr(w)) for k, n, w in regels)


# Elke regel die over het plaatje of de kaartsoort gaat, in elke schrijfwijze
# die in deze site voorkomt: property= of name=, met of zonder aanhalingstekens,
# met of zonder / aan het eind. twitter:card hoort erbij: Quarto zet hem op
# `summary` (de kleine kaart) zolang een bladzij geen plaatje heeft, en met een
# plaatje hoort hij `summary_large_image` te zijn. Eén bron, dus: dit blok.
_REGEL = re.compile(
    r'[ \t]*<meta\b[^>]*\b(?:property|name)\s*=\s*["\']?'
    r'(?:og:image(?::[a-z_]+)?|twitter:image(?::[a-z_]+)?|twitter:card)'
    r'(?=["\'\s/>])[^>]*>[ \t]*\n?', re.I)
_OG_IMAGE = re.compile(
    r'<meta\b[^>]*\bproperty\s*=\s*["\']?og:image(?=["\'\s/>])[^>]*>', re.I)
_CONTENT = re.compile(r'\bcontent\s*=\s*(?:"([^"]*)"|\'([^\']*)\'|([^\s>]+))', re.I)


def plaatjes(tekst: str) -> list[str]:
    """De content van elke <meta property="og:image">, in volgorde."""
    uit = []
    for m in _OG_IMAGE.finditer(tekst):
        c = _CONTENT.search(m.group(0))
        uit.append(next(g for g in c.groups() if g is not None) if c else '')
    return uit


def zonder_plaatje(tekst: str) -> str:
    return _REGEL.sub('', tekst)


def eigen_adressen() -> set[str]:
    """Elk adres dat van deze regel komt: elk ontwerp, elke taal. Een og:image met
    een van deze adressen is van ons (ook een vorige keuze) en wordt vervangen."""
    return {adres(t, o) for o in ONTWERPEN for t in TALEN}


def met_plaatje(tekst: str, plek_van, regels: str) -> tuple[str, str]:
    """Haal elke plaatjesregel weg en zet `regels` er één keer in, op de plek die
    `plek_van(kaal)` geeft (tellerregel.kopplek).

    Uitslagen: `al_goed` · `gezet` · `vreemd` · `geen_head`. Idempotent: een
    bladzij die het goede blok al draagt, komt byte voor byte terug. `vreemd`: de
    bladzij draagt een og:image die niet van deze regel komt; dan blijft ze
    onaangeroerd en weigert de bouwstap (zie de kop).
    """
    eigen = eigen_adressen()
    if any(p not in eigen for p in plaatjes(tekst)):
        return tekst, 'vreemd'
    kaal = zonder_plaatje(tekst)
    plek = plek_van(kaal)
    if plek is None:
        return tekst, 'geen_head'
    nieuw = kaal[:plek] + regels + kaal[plek:]
    return (tekst, 'al_goed') if nieuw == tekst else (nieuw, 'gezet')
