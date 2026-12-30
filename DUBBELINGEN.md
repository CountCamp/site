# Wat op meer dan één plek staat

Afspraak van Ben, 9-8-2026: *"hou onze acties genoteerd, dus als we iets
veranderen, dat het bij beide of meer plekken mee verandert."*

Dit is die lijst. Alles hieronder bestaat **meer dan één keer**. Verander je er
één, dan is het werk pas af als de andere mee zijn. Elke regel noemt daarom niet
alleen de plekken maar ook de **handeling**.

Regel bij twijfel: de kolom *bron* is de waarheid. De rest zijn kopieën, en
kopieën repareer je nooit ter plekke — je verandert de bron en kopieert opnieuw.

---

## 1. De speeltjes

| | |
|---|---|
| **bron** | `countcamp_lab/boek/04_speeltjes/*.html` (hoeveel zegt `ls`; hier stond tot 11-11-2026 "twaalf stuks") |
| **kopie 1** | `countcamp_site/speeltjes/*.html` — de speelkist, met een terugknop naar `/speeltjes/` |
| **kopie 2–4** | `countcamp_site/oefenboeken/broertjes/{r,jasp,spss}/speeltjes/` — hoeveel per oefenboek zegt `bouw_speelkist.py` in zijn regel *de broertjes* (hier stond tot 30-12-2026 "zeven"; het waren er toen acht), aangeroepen vanuit de hoofdstukken. Niet elk speeltje staat hier: *Draai het om* (30-12-2026) alleen in de kist |
| **kopie 5** | `countcamp_site/manuscript/h3_grabbel.html` — waar hoofdstuk 3 naartoe linkt |
| **kopie 6** | `countcamp_site/en/toys/*.html` — de Engelse speelkist (25-10-2026), uit `<naam>_en.html` in het lab, zonder MIEKE-/BEN-notities en met een terugknop naar `/en/toys/`. Die `_en.html` is zelf weer **afgeleid** uit het Nederlandse speeltje (`_vertaal_speeltjes_en.py`): verander je het Nederlands, draai dat script dan eerst |
| **handeling** | bron wijzigen → `python3 countcamp_site/_tools/bouw_speelkist.py` → `python3 countcamp_lab/boek/04_speeltjes/_proef_kopieen.py` → `rm -rf _site && quarto render --to html` → committen en pushen → `curl` op de live-URL |

**Kopie 2–4 hebben een tweede schrijver** (gemeten 25-10-2026, spoor en_speeltjes): de
broertjes-oefenboeken brengen hun eigen kopie mee uit
`countcamp_lab/boek/oefenboeken/broertjes/{r,jasp,spss}/speeltjes/`, en die liep op die dag
achter op `04_speeltjes` — alle 21 bestanden; `bouw_speelkist.py` zou ze dus alle 21
veranderen. Wie het laatst draait, wint. Dat is niet opgelost; het staat hier zodat niemand
schrikt van 21 gewijzigde oefenboek-bladzijden na een run die over iets anders ging.

Het script doet **alle zes de bestemmingen** in één keer, inclusief de losse
adressen hieronder en de drie broertjes-mappen. Het controleert per bestand of de
teller er nog in zit en meldt wat er in een doelmap staat zonder bron. Ververs je
er één met de hand, dan lopen de andere vier stil uit de pas — dat is op 9-8-2026
bijna gebeurd met de tabellen.

**Wat 10-8-2026 leerde: kopie 5 stond er niet in.** `manuscript/h3.html` linkt met
`<a href="h3_grabbel.html">` naar zijn eigen kopie van de grabbelton, en die kopie
kende het bouwscript niet. Hij liep dus stil achter — 25006 bytes tegen 25990 in
de bron. Wie in het boek op *"Open de grabbelton"* klikte, kreeg een oudere
grabbelton dan wie hem uit de speelkist pakte. Geen 404, geen klacht, geen alarm:
precies de fout die een register moet vangen en die dit register miste omdat de
bestemming er niet in stond. Nu wél, en `_proef_kopieen.py` leest alle
kopieën terug en vergelijkt ze teken voor teken met de bron (het aantal staat in
zijn laatste regel; hier stond tot 11-11-2026 met de hand "vierendertig").

