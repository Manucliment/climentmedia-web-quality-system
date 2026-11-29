// Fixture de MED-03 (29-nov-2026), espejo de med03-gtag-directo: GA4 esta cargado con gtag.js, pero el evento
// solo va al dataLayer (sin reenvio a gtag) y el contenedor no lo escucha. Cargar GA4 no lo excusa: FALLO.
document.querySelector('form').addEventListener('submit', function () {
  window.dataLayer.push({ event: 'cita_enviada', formulario: 'cita' });
});
