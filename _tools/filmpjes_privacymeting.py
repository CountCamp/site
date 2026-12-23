#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""filmpjes_privacymeting.py — wat haalt een bladzij met filmpjes op, en wat laat
hij achter in de browser, vóór iemand op afspelen drukt?

    python3 _tools/filmpjes_privacymeting.py --site _site [--bladzij videos/index.html]
                                             [--breed 1280] [--hoog 900] [--klik]

HOE. Chrome zonder scherm, MET internet (anders zie je juist niet wat er naar
buiten gaat), met een vers profiel. De bladzij staat in een iframe van --breed
bij --hoog px (het eerste scherm van een bezoeker; lazy geladen spelers verder
naar beneden komen dan niet mee, net als bij een echte bezoeker die niet scrolt).
Met --klik drukt een scriptje na het laden één keer op de eerste afspeelknop
(.cc-filmpje-start) en wacht dan nog even.
Na afloop leest het:
  - het netwerklog van Chrome (--log-net-log): elk verzoek, per host geteld;
  - de cookies in het profiel (Default/Cookies, sqlite): host en naam;
  - de localStorage in het profiel (Default/Local Storage/leveldb): per oorsprong.
De eigen server (127.0.0.1) telt niet mee: dat is de site zelf.

WAAROM (23-12-2026, spoor videopagina, opdracht goatcounter). De vraag was hoe
je het afspelen per filmpje telt, en wat dat kost aan privacy. Dat kost-deel
moet uit een meting komen, niet uit een herinnering: dit is die meting, en hij
is te herhalen zodra YouTube iets verandert.

Afloop: 0 gemeten, 3 kon niet kijken (geen Chrome, geen bladzij, of Chrome
schreef geen netwerklog: dan is er niets gemeten, en dat is geen "niets gevonden").
"""
from __future__ import annotations

import argparse
import collections
import functools
import glob
import http.server
import json
import os
import re
import socket
import sqlite3
import subprocess
import sys
import tempfile
import threading
import time
import urllib.parse

CHROME = os.environ.get("CHROME", "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome")
OMHULSEL = "__privacymeting__.html"


class Stil(http.server.SimpleHTTPRequestHandler):
    def log_message(self, *a):
        pass


def omhulsel(bladzij: str, breed: int, hoog: int, klik: bool) -> str:
    klikken = """
    setTimeout(function () {
      var k = f.contentDocument.querySelector('.cc-filmpje-start');
      document.getElementById('KLIK').textContent = k ? 'geklikt' : 'geen knop';
      if (k) k.click();
    }, 3000);""" if klik else ""
    return f"""<!doctype html><html><head><meta charset="utf-8"></head><body style="margin:0">
