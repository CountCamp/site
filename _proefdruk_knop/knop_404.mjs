// knop_404.mjs — de knop op de foutbladzij (404.html) zoals de browser hem tekent,
// vóór en na de tweede ronde van spoor site_knop (3-12-2026). Wordt aangeroepen door
// meet_404.py; los draaien kan ook:
//
//   node _proefdruk_knop/knop_404.mjs <site-wortel> <styles.css> <uitmap> <stand>
//
// Zelfde werkwijze als knop.mjs hiernaast (eigen servertje op 127.0.0.1, Chrome
// zonder scherm en zonder internet, bestuurd via het DevTools-protocol), met twee
// verschillen:
//   - de stand zit niet alleen in styles.css maar ook in de bladzij zelf (de knop
//     wisselt van klasse), dus "voor" en "na" zijn twee runs op twee bouwsels; elke
//     vraag naar /styles.css krijgt <styles.css>;
//   - naast de 404 meet hij ook de knop op steun.html, de knop waarvan de 404 de
//     vorm overneemt, zodat meet_404.py per toestand kan zeggen of ze gelijk zijn.
// Uit: <uitmap>/metingen_404_<stand>.json, en afdrukken 404_<breed>_<stand>.png
// (de hele bladzij, voettekst incluis), 404_<breed>_<stand>_aanwijzen.png en
// 404_1300_<stand>_focus.png.