**Wat 11-11-2026 leerde: twee lijsten, één vergeten.** `bouw_speelkist.py` en
`_proef_kopieen.py` dragen elk hun eigen `KIST`. Het dummy-speeltje kwam in de eerste
en niet in de tweede (die staat in het lab), en dan zegt de proef niets over die kopie
— geen ONTBREEKT, geen WIJKT AF, hij telt hem gewoon niet. Wie een speeltje toevoegt,
voegt het in beide toe, tot de proef zijn lijst uit het bouwscript leest.
**Ingetrokken:** dat doet hij inmiddels (de kop van `_proef_kopieen.py`: *"Tot
11-11-2026 had deze proef er een eigen kopie van"*; hij importeert `KIST`,
`LOSSE_ADRESSEN` en `EN_KIST` uit `bouw_speelkist.py`). Eén lijst dus: een speeltje
erbij is één regel in `KIST`. Nagemeten 30-12-2026 met *Draai het om*: de proef telde
het mee (`speeltjes/draai-het-om.html  gelijk  h7`) zonder dat er in het lab iets
veranderde.

## 2. Tabellen aflezen — Nederlands en Engels

| | |
|---|---|
| **bron** | `countcamp_lab/boek/04_speeltjes/tabellen_aflezen.html` (NL) en `tabellen_aflezen_en.html` (EN) |
| **live** | `/tabellen/index.html` en `/tables/index.html` |
| **beschreven in** | de tegel op de homepage (`index.qmd`) én de kaart in de speelkist (`speeltjes/index.qmd`) |
| **handeling** | `bouw_speelkist.py` kopieert beide; een inhoudelijke wijziging in de NL-versie hoort **altijd** ook in de EN-versie, en daarna loop je beide kaartteksten na |

De adressen `/tabellen/` en `/tables/` zijn eerder gedeeld met studenten en
verhuizen niet. De speelkist linkt ernaartoe in plaats van een eigen kopie te
maken.

## 3. Power

| | |
|---|---|
| **bron** | `countcamp_lab/boek/04_speeltjes/power_speeltje.html` |
| **live** | `/power/index.html` |
| **beschreven in** | de kaart in de speelkist |

## 3b. De weg terug naar het hoofdstuk

| | |
|---|---|
| **bron** | de voet van elk speeltje: `<p class="foot">De regressieve ruggengraat · <a>Hoofdstuk N — titel</a> · …` |
| **gezet door** | `countcamp_lab/boek/04_speeltjes/_zet_hoofdstukvoeten.py` (kaart van speeltje → hoofdstuk staat bovenin dat script) |
| **handeling** | hernummert of hertitelt het boek → script opnieuw draaien → `bouw_speelkist.py` → publiceren |

Het script **tikt de hoofdstuktitels niet over**: het leest ze uit
`manuscript/hN.html` (`<title>`). Een volgende rotatie hoeft hier dus niet nog
een keer met de hand te landen — alleen het script opnieuw draaien.

De link is **absoluut** (`https://countcamp.org/manuscript/hN.html`). Dat moet
wel: hetzelfde bestand staat op vijf dieptes tegelijk, en één relatief pad kan
daar niet op alle vijf kloppen.

`s2_schud_tabel.html` krijgt bewust **geen** link: het hoort bij schil-eenheid S2
(kruistabel en χ²) en die staat niet in het boek. Liever geen link dan een
verzonnen link.

De **W-nummers** in diezelfde voet zijn iets anders en roteren niet mee met het
boek — zie `oefenboeken/broertjes/OPDRACHT_MAP.md`.

## 4. De tekst van een speeltje staat op drie plekken

De titel en de omschrijving van elk speeltje leven in het speeltje zelf (`<h1>`
en de lede), in de kaart in de speelkist, en soms in een homepage-tegel.
Verander je de toon of de belofte van een speeltje, loop dan alle drie na.

## 5. GoatCounter

Wat er op de site komt, staat op **één** plek: `_tools/teller.html` (het blok
met de hostwacht: count.js alleen op countcamp.org, niet onder `/pr-preview/`).
De bouw zet dat blok na elke render in elke bladzij en haalt elke andere teller
weg (`_tools/teller_zetten.py`, post-render in `_quarto.yml`); in een proefdruk
zet hij er geen, wel de balk en noindex. Sinds 14-11-2026 (spoor teller2; het
ontwerp is van 8-10, spoor teller). De teller veranderen = alleen
`_tools/teller.html` veranderen.

