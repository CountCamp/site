# Proefdruk site_knop — 3-12-2026

Ben, bij een schermafdruk van countcamp.org/steun.html: *"Maar ik vind niet dat die
knop zo heftig blauw moet toch?"* De steunknop van de site (`a.cc-steun-knop` in
`styles.css`) krijgt daarom de omlijnde vorm van de knop onder elk hoofdstuk: geen
vulling, letter en dunne rand in het donkerblauw van de koppen, en pas gevuld onder de
muis of met toetsenbordfocus. Maat, letter, tekst en de noot *eenmalig, via Stripe*
blijven zoals ze waren.

## Hoe dit gemaakt is

- `_tools/publiceer_en.sh`: KLAAR, afloop 0. `en/` byte voor byte gelijk (de Engelse
  bladzijden laden `../styles.css`; alleen `_tools/en_manifest.txt` veranderde, en dat is
  teruggezet: er is niets Engels te leveren). Kop van die run:
  `# MANIFEST status=OK afloop=0 bladzijden=45 libs=14 machine=broodje bron=sessie wanneer=2026-12-03T22:19:54+0100`,
  `# bron_commit=451f4338 bron_schoon=ja`.
- `_tools/naar_buiten.sh --nakijken`: "Alle poorten staan groen."
- `python3 _proefdruk_knop/meet_knop.py`: meet en drukt af uit de gebouwde `_site/`,
  via `knop.mjs` (Chrome zonder scherm en zonder internet, bestuurd via het
  DevTools-protocol). "voor" = dezelfde bladzij met `styles.css` van 7a808671, "na" =
  de gebouwde. De uitkomst staat in `contrast.txt`, de ruwe browserwaarden in
  `metingen.json`. Afloop 0 = alles in "na" haalt WCAG AA.
- Aanwijzen is echt aanwijzen: de muis gaat boven de knop (`Input.dispatchMouseEvent`),
  en de meting toetst met `:hover` of hij er ook zat. Focus is afgedwongen
  (`CSS.forcePseudoState`: focus + focus-visible).

## Wat je ziet

