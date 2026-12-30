# speeltjes/ — de speelkist

De HTML-bestanden hier zijn **kopieën**. De bron staat in
`countcamp_lab/boek/04_speeltjes/`. Wijzig daar, en kopieer opnieuw met
`countcamp_site/_tools/bouw_speelkist.py` (dat schrijft ook deze map).

Bij het kopiëren wordt één ding veranderd: de terugknop bovenaan wijst hier naar
`/speeltjes/` in plaats van naar de voordeur.

Let op: dezelfde speeltjes staan óók in de drie broertjes-oefenboeken
(`oefenboeken/broertjes/{r,jasp,spss}/speeltjes/`). Dat zijn aparte kopieën, met
hun eigen terugknop. Verander je een speeltje, ververs dan beide plekken.

Een deel van de speeltjes heeft een Engelse tweeling in `/en/toys/` (sinds 25-10-2026;
welke, staat in `EN_KIST` in `bouw_speelkist.py` — hier stond tot 30-12-2026 "twee", het
olifantengeheugen en schud-correlatie, en het waren er toen negen). Die kopieën krijgen bij het kopiëren het
knopje NL · EN, en de Nederlandse kant de taalbalk (`_tools/taalparen.tsv`). De
Engelse kist zelf is `en/toys/index.qmd`.

`vertrekpunt.html` (*Kies je vertrekpunt*, 11-11-2026) is het dummy-speeltje uit
`dummy_speeltje.html` in het lab (spoor dummy_speeltje). Het staat alleen in de kist:
geen hoofdstuk en geen oefenboek linkt ernaartoe — dat is een apart besluit, en het
voorstel waar dat kan staat in `~/Documents/Ben_OS/_logs/dummy_speeltje_2026-11-10.md`
(*Waar het vandaan gelinkt kan worden*). Het heeft geen Engelse tweeling. De rubriek
*Kiezen* en de kaarttekst zijn van C (spoor site_pers), niet uit de Bib: geen van de
vijf rubrieken paste, want *Ontleden* begint met *"Eén verandering"*, en dat is
Solomon. *"met op elke dummy een 0"* leunt op Bens eigen zin in een bijles (*"staat
er bij beide dummies een nul, dan weet je dat het die weggelaten categorie is"*,
Bib-unit `uitleg-bij-dummies-is-alles-ten-opzichte-van-de-referentiegroep`,
`auteur: Ben`). Drie rondes met twee testlezers, A en B (dezelfde letters als in
`_solomon_ontwerp.md`); wat ze vonden en wat er daarom staat:

- *"de gewichten springen"* las testlezer B naast wandelaars als lichaamsgewicht → het woord
  staat er niet meer.
- *"Zes groepen"* deed testlezer A één factor met zes niveaus verwachten → de zes bij naam
  (wachtlijst, stappenteller of wandelmaatje × zomer of winter).
- De kaart gaf eerst het antwoord (*"de voorspellingen blijven staan"*) vóór het speeltje
  vraagt *"Gok eerst"* — testlezer A: *"de gok is er daarmee wel uit"* → de kaart eindigt nu
  zoals de lede van het speeltje: *"kijk wat er springt, en wat er blijft staan"*. Lezersronde
  3, testlezer A: *"Ik wil klikken — juist omdat ik nu níét weet wat er springt."*
- *"nullijn"* in de inleiding was voor testlezer A een derde naam naast vertrekpunt en
  referentiecategorie → *"een ander vertrekpunt"*.

Wat de lezers bij het speeltje zelf vonden (de lede is nu moeilijker dan de kaart) staat
in het verslag `~/Documents/Ben_OS/_logs/site_pers_2026-11-11.md`; dat is lab-tekst.

`draai-het-om.html` (*Draai het om*, 30-12-2026; Ben: *"Zet maar online"*) is
`omdraaien.html` uit het lab (spoor speeltje_omdraaien); de voet linkt naar H7. Het staat
alleen in de kist: geen kopie bij de broertjes, geen Engelse tweeling, dus ook geen regel
in `_tools/taalparen.tsv`. De rubriek *Omdraaien* en de kaarttekst zijn van C (spoor
omdraaien_kist), niet uit de Bib. Een eigen rubriek, want geen van de zes paste: *Kiezen*
is *"een ander vertrekpunt"* (welke groep de nul krijgt), *Ontleden* is één verandering
uit elkaar halen, en hier blijft elk antwoord staan en verandert alleen welke score erbij
hoort. De kleur is
rood (`.cc-card-omdraaien` in `styles.css`), de enige huiskleur die nog geen rubriek had;
hij staat wel dicht bij het oranje van *Kiezen* erboven.