Daarnaast staat er nog een **oude regel per bestand** in alles wat als bijlage
binnenkomt — de losse speeltjes, het boek (`manuscript/h*.html`), de
handleiding, de oefenboeken en `en/`. Die doet op de site niets meer (de bouw
vervangt hem), maar hij blijft staan: het lab zet hem er bij elke levering weer
in, en `controleer_tellers.py` eist hem nog (zie hieronder). Tot 14-11-2026 kwam
de teller op de bladzijden die de site zelf rendert uit `_quarto-echt.yml`
(daarvóór, tot 12-8-2026, uit `_quarto.yml`).

**Wie het nakijkt:**
- `_tools/tellerwacht.py` leest de GEBOUWDE site na, elke bladzij: `--echt`
  precies één teller en het is die uit `teller.html`; `--spook` geen enkele,
  wel balk en noindex. Draait in `publish.yml` tussen bouwen en publiceren
  (rood = er gaat niets live), in `proefdruk.yml`, en in `naar_buiten.sh` na de
  bouw (blokkerend op `--productie`, meldend op `--lokaal`).
- `_tools/controleer_tellers.py` loopt de BRONNEN van de bijlagen na
  (oefenboeken/, werkboeken/, en/, manuscript/, speeltjes/, tabellen/, tables/,
  power/), blokkerend in `naar_buiten.sh --productie` en `--nakijken`. Hij vangt
  een bijlage zonder teller al vóór er gebouwd wordt.

## 6. Huisstijl van de broertjes

`countcamp_lab/boek/oefenboeken/broertjes/_huisstijl/werkboek.css` is de bron;
`uitrol.sh` kopieert hem naar de drie oefenboeken en `uitrol.sh --check` meldt
drift (exit 1). Nooit een van de drie kopieën met de hand bijwerken.

## 7. De diamantjes — de dataset staat op zeven plekken

| | |
|---|---|
| **bron** | `countcamp_lab/boek/oefenboeken/broertjes/r/10_data/genereer_diamantjes.R` → `diamantjes.csv` |
| **kopie 1** | `boek/01_schetsen/_waarheid_getallen.R` — het waarheidsscript van het boek, met een eigen `data.frame` |
| **kopie 2–6** | `boek/02_figuren/_bouw_figuren.R`, `_bouw_decompositie.R`, `_bouw_h8_wegrekenen.R`, `_bouw_h11_muur.R`, `_bouw_h12.R` — elk met de karaatreeks hardgecodeerd |
| **en verder** | elk getal dat eruit volgt staat overgeschreven in Boekie (H1, H4, H5, H8, H9, H11, H12) en in de drie broertjes |
| **handeling** | bron wijzigen → alle kopieën na → `Rscript _waarheid_getallen.R` → de vijf figuur-scripts draaien → `python3 boek/_tools/getallen_kaart.py --oud <oud register>` tot hij leeg is → renderen en publiceren |

**Hoe je weet dat je klaar bent.** `getallen_register.R` rekent elk gepubliceerd
getal opnieuw uit; `getallen_kaart.py` zoekt ze op in de hele tekst en meldt met
`--oud` welke regels nog naar de vorige werkelijkheid wijzen. Zolang die lijst
niet leeg is, ben je niet klaar. Regels die terecht blijven staan — afwijkingen
als 0,5 en −0,6 veranderen niet bij een verschuiving — staan met reden in
`boek/_tools/getallen_uitzonderingen.tsv`, zodat het alarm niet blijft loeien.

**Wat 9-8-2026 leerde.** De karaatwaarden gingen met 0,6 omhoog. De tekst was
binnen een uur bij, maar de **figuren** logen nog: de centroïde stond op (1, 50)
hardgecodeerd en de regressielijn kwam uit `_waarheid.rds`, dat niemand opnieuw
had gedraaid. De grafiek zag er volkomen normaal uit — alleen lag de lijn er
naast. Sindsdien rekenen de figuren hun eigen gemiddelden uit in plaats van ze te
onthouden.


## 8. De oefenboek-beschrijvingen staan op twee bladzijden

| | |
|---|---|
| **bron** | `oefenboeken/index.qmd` — de volledige plank: R, JASP, SPSS, GGZ-VS, OZP 1, MVDA, JASP-handleiding |
| **kopie 1** | `manuscript/index.qmd` — onderaan de boekpagina, **alleen de drie broertjes** (R, JASP, SPSS) |
| **bewaakt door** | `python3 _tools/vergelijk_broertjes.py` (ná een render) — leest de drie alinea's uit beide gerenderde bladzijden; exit 1 bij verschil, exit 2 als hij ze niet kán vinden |

