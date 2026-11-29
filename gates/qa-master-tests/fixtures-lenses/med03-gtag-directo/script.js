// Fixture de MED-03 (29-nov-2026), la forma de una web de servicios: un ayudante local empuja al dataLayer
// y reenvia el mismo evento a GA4 con gtag('event', o.event, { send_to }). El contenedor no escucha ninguno
// de sus nombres; GA4 los recibe por gtag.js. Y data-thanks lleva el TIPO de lead, no el nombre del evento.
(function () {
  var w = window, d = document;
  w.dataLayer = w.dataLayer || [];
  function gtag() { w.dataLayer.push(arguments); }
  function push(o) {
    w.dataLayer.push(o);
    if (!w.miGA || !o || !o.event) return;
    var p = { send_to: w.miGA };
    for (var k in o) { if (k !== 'event' && Object.prototype.hasOwnProperty.call(o, k)) p[k] = o[k]; }
    gtag('event', o.event, p);
  }
  d.addEventListener('click', function (ev) {
    var el = ev.target.closest ? ev.target.closest('[data-event]') : null;
    if (el) push({ event: el.getAttribute('data-event'), location: 'section' });
  });
  var gracias = d.body.getAttribute('data-thanks');
  if (gracias) push({ event: 'lead_thanks', lead_type: gracias });
})();
