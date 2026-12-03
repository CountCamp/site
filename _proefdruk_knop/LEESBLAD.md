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