Een vaste woordregel van Ben: **de scores op een stelling omdraaien, nooit de stelling
omdraaien** — de stelling blijft staan zoals hij er staat. Dat geldt voor de kaart en de
rubriekregel allebei. *"Bij twee betekent een hoge score veel ochtendhumeur"* leunt op
Bens eigen zin over hercoderen in een bijles (*"ná het hercoderen betekent hoog scoren
juist wél anti"*, Bib-unit `uitleg-na-hercoderen-betekent-hoog-scoren-juist-anti`,
`auteur: Ben`; `bib_query.sh hercoderen` gaf alleen treffers via de inhoud, geen tag) en
op de woorden van het speeltje zelf (*"hoort een hoge score bij veel ochtendhumeur"*).
*"die zegt hoe goed de scores op de stellingen dezelfde kant op gaan"* is de zin waarmee
het speeltje alpha uitlegt. Eerst stond er een ingekorte versie zonder *"op de
stellingen"*; de neerlandicus (eindlezing): dan wijst *"de scores"* terug naar *"de scores
op die stelling"* en zegt alpha of acht mensen op één stelling hetzelfde antwoorden — een
verkeerd idee van alpha. Wat alpha níét zegt (geen validiteit, niet één ding of twee; de
huisregel van 19-5) kan een kaart niet dragen; het speeltje zegt het wel.

Testlezers A en B (zoals hierboven); wat ze vonden en wat er daarom staat:

- *"bij één ervan wijst een hoge score de andere kant op"* (de woorden van de lede) —
  allebei: de andere kant dan wát? De twee andere stellingen staan niet op de kaart →
  nu staat de vergelijking er zelf: *"Bij twee betekent een hoge score veel
  ochtendhumeur, bij de derde juist weinig"*.
- *"Dezelfde antwoorden, andere scores"* als rubriekregel — allebei twee keer gelezen:
  op een vijfpuntsschaal is een antwoord voor hen een getal. Testlezer A: *"de persoon
  heeft niets anders gezegd, wíj hangen er een ander cijfer aan. Dat is eigenlijk
  precies het punt"* → dat punt staat er nu als handeling: *"Niemand geeft een ander
  antwoord; jij verandert alleen welke score erbij hoort."* Zo herhaalt de rubriekregel
  ook de opdracht van de kaart niet meer (testlezer B las hem twee keer).
- *"kijk hoe het diagram omklapt"* — testlezer B: *"dat is precies het beeld dat ik zelf
  had willen zien gebeuren"* → *"kijk wat er gebeurt met het diagram"*. Daarmee wijkt de
  kaart af van de opdracht ("watch the diagram fold over"): het diagram, de totalen en
  alpha staan er alle drie, maar wat er gebeurt niet.
- *"Cronbach's alpha"* als laatste woord, zonder uitleg — testlezer B wilde het als eerste
  schrappen, testlezer A schrok ervan en werd er tegelijk door getrokken (*"een
  tentamenwoord"*) → alpha blijft, met een halve zin uit het speeltje erachter.
- Ronde 2, over die halve zin. Testlezer B: *"zonder is alpha een woord dat ik moet
  kénnen, mét is het iets om naar te kíjken"*. Testlezer A: hij kalmeert, maar *"de
  halve zin die bedoeld is om mij rustig te maken, is dezelfde halve zin die mij de
  uitkomst laat voorspellen"* — wie nadenkt, raadt dat alpha stijgt. Hij blijft toch
  staan (besluit C): waar het speeltje om draait is dat alpha eerst ónder nul ligt, en
  dat verklapt hij niet. Testlezer A ging er zelf van uit dat alpha tussen 0 en 1 zit.
- *"de totalen"* — testlezer A, twee rondes: totalen van wat? → *"ieders totaal"* (het
  woord van de neerlandicus, die het eerst liet staan omdat *De totalen* in het menu van
  het speeltje staat). *"ieders totaal"* en *"op de stellingen"* kwamen na ronde 2; de
  neerlandicus las het eerste, het tweede is zijn eigen voorstel, woordelijk. Geen
  testlezer zag ze nog.
- De rubriekregel landde in ronde 2 bij testlezer A in één keer; bij testlezer B de
  tweede helft meteen en de eerste (*"Niemand geeft een ander antwoord"* — wie?) pas bij
  de kaart: *"korte hapering, geen dichtklap"*. Laten staan. De zin volgt het speeltje
  zelf: *"De antwoorden staan er nog; alleen de scores op fluiten zijn omgedraaid."*

`/power/`, `/tabellen/` en `/tables/` blijven staan waar ze stonden — die adressen
zijn eerder gedeeld en worden niet verplaatst. De speelkist linkt ernaartoe.