<iframe id="v" src="/{bladzij}" style="border:0;display:block;width:{breed}px;height:{hoog}px"></iframe>
<pre id="KLIK">niet geklikt</pre>
<script>
var f = document.getElementById('v');
f.addEventListener('load', function () {{ {klikken} }});
</script></body></html>"""


def hosts_uit_netlog(pad: str) -> collections.Counter:
    with open(pad, encoding="utf-8", errors="replace") as fh:
        tekst = fh.read()
    # Een net-log die Chrome niet netjes afsloot mist de slotaccolade; repareer dat.
    try:
        log = json.loads(tekst)
    except json.JSONDecodeError:
        tekst = tekst.rstrip().rstrip(",")
        log = json.loads(tekst + "]}")
    teller: collections.Counter = collections.Counter()
    for e in log.get("events", []):
        url = (e.get("params") or {}).get("url")
        if not url or not url.startswith(("http://", "https://", "ws://", "wss://")):
            continue
        # Elk verzoek staat in het log onder meerdere gebeurtenissen; tel alleen
        # het begin van een verzoek (URL_REQUEST_START_JOB, of een websocket).
        if e.get("type") not in (log["constants"]["logEventTypes"].get("URL_REQUEST_START_JOB"),):
            continue
        host = urllib.parse.urlsplit(url).hostname or "?"
        if host in ("127.0.0.1", "localhost"):
            continue
        teller[host] += 1
    return teller


def cookies(profiel: str) -> list[tuple[str, str]]:
    pad = os.path.join(profiel, "Default", "Cookies")
    if not os.path.isfile(pad):
        return []
    kopie = pad + ".lees"
    with open(pad, "rb") as a, open(kopie, "wb") as b:
        b.write(a.read())
    con = sqlite3.connect(kopie)
    try:
        return sorted(set(con.execute("select host_key, name from cookies").fetchall()))
    finally:
        con.close()


def localstorage(profiel: str) -> dict[str, list[str]]:
    """Oorsprong -> sleutels, ruw gelezen uit de leveldb-bestanden. Een sleutel
    heet daar '_<oorsprong>\\x00\\x01<sleutel>'. In een iframe van een andere
    site is de opslag gepartitioneerd, en dan is de oorsprong
    '<oorsprong>/^0<bovenliggende site>': zo schreef youtube-nocookie.com hier
    (gemeten 23-12-2026). De eerste versie van deze lezer gooide alles weg waar
    127.0.0.1 in stond, en zag daardoor juist die sleutels niet: 0 waar er 3 waren.
    Alleen de site zelf (oorsprong begint met http://127.0.0.1) telt niet mee."""
    uit: dict[str, set] = collections.defaultdict(set)
    for p in glob.glob(os.path.join(profiel, "Default", "Local Storage", "leveldb", "*")):
        if not p.endswith((".log", ".ldb")):
            continue
        data = open(p, "rb").read()
        for m in re.finditer(rb"_(https?://[^\x00]{3,200})\x00\x01([\x20-\x7e]{1,100})", data):
            oorsprong = m.group(1).decode("utf-8", "replace")
            if oorsprong.startswith(("http://127.0.0.1", "http://localhost")):
                continue
            uit[oorsprong.replace("/^0", "  (in een iframe op ") + (")" if "/^0" in oorsprong else "")].add(
                m.group(2).decode("utf-8", "replace"))
    return {o: sorted(k) for o, k in uit.items()}


def indexeddb(profiel: str) -> list[str]:
    """Welke oorsprongen hebben een IndexedDB? Chrome zet die (ook gepartitioneerd)
    onder Default/IndexedDB of Default/WebStorage/<n>/IndexedDB; de naam van de
    map of de leveldb-inhoud noemt de oorsprong."""
    gevonden = set()
    for p in glob.glob(os.path.join(profiel, "Default", "**", "*"), recursive=True):
        if "IndexedDB" not in p:
            continue
        naam = os.path.basename(p)
        m = re.match(r"(https?)_(.+?)_\d+\.indexeddb", naam)
        if m:
            gevonden.add(f"{m.group(1)}://{m.group(2)}")
    for p in glob.glob(os.path.join(profiel, "Default", "WebStorage", "**", "*"), recursive=True):
        if os.path.isfile(p) and p.endswith((".log", ".ldb")):
            for m in re.finditer(rb"(https?://[a-z0-9.\-]+)", open(p, "rb").read()):
                h = m.group(1).decode()
                if "127.0.0.1" not in h:
                    gevonden.add(h)
    return sorted(gevonden)


LEEG = "__privacymeting_leeg__.html"


def meet_een(basis: str, doel: str, a, w: str) -> dict:
    """Eén run van Chrome op <basis>/<doel>, met een vers profiel in <w>."""
    profiel = os.path.join(w, "profiel")
    netlog = os.path.join(w, "net.json")
    r = subprocess.run(
        [CHROME, "--headless=new", "--disable-gpu", "--no-sandbox", "--no-first-run",
         "--no-default-browser-check", f"--user-data-dir={profiel}",
         # Chrome's eigen achtergrondverkeer (updates, componenten, sync) uit;
         # wat er dan nog overblijft, meet de nulmeting (zie main).
         "--disable-background-networking", "--disable-component-update",
         "--disable-sync", "--disable-default-apps", "--no-pings",
         "--disable-domain-reliability", "--metrics-recording-only",
         "--disable-features=OptimizationHints,MediaRouter,Translate",
         f"--log-net-log={netlog}", "--net-log-capture-mode=Default",
         "--hide-scrollbars", f"--window-size={max(a.breed, 800)},{a.hoog + 100}",
         f"--virtual-time-budget={a.wacht * 1000}", "--dump-dom", f"{basis}/{doel}"],
        capture_output=True, text=True, timeout=a.wacht + 120)
    time.sleep(1)
    if not os.path.isfile(netlog) or os.path.getsize(netlog) < 100:
        return {"fout": f"Chrome schreef geen netwerklog. {(r.stderr or '')[-300:]}"}
    klik = re.search(r'<pre id="KLIK">(.*?)</pre>', r.stdout or "")
    return {"hosts": hosts_uit_netlog(netlog), "cookies": cookies(profiel),
            "localstorage": localstorage(profiel), "indexeddb": indexeddb(profiel),
            "klik": klik.group(1) if klik else None}


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--site", required=True)
    ap.add_argument("--bladzij", default="videos/index.html")
    ap.add_argument("--breed", type=int, default=1280)
    ap.add_argument("--hoog", type=int, default=900)
    ap.add_argument("--klik", action="store_true")
    ap.add_argument("--wacht", type=int, default=12, help="seconden dat de bladzij openstaat")
    ap.add_argument("--bewaar", metavar="MAP", help="laat de profielen en netwerklogs daar staan, om na te kijken")
    ap.add_argument("--json", metavar="BESTAND", help="schrijf de uitkomst ook als JSON (voor een verslag dat niets overtikt)")
    a = ap.parse_args()
    wortel = os.path.abspath(a.site)
    if not os.path.isfile(CHROME):
        print(f"KON NIET KIJKEN: geen Chrome op {CHROME}")
        return 3
    if not os.path.isfile(os.path.join(wortel, a.bladzij)):
        print(f"KON NIET KIJKEN: {a.bladzij} bestaat niet onder {wortel}")
        return 3
    srv = http.server.ThreadingHTTPServer(("127.0.0.1", 0), functools.partial(Stil, directory=wortel))
    threading.Thread(target=srv.serve_forever, daemon=True).start()
    basis = f"http://127.0.0.1:{srv.server_address[1]}"
    hulsel, leeg = os.path.join(wortel, OMHULSEL), os.path.join(wortel, LEEG)
    with open(hulsel, "w", encoding="utf-8") as fh:
        fh.write(omhulsel(a.bladzij, a.breed, a.hoog, a.klik))
    # De nulmeting: een lege bladzij, met hetzelfde venster en dezelfde
    # schakelaars. Wat Chrome dan nog zelf ophaalt (gemeten 23-12-2026:
    # accounts.google.com, clients2.google.com, www.google.com en
    # www.gstatic.com, elk één keer), komt niet van de bladzij en gaat van de
    # telling af.
    with open(leeg, "w", encoding="utf-8") as fh:
        fh.write('<!doctype html><html><head><meta charset="utf-8"></head><body><p>leeg</p></body></html>')
    try:
        with tempfile.TemporaryDirectory(prefix="privacymeting_") as w:
            if a.bewaar:
                w = os.path.abspath(a.bewaar)
            os.makedirs(os.path.join(w, "bladzij"), exist_ok=True)
            os.makedirs(os.path.join(w, "nul"), exist_ok=True)
            m = meet_een(basis, OMHULSEL, a, os.path.join(w, "bladzij"))
            n = meet_een(basis, LEEG, a, os.path.join(w, "nul"))
    finally:
        for p in (hulsel, leeg):
            if os.path.exists(p):
                os.remove(p)
        srv.shutdown()
    for x in (m, n):
        if "fout" in x:
            print("KON NIET KIJKEN: " + x["fout"])
            return 3

    netto = collections.Counter()
    for h, c in m["hosts"].items():
        if c - n["hosts"].get(h, 0) > 0:
            netto[h] = c - n["hosts"].get(h, 0)
    manifest = (f"gemeten={time.strftime('%Y-%m-%d %H:%M %z')} machine={socket.gethostname()} "
                f"bladzij={a.bladzij} site={wortel} venster={a.breed}x{a.hoog} "
                f"klik={'ja: ' + str(m['klik']) if a.klik else 'nee'} wacht={a.wacht}s "
                f"nulmeting={sum(n['hosts'].values())} verzoek(en)")
    print(f"# MANIFEST {manifest}")
    print(f"verzoeken naar buiten door de bladzij: {sum(netto.values())}, naar {len(netto)} host(s) "
          f"(gemeten {sum(m['hosts'].values())}, min {sum(n['hosts'].values())} van Chrome zelf)")
    for h, c in sorted(netto.items(), key=lambda x: (-x[1], x[0])):
        print(f"  {c:4d}  {h}")
    print(f"cookies in de browser: {len(m['cookies'])}")
    for h, c in m["cookies"]:
        print(f"        {h}  {c}")
    ls = m["localstorage"]
    print(f"localStorage: {sum(len(k) for k in ls.values())} sleutel(s), van {len(ls)} oorsprong(en) "
          f"(ruw gelezen; een sleutel kan een teken te veel dragen)")
    for o, k in sorted(ls.items()):
        print(f"        {o}: {', '.join(k)}")
    idb = m["indexeddb"]
    print(f"IndexedDB: {len(idb)} oorsprong(en)" + (": " + ", ".join(idb) if idb else ""))
    if a.json:
        with open(a.json, "w", encoding="utf-8") as fh:
            json.dump({"manifest": manifest, "hosts": dict(netto), "hosts_gemeten": dict(m["hosts"]),
                       "nulmeting": dict(n["hosts"]), "cookies": m["cookies"], "localstorage": ls,
                       "indexeddb": idb, "klik": m["klik"]}, fh, ensure_ascii=False, indent=1)
    return 0


if __name__ == "__main__":
    sys.exit(main())