| afdruk | wat |
|---|---|
| `steun_1300_voor.png` → `steun_1300_na.png` | de knop op de steunbladzij: vol donkerblauw → omlijnd; de noot ernaast staat op dezelfde plek |
| `steun_390_voor.png` → `steun_390_na.png` | idem op een telefoon; de noot staat in beide eronder |
| `steun_1300_voor_aanwijzen.png`, `steun_1300_na_aanwijzen.png` | onder de muis: vroeger het lichtere blauw (#2a79a7), nu vult hij zich met het donkerblauw |
| `steun_390_voor_aanwijzen.png`, `steun_390_na_aanwijzen.png` | idem op 390 (een tik op een telefoon geeft dezelfde toestand) |
| `steun_1300_voor_focus.png`, `steun_1300_na_focus.png` | met het toetsenbord: vroeger Chromes eigen dunne ring, nu de ring van de hoofdstukken (2 px #2f5d86, 2 px los van de knop) |
| `en_support_{390,1300}_{voor,na}.png` | de Engelse steunbladzij |
| `manuscript_index_{390,1300}_{voor,na}.png` | het steunblok onder de inhoudsopgave van het boek, met *Liever zelf overmaken? ›* eronder |
| `en_book_index_{390,1300}_{voor,na}.png` | idem in het Engels |
| `manuscript_h4_{390,1300}_na.png` | de maatstaf: de knop onder hoofdstuk 4, onveranderd (die bladzij laadt `styles.css` niet) |

## Wat de meting zegt (uit `contrast.txt`)

- Op alle 8 combinaties van bladzij en breedte geeft de browser de siteknop nu dezelfde
  letter-, vul-, rand- en ringkleur als de knop onder hoofdstuk 4, in rust, onder de
  muis en met focus. Vóór verschilden ze op 11 van die punten, bv. de letter in rust:
  papierwit `rgb(253, 252, 249)` tegen donkerblauw `rgb(26, 58, 92)`.
- De knop is even groot gebleven, tot op de honderdste pixel: bv. steun.html
  287,27 × 48,69 px vóór en na. De rand van 1 px is van de binnenruimte afgegaan.
- Contrast "na", op het papier #fdfcf9: letter 11,35:1; rand 3,14:1 (een rand met
  55 % dekking komt uit op #8091a3); focusring 6,75:1; gevuld, papierwit op
  donkerblauw, 11,35:1. AA vraagt 4,5:1 voor tekst en 3:1 voor rand en ring.

---

# Tweede ronde — de 404-knop, de voettekst, één Engelse spreuk (3-12-2026)

Ben liet C de zware knoppen opzoeken (*"beter zoek jij ze op toch?"*). In de gebouwde site
(500 html-bladzijden in `_site/`, 44 in `_site_en/`, nagelopen met een Python-wandeling over
`<a>` en `<button>` met de klasse `btn`) is er naast de steunknop precies één:
`_site/404.html`, `btn btn-primary`. De andere 408 `btn`'s zijn Quarto's eigen knopjes (zijbalk
open/dicht, zoeken). De Engelse bouw heeft geen eigen 404.

| bestand | vóór | na |
|---|---|---|
| `404.qmd` r.18 | `{.btn .btn-primary style="margin-top:1.5rem;"}` | `{.cc-knop style="margin-top:1.5rem;"}` |
| `styles.css` r.777–808 | regels voor `a.cc-steun-knop` | dezelfde regels voor `a.cc-steun-knop, a.cc-knop` (rust, aanwijzen/focus, focusring) |
| `_quarto.yml` r.66 | `Bouwt met [Quarto]…` | `Gebouwd met [Quarto]…` |
| `en/book/index.qmd` r.41 | `then the material in.` | `then the numbers in.` (MIEKE-notitie r.27–40 bijgewerkt; de reden van 28-11 staat er als INGETROKKEN) |

## Hoe dit gemaakt is

- Tussendoor kwam main op 67c068d5 (spoor telmee404: de regel *"Deze pagina telt niet mee.
  Jij wel."* boven de knop, Bens woorden). Main is onder dit werk gezet (409266f4; de botsing in
  404.qmd was alleen dat beide wijzigingen aan dezelfde plek grensden, en beide staan er).
- `python3 _proefdruk_knop/meet_404.py voor --css-van 67c068d5`: gebouwd met 404.qmd en
  `_quarto.yml` tijdelijk precies zoals op main (`git diff main` gaf 0 regels), via
  `_tools/schone_bouw.py`, met `styles.css` van main. Daarna die twee terug en de echte bouw;
  `meet_404.py na` op die bouw. Zo verschillen vóór en na alleen in deze wijziging, en staat
  de telregel op allebei. Zelfde werkwijze als `meet_knop.py`
  (`knop_404.mjs`: Chrome zonder scherm, muis echt boven de knop, focus afgedwongen), en
  dezelfde rekenregel voor het contrast. Uitkomst: `contrast_404.txt`.
- `_tools/publiceer_en.sh`: KLAAR, afloop 0 (`publiceer_en_2026-12-03.log`). Nederlands
  ongemoeid: 1622 bestanden, 0 anders. In `en/` veranderde alleen `en/book/index.html`.
- `_tools/naar_buiten.sh --nakijken`: "Alle poorten staan groen", afloop 0
  (`naar_buiten_nakijken_2026-12-03.log`).
- taalnaad (`taalnaad.py kijk --geen-takken`), op main en op deze tak: dezelfde regels
  (`taalnaad_main.txt`, `taalnaad_site_knop.txt`). Het rood dat er staat, stond er al: 1 achter
  (`en/workbooks/index.qmd`), 2 onleesbaar (twee speeltjes), 3 NAAD-regels in de kop van
  `en/book/index.qmd` en `en/workbooks/index.qmd`. Deze tak raakt geen enkele kop: de wijziging
  in `en/book/index.qmd` begint op r.28, na de YAML.

## Wat je ziet

| afdruk | wat |
|---|---|
| `404_390_voor.png` → `404_390_na.png` | de hele foutbladzij op een telefoon: de knop van vol Bootstrap-blauw naar omlijnd, en onderaan "Bouwt met Quarto." → "Gebouwd met Quarto." |
| `404_1300_voor.png` → `404_1300_na.png` | idem op 1300 px |
| `404_{390,1300}_{voor,na}_aanwijzen.png` | onder de muis: vroeger een iets donkerder Bootstrap-blauw, nu het donkerblauw van de koppen, zoals de steunknop |
| `404_1300_{voor,na}_focus.png` | met het toetsenbord: nu de ring van de steunknop (2 px #2f5d86) |

## Wat de meting zegt (uit `contrast_404.txt`)

- Vóór: wit op Bootstraps blauw #2780e3 = 3,97:1 in rust. Dat haalt AA niet (4,5:1), en het is
  niet het blauw van de site (#2a79a7 of #1a3a5c) maar dat van het thema cosmo.
- Na: in rust, onder de muis en met focus op 390 en 1300 px gelijk aan de steunknop op
  steun.html, op alle 12 gemeten velden (letter, vulling, rand, randdikte, ring, hoek,
  lettergrootte, gewicht, binnenruimte …). Vóór, op main: 28 verschillen per breedte met de
  steunknop zoals die op main staat (daar nog gevuld; de eerste ronde van site_knop is nog
  niet binnen), bv. de letter in rust wit `rgb(255, 255, 255)` tegen papierwit
  `rgb(253, 252, 249)`.
- De knop werd groter: 245,56 × 40,25 → 291,22 × 48,69 px. Dat is de maat van de steunknop
  (zelfde binnenruimte en letter); de tekst is iets langer dan "Geef een bedrag naar keuze".
  De letter gaat van de schreefletter van de bladzij (op de afdruk te zien; `body` zet Georgia,
  de lettersoort zelf is niet gemeten) naar de Helvetica van de steunknop.
- Niet gemeten: Bootstraps eigen focusteken (een `box-shadow`); de meting leest alleen
  `outline`. Vóór staat daarom bij focus geen ring, wat niet wil zeggen dat er niets was.
