#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""publish_assets_test.py — ziet de asset-controle van publish_workbook.py een echt
ontbrekend bestand, en blijft hij stil bij JavaScript dat alleen op een link lijkt?

    python3 _tools/tests/publish_assets_test.py

WAAROM (spoor en_pers_jasp, 30-11-2026). validate_assets() zoekt elke `href="…"` en
`src="…"` in een bladzij met een tekstpatroon. Quarto's lightbox (het vergrootglas bij
de klikbeelden) zet in de bladzij  querySelector(`a[href="${href}"] img`) , en het
patroon las dat als een bestand "${href}": 4 keer MIST op het Engelse JASP-oefenboek,
afloop 1, terwijl er niets ontbrak. Sindsdien leest de controle de binnenkant van een
<script>-blok niet meer, en de tag zelf wel.

Een uitzondering is zo sterk als de toets die laat zien dat hij niet te ruim is. Dus
niet alleen "de lightbox geeft 0", maar ook: een ontbrekende `<script src>` blijft een
gat, een ontbrekend plaatje ná een scriptblok ook, en een plaatje tussen twee
scriptblokken ook (het patroon mag niet van het eerste <script> tot het laatste
</script> slikken). En gevallen 1 bewijst dat hij de val echt raakt: zonder de
herstelling vindt het oude patroon er "${href}" in.

Afloop: 0 alles goed · 1 minstens één fout.
"""
from __future__ import annotations

import os
import re
import sys
import tempfile

HIER = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HIER))
from publish_workbook import validate_assets  # noqa: E402

LIGHTBOX = """<script>var lightboxQuarto = GLightbox({"selector":".lightbox"});
lightboxQuarto.on('slide_before_load', (data) => {
  const href = data.trigger.getAttribute('href');
  const imgEl = window.document.querySelector(`a[href="${href}"] img`);
});
</script>"""

# (naam, bladzij, bestanden die bestaan, verwacht aantal MIST)
GEVALLEN = [
    ("1 lightbox met ${href}, plaatje bestaat",
     f'<html><body><a href="_figuren/klik00/a.png" class="lightbox"><img src="_figuren/klik00/a.png"></a>\n{LIGHTBOX}\n</body></html>',
     ["_figuren/klik00/a.png"], 0),
    ("2 <script src> naar een bestand dat er niet is",
     '<html><head><script src="libs/quarto-contrib/glightbox/weg.js"></script></head><body></body></html>',
     [], 1),
    ("3 <script src> naar een bestand dat er wel is",
     '<html><head><script src="libs/quarto-contrib/glightbox/glightbox.min.js"></script></head><body></body></html>',
     ["libs/quarto-contrib/glightbox/glightbox.min.js"], 0),
    ("4 ontbrekend plaatje ná een scriptblok",
     f'<html><body>{LIGHTBOX}\n<img src="_figuren/klik01/weg.png"></body></html>',
     [], 1),
    ("5 ontbrekend plaatje tussen twee scriptblokken",
     f'<html><body>{LIGHTBOX}\n<img src="_figuren/klik11/weg.png">\n{LIGHTBOX}</body></html>',
     [], 1),
    ("6 SCRIPT in hoofdletters, ${href} erin",
     '<html><body><SCRIPT type="text/javascript">x = `a[href="${href}"]`;</SCRIPT></body></html>',
     [], 0),
]


def main() -> int:
    fout = 0
    # Raakt geval 1 de val? Het oude patroon, zonder herstelling, moet er "${href}" in vinden.
    oud = set(re.findall(r'(?:href|src)="([^"]+)"', GEVALLEN[0][1]))
    if "${href}" in oud:
        print("ok    0 geval 1 raakt de val: het oude patroon leest er \"${href}\" in")
    else:
        print("FOUT  0 geval 1 raakt de val niet: het oude patroon vindt geen \"${href}\" -- de toets bewijst niets")
        fout += 1
    for naam, bladzij, bestaat, verwacht in GEVALLEN:
        with tempfile.TemporaryDirectory() as d:
            with open(os.path.join(d, "bladzij.html"), "w", encoding="utf-8") as fh:
                fh.write(bladzij)
            for rel in bestaat:
                p = os.path.join(d, rel)
                os.makedirs(os.path.dirname(p), exist_ok=True)
                open(p, "w").close()
            mist = validate_assets(d)
        if len(mist) == verwacht:
            print(f"ok    {naam}: {len(mist)} MIST")
        else:
            print(f"FOUT  {naam}: {len(mist)} MIST, verwacht {verwacht} -- {mist}")
            fout += 1
    print(f"\n{len(GEVALLEN) + 1 - fout} ok, {fout} fout")
    return 1 if fout else 0


if __name__ == "__main__":
    sys.exit(main())