Ben, 10-8-2026: *"de broertjes kunnen gewoon blijven, dan is het overzichtelijk
genoeg en wordt het niet te veel op een pagina."* Bewuste keuze: wie onderaan het
boek is beland moet meteen zien wáár hij verder kan, zonder eerst een tussenpagina.

**Van vier naar drie (11-8-2026).** Het GGZ-VS/JASP-werkboek is van de boekpagina
áf en staat voortaan op **één** plek: de oefenboeken-bladzij. Reden: de broertjes
zijn de werkarm van dít boek — dezelfde hoofdstukken, dezelfde volgorde, dezelfde
nummers. Het GGZ-VS-werkboek doet iets anders (je leest en beoordeelt andermans
analyse; dat hoort bij een opleiding). Praktisch scheelt het ook het meeste: die
beschrijving was de langste van de vier en dus de tekst die het makkelijkst uit de
pas loopt. Er is nu **drie** in plaats van vier om synchroon te houden, en van de
GGZ-VS-tekst bestaat maar één exemplaar — die kan dus niet meer uit de pas lopen.
De boekpagina wijst voor de rest in één regel naar de oefenboeken-bladzij.

**Waar het misgaat.** Op 10-8 waren de twee kopieën al uit elkaar gelopen — de
boekpagina zei *"een oefenboek-schil"* waar de andere *"een oefenboek"* zei, en
*"in drie regels"* tegen *"in een paar regels"*. Toen gelijkgetrokken, maar alleen
per zinsnede: de R- en JASP-beschrijving op de boekpagina waren nog steeds
kortere, eigen samenvattingen. Sinds 11-8 zijn het **letterlijk** dezelfde drie
alinea's, en dat is nu ook te meten in plaats van te geloven — draai
`_tools/vergelijk_broertjes.py` na een render. **Verandert er iets aan een
oefenboek-beschrijving, verander het op béíde bladzijden.**

De uitweg als dit blijft schuiven: één bron maken en de tegels genereren, zoals
de sectie-overzichten uit `genereer_secties.py` komen. Nu niet gedaan omdat drie
tegels dat nog niet waard zijn — en omdat de vergelijker het stil houden nu
onmogelijk maakt.

## 9. De vorm van de boekenplank

| | |
|---|---|
| **bron** | `oefenboeken/vorm.js` (`VORM_STANDAARD`) — één woord, `"rug"` of `"kaart"` |
| **gebruikt door** | `oefenboeken/index.qmd`, `oefenboeken/broertjes/index.html`, en sinds 11-8 ook `manuscript/index.qmd` (voet van de boekpagina) |
| **opmaak** | `styles.css`, blok "De boekenplank in twee vormen" (`.cc-plank` / `.cc-boek` / `.cc-chip`), plus de eigen `<style>` in `broertjes/index.html` |

De drie bladzijden laden hetzelfde scriptje met een relatief pad
(`vorm.js`, `../vorm.js`, `../oefenboeken/vorm.js`). Wie de vorm omzet, zet 'm
dus voor alle drie tegelijk om. Bouw je een vierde lijst met boeken: gebruik
`.cc-plank`/`.cc-boek` en laad `vorm.js` — geen eigen variant, anders spreekt de
site weer twee talen. Zonder JavaScript geldt de rug-vorm.

## 10. De vakken staan op vier plekken

| | |
|---|---|
| **bron** | `oefenboeken/index.qmd` — de plank, met "Volg je een vak?" bovenaan (Ben, 14-11-2026: *"Bovenaan de plank"*) |
| **kopie 1** | `en/workbooks/index.qmd` — de Engelse plank: elk boek met een link, in dezelfde volgorde, met "(in Dutch)" in de titel |
| **kopie 2** | `index.qmd` — de kaart *Oefenboeken* op de thuispagina linkt elk vak (`.cc-boek-vak` met een link) |
| **kopie 3** | `en/index.qmd` — de kaart *Practice books* linkt elk vak van de Engelse plank |
| **bewaakt door** | `python3 _tools/plankwacht.py` (de spiegel), blokkerend in `naar_buiten.sh --productie`; getoetst in `_tools/tests/plankwacht_test.sh`, zaken 16 t/m 16i |
| **handeling** | een vak erbij → een kaart op beide planken, op dezelfde plek, en een link op beide thuiskaarten → `bash _tools/publiceer_en.sh` → `naar_buiten.sh --nakijken` |

