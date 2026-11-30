#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""en_links_script_test.py — ziet de linkkeuring van en_bouw.py (keur_links) een
echte dode link, ook in een script, en blijft hij stil bij een plek in een
JavaScript-sjabloon die alleen op een link lijkt?

    python3 _tools/tests/en_links_script_test.py

WAAROM (spoor en_pers_jasp, 30-11-2026). keur_links() zoekt elke `href="…"` en
`src="…"` in een bladzij met een tekstpatroon (REF). Quarto's lightbox (het
vergrootglas bij de klikbeelden) zet in de bladzij  querySelector(`a[href="${href}"] img`) ,
en REF las dat als een link naar het bestand "${href}". Sinds de Nederlandse
JASP-pers van 29-11 (f5cdd4f7) stonden er zo 4 gaten op Nederlandse tweelingen, en
was elke run van publiceer_en.sh afloop 1, wat er in en/ ook stond. Sindsdien telt
een verwijzing met `${` erin niet mee (SJABLOONPLEK), en dat wordt hardop geteld.

Waarom niet de hele binnenkant van <script> overslaan: gemeten op de 84 gekeurde
bladzijden verdween dan ook een échte link -- manuscript/h0 t/m h3 -> woorden.html,
die alleen in een script staat. Geval 5 houdt precies dat vast: een dode link in
een script blijft een gat. Geval 0 bewijst dat geval 1 de val echt raakt.

Afloop: 0 alles goed · 1 minstens één fout.
"""
from __future__ import annotations

import os
import sys
import tempfile

HIER = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HIER))
import en_bouw  # noqa: E402

LIGHTBOX = """<script>var lightboxQuarto = GLightbox({"selector":".lightbox"});
lightboxQuarto.on('slide_before_load', (data) => {
  const href = data.trigger.getAttribute('href');
  const imgEl = window.document.querySelector(`a[href="${href}"] img`);
});
</script>"""

# (naam, bladzij, bestanden die bestaan, verwacht aantal gaten, verwacht aantal sjabloonplekken)
GEVALLEN = [
    ("1 lightbox met ${href}, link bestaat",
     f'<html><body><a href="_figuren/klik00/a.png" class="lightbox"><img src="_figuren/klik00/a.png"></a>\n{LIGHTBOX}\n</body></html>',
     ["en/_figuren/klik00/a.png"], 0, 1),
    ("2 <script src> naar een bestand dat er niet is",
     '<html><head><script src="libs/quarto-contrib/glightbox/weg.js"></script></head><body></body></html>',
     [], 1, 0),
    ("3 <script src> naar een bestand dat er wel is",
     '<html><head><script src="libs/quarto-contrib/glightbox/glightbox.min.js"></script></head><body></body></html>',
     ["en/libs/quarto-contrib/glightbox/glightbox.min.js"], 0, 0),
    ("4 dode link naast de lightbox",
     f'<html><body>{LIGHTBOX}\n<a href="weg.html">x</a></body></html>',
     [], 1, 1),
    ("5 dode link BINNEN een script (zoals manuscript/h0 -> woorden.html)",
     '<html><body><script>el.innerHTML = \'<a href="woorden_weg.html">woordenlijst</a>\';</script></body></html>',
     [], 1, 0),
    ("6 levende link binnen een script",
     '<html><body><script>el.innerHTML = \'<a href="woorden.html">woordenlijst</a>\';</script></body></html>',
     ["en/woorden.html"], 0, 0),
]


def main() -> int:
    fout = 0
    if "${href}" in en_bouw.REF.findall(GEVALLEN[0][1]):
        print("ok    0 geval 1 raakt de val: REF leest er \"${href}\" in")
    else:
        print("FOUT  0 geval 1 raakt de val niet: REF vindt geen \"${href}\" -- de toets bewijst niets")
        fout += 1
    for naam, bladzij, bestaat, verwacht, verwacht_sjabloon in GEVALLEN:
        with tempfile.TemporaryDirectory() as site:
            os.makedirs(os.path.join(site, "en"))
            with open(os.path.join(site, "en", "bladzij.html"), "w", encoding="utf-8") as fh:
                fh.write(bladzij)
            for rel in bestaat:
                p = os.path.join(site, rel)
                os.makedirs(os.path.dirname(p), exist_ok=True)
                open(p, "w").close()
            gaten, _n, _vb, sjabloon = en_bouw.keur_links(site, ["en/bladzij.html"])
        if len(gaten) == verwacht and sjabloon == verwacht_sjabloon:
            print(f"ok    {naam}: {len(gaten)} gat(en), {sjabloon} sjabloonplek(ken) niet meegeteld")
        else:
            print(f"FOUT  {naam}: {len(gaten)} gat(en) en {sjabloon} sjabloonplek(ken), "
                  f"verwacht {verwacht} en {verwacht_sjabloon} -- {gaten}")
            fout += 1
    print(f"\n{len(GEVALLEN) + 1 - fout} ok, {fout} fout")
    return 1 if fout else 0


if __name__ == "__main__":
    sys.exit(main())
