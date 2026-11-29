// Fixture de MED-03 (29-nov-2026), espejo de med03-gtag-directo: el mismo ayudante con su reenvio a gtag, pero la
// pagina no carga gtag.js con un G- propio. Ese gtag() solo empuja al dataLayer, el contenedor no escucha el
// evento, y no llega a ninguna parte: FALLO.
(function () {
  var w = window, d = document;
  function gtag() { w.dataLayer.push(arguments); }
  function push(o) {
    w.dataLayer.push(o);
    gtag('event', o.event, { send_to: 'G-NINGUNO' });
  }
  d.addEventListener('click', function (ev) {
    var el = ev.target.closest ? ev.target.closest('[data-event]') : null;
    if (el) push({ event: el.getAttribute('data-event') });
  });
})();