Vergeleken wordt het **doel** van elke link, niet de tekst: de Engelse titel is
een andere dan de Nederlandse, en hoe een kaart heet is aan Mieke. Wat de
spiegel dus niet ziet: of de twee planken hetzelfde *zeggen* over een boek.
Kaarten zonder link (OZP 2, STAT 3) mogen in het Engels wegblijven.

Aanleiding: Toetsende Statistiek kwam op 12-11-2026 op de Nederlandse plank en
stond twee dagen niet op de Engelse; niets zei het (`_logs/site_wegen_2026-11-14.md`).

## 11. Het boekoverzicht in twee talen

| | |
|---|---|
| **bron** | `manuscript/index.qmd` — de tekst en het stijlblok van de inhoudsopgave (`.cc-toc`); de onderwerpregels per hoofdstuk staan in de Nederlandse bladzijden zelf (`manuscript/h<n>.html`, `<p class="subtitle lead">`) |
| **kopie 1** | `en/book/index.qmd` (28-11-2026, spoor boek_overzicht_en) — een vertaling van de tekst; het stijlblok **letterlijk**, met daaronder alleen de grijze rij |
| ~~**kopie 2**~~ | **INGETROKKEN 5-12-2026** (spoor wegwijzer_site; Ben, 5-12: *"1 t/m 7 allemaal Ja!"* op het voorstel oefenboek_wegwijzer, punt 3). Was: `en/book/index.qmd`, "The practice books" — de drie kaarten zijn **letterlijk** die van "With the book" op `en/workbooks/index.qmd`. Die kopie liep 48 minuten na haar ontstaan al achter (JASP-landing 28-11, 18:26) en op 5-12 opnieuw bij R. Nu noemt elke kaart het boek (`data-oefenboek="r"`), en kiest `_tools/oefenboek_kaart_en.lua` bij elke bouw het adres, de `hreflang` en *"(in Dutch)"*: het Engelse oefenboek als `en/workbooks/<boek>/index.html` er is, anders het Nederlandse. Het adres in de bron is het vangnet, de Engelse plank |
| **kopie 2b** | `en/book/index.qmd`, "The practice books" — alleen nog de **zin onder elke kaart**: letterlijk die van de Nederlandse kaart van hetzelfde boek op `en/workbooks/index.qmd` |
| **bewaakt door** | de tekst: het `nl_bron`-stempel (stap 0 van `publiceer_en.sh`, BIJ TE WERKEN). De onderwerpregels: `_tools/boek_inhoud_en.lua` leest ze bij elke bouw uit de bladzijden en meldt een tabelrij die achterloopt (BIJ TE WERKEN in de uitvoer van `en_bouw.py`). Adres, taal en label van de drie kaarten: niet dubbel meer, en `_tools/oefenwijzer.py` (R1, R3, R4) leest na wat het filter koos, in de keuring en in `naar_buiten.sh`. Het stijlblok en de zin onder elke kaart (kopie 2b): **niets** — met het oog |
| **handeling** | Nederlands stijlblok veranderd → het Engelse blok erboven mee. De zin onder een Nederlandse broertjeskaart op `en/workbooks/index.qmd` veranderd → die op `en/book/index.qmd` mee. Een Engels oefenboek erbij: **niets** — het filter ziet het bij de volgende bouw. Daarna `bash _tools/publiceer_en.sh` |

