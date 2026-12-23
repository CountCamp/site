#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""filmteller_browser_test.py — klikt in een echte browser op elke afspeelkaart van
videos/ en kijkt wat er geteld wordt, en waar naartoe.

    python3 _tools/tests/filmteller_browser_test.py [--site _site]
    Of hij bijt: bash _tools/tests/filmteller_browser_mutatieproef.sh

Vooraf nodig: een gebouwde videos/index.html (met de afspeelkaarten van
_tools/filmpje.lua en het script _tools/filmpje.js) en Google Chrome. Zonder een
van beide: afloop 3, niet gemeten.

HOE. Zoals filmkaarten_browser_test.py: een eigen http-servertje, Chrome zonder
scherm en zonder internet (er wordt dus niets echt afgespeeld en niets echt
geteld), de bladzij in een iframe. Drie rondes:
  PROEF   op 127.0.0.1, dus geen echte site. filmpje.js zet daar zijn stub neer.
          Vóór een klik: geen speler, en nog geen telling. Daarna per kaart één
          klik: precies één telling erbij, met path video/<anker van de sectie>/
          play, de titel van het filmpje en event: true; op de plek van de kaart
          de speler (youtube-nocookie.com/embed/<ID>?autoplay=1, met title en
          referrerpolicy); en het bordje van de telproef noemt het pad.
  ECHT    dezelfde bladzij onder de naam countcamp.org (Chrome stuurt die naam
          naar het eigen servertje). Daar mag er GEEN stub staan en geen bordje:
          de telling hoort naar de echte teller te gaan. De toets zet zelf een
          nep-window.goatcounter neer (zoals count.js dat zou doen), klikt op de
          eerste kaart, en eist dat die precies één telling kreeg, met hetzelfde
          path, titel en event: true.
  PRDRUK  dezelfde bladzij als countcamp.org/pr-preview/pr-9/videos/: zo staat
          een proefdruk op internet. Daar hoort weer de stub (een proefdruk
          telt nooit mee), met dezelfde eisen als in de ronde PROEF.

