#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""publish_refs_test.py — hernoemt de pers `_common/` naar `common/` waar de browser
iets laadt, en laat hij `_common/` staan waar de lezer het leest of overneemt?

    python3 _tools/tests/publish_refs_test.py                      # deze publish_workbook.py
    python3 _tools/tests/publish_refs_test.py <pad>/publish_workbook.py   # een andere versie

WAAROM (spoor mapnaam_common, 20-12-2026). rewrite_refs() verving elk "_common/" in de
hele bladzij. Het MVDA-oefenboek zei daardoor op 8 plekken common/R/, bv. thema 2 in
code: "Hij komt uit ../common/R/venn.R". De download-ZIP houdt de map _common/, dus
wie dat overnam kreeg in R "cannot open file". Ben, 20-12: "Repareer die mapnaam".

Eén bladzij met beide soorten erin: links, scripts en url() moeten common/ worden;
lezerstekst, code en alt/title moeten _common/ houden. site_libs/ blijft overal libs/,
zoals altijd. Met de versie van vóór 20-12 (git show f87bf3ec:_tools/publish_workbook.py)
zakt hij: dat bewijst dat de toets de fout echt ziet.

Afloop: 0 alles goed · 1 minstens één fout.
"""
from __future__ import annotations

import importlib.util
import os
import sys

HIER = os.path.dirname(os.path.abspath(__file__))
PERS = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(HIER), "publish_workbook.py")
sys.path.insert(0, os.path.dirname(HIER))  # tellerregel.py, dat publish_workbook importeert
spec = importlib.util.spec_from_file_location("publish_workbook_onder_toets", PERS)
pw = importlib.util.module_from_spec(spec)
spec.loader.exec_module(pw)


def herschrijf(tekst: str, soort: str) -> str:
    try:
        return pw.rewrite_refs(tekst, soort)
    except TypeError:  # de versie van vóór 20-12 kende geen soort
        return pw.rewrite_refs(tekst)


BLADZIJ = """<html><head>
<link rel="stylesheet" href="../_common/styles/countcamp.css">
<script src="site_libs/quarto-nav/quarto-nav.js"></script>
<script>fetch("../_common/data/kaart.json");</script>
<style>@import "../_common/styles/extra.css"; .k{background:url(../_common/plaatje.png)}</style>
</head><body>
<p>Download de <a href="../_common/mvda_werkboek_bron.zip">bron</a>.</p>
<img src="../_common/a.png" srcset="../_common/a.png 1x, ../_common/a2.png 2x" alt="uit ../_common/R/">
<div data-src="../_common/b.png" style="background:url('../_common/c.png')"></div>
<a title="1 > 0, uit _common/R/" href="_common/d.html">d</a>
<a href="bron_common/e.html">e</a>
<p>De data van dit thema ligt in <code>07_mediatie/data/</code>, de helper-functies in <code>_common/R/</code>.</p>
<pre class="sourceCode r"><code class="sourceCode r"><span id="cb3-1"><a href="#cb3-1" aria-hidden="true" tabindex="-1"></a><span class="co"># precies het oppervlak heeft dat je vraagt. Hij komt uit ../_common/R/venn.R,</span></span>
<span id="cb3-2"><a href="#cb3-2" aria-hidden="true" tabindex="-1"></a><span class="fu">source</span>(<span class="st">&quot;../_common/R/kaapa.R&quot;</span>)</span></code></pre>
</body></html>"""

CSS = """/* RUIMTE ROND EEN TEKEN staat in _common/filters/wiskunde.lua */
@font-face { src: url("../_common/styles/fonts/a.woff2"); }
.b { background: url(_common/b.png); }"""

JSON = ('[{"objectID":"_common/x.html","href":"_common/x.html",'
        '"text":"# In huisstijl (KAAPA, via ../_common/R/kaapa.R)."}]')

# (naam, soort, invoer, moet erin staan, mag er niet in staan)
GEVALLEN = [
    ("1 stijlblad <link href>", "html", BLADZIJ,
     'href="../common/styles/countcamp.css"', 'href="../_common/styles/countcamp.css"'),
    ("2 download <a href>", "html", BLADZIJ,
     'href="../common/mvda_werkboek_bron.zip"', "_common/mvda_werkboek_bron.zip"),
    ("3 <img src> en srcset", "html", BLADZIJ,
     'srcset="../common/a.png 1x, ../common/a2.png 2x"', "../_common/a2.png"),
    ("4 data-* en style=url()", "html", BLADZIJ,
     """data-src="../common/b.png" style="background:url('../common/c.png')\"""", "_common/c.png"),
    ("5 '>' in een attribuut, href erna", "html", BLADZIJ,
     'href="common/d.html"', 'href="_common/d.html"'),
    ("6 <script> dat een bestand laadt", "html", BLADZIJ,
     'fetch("../common/data/kaart.json")', "_common/data/kaart.json"),
    ("7 <style> met @import en url()", "html", BLADZIJ,
     '@import "../common/styles/extra.css"; .k{background:url(../common/plaatje.png)}', "_common/plaatje.png"),
    ("8 site_libs/ wordt libs/, zoals altijd", "html", BLADZIJ,
     'src="libs/quarto-nav/quarto-nav.js"', "site_libs/"),
    ("9 lezerstekst houdt _common/", "html", BLADZIJ,
     "de helper-functies in <code>_common/R/</code>", "<code>common/R/</code>"),
    ("10 code houdt _common/ (ook wat de kopieerknop pakt)", "html", BLADZIJ,
     "Hij komt uit ../_common/R/venn.R,", "../common/R/venn.R"),
    ("11 code in een string houdt _common/", "html", BLADZIJ,
     "&quot;../_common/R/kaapa.R&quot;", "../common/R/kaapa.R"),
    ("12 alt en title houden _common/", "html", BLADZIJ,
     'alt="uit ../_common/R/"', 'title="1 > 0, uit common/R/"'),
    ("13 bron_common/ is geen _common/", "html", BLADZIJ,
     'href="bron_common/e.html"', "broncommon/"),
    ("14 css: url() wel, commentaar niet", "css", CSS,
     'staat in _common/filters/wiskunde.lua */\n@font-face { src: url("../common/styles/fonts/a.woff2"); }\n'
     ".b { background: url(common/b.png); }", "url(_common/"),
    ("15 search.json: href wel, tekst niet", "json", JSON,
     '"objectID":"common/x.html","href":"common/x.html","text":"# In huisstijl (KAAPA, via ../_common/R/kaapa.R)."',
     '"href":"_common/'),
]


def main() -> int:
    print(f"onder toets: {PERS}")
    fout = 0
    for naam, soort, invoer, moet, niet in GEVALLEN:
        uit = herschrijf(invoer, soort)
        if moet in uit and niet not in uit:
            print(f"ok    {naam}")
        else:
            fout += 1
            waarom = [] if moet in uit else [f"mist {moet!r}"]
            if niet in uit:
                waarom.append(f"bevat nog {niet!r}")
            print(f"FOUT  {naam}: {'; '.join(waarom)}")
    print(f"\n{len(GEVALLEN) - fout} ok, {fout} fout")
    return 1 if fout else 0


if __name__ == "__main__":
    sys.exit(main())