Waarom het stijlblok niet naar `styles.css` gaat, waar het maar één keer zou staan:
`styles.css` hoort bij elke Nederlandse bladzij, en een Engelse stap verandert niets
aan de Nederlandse site (Ben, 27-10-2026: *"een en_-stap mag de NL-uitvoer niet
raken"*). Wie het boekoverzicht in beide talen tegelijk aanpakt, kan het daar wel
heen verhuizen.

Wat níét dubbel is: welke hoofdstukken er zijn en welke Engels. Dat rekent het
filter bij elke bouw uit (`manuscript/h<n>.html`, `en/book/h<n>.html`), en titels en
bewegingen leest het uit die bladzijden. Alleen de vertaling van wat nog niet Engels
is, staat getikt — in de tabel op `en/book/index.qmd`, naast het Nederlands.

`vorm.js` (zie 9) laadt de Engelse boekbladzij niet, net als `en/workbooks/index.qmd`:
zonder het scriptje geldt de rug-vorm, en dat is ook `VORM_STANDAARD` (nagekeken
28-11-2026). Zet iemand de standaard op `"kaart"`, dan blijven de twee Engelse planken
rug — en die zou dan ook hier vermeld moeten staan.

## 12. De steunknop, en de zin erbij, staan op meer plekken per taal

| | |
|---|---|
| **bron** | `steun.qmd` en `en/support.qmd` — de knop *Geef een bedrag naar keuze* / *Give an amount of your choice*, klasse `.cc-steun-knop`, link `{{< var steun.stripe >}}`, met direct ernaast de noot *eenmalig, via Stripe* / *one-off, via Stripe* (klasse `.cc-steun-noot`, knop en noot samen in `.cc-steun-paar`). Die noot staat sinds 3-12-2026 (spoor site_steun_af, Ben: *"2 ja"*) bij **elke** Stripe-knop, in dezelfde woorden als onder de hoofdstukken; daarvóór stond hier *iDEAL of creditcard, via Stripe. Je kiest zelf hoeveel.* en onder het boek geen noot |
| **kopie 1** | `manuscript/index.qmd` en `en/book/index.qmd`, het blok `.cc-boek-steun` onderaan het boekdeel (3-12-2026, spoor boek_steun): dezelfde knoptekst en dezelfde noot, letterlijk, plus een kleine link naar de kop *Liever zelf overmaken?* / *Prefer a bank transfer?* (anker `#liever-zelf-overmaken` / `#prefer-a-bank-transfer`). Erboven zin B, door Ben gekozen op 3-12-2026: *Dit boek maak ik in de uren naast mijn betaalde werk. Het liefst zou ik niets anders doen. Een gift gaat vooral naar dit boek.* / *I make this book in the hours around my paid work. Given the choice, I'd do nothing else. A gift goes mainly into this book.* |
| **kopie 2** (lab) | `countcamp_lab/boek/_atelier/_afterbody.html` (sjabloon `cc-steun-sjabloon`, onder elk hoofdstuk) en de Engelse afleiding uit `boek/en/_maak_afterbody_en.py`: dezelfde zin B, dezelfde knoptekst, en de link **met de hand** — het lab rendert zonder de site en kan `_variables.yml` niet lezen. Daarachter staat *eenmalig, via Stripe* / *one-off, via Stripe*, en geen overmaaklink. Op 3-12-2026 nog op de lab-tak `worktree-boek_steun_h` (c74280c34), niet in de lab-main; later die dag wel, nagemeten door spoor site_steun_af in lab-main 40cac88e2 (`_afterbody.html` r. 44, `boek/en/_maak_afterbody_en.py` r. 277) |
| **bewaakt door** | de **link**: op de site niets nodig, hij komt uit `_variables.yml` (en `_tools/variabelenwacht.py` ziet een Engelse bladzij die hem niet draagt); in het lab `boek/_tools/steunregel_wacht.py`, die hem vergelijkt met `steun.stripe` en daarvoor `lees_variabelen` uit `_tools/variabelenwacht.py` van déze repo laadt — hernoem die functie niet zonder het lab mee te nemen. De **knoptekst**, **zin B** en de **ankers**: **niets** — met het oog. `en_bouw.py` toetst wel of `steun.html` bestaat, maar knipt het `#anker` eraf (`los_op`). Verandert de kop op `steun.qmd`, dan verandert Quarto het anker mee en springt de kleine link nergens meer heen, zonder foutmelding |
| **handeling** | Knoptekst, noot of kop op `steun.qmd` / `en/support.qmd` veranderd → het blok op de boekbladzij mee, en knoptekst en noot in het lab. Wordt de link ooit een maandbedrag, dan klopt *eenmalig* nergens meer: op alle vier de site-plekken en in het lab. Zin B veranderd → op de boekbladzij (NL en EN) en in het lab tegelijk. Daarna `bash _tools/publiceer_en.sh` voor de Engelse kant, en in het lab een volledige NL-pers (`_afterbody.html` raakt alle hoofdstukken) |

Waarom dezelfde woorden en niet een eigen knop: Ben vroeg op 3-12-2026 of de
donatielinks op de hele site "in overeenstemming" zijn, "geen verwarring". Eén
knoptekst per taal, waar hij ook staat.
