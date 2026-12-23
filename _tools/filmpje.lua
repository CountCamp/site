--[[
filmpje.lua — een YouTube-filmpje op de site, of een kaart zolang het er nog niet is.

    {{< filmpje YT_SD_GEZELLIG titel="De standaardafwijking: van gokfout naar liniaaltje" >}}
    {{< filmpje dQw4w9WgXcQ   titel="..." >}}

Een bladzij zet dit aan in haar eigen kop (`shortcodes: [../_tools/filmpje.lua]`),
niet in _quarto.yml: alleen videos/index.qmd gebruikt het (23-12-2026, spoor
videopagina).

Waarom niet Quarto's eigen {{< video >}}
----------------------------------------
1. Quarto 1.9.38 maakt van youtube-nocookie.com stilzwijgend youtube.com.
   Gemeten in een wegwerpbouw (23-12-2026): {{< video
   https://www.youtube-nocookie.com/embed/abcdefghijk >}} gaf
   src="https://www.youtube.com/embed/abcdefghijk". youtube-nocookie.com is
   YouTube's "privacy-enhanced mode": volgens YouTube zelf bewaart het niets
   over een bezoeker zolang die niet afspeelt. Dat is minder, niet niets:
   Stefan Judis zag vóór het afspelen al een localStorage-regel van youtube.com
   (stefanjudis.com/notes/the-lie-of-youtubes-privacy-enhanced-embed-mode).
   Wie het zeker wil weten, kijkt in de browser na het openen van de bladzij.
2. Zolang een filmpje nog niet geüpload is, staat er een merk in plaats van een
   ID. Met {{< video >}} gaf dat een speler met een foutmelding erin.

Wat het doet
------------
- Eerste argument begint met YT_ (alleen hoofdletters, cijfers en _): nog niet
  geüpload. Het zet een kaart neer, even groot als de speler, met het merk
  <MERK>_NOG_KIEZEN erin. Dat merk ziet _tools/invulwacht.py in de gebouwde
  site: een proefdruk laat hem door en noemt hem, een echte bouw zakt erop. Zo
  kan de bladzij niet live gaan met een lege plek waar een film hoort.
- Eerste argument is een YouTube-ID (11 tekens: letters, cijfers, - en _): een
  AFSPEELKAART in dezelfde omhulling als {{< video >}}
  (div.quarto-video.ratio.ratio-16x9), dus met dezelfde maten. De kaart is een
  link naar het filmpje op youtube-nocookie.com, met het voorplaatje uit de
  repo erin (videos/plaatjes/<ID>.jpg, of plaatje="..."; ophalen met
  _tools/filmplaatjes.py) en een afspeelknop. Pas bij een klik zet
  _tools/filmpje.js er de speler neer (autoplay=1), en die klik telt als één
  keer afspelen (video/<anker>/play). Tot die klik vraagt de bladzij niets aan
  YouTube. Ontbreekt het plaatje, dan geeft de bouw een WARN en staat er een
  donker vlak met de knop.
  (Opdracht goatcounter, 23-12-2026; een voorstel voor Ben. Daarvóór stond hier
  meteen de speler, en die haalde bij het openen van de bladzij al van alles bij
  YouTube en Google en schreef in de localStorage van de bezoeker; hoeveel,
  meet _tools/filmpjes_privacymeting.py.)
- Iets anders (een hele link, een tikfout), of geen `titel`: ook een kaart, met
  FILMPJE_ONLEESBAAR_NOG_KIEZEN of FILMPJE_TITEL_NOG_KIEZEN, en een WARN in de
  uitvoer van Quarto die zegt wat er moet staan. Dus nooit een kapotte speler,
  en een echte bouw zakt erop, net als op een merk.
  Waarom niet gewoon error(): in een shortcode is dat in Quarto 1.9.38 NIET
  fataal. Gemeten 23-12-2026 in een wegwerpbouw: de uitvoer zei "ERROR
  (../_tools/filmpje.lua:83) ... is geen YouTube-ID", quarto render eindigde
  met 0, en in de bladzij stond een speler met de hele link achter /embed/.
  Ook schone_bouw.py laat zo'n ERROR-regel door. Dezelfde keuze als het
  agenda-sjabloon: een onleesbare vorm wordt een merk (PRIJS_ONLEESBAAR_NOG_KIEZEN).

`titel` wordt het aria-label van de kaart ("Afspelen: <titel>") en, na de
klik, de title van de iframe (filmpje.js leest hem uit data-titel): dat leest
een schermlezer voor, en zonder title meldt hij alleen "frame". Na de bouw staat een < daarin weer als <
(Quarto schrijft de bladzij opnieuw uit, en in een attribuut tussen
aanhalingstekens hoeft alleen & en " geëscapet); dat is geldige HTML.

referrerpolicy (nu in filmpje.js, op de iframe die na de klik komt) staat erbij omdat YouTube sinds 2025 een speler zonder Referer
weigert: "Error 153 Video player configuration error" (Simon Willison,
til.simonwillison.net/youtube/fixing-153-embed, 1-12-2025: Django's standaard
Referrer-Policy same-origin brak zijn embeds). strict-origin-when-cross-origin is ook wat een browser
zonder opgave kiest; hier staat het zodat een site-breed no-referrer (dat er nu
niet is: nagemeten in _quarto*.yml, styles.css en _tools/, 23-12-2026) deze
speler niet stil breekt.

Getoetst door _tools/tests/filmpje_test.sh.
]]

local function html_veilig(s)
  return (s:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"):gsub('"', "&quot;"))
end

local function blok(html, context)
  if context == "inline" then
    return pandoc.RawInline("html", html)
  end
  return pandoc.RawBlock("html", html)
end

-- Een kaart op de plek van de speler, even groot, met het merk erin.
local function kaart(zin, merk, context)
  return blok(
    '<div class="quarto-video ratio ratio-16x9 cc-filmpje-wacht">'
      .. '<div class="cc-card d-flex flex-column align-items-center justify-content-center text-center">'
      .. "<p>" .. zin .. "</p>"
      .. "<p><code>" .. merk .. "</code></p>"
      .. "</div></div>",
    context)
end

return {
  ["filmpje"] = function(args, kwargs, meta, raw_args, context)
    local id = args[1] and pandoc.utils.stringify(args[1]) or ""
    local titel = kwargs["titel"] and pandoc.utils.stringify(kwargs["titel"]) or ""
    if titel == "" then
      quarto.log.warning("filmpje: '" .. id .. "' heeft geen titel. Zet er titel=\"...\" bij; "
        .. "die leest een schermlezer voor.")
      return kaart("Dit filmpje heeft nog geen titel voor de schermlezer.", "FILMPJE_TITEL_NOG_KIEZEN", context)
    end

    if id:match("^YT_[A-Z0-9_]+$") and #id ~= 11 then
      return kaart("Dit filmpje staat hier nog niet.", id .. "_NOG_KIEZEN", context)
    end

    if not (#id == 11 and id:match("^[A-Za-z0-9_-]+$")) then
      quarto.log.warning("filmpje: '" .. id .. "' is geen YouTube-ID. Zet alleen de 11 tekens na "
        .. "youtu.be/ of watch?v= neer, of laat het merk (YT_...) staan zolang het ID er "
        .. "nog niet is.")
      return kaart("Wat hier in de bron staat, is geen YouTube-ID.", "FILMPJE_ONLEESBAAR_NOG_KIEZEN", context)
    end

    -- De afspeelkaart (opdracht goatcounter, 23-12-2026): het voorplaatje uit de
    -- repo met een knop, en pas na een klik de speler; zie de kop hierboven en
    -- _tools/filmpje.js. Het script komt mee op elke bladzij met een filmpje.
    quarto.doc.add_html_dependency({
      name = "cc-filmpje",
      version = "1",
      scripts = { { path = "filmpje.js", afterBody = true } },
    })
    -- Let op: een kwarg die er niet staat, is in een Quarto-shortcode een LEGE
    -- tekst en geen nil (gemeten 23-12-2026: `kwargs["plaatje"] and ... or ...`
    -- gaf src="", en de controle hieronder keek toen naar de map zelf).
    local plaatje = pandoc.utils.stringify(kwargs["plaatje"] or "")
    if plaatje == "" then plaatje = "plaatjes/" .. id .. ".jpg" end
    local bron = quarto.doc.input_file and (pandoc.path.directory(quarto.doc.input_file) .. "/" .. plaatje) or nil
    if bron then
      local f = io.open(bron, "rb")
      if f then f:close() else
        quarto.log.warning("filmpje: het voorplaatje " .. plaatje .. " voor " .. id .. " ontbreekt. "
          .. "Haal het met: python3 _tools/filmplaatjes.py")
      end
    end
    local t = html_veilig(titel)
    return blok(
      '<div class="quarto-video ratio ratio-16x9 cc-filmpje" data-filmpje="' .. id .. '" data-titel="' .. t .. '">'
        .. '<a class="cc-filmpje-start" href="https://www.youtube-nocookie.com/embed/' .. id .. '"'
        .. ' aria-label="Afspelen: ' .. t .. '">'
        .. '<img src="' .. html_veilig(plaatje) .. '" alt="" loading="lazy" decoding="async">'
        .. '<span class="cc-filmpje-knop" aria-hidden="true"></span>'
        .. "</a></div>",
      context)
  end,
}
