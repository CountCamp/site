# `_tools/` — de schakelaars

Alles wat de site verlaat, gaat door één deur: `_tools/naar_buiten.sh`. Wat
daar en in de Actions (`.github/workflows/publish.yml`, `proefdruk.yml`) tegenhoudt,
staat in de kop van elk script. Dit bestand noemt alleen de **schakelaars**: de
plekken waar een wachter die eerst alleen meldt, later gaat blokkeren. Zo'n
wachter komt er in fasen, omdat een deel van wat hij vindt nog gerepareerd wordt.
Een wachter die vanaf de eerste dag afgaat op wat nog niet gerepareerd kán zijn,
leer je wegklikken.

## `DOLLAR_EN_STERRETJES_BLOKKEREN` in `_tools/notatiewacht.py`

**Wat hij doet.** De notatiewacht leest wat een lezer ziet en zoekt drie soorten
kapotte notatie:

- **bytes**: `<e2><88><92>0.6` waar `−0.6` hoort;
- **dollar**: `$p$` in een tooltip;
- **sterretjes**: `*d*` die een schermlezer als "sterretje d sterretje" voorleest.

Bytes houden altijd tegen. Dollar en sterretjes houden alleen tegen als deze ene
regel op `True` staat. Staat hij op `False`, dan meldt de wachter ze met een
telling per boek en één voorbeeld, en is zijn afloop 0.

**Waar hij werkt.** In alle drie de persen tegelijk, want alle drie lezen de
afloop van de wachter:

| pers | leest | bytes | dollar, sterretjes |
|---|---|---|---|
| `naar_buiten.sh --nakijken`, `--productie` | de werkkopie (`--repo`) | via `tekenwacht.py`, blokkeert | volgens de schakelaar |
| `naar_buiten.sh --lokaal`, `--proefdruk` | de werkkopie (`--repo`) | via `tekenwacht.py`, meldt | meldt, ook met de schakelaar aan |
| `publish.yml`, `proefdruk.yml` | de bouw (`_site/`) | de notatiewacht zelf, blokkeert | volgens de schakelaar |

In `naar_buiten.sh` leest `tekenwacht.py` de bytes en draait de notatiewacht met
`--zonder-bytes`. Zo geeft één fout één rode poort. In de Actions draait de
tekenwacht niet. Daar leest de notatiewacht de bytes zelf, en het patroon voor
`'e'en` haalt hij uit `tekenwacht.py`.

**Wanneer om.** Zodra twee dingen geland zijn:

1. de reparatie van de attributen (spoor `attributen_bron`, in het lab): de
   kadertitels en paginatitels met `$…$` of `*…*`;
2. Bens besluit over de *Handleiding Statistiek met JASP* van 2021
   (`manuscript/handleiding/`, 3 dollars).

**Hoe om.** Eén regel, één commit:

```python
DOLLAR_EN_STERRETJES_BLOKKEREN = True
```

**Daarna nakijken.**

```bash
python3 _tools/notatiewacht.py --repo --zonder-bytes   # moet 0 dollar en 0 sterretjes geven
bash _tools/naar_buiten.sh --nakijken                   # afloop 0
bash _tools/tests/notatiewacht_test.sh                  # de toets leest de schakelaar zelf
bash _tools/tests/notatiewacht_bedrading_test.sh
```

Een waarde die geen `True` of `False` is (een tekst `"False"`, een `0`), laat
de wachter niet stil als "uit" gelden. Hij geeft dan afloop 3: hij kon niet kijken.

**Let op bij de proefdruk.** In een proefdruk staat de titel van de pull request
in de balk bovenaan elke bladzij (`_spooksite/maak_banner.sh`). Een titel met
`*…*` erin wordt met de schakelaar aan een sterretjesvondst op elke bladzij. Dan
houdt de proefdruk van die PR zichzelf tegen.

## `_tools/oefenwijzer_regels.tsv`

Dit is dezelfde gedachte, maar per regel. De oefenwijzer heeft vijf regels, R1
tot en met R5. Per regel staat in de tabel `blokkeert` of `waarschuwt`, met de
datum en de reden. Zie de kop van `oefenwijzer_nakijken` in `naar_buiten.sh`.
