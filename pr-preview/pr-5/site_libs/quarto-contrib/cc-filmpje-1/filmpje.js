/* filmpje.js — de afspeelkaart van _tools/filmpje.lua: pas bij een klik de
   speler van youtube-nocookie.com, en die klik telt als één keer afspelen.

   Spoor videopagina, opdracht goatcounter (23-12-2026). Ben: "en misschien
   goatcounter bijwerken vanweg filmpjes?". Een VOORSTEL: dit staat pas op de
   echte site als Ben ja zegt.

   WAT HET DOET. Elke kaart is een link (a.cc-filmpje-start) naar het filmpje op
   youtube-nocookie.com, met het voorplaatje uit de repo erin. Zonder JavaScript
   opent die link gewoon het filmpje. Met JavaScript:
     1. telt de klik: video/<anker>/play, waarbij <anker> het id is van de
        sectie waar de kaart in staat (#sd-gezellig, #gemiddelde-nerd,
        #sd-nerd). Niet per film getypt: wie een filmpje toevoegt onder een
        nieuwe kop met een eigen anker, krijgt vanzelf een eigen telling.
        Staat de kaart in geen sectie met een id, dan telt hij niet (en speelt
        hij wel).
     2. zet op de plek van de kaart de speler neer, met autoplay=1, zodat één
        klik genoeg is. Dezelfde iframe als vóór de kaart er was: zelfde
        adres, title, allow en referrerpolicy.
   Tot die klik vraagt de bladzij niets aan YouTube of Google: het plaatje
   komt uit videos/plaatjes/ (gemeten met _tools/filmpjes_privacymeting.py).

   WAAR HET TELT. Alleen op de echte site (countcamp.org, niet onder
   /pr-preview/): daar laadt _tools/teller.html de teller, en daar roept dit
   window.goatcounter.count aan. Overal anders (een proefdruk, broodje,
   127.0.0.1 in een toets) staat er een STUB: die telt niets, schrijft de
   telling in de console en in een klein bordje rechtsboven, en bewaart hem in
   window.ccFilmTelproef zodat _tools/tests/filmteller_browser_test.py hem kan
   lezen. Dezelfde hostregel als teller.html, met opzet letterlijk.

   Getoetst door _tools/tests/filmteller_browser_test.py (klikt in Chrome op elke
   kaart), met een mutatieproef ernaast. */
(function () {
  'use strict';
  var h = location.hostname, p = location.pathname;
  var echt = (h === 'countcamp.org' || h === 'www.countcamp.org') && p.indexOf('/pr-preview/') !== 0;

  if (!echt) {
    window.ccFilmTelproef = [];
    var bordje = null;
    window.goatcounter = {
      count: function (o) {
        window.ccFilmTelproef.push(o);
        if (window.console) console.log('[telproef, niet echt geteld] ' + o.path, o);
        if (!bordje) {
          bordje = document.createElement('div');
          bordje.className = 'cc-telproef';
          document.body.appendChild(bordje);
        }
        bordje.textContent = 'telproef, niet echt geteld: ' + o.path;
      }
    };
  }

  function anker(kaart) {
    var s = kaart.closest('section[id]');
    return s ? s.id : null;
  }

  function tel(pad, titel) {
    var pogingen = 0;
    (function probeer() {
      var gc = window.goatcounter;
      if (gc && typeof gc.count === 'function') {
        gc.count({path: pad, title: titel, event: true});
      } else if (++pogingen < 40) {
        // count.js laadt async; wie snel klikt, is er eerder dan de teller.
        setTimeout(probeer, 250);
      }
    })();
  }

  function speel(kaart) {
    var vak = kaart.parentNode;
    var id = vak.getAttribute('data-filmpje');
    var titel = vak.getAttribute('data-titel') || '';
    var naam = anker(vak);
    if (naam) tel('video/' + naam + '/play', titel);
    var f = document.createElement('iframe');
    f.src = 'https://www.youtube-nocookie.com/embed/' + id + '?autoplay=1';
    f.title = titel;
    f.setAttribute('frameborder', '0');
    f.setAttribute('allow', 'accelerometer; autoplay; clipboard-write; encrypted-media; gyroscope; picture-in-picture');
    f.setAttribute('referrerpolicy', 'strict-origin-when-cross-origin');
    f.setAttribute('allowfullscreen', '');
    vak.replaceChild(f, kaart);
    f.focus();
  }

  document.addEventListener('click', function (e) {
    var kaart = e.target.closest ? e.target.closest('a.cc-filmpje-start') : null;
    // Met Ctrl, Cmd of Shift, of met de middelste knop: gewoon de link volgen
    // (een nieuw tabblad); dat telt niet.
    if (!kaart || e.button !== 0 || e.ctrlKey || e.metaKey || e.shiftKey) return;
    e.preventDefault();
    speel(kaart);
  });
})();