import { spawn } from "node:child_process";
import { createServer } from "node:http";
import { mkdtempSync, readFileSync, writeFileSync, existsSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { join, extname, normalize } from "node:path";

const [wortel, css, uit, stand] = process.argv.slice(2);
if (!wortel || !css || !uit || !["voor", "na"].includes(stand)) {
  console.error("gebruik: node knop_404.mjs <site-wortel> <styles.css> <uitmap> voor|na");
  process.exit(2);
}
const CHROME = process.env.CHROME || "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome";
// per bladzij: welke link de knop is. Op de 404 de enige link in de held; zo vindt
// dezelfde zoekregel hem vóór (a.btn) en na (a.cc-knop).
const BLADZIJDEN = [["404.html", ".cc-hero a"], ["steun.html", "a.cc-steun-knop"]];
const BREEDTES = [390, 1300];
const SOORT = { ".html": "text/html; charset=utf-8", ".css": "text/css", ".js": "text/javascript",
  ".svg": "image/svg+xml", ".png": "image/png", ".jpg": "image/jpeg", ".json": "application/json",
  ".woff": "font/woff", ".woff2": "font/woff2", ".ico": "image/x-icon" };

const server = createServer((req, res) => {
  let pad = decodeURIComponent(new URL(req.url, "http://x").pathname);
  if (pad.endsWith("/")) pad += "index.html";
  const bestand = pad === "/styles.css" ? css : join(wortel, normalize(pad));
  if (!existsSync(bestand)) { res.writeHead(404); res.end(); return; }
  res.writeHead(200, { "content-type": SOORT[extname(bestand)] || "application/octet-stream",
    "cache-control": "no-store" });
  res.end(readFileSync(bestand));
});
await new Promise((r) => server.listen(0, "127.0.0.1", r));
const basis = `http://127.0.0.1:${server.address().port}`;

const profiel = mkdtempSync(join(tmpdir(), "knop404_"));
const chrome = spawn(CHROME, ["--headless=new", "--disable-gpu", "--no-sandbox", "--no-first-run",
  `--user-data-dir=${profiel}`, "--lang=nl-NL", "--accept-lang=nl-NL,nl",
  "--host-resolver-rules=MAP * ~NOTFOUND , EXCLUDE 127.0.0.1", "--hide-scrollbars",
  "--remote-debugging-port=0", "about:blank"], { stdio: "ignore" });

const slaap = (ms) => new Promise((r) => setTimeout(r, ms));
const poortbestand = join(profiel, "DevToolsActivePort");
for (let i = 0; i < 100 && !existsSync(poortbestand); i++) await slaap(100);
if (!existsSync(poortbestand)) { console.error("KON NIET KIJKEN: Chrome gaf geen DevTools-poort"); process.exit(3); }
const [poort, pad] = readFileSync(poortbestand, "utf8").trim().split("\n");

const ws = new WebSocket(`ws://127.0.0.1:${poort}${pad}`);
await new Promise((r, f) => { ws.onopen = r; ws.onerror = f; });
let volgnr = 0;
const wacht = new Map();
const gebeurtenissen = [];
ws.onmessage = (e) => {
  const m = JSON.parse(e.data);
  if (m.id && wacht.has(m.id)) { const { r, f } = wacht.get(m.id); wacht.delete(m.id); m.error ? f(new Error(JSON.stringify(m.error))) : r(m.result); }
  else if (m.method) gebeurtenissen.push(m);
};
const stuur = (method, params = {}, sessionId) => new Promise((r, f) => {
  const id = ++volgnr; wacht.set(id, { r, f });
  ws.send(JSON.stringify({ id, method, params, ...(sessionId ? { sessionId } : {}) }));
});

const { targetId } = await stuur("Target.createTarget", { url: "about:blank" });
const { sessionId: s } = await stuur("Target.attachToTarget", { targetId, flatten: true });
const z = (m, p) => stuur(m, p, s);
await z("Page.enable"); await z("DOM.enable"); await z("CSS.enable"); await z("Network.enable");
await z("Network.setCacheDisabled", { cacheDisabled: true });

const evalueer = async (expr) => (await z("Runtime.evaluate", { expression: expr, returnByValue: true, awaitPromise: true })).result.value;

// dezelfde velden als LEES in knop.mjs, zodat meet_knop.toestand() ze kan lezen,
// plus de klasse van de knop en de voettekst rechts
const lees = (sel) => `(() => {
  const k = document.querySelector(${JSON.stringify(sel)});
  if (!k) return null;
  const cs = getComputedStyle(k), b = k.getBoundingClientRect();
  let el = k.parentElement, achter = "rgb(255, 255, 255)", van = "(niets: wit van het venster)";
  while (el) { const c = getComputedStyle(el).backgroundColor;
    if (c && c !== "rgba(0, 0, 0, 0)" && c !== "transparent") { achter = c; van = el.tagName.toLowerCase() + (el.className ? "." + String(el.className).split(" ").join(".") : ""); break; }
    el = el.parentElement; }
  const voet = document.querySelector(".nav-footer-right");
  return { onder_muis: k.matches(":hover"), klasse: k.className, href: k.getAttribute("href"),
    tekst: k.textContent.trim(), kleur: cs.color, vulling: cs.backgroundColor,
    rand: cs.borderTopColor, randdikte: cs.borderTopWidth, ring: cs.outlineColor,
    ringdikte: cs.outlineWidth, ringstijl: cs.outlineStyle, ringafstand: cs.outlineOffset,
    binnenruimte: cs.padding, letter: cs.fontSize, gewicht: cs.fontWeight, onderstreping: cs.textDecorationLine,
    hoek: cs.borderTopLeftRadius,
    breed: b.width, hoog: b.height, x: b.x, y: b.y + window.scrollY,
    achter, achter_van: van, scherm_breed: document.documentElement.clientWidth,
    voet: voet ? voet.textContent.trim() : null };
})()`;

async function laad(url, breed) {
  await z("Emulation.setDeviceMetricsOverride", { width: breed, height: 900, deviceScaleFactor: 2, mobile: breed < 600 });
  gebeurtenissen.length = 0;
  await z("Page.navigate", { url });
  for (let i = 0; i < 100 && !gebeurtenissen.some((g) => g.method === "Page.loadEventFired"); i++) await slaap(100);
  await slaap(700);
  // venster zo hoog als de bladzij, zoals in knop.mjs: niets scrollt, de menubalk blijft boven
  const hoog = await evalueer("document.documentElement.scrollHeight");
  await z("Emulation.setDeviceMetricsOverride", { width: breed, height: hoog, deviceScaleFactor: 2, mobile: breed < 600 });
  await evalueer("window.scrollTo(0, 0)");
  await slaap(500);
  return hoog;
}

async function afdruk(naam, clip) {
  const { data } = await z("Page.captureScreenshot", { format: "png", captureBeyondViewport: false,
    clip: { ...clip, scale: 1 } });
  writeFileSync(join(uit, naam), Buffer.from(data, "base64"));
  return naam;
}
// de strook rond de knop: de zin erboven en wat ruimte eronder
const strook = (k) => ({ x: 0, y: Math.max(0, k.y - 200), width: k.scherm_breed, height: k.hoog + 300 });

const metingen = [];
try {
  for (const [bladzij, sel] of BLADZIJDEN) {
    for (const breed of BREEDTES) {
      const hoog = await laad(`${basis}/${bladzij}`, breed);
      const stam = `${bladzij.replace(/\.html$/, "")}_${breed}_${stand}`;
      await z("Input.dispatchMouseEvent", { type: "mouseMoved", x: 1, y: 1 });
      await slaap(200);
      const rust = await evalueer(lees(sel));
      if (!rust) { metingen.push({ bladzij, breed, stand, fout: `geen ${sel} op de bladzij` }); continue; }
      const rij = { bladzij, breed, stand, rust, afdrukken: [] };
      // op de 404 de hele bladzij: zo staat de voettekst er ook op
      if (bladzij === "404.html") rij.afdrukken.push(await afdruk(`${stam}.png`, { x: 0, y: 0, width: rust.scherm_breed, height: hoog }));
      const midden = await evalueer(`(() => { const b = document.querySelector(${JSON.stringify(sel)}).getBoundingClientRect(); return {x: b.x + b.width / 2, y: b.y + b.height / 2}; })()`);
      await z("Input.dispatchMouseEvent", { type: "mouseMoved", x: midden.x, y: midden.y });
      await slaap(300);
      rij.aanwijzen = await evalueer(lees(sel));
      if (!rij.aanwijzen.onder_muis) console.log(`  ${stam}: LET OP, de muis raakte de knop niet (muis naar ${JSON.stringify(midden)})`);
      else if (bladzij === "404.html") rij.afdrukken.push(await afdruk(`${stam}_aanwijzen.png`, strook(rij.aanwijzen)));
      await z("Input.dispatchMouseEvent", { type: "mouseMoved", x: 1, y: 1 });
      const { root } = await z("DOM.getDocument", { depth: 0 });
      const { nodeId } = await z("DOM.querySelector", { nodeId: root.nodeId, selector: sel });
      await z("CSS.forcePseudoState", { nodeId, forcedPseudoClasses: ["focus", "focus-visible"] });
      await slaap(300);
      rij.focus = await evalueer(lees(sel));
      if (bladzij === "404.html" && breed === 1300) rij.afdrukken.push(await afdruk(`${stam}_focus.png`, strook(rij.focus)));
      await z("CSS.forcePseudoState", { nodeId, forcedPseudoClasses: [] });
      metingen.push(rij);
      console.log(`  ${stam}: ${rij.afdrukken.length} afdruk(ken)`);
    }
  }
} finally {
  writeFileSync(join(uit, `metingen_404_${stand}.json`), JSON.stringify({ basis: wortel, css, stand, metingen }, null, 1));
  ws.close(); server.close();
  await new Promise((r) => { chrome.once("exit", r); chrome.kill(); });
  try { rmSync(profiel, { recursive: true, force: true }); }
  catch (e) { console.log(`  (tijdelijk Chrome-profiel bleef staan: ${profiel}, ${e.code})`); }
}
