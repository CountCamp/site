// knop.mjs — de steunknop zoals de browser hem tekent, vóór en na spoor site_knop
// (3-12-2026). Wordt aangeroepen door meet_knop.py; los draaien kan ook:
//
//   node _proefdruk_knop/knop.mjs <site-wortel> <oude-styles.css> <uitmap>
//
// Wat het doet: een eigen servertje op 127.0.0.1 biedt de gebouwde site aan
// (<site-wortel>, normaal _site/). In de stand "voor" krijgt elke vraag naar
// /styles.css het oude bestand, in de stand "na" het gebouwde. Verder is de
// bladzij dezelfde: het spoor veranderde alleen styles.css (meet_knop.py toetst
// dat _site/styles.css gelijk is aan styles.css).
// Chrome draait zonder scherm en zonder internet, zoals in _tools/kiek.py, maar
// bestuurd via het DevTools-protocol. Daardoor kan dit wat kiek.py niet kan:
//   - een echte telefoonbreedte (Emulation, 390 px), zonder iframe;
//   - de muis echt boven de knop zetten (Input.dispatchMouseEvent), dus :hover
//     zoals een bezoeker het krijgt, en de knop toetsenbordfocus geven
//     (CSS.forcePseudoState focus + focus-visible);
//   - per toestand uitlezen wat de cascade oplevert (getComputedStyle), niet
//     wat het stijlblad belooft.
// Uit: <uitmap>/metingen.json en per bladzij/breedte/stand een afdruk van de
// strook rond de knop (<bladzij>_<breed>_<stand>[_aanwijzen|_focus].png).