Spoor videopagina, opdracht goatcounter, 23-12-2026. Afloop: 0 groen, 1 gezakt,
3 kon niet kijken.
"""
from __future__ import annotations

import argparse
import functools
import html
import http.server
import json
import os
import re
import subprocess
import sys
import tempfile
import threading

CHROME = os.environ.get("CHROME", "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome")
REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OMHULSEL = "__filmteller_meet__.html"
ANKERS = ["sd-gezellig", "gemiddelde-nerd", "sd-nerd"]


class Stil(http.server.SimpleHTTPRequestHandler):
    def log_message(self, *a):
        pass


# Het scriptje in het omhulsel. In de ronde ECHT zet het eerst een nep-teller neer.
JS = r"""
var f = document.getElementById('v'), uit = {ronde: RONDE};
f.addEventListener('load', function () {
  setTimeout(function () {
    var w = f.contentWindow, d = f.contentDocument;
    var kaarten = Array.prototype.slice.call(d.querySelectorAll('.cc-films a.cc-filmpje-start'));
    uit.host = w.location.hostname;
    uit.voor = {kaarten: kaarten.length, spelers: d.querySelectorAll('.cc-films iframe').length,
                stub: !!w.ccFilmTelproef, tellingen: w.ccFilmTelproef ? w.ccFilmTelproef.length : null,
                goatcounter: typeof w.goatcounter, bordje: !!d.querySelector('.cc-telproef')};
    var nep = [];
    if (RONDE === 'echt') { w.goatcounter = {count: function (o) { nep.push(o); }}; }
    uit.kliks = [];
    var alle = RONDE === 'echt' ? kaarten.slice(0, 1) : kaarten;
    alle.forEach(function (k) {
      var vak = k.parentNode, sectie = vak.closest('section[id]');
      var voor = RONDE === 'echt' ? nep.length : (w.ccFilmTelproef ? w.ccFilmTelproef.length : 0);
      k.click();
      var lijst = RONDE === 'echt' ? nep : (w.ccFilmTelproef || []);
      var fr = vak.querySelector(':scope > iframe');
      var b = d.querySelector('.cc-telproef');
      uit.kliks.push({sectie: sectie ? sectie.id : null, id: vak.getAttribute('data-filmpje'),
                      titel: vak.getAttribute('data-titel'),
                      erbij: lijst.length - voor, laatste: lijst.length ? lijst[lijst.length - 1] : null,
                      kaart_weg: !vak.querySelector('a.cc-filmpje-start'),
                      speler: fr ? {src: fr.getAttribute('src'), title: fr.getAttribute('title'),
                                    rp: fr.getAttribute('referrerpolicy'), allow: fr.getAttribute('allow')} : null,
                      bordje: b ? b.textContent : null});
    });
    uit.na = {stub: !!w.ccFilmTelproef, bordje: !!d.querySelector('.cc-telproef')};
    var p = document.createElement('pre'); p.id = 'MEET'; p.textContent = JSON.stringify(uit);
    document.body.appendChild(p);
  }, 800);
});
"""


PRDRUK = "pr-preview/pr-9"   # een proefdruk-adres zoals op countcamp.org


def omhulsel(ronde: str) -> str:
    bladzij = f"/{PRDRUK}/videos/index.html" if ronde == "prdruk" else "/videos/index.html"
    return (f'<!doctype html><html><head><meta charset="utf-8"></head><body style="margin:0">'
            f'<iframe id="v" src="{bladzij}" style="border:0;display:block;width:1280px;height:900px">'
            f'</iframe><script>{JS.replace("RONDE", json.dumps(ronde))}</script></body></html>')


def meet(poort: int, wortel: str, ronde: str) -> dict | None:
    with open(os.path.join(wortel, OMHULSEL), "w", encoding="utf-8") as fh:
        fh.write(omhulsel(ronde))
    if ronde in ("echt", "prdruk"):
        regels = f"MAP countcamp.org 127.0.0.1:{poort}, MAP * ~NOTFOUND , EXCLUDE 127.0.0.1"
        url = f"http://countcamp.org/{OMHULSEL}"
    else:
        regels = "MAP * ~NOTFOUND , EXCLUDE 127.0.0.1"
        url = f"http://127.0.0.1:{poort}/{OMHULSEL}"
    with tempfile.TemporaryDirectory(prefix="filmteller_") as profiel:
        r = subprocess.run(
            [CHROME, "--headless=new", "--disable-gpu", "--no-sandbox", "--no-first-run",
             f"--user-data-dir={profiel}", f"--host-resolver-rules={regels}",
             # In de ronde ECHT maakt Chrome van http://countcamp.org vanzelf https
             # (HTTPS-Upgrades), en het servertje spreekt geen TLS: dan
             # ERR_BLOCKED_BY_CLIENT (gemeten 23-12-2026). Die upgrade dus uit, en
             # voor de zekerheid ook de controle op een openbare naam die naar
             # 127.0.0.1 wijst (Local Network Access).
             "--disable-features=HttpsUpgrades,HttpsFirstModeV2,HttpsFirstBalancedMode,"
             "LocalNetworkAccessChecks",
             "--hide-scrollbars", "--virtual-time-budget=5000", "--window-size=1280,900",
             "--dump-dom", url],
            capture_output=True, text=True, timeout=120)
    m = re.search(r'<pre id="MEET">(.*?)</pre>', r.stdout, re.S)
    if not m:
        print(f"  GEEN MAAT in ronde {ronde}: {(r.stderr or '')[-300:]}")
        return None
    return json.loads(html.unescape(m.group(1)))


def toets_proef(d: dict, host: str = "127.0.0.1") -> list[str]:
    fout = []
    v = d["voor"]
    if d["host"] != host:
        return [f"de proef draaide op {d['host']!r}, niet op {host}: niets gemeten"]
    if v["kaarten"] != len(ANKERS):
        fout.append(f"{v['kaarten']} afspeelkaarten in de omhulling, niet {len(ANKERS)}")
    if v["spelers"]:
        fout.append(f"vóór een klik staan er al {v['spelers']} spelers op de bladzij")
    if not v["stub"]:
        fout.append("op een proefdruk staat geen stub (window.ccFilmTelproef ontbreekt)")
    elif v["tellingen"]:
        fout.append(f"vóór een klik zijn er al {v['tellingen']} tellingen")
    if [k["sectie"] for k in d["kliks"]] != ANKERS:
        fout.append(f"geklikt in de secties {[k['sectie'] for k in d['kliks']]}, niet {ANKERS}")
    for k in d["kliks"]:
        pad = f"video/{k['sectie']}/play"
        wie = f"#{k['sectie']}"
        if k["erbij"] != 1:
            fout.append(f"{wie}: {k['erbij']} tellingen bij één klik")
        l = k["laatste"] or {}
        if l.get("path") != pad:
            fout.append(f"{wie}: geteld als {l.get('path')!r}, niet {pad!r}")
        if l.get("title") != k["titel"]:
            fout.append(f"{wie}: de titel van de telling is {l.get('title')!r}")
        if l.get("event") is not True:
            fout.append(f"{wie}: de telling is geen event (event: {l.get('event')!r})")
        s = k["speler"]
        if not k["kaart_weg"] or not s:
            fout.append(f"{wie}: na de klik staat er geen speler op de plek van de kaart")
            continue
        if s["src"] != f"https://www.youtube-nocookie.com/embed/{k['id']}?autoplay=1":
            fout.append(f"{wie}: de speler laadt {s['src']!r}")
        if s["title"] != k["titel"]:
            fout.append(f"{wie}: de speler heeft title {s['title']!r}")
        if s["rp"] != "strict-origin-when-cross-origin":
            fout.append(f"{wie}: de speler heeft referrerpolicy {s['rp']!r} (zonder: YouTube-fout 153)")
        if "autoplay" not in (s["allow"] or ""):
            fout.append(f"{wie}: de speler mag niet vanzelf starten (allow: {s['allow']!r})")
        if not k["bordje"] or pad not in k["bordje"]:
            fout.append(f"{wie}: het bordje van de telproef zegt {k['bordje']!r}")
    return fout


def toets_echt(d: dict) -> list[str]:
    fout = []
    v = d["voor"]
    if d["host"] != "countcamp.org":
        return [f"de ronde ECHT draaide op {d['host']!r}, niet op countcamp.org: niets gemeten"]
    if v["stub"] or v["goatcounter"] != "undefined":
        fout.append(f"op countcamp.org staat een stub of een eigen window.goatcounter "
                    f"(ccFilmTelproef: {v['stub']}, goatcounter: {v['goatcounter']}); "
                    f"dat hoort alleen count.js te doen")
    if v["bordje"] or d["na"]["bordje"]:
        fout.append("op countcamp.org staat het bordje van de telproef")
    if len(d["kliks"]) != 1:
        return fout + [f"{len(d['kliks'])} kliks in de ronde ECHT, niet 1"]
    k = d["kliks"][0]
    l = k["laatste"] or {}
    if k["erbij"] != 1 or l.get("path") != f"video/{k['sectie']}/play" or l.get("event") is not True \
            or l.get("title") != k["titel"]:
        fout.append(f"op countcamp.org kreeg window.goatcounter.count {k['erbij']} telling(en), "
                    f"laatste {l!r}")
    return fout


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--site", default=os.path.join(REPO, "_site"))
    a = ap.parse_args()
    wortel = os.path.abspath(a.site)
    if not os.path.isfile(CHROME):
        print(f"KON NIET KIJKEN: Chrome staat niet op {CHROME}")
        return 3
    if not os.path.isfile(os.path.join(wortel, "videos", "index.html")):
        print(f"KON NIET KIJKEN: {wortel}/videos/index.html is niet gebouwd")
        return 3
    srv = http.server.ThreadingHTTPServer(("127.0.0.1", 0), functools.partial(Stil, directory=wortel))
    threading.Thread(target=srv.serve_forever, daemon=True).start()
    # Voor de ronde PRDRUK een eigen wortel: daarin wijst pr-preview/pr-9 naar de site.
    pr = tempfile.TemporaryDirectory(prefix="filmteller_pr_")
    os.makedirs(os.path.join(pr.name, os.path.dirname(PRDRUK)))
    os.symlink(wortel, os.path.join(pr.name, PRDRUK))
    srv2 = http.server.ThreadingHTTPServer(("127.0.0.1", 0), functools.partial(Stil, directory=pr.name))
    threading.Thread(target=srv2.serve_forever, daemon=True).start()
    try:
        proef = meet(srv.server_address[1], wortel, "proef")
        echt = meet(srv.server_address[1], wortel, "echt")
        prdruk = meet(srv2.server_address[1], pr.name, "prdruk")
    finally:
        p = os.path.join(wortel, OMHULSEL)
        if os.path.exists(p):
            os.remove(p)
        srv.shutdown()
        srv2.shutdown()
        pr.cleanup()
    if proef is None or echt is None or prdruk is None:
        print("KON NIET KIJKEN: minstens één ronde gaf geen maat")
        return 3
    gezakt = 0
    for naam, d, f in (("proef (127.0.0.1)", proef, toets_proef), ("echt (countcamp.org)", echt, toets_echt),
                       (f"proefdruk (countcamp.org/{PRDRUK}/)", prdruk,
                        lambda x: toets_proef(x, "countcamp.org"))):
        fout = f(d)
        if fout:
            gezakt += 1
            print(f"  ZAKT  {naam}: " + "; ".join(fout))
        else:
            paden = ", ".join((k["laatste"] or {}).get("path", "?") for k in d["kliks"])
            print(f"  ok    {naam}: {len(d['kliks'])} klik(s), geteld als {paden}")
    print(f"\n3 rondes, {gezakt} gezakt")
    return 1 if gezakt else 0


if __name__ == "__main__":
    sys.exit(main())
