--[[
oefenboek_kaart_en.lua — de drie broertjeskaarten onder "The practice books" op het
Engelse boekoverzicht (en/book/index.qmd): welk adres, welke hreflang, en of er
"(in Dutch)" bij staat, bij elke bouw uitgerekend.

Waarom uitgerekend, en niet getikt
----------------------------------
Tot 5-12-2026 waren die drie kaarten een letterlijke kopie van "With the book" op
de Engelse plank (DUBBELINGEN.md §11, kopie 2), bewaakt door "niets — met het
oog". De kopie ontstond op 28-11 om 17:38; om 18:26 zette de JASP-landing een
Engelse kaart op de plank en raakte de kopie niet aan. Op 5-12 gebeurde het
opnieuw bij R. Twee keer stuurde het boekoverzicht een Engelse lezer naar het
Nederlands terwijl het Engels er stond (voorstel oefenboek_wegwijzer §3, P2).
Ben, 5-12-2026, op dat voorstel: "1 t/m 7 allemaal Ja!" (punt 3: de drie
broertjes blijven, met een adres dat de bouw kiest).

Dus noemt de kaart het BOEK, niet het adres, en kiest dit filter het adres uit
wat er in de bouwmap staat — zoals _tools/boek_inhoud_en.lua dat voor de
hoofdstukken doet:

  * een link met data-oefenboek="r", "jasp" of "spss";
  * bestaat en/workbooks/<boek>/index.html: daarheen, hreflang="en";
  * anders, bestaat oefenboeken/broertjes/<boek>/index.html: daarheen,
    hreflang="nl", en " (in Dutch)" in de linktekst, vóór een slotpijl "→";
  * anders blijft het adres dat in de bron staat: het VANGNET, de Engelse plank
    (../workbooks/index.qmd#with-the-book). Een lezer landt dan op de plank, nooit
    op een dode link of een link in de verkeerde taal.

Landt het Engelse SPSS-boek, dan wordt zijn kaart bij de volgende bouw Engels,
zonder dat iemand deze bladzij aanraakt.

Het label staat in een eigen span (class "cc-oefen-nl"), dezelfde vorm die
_tools/oefenwijzer.py in de hoofdstukken zet: dan zoekt een wachter naar één vorm.

Hardop, maar zonder te stoppen
------------------------------
Elke bouw meldt één regel met wat hij koos ("MELD: oefenboekkaarten ..."), ook als
alles klopt: stilte zegt niet dat er gekeken is. Een kaart die op het vangnet blijft,
of een data-oefenboek dat dit filter niet kent, meldt hij ook — en de bouw gaat door.
Het voorstel (§6.2 C): "Kan het filter een adres niet vinden, dan zegt het dat in de
uitvoer, maar het stopt de bouw niet. Stoppen doen de keuring en naar_buiten.sh
--productie." Dat doet _tools/oefenwijzer.py: R1 (een Nederlandse kaart terwijl het
Engels er is), R3 ("(in Dutch)" bij een Engels doel) en R4 (een kaart op het vangnet
terwijl er een doel is).
Bewust zonder de woorden WARN en ERROR in een melding: die leest _tools/en_bouw.py als
een fout, en dit is er geen.

Ontstaan: spoor wegwijzer_site, 5-12-2026. Getoetst door
_tools/tests/oefenboek_kaart_en_test.sh.
]]

local NAAM = "oefenboek_kaart_en.lua"
local BOEKEN = { r = "R", jasp = "JASP", spss = "SPSS" }
local VOLGORDE = { "r", "jasp", "spss" }

local function meld(tekst)
  io.stderr:write("MELD: " .. tekst .. "\n")
end

local function bestaat(pad)
  local f = io.open(pad, "rb")
  if not f then return false end
  f:close()
  return true
end

-- " (in Dutch)" als span, vóór een slotpijl als de linktekst op "→" eindigt.
local function met_label(inhoud)
  local label = pandoc.Span({ pandoc.Str("(in"), pandoc.Space(), pandoc.Str("Dutch)") },
    pandoc.Attr("", { "cc-oefen-nl" }))
  local n = #inhoud
  if n > 0 and inhoud[n].t == "Str" and inhoud[n].text == "→" then
    inhoud:insert(n, pandoc.Space())
    inhoud:insert(n, label)
    -- [..., Space, label, Space, "→"] : de spatie vóór het label stond er al
  else
    inhoud:insert(pandoc.Space())
    inhoud:insert(label)
  end
  return inhoud
end

local gekozen, vangnet, onbekend = {}, {}, {}

return {
  {
    Link = function(link)
      local boek = link.attributes["data-oefenboek"]
      if not boek then return nil end
      if not BOEKEN[boek] then
        table.insert(onbekend, boek)
        return nil
      end
      local wortel = quarto.project.directory
      if not wortel then
        table.insert(vangnet, BOEKEN[boek] .. " (geen projectmap)")
        return nil
      end
      local en = "en/workbooks/" .. boek .. "/index.html"
      local nl = "oefenboeken/broertjes/" .. boek .. "/index.html"
      if bestaat(wortel .. "/" .. en) then
        link.target = "../workbooks/" .. boek .. "/index.html"
        link.attributes["hreflang"] = "en"
        gekozen[boek] = en:gsub("index%.html$", "") .. " (Engels)"
      elseif bestaat(wortel .. "/" .. nl) then
        link.target = "../../oefenboeken/broertjes/" .. boek .. "/index.html"
        link.attributes["hreflang"] = "nl"
        link.content = met_label(link.content)
        gekozen[boek] = nl:gsub("index%.html$", "") .. " (in Dutch)"
      else
        table.insert(vangnet, BOEKEN[boek])
        gekozen[boek] = "het vangnet " .. link.target .. " (geen " .. en .. " en geen " .. nl .. ")"
      end
      return link
    end,
    Pandoc = function(doc)
      local delen = {}
      for _, b in ipairs(VOLGORDE) do
        if gekozen[b] then table.insert(delen, BOEKEN[b] .. " → " .. gekozen[b]) end
      end
      meld("oefenboekkaarten " .. NAAM .. ": " .. (#delen > 0 and table.concat(delen, ", ")
        or "geen enkele link met data-oefenboek op deze bladzij"))
      for _, b in ipairs(VOLGORDE) do
        if not gekozen[b] then
          meld("BIJ TE WERKEN: " .. NAAM .. ": geen kaart met data-oefenboek=\"" .. b .. "\" — staat hij er niet (meer)?")
        end
      end
      if #vangnet > 0 then
        meld("BIJ TE WERKEN: " .. NAAM .. ": " .. table.concat(vangnet, ", ")
          .. " blijft op het vangnet (de plank): geen Engelse en geen Nederlandse voorpagina gevonden")
      end
      if #onbekend > 0 then
        meld("BIJ TE WERKEN: " .. NAAM .. ": data-oefenboek=\"" .. table.concat(onbekend, "\", \"")
          .. "\" kent dit filter niet (r, jasp of spss); die link blijft zoals hij staat")
      end
      return doc
    end,
  },
}