import { spawn } from "node:child_process";
import { createServer } from "node:http";
import { mkdtempSync, readFileSync, writeFileSync, existsSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { join, extname, normalize } from "node:path";

const [wortel, oudeCss, uit] = process.argv.slice(2);
if (!wortel || !oudeCss || !uit) {
  console.error("gebruik: node knop.mjs <site-wortel> <oude-styles.css> <uitmap>");
  process.exit(2);
}
const CHROME = process.env.CHROME || "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome";
// manuscript/h4.html is de maatstaf: de knop onder een hoofdstuk, waarvan de stijl
// in de bladzij zelf staat (uit het lab). Die laadt styles.css niet, dus voor en
// na moeten daar gelijk zijn -- en na moet de site dezelfde kleuren geven.
const BLADZIJDEN = ["steun.html", "en/support.html", "manuscript/index.html", "en/book/index.html", "manuscript/h4.html"];
const MAATSTAF = "manuscript/h4.html";
const BREEDTES = [390, 1300];
const STANDEN = ["voor", "na"];
const SOORT = { ".html": "text/html; charset=utf-8", ".css": "text/css", ".js": "text/javascript",
  ".svg": "image/svg+xml", ".png": "image/png", ".jpg": "image/jpeg", ".json": "application/json",
  ".woff": "font/woff", ".woff2": "font/woff2", ".ico": "image/x-icon" };

let stand = "na";
const server = createServer((req, res) => {
  let pad = decodeURIComponent(new URL(req.url, "http://x").pathname);
  if (pad.endsWith("/")) pad += "index.html";
  const bestand = pad === "/styles.css" && stand === "voor" ? oudeCss : join(wortel, normalize(pad));
  if (!existsSync(bestand)) { res.writeHead(404); res.end(); return; }
  res.writeHead(200, { "content-type": SOORT[extname(bestand)] || "application/octet-stream",
    "cache-control": "no-store" });
  res.end(readFileSync(bestand));
});
await new Promise((r) => server.listen(0, "127.0.0.1", r));
const basis = `http://127.0.0.1:${server.address().port}`;

const profiel = mkdtempSync(join(tmpdir(), "knop_"));
const chrome = spawn(CHROME, ["--headless=new", "--disable-gpu", "--no-sandbox", "--no-first-run",
  `--user-data-dir=${profiel}`, "--lang=nl-NL", "--accept-lang=nl-NL,nl",
  "--host-resolver-rules=MAP * ~NOTFOUND , EXCLUDE 127.0.0.1", "--hide-scrollbars",
  "--remote-debugging-port=0", "about:blank"], { stdio: "ignore" });

const slaap = (ms) => new Promise((r) => setTimeout(r, ms));
let poortbestand = join(profiel, "DevToolsActivePort");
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

// wat de cascade de knop geeft, plus de achtergrond waar hij op staat
const LEES = `(() => {
  const k = document.querySelector("a.cc-steun-knop");
  if (!k) return null;
  const cs = getComputedStyle(k), b = k.getBoundingClientRect();
  let el = k.parentElement, achter = "rgb(255, 255, 255)", van = "(niets: wit van het venster)";
  while (el) { const c = getComputedStyle(el).backgroundColor;
    if (c && c !== "rgba(0, 0, 0, 0)" && c !== "transparent") { achter = c; van = el.tagName.toLowerCase() + (el.className ? "." + String(el.className).split(" ").join(".") : ""); break; }
    el = el.parentElement; }
  const noot = k.parentElement.querySelector(".cc-steun-noot");
  const nb = noot ? noot.getBoundingClientRect() : null;
  const mx = b.x + b.width / 2, my = b.y + b.height / 2, daar = document.elementFromPoint(mx, my);
  return { onder_muis: k.matches(":hover"),
    op_het_midden: daar ? daar.tagName.toLowerCase() + (daar.className ? "." + String(daar.className).split(" ").join(".") : "") : null,
    midden: { x: mx, y: my, venster_hoog: window.innerHeight, venster_breed: window.innerWidth },
    tekst: k.textContent.trim(), kleur: cs.color, vulling: cs.backgroundColor,
    rand: cs.borderTopColor, randdikte: cs.borderTopWidth, ring: cs.outlineColor,
    ringdikte: cs.outlineWidth, ringstijl: cs.outlineStyle, ringafstand: cs.outlineOffset,
    binnenruimte: cs.padding, letter: cs.fontSize, onderstreping: cs.textDecorationLine,
    breed: b.width, hoog: b.height, x: b.x, y: b.y + window.scrollY,
    achter, achter_van: van, scherm_breed: document.documentElement.clientWidth,
    noot: nb ? { tekst: noot.textContent.trim(), x: nb.x, y: nb.y + window.scrollY, breed: nb.width } : null };
})()`;

async function laad(url, breed) {
  await z("Emulation.setDeviceMetricsOverride", { width: breed, height: 900, deviceScaleFactor: 2, mobile: breed < 600 });
  gebeurtenissen.length = 0;
  await z("Page.navigate", { url });
  for (let i = 0; i < 100 && !gebeurtenissen.some((g) => g.method === "Page.loadEventFired"); i++) await slaap(100);
  await slaap(700);
  // Het venster zo hoog als de hele bladzij: dan hoeft er niets te scrollen en
  // blijft de vaste menubalk bovenaan. Met een venster van 900 px en
  // captureBeyondViewport tekende hij zich op 390 px midden in de strook, onder
  // de knop (gemeten 3-12, steun.html), en verschoof de bladzij na de afdruk.
  const hoog = await evalueer("document.documentElement.scrollHeight");
  await z("Emulation.setDeviceMetricsOverride", { width: breed, height: hoog, deviceScaleFactor: 2, mobile: breed < 600 });
  await evalueer("window.scrollTo(0, 0)");
  await slaap(500);
}

async function afdruk(naam, k) {
  // de strook rond de knop: 260 px erboven (de zin waar hij bij hoort), 140 eronder
  const y = Math.max(0, k.y - 260);
  const { data } = await z("Page.captureScreenshot", { format: "png", captureBeyondViewport: false,
    clip: { x: 0, y, width: k.scherm_breed, height: k.hoog + 400, scale: 1 } });
  writeFileSync(join(uit, naam), Buffer.from(data, "base64"));
  return naam;
}

const metingen = [];
try {
  for (const st of STANDEN) {
    stand = st;
    for (const bladzij of BLADZIJDEN) {
      for (const breed of BREEDTES) {
        await laad(`${basis}/${bladzij}?stand=${st}`, breed);
        const stam = `${bladzij.replace(/\//g, "_").replace(/\.html$/, "")}_${breed}_${st}`;
        // muis ver weg: de rusttoestand
        await z("Input.dispatchMouseEvent", { type: "mouseMoved", x: 1, y: 1 });
        await slaap(200);
        const rust = await evalueer(LEES);
        if (!rust) { metingen.push({ bladzij, breed, stand: st, fout: "geen a.cc-steun-knop op de bladzij" }); continue; }
        const rij = { bladzij, breed, stand: st, rust, afdrukken: [] };
        if (bladzij !== MAATSTAF || st === "na") rij.afdrukken.push(await afdruk(`${stam}.png`, rust));
        // de muis echt boven de knop (of hij er ook echt zat, toetst onder_muis:
        // met een venster van 900 px lag het midden op steun.html bij 390 px na de
        // afdruk op y = -148, boven het venster, en gaf "aanwijzen" de rusttoestand)
        const midden = await evalueer(`(() => { const b = document.querySelector("a.cc-steun-knop").getBoundingClientRect(); return {x: b.x + b.width / 2, y: b.y + b.height / 2}; })()`);
        await z("Input.dispatchMouseEvent", { type: "mouseMoved", x: midden.x, y: midden.y });
        await slaap(300);
        rij.aanwijzen = await evalueer(LEES);
        rij.muis_naar = midden;
        // alleen een afdruk "aanwijzen" als de knop ook echt onder de muis zat
        if (!rij.aanwijzen.onder_muis) console.log(`  ${stam}: LET OP, de muis raakte de knop niet (op het midden ligt ${rij.aanwijzen.op_het_midden}, muis naar ${JSON.stringify(midden)}, venster ${JSON.stringify(rij.aanwijzen.midden)})`);
        else if (bladzij === "steun.html") rij.afdrukken.push(await afdruk(`${stam}_aanwijzen.png`, rij.aanwijzen));
        await z("Input.dispatchMouseEvent", { type: "mouseMoved", x: 1, y: 1 });
        // toetsenbordfocus
        const { root } = await z("DOM.getDocument", { depth: 0 });
        const { nodeId } = await z("DOM.querySelector", { nodeId: root.nodeId, selector: "a.cc-steun-knop" });
        await z("CSS.forcePseudoState", { nodeId, forcedPseudoClasses: ["focus", "focus-visible"] });
        await slaap(300);
        rij.focus = await evalueer(LEES);
        if (bladzij === "steun.html" && breed === 1300) rij.afdrukken.push(await afdruk(`${stam}_focus.png`, rij.focus));
        await z("CSS.forcePseudoState", { nodeId, forcedPseudoClasses: [] });
        metingen.push(rij);
        console.log(`  ${stam}: ${rij.afdrukken.length} afdruk(ken)`);
      }
    }
  }
} finally {
  writeFileSync(join(uit, "metingen.json"), JSON.stringify({ basis: wortel, oude_css: oudeCss, metingen }, null, 1));
  ws.close(); server.close();
  // eerst Chrome echt dicht, anders schrijft hij nog in zijn profiel terwijl dat weggaat
  await new Promise((r) => { chrome.once("exit", r); chrome.kill(); });
  try { rmSync(profiel, { recursive: true, force: true }); }
  catch (e) { console.log(`  (tijdelijk Chrome-profiel bleef staan: ${profiel}, ${e.code})`); }
}
