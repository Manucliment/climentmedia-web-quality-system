/* =============================================================================
 *  measure-screens.js — GATE de densidad y de CTAs
 * =============================================================================
 *  Se pega en la consola del navegador, o se ejecuta con el javascript_tool del
 *  panel. Devuelve VEREDICTO: PASA o FALLA.
 *
 *  POR QUE EXISTE
 *  --------------
 *  Manuel, 7-ago-2026: «el tema de desborde de las secciones para que encajen
 *  con una pantalla impresa en PC o en tlf no lo has cumplido en ninguna web,
 *  es muy importante que lo tengas siempre en cuenta y tambien la prioridad de
 *  CTAs y distribucion».
 *
 *  Tenia razon, y lo peor no era el fallo: era que NUNCA LO HABIA MEDIDO. No
 *  hay ninguna comprobacion en el QA que mire cuanto ocupa una seccion ni donde
 *  caen los botones. Un checklist que no lo pregunta nunca lo encuentra.
 *
 *  Medido el 7-ago a 1280x720:
 *    site-a.example   8,2 pantallas · 2 secciones desbordan · 3 CTA, TODOS en el hero
 *    site-d    3,2 pantallas · 0 desbordan · 4 CTA repartidos        <- el unico que cumple
 *    site-c   17,9 pantallas · prosa lineal sin secciones · 32 de 39 bloques sin CTA
 *
 *  LA CAUSA RAIZ, para no repetirla: BC cumple porque se construyo desde una
 *  spec con secciones definidas. Site C falla porque reproduce la prosa lineal de
 *  su WordPress. **Fidelidad al CONTENIDO no es fidelidad a la MAQUETA.** Al
 *  migrar se conservan los textos; la estructura se rehace.
 * ========================================================================== */
(() => {
  const vh = innerHeight, vw = innerWidth;

  // ⚠️ NO se asume <section>: Site C usa <p> y <figure> sueltos colgando de <main>
  // y un selector de 'section' solo cubria el 12% de la pagina. Se miran los
  // hijos DIRECTOS del contenedor principal, sea cual sea la etiqueta.
  const main = document.querySelector('main') || document.body;
  // 27-oct-2026 · «btn» no es subcadena de «button»: los temas de Shopify (Horizon y casi todos) llaman a sus botones
  // class="button", y una portada con sus CTA daba «3,1 pantallas sin un solo CTA» en falso (trampa de diseño E1). Se
  // reconocen tambien `button`, `role=button` e `input[type=submit]`. Un <button> a secas NO cuenta: el del menu o el de
  // un acordeon no llevan a convertir.
  // 26-dic-2026 · UN <button> CON CLASE DE BOTON QUE ABRE EL FORMULARIO ES UN CTA. `a[class*=btn]` contaba y
  //  `button[class*=btn]` no: una guia con cuatro botones «Recibela en tu correo» (abren el paso 1 en el sitio, sin
  //  navegar) daba «7,9 pantallas sin un solo CTA». Fuera los conmutadores (aria-expanded) y las pestanas, como en
  //  `eleccion`. Banco: f46 PASA (FALLA con el gate de antes); f47, los mismos botones con aria-expanded, FALLA.
  const BTN_CLASE = "button[class*=btn]:not([aria-expanded]):not([role=tab])";
  const CTA = 'a.btn,button.btn,a[class*=btn],' + BTN_CLASE + ',a[class*=cta],a[href*="wa.me"],' +
              'a[href*="whatsapp"],a[href^="tel:"],button[type=submit],form,' +
              'a[class*=button],button[class*=button],[role=button][href],input[type=submit]';

  // 🔴 18-ago-2026 · QUE ES UN "BLOQUE" CUANDO EL BLOQUE ES UNA LISTA.
  // Medidos los 19 moldes de blueprint/moulds/ a 390x844 en el servidor
  // (innerWidth 390, coincide:true en los 19): DIEZ pasan de una pantalla con
  // su propio contenido de ejemplo. Pero al bajar un nivel, NINGUNA de sus
  // unidades lo hace: par-alterno son 3 filas de 625/582/556 px (0,74 · 0,69 ·
  // 0,66 pantallas), la rejilla son 6 tarjetas, la escalera son 3 planes.
  // Lo que desborda es SIEMPRE la suma, nunca la pieza.
  //
  // Asi que la regla, tal como estaba escrita, decia en realidad «ninguna
  // seccion puede tener mas de dos ideas» — y eso choca de frente con
  // 09-tipos-de-pagina §2.1, que manda una `oferta` de 3 a 6 elementos en UNA
  // seccion. Dos documentos canonicos pidiendo cosas incompatibles: usar el
  // repertorio que la skill obliga a usar ponia en rojo el gate que la misma
  // skill obliga a pasar. En la prueba de site-f costo 21/24 -> 17/24.
  //
  // El motivo del umbral era «si no cabe de un vistazo, no se lee: se hojea».
  // En una LISTA hojear es el comportamiento correcto: para eso es una lista.
  // En un muro de prosa, hojear es perderse. Por eso ahora se mide la UNIDAD
  // —la pieza repetida— y se deja un tope aparte para el contenedor.
  const altoDe = c => c.getBoundingClientRect().height;
  // Una UNIDAD es una pieza repetida Y ESTRUCTURADA: la fila de un par-alterno,
  // una tarjeta, un plan, una fila de tabla. Ocho <p> seguidos tambien se
  // repiten, y NO son unidades: son un muro de prosa, que es justo lo que este
  // gate existe para cazar (Site C: 39 bloques de <p> y <figure> sueltos). El
  // discriminador es el mismo que usa structure-gate.js en esProsa(): la pieza
  // tiene estructura propia —dos hijos o un titular— o no cuenta.
  const estructurada = c => {
    if (c.tagName === 'P') return false;          // un parrafo NUNCA es una unidad
    let n = c, v = 0;
    while (n.children.length === 1 && v++ < 4) n = n.children[0];   // li > figure > ...
    return n.children.length >= 2 ||
           !!c.querySelector('h1,h2,h3,h4,h5,h6,img,picture,figure,video,svg,table');
  };
  const unidadesDe = (el) => {
    let n = el;
    for (let vueltas = 0; vueltas < 8; vueltas++) {
      const hijos = [...n.children].filter(c => altoDe(c) > 20);
      if (!hijos.length) break;
      const forma = c => c.tagName + '.' + ((c.className || '') + '').split(' ')[0];
      const grupos = {};
      for (const c of hijos) { const k = forma(c); (grupos[k] = grupos[k] || []).push(c); }
      const buenos = Object.values(grupos)
        .filter(g => g.length >= 2 && g.filter(estructurada).length >= g.length / 2);
      if (buenos.length) return buenos.flat();
      // Sin repeticion util: se baja por el hijo que se lleva el grueso del alto
      // (el h2 y el subtitulo son cromo; la lista esta dentro de UN contenedor).
      const mayor = hijos.reduce((a, b) => (altoDe(b) > altoDe(a) ? b : a));
      if (altoDe(mayor) < altoDe(n) * 0.55) break;   // ninguno domina: el bloque es la unidad
      n = mayor;
    }
    return [el];
  };

  // ── LA MEDIDA CANDIDATA · «el tramo mas largo sin una parada» ──────────────
  //  El umbral del 55% de arriba me lo invente yo, y en la web de prueba produjo
  //  CINCO acusaciones falsas: una seccion de h2 + subtitulo + parrafo + lista de
  //  4 tarjetas + CTA, donde la lista es el 52% del alto. Por tres puntos el
  //  detector se rinde y declara «el bloque entero es la unidad» -- cuando ninguna
  //  pieza de esa seccion pasa de 136 px.
  //
  //  El motivo del umbral era: «si no cabe de un vistazo, no se lee: se hojea».
  //  Entonces lo que hay que medir no es el tamano de la pieza, es **cuanto se
  //  recorre sin encontrar donde pararse**. Una parada es un titular, un item de
  //  lista, una imagen, una fila de tabla, un boton. Un parrafo NO lo es.
  //  Se calcula aqui para poder comparar las dos medidas sobre el mismo parque
  //  antes de cambiar el veredicto. Si la nueva es estrictamente mejor, sustituye.
  //  QUE CUENTA COMO PARADA, decidido por principio y ANTES de mirar si conviene:
  //  cualquier elemento que le da al ojo un sitio donde aterrizar. Titulares,
  //  items de lista, medios, filas de tabla, terminos de definicion, botones,
  //  resumenes de acordeon **y los campos de un formulario con su etiqueta** --
  //  un formulario no se hojea, se rellena, y se recorre por sus etiquetas
  //  exactamente igual que una lista por sus items.
  //  Un PARRAFO no es una parada. Ahi esta toda la regla.
  //
  //  🔴 27-sep-2026 · FALTABA `blockquote`, y por el principio de arriba es una
  //     parada: una cita es un bloque APARTADO -sangrado o con filete, y el
  //     navegador ya la sangra sin CSS-, de la misma familia que `figure`, que si
  //     estaba. Se anade sin aflojar nada que ya se mida: la parada es el BORDE
  //     SUPERIOR del elemento, asi que una cita que envuelve un muro de parrafos
  //     sigue dando su tramo entero (caso f12 del banco).
  //     Y lo que NO cambia, a proposito: un <p> con estilo de cita sigue sin ser
  //     parada (caso f11, gemelo de f10). Es la misma linea que f8/f9: el ojo
  //     aterriza donde la ESTRUCTURA lo dice, no donde la hoja de estilo lo
  //     pinta, porque el estilo se le pone a cualquier cosa (07-trampas §66).
  //     Medido en una web de una pagina (site-g) a 390x844: su «cita destacada»
  //     era un <p class>, y con esta linea el tramo sigue en 856 px. Esta linea
  //     no la aprueba; un <h3> que parta la historia, si (467 px).
  const PARADA = 'h1,h2,h3,h4,h5,h6,li,img,picture,figure,blockquote,svg,video,tr,dt,' +
                 'button,summary,label,input,select,textarea';
  //  🔴 14-nov-2026 · Y UN ENLACE CON FORMA DE BOTON. La lista contaba `button` y `svg`, pero no un `a.btn`: en los
  //     articulos de una tienda Shopify un «Ver los kits» entre tramos solo partia el tramo si llevaba una flecha
  //     SVG dentro (su repo, _medicion/cta-blog-20261112/qa-v3.txt). Es un boton, y la regla ya dice que un boton
  //     es una parada. Va con el mismo selector de CTA de arriba, menos lo que solo es un enlace de texto (tel:, wa.me,
  //     un form entero), y FUERA de un <p>: un enlace dentro de un parrafo se lee con el parrafo (una web de cliente, 10-nov: los
  //     botones a mitad de tramo dentro de <p> no partian nada, y asi sigue). Casos f27 y f28 del banco.
  const PARADA_CTA = 'a.btn,a[class*=btn],' + BTN_CLASE + ',a[class*=cta],a[class*=button],[role=button][href]';
  const esParada = (e) => !e.matches(PARADA_CTA) || !e.closest('p');
  const tramoSinParada = (el) => {
    const r0 = el.getBoundingClientRect();
    const tops = [...el.querySelectorAll(PARADA + ',' + PARADA_CTA)].filter(esParada)
      .map(e => e.getBoundingClientRect())
      .filter(r => r.height > 4)
      .map(r => r.top - r0.top)
      .filter(t => t >= 0 && t <= r0.height)
      .sort((a, b) => a - b);
    const puntos = [0, ...tops, r0.height];
    let peor = 0;
    for (let i = 1; i < puntos.length; i++) peor = Math.max(peor, puntos[i] - puntos[i - 1]);
    return Math.round(peor);
  };

    // 🔴 19-ago-2026 · UN ENVOLTORIO DE MAQUETA ESCONDIA LAS SECCIONES.
    // `main.children` daba por bloque cada hijo directo, y una web que envuelve
    // sus secciones en un <div class="env"> -legitimo, es un contenedor de
    // ancho- convertia DIEZ secciones en UN bloque de 12,8 pantallas. Medido:
    // la home de site-c emitia 11 data-sec y el gate veia 1; su /contacto, 0 de 5.
    // El gate acusaba a la web de un bloque gigante que no existe.
    // Se desciende SOLO cuando el hijo no es una seccion Y contiene 2 o mas
    // [data-sec]: asi no puede dispararse en una pagina que no declara roles
    // -que son 3 de las 6 webs- ni partir un bloque que de verdad es uno.
    // 🔴 3-nov-2026 · Y EL ENVOLTORIO SIN data-sec. Una ficha de producto metia la
    // pagina entera en <main><div id="product">: galeria con la compra, historia y
    // relacionados -dos <section> y un contenedor-, y el gate veia UN bloque de 5,2
    // pantallas a 390 (3,4 a 1298) y lo acusaba como «contenedor de mas de 3». El
    // tope del contenedor es para una seccion que es una pagina dentro de la pagina,
    // no para la pagina. Se baja un nivel SOLO si ese hijo es el UNICO de <main> y
    // tiene 2 o mas hijos DIRECTOS que son secciones (<section>, <article> o
    // [data-sec]). Asi una <section> sola llena de tarjetas -f4, doce unidades en
    // cinco pantallas- sigue siendo un bloque y sigue cayendo por el tope.
    // 🔴 14-nov-2026 · UN CTA QUE NO SE VE NO CORTA NADA. `ctas` era `querySelectorAll(CTA).length`: un boton con
    // display:none partia un tramo «sin CTA» que el visitante recorre entero. En el listado del blog de una tienda Shopify, a
    // 1298, 2 de los 5 botones van ocultos a proposito y el gate veia 1 CTA en cada bloque (su repo,
    // _medicion/cta-listado-20261112/). Se cuentan los que miden algo y no van con visibility:hidden, como las
    // paradas (height > 4). Caso f26 del banco.
    const seVe = (e) => { const r = e.getBoundingClientRect();
      return r.height > 4 && r.width > 4 && getComputedStyle(e).visibility !== 'hidden'; };
    const esSeccion = c => /^(SECTION|ARTICLE)$/.test(c.tagName) || c.hasAttribute('data-sec');
    // 🔴 5-nov-2026 · Y CON UN HERMANO. La misma ficha con un bloque de texto propio
    // al lado (<main><div id="product">…</div><section>…</section></main>, fuera
    // del envoltorio para que la hidratacion no lo pise) volvia a dar UN bloque de
    // 3,4 pantallas a 1298: la regla exigia que el envoltorio fuera el UNICO hijo de
    // <main>. Lo que hace envoltorio a un hijo es no ser seccion y tener 2 o mas
    // secciones directas, no estar solo: se baja un nivel en CADA hijo asi. Una
    // <section> sola llena de tarjetas sigue siendo un bloque (f4, f20, f22).
    const esEnvoltorio = c => !esSeccion(c) && [...c.children].filter(esSeccion).length >= 2;
    // 🔴 7-dic-2026 · Y CUATRO ENVOLTORIOS ABAJO. La regla del 19-ago encontraba las [data-sec] a cualquier profundidad
    // (querySelectorAll) pero bajaba UN nivel. Un constructor de paginas (Elementor) mete el texto de un articulo en
    // contenedor > interior > widget > cuerpo, y con las secciones marcadas en el cuerpo el bloque seguia siendo el
    // contenedor entero (7 pantallas en una tienda de cliente, 7-dic). Se baja por cada envoltorio que las contiene hasta
    // llegar a ellas; un hijo sin [data-sec] dentro sigue siendo un bloque, y una [data-sec] gigante sigue cayendo (f35).
    const abrir = c => (!c.hasAttribute('data-sec') && c.querySelectorAll('[data-sec]').length >= 2)
      ? [...c.children].flatMap(abrir) : [c];
    const hijosReales = [...main.children].flatMap(c => esEnvoltorio(c) ? [...c.children] : [c]).flatMap(abrir);
    // 🔴 26-dic-2026 · UN LISTADO EN EL QUE CADA UNIDAD LLEVA SU BOTON. El tope del contenedor (abajo) es para la seccion
    //  que es una pagina dentro de la pagina: f4, f20 y f22, doce unidades sin un solo enlace. Una rejilla de producto de
    //  una tienda de cliente (24 a 32 tarjetas, cada una con su boton, 3,5 a 6,8 pantallas a 390, el tramo mas largo sin
    //  parada en 0,31) caia igual, y para pasar habia que partirla en rejillas de menos de 3 pantallas: una seccion que la
    //  anatomia no pide y que quien llega no ve [trap:design-E4]. En una lista hojear es lo correcto (18-ago, arriba), y
    //  aqui no se recorre nada sin tener donde pulsar. Queda fuera del tope SOLO si se cumplen las tres:
    //    · tiene 2 o mas unidades (no «el bloque es la unidad») y CADA una lleva un CTA que se ve;
    //    · el tramo sin parada no pasa de 1 pantalla;
    //    · lo que no son unidades (cabecera, filtros, texto) cumple el tope de siempre, 3 pantallas: dos tarjetas con
    //      boton al final de un texto mas largo no hacen de la seccion un listado. (Primero fue 1 pantalla; la categoria
    //      de la tienda lleva 1,16 de filtros y cabecera, y el tope de 1 no tiene otra razon que ser un numero redondo.)
    //  Banco: f41 PASA (24 tarjetas con boton) y f44 (una de ellas, tarjeta-enlace con su boton en un span); f42 (la mitad
    //  sin boton), f43 (dos tarjetas y texto largo) y f45 (tarjetas que son un <a> sin boton) FALLAN, y
    //  f4, f20, f22 y f35 siguen cayendo. Lo largo de la pagina lo sigue midiendo el techo de pantallas.
    //  Una tarjeta que es entera un enlace y pinta su boton en un <span class="..cta.."> lleva su CTA (la tarjeta «a medida»
    //  de la misma tienda: el selector CTA mira la clase del <a>, no la del span). Un <a> a secas, sin ese boton, no (f45).
    const BOTON_PINTADO = '[class*=cta],[class*=btn],[class*=button]';
    const conCTA = x => (x.matches(CTA) && seVe(x)) || [...x.querySelectorAll(CTA)].some(seVe) ||
      (x.matches('a[href]') && seVe(x) && [...x.querySelectorAll(BOTON_PINTADO)].some(seVe));
    const listadoDe = (s, u) => {
      if (u.length < 2 || u.includes(s) || !u.every(conCTA)) return { listado: false };
      const top0 = s.getBoundingClientRect().top;
      const tramos = u.map(e => e.getBoundingClientRect()).filter(r => r.height > 4)
        .map(r => [r.top - top0, r.bottom - top0]).sort((a, b) => a[0] - b[0]);
      let cubierto = 0, ini = null, fin = null;
      for (const [a, b] of tramos) {        // la union de las unidades; el hueco entre filas (<= 48 px) cuenta como suyo
        if (fin !== null && a <= fin + 48) { fin = Math.max(fin, b); continue; }
        if (fin !== null) cubierto += fin - ini;
        ini = a; fin = b;
      }
      if (fin !== null) cubierto += fin - ini;
      const restoPx = Math.max(0, Math.round(s.getBoundingClientRect().height - cubierto));
      return { listado: true, restoPx };
    };
    const bloques = hijosReales
    .map((s, i) => {
      const px = Math.round(s.getBoundingClientRect().height);
      const h = s.querySelector('h1,h2,h3');
      const u = unidadesDe(s);
      const uPx = Math.max(...u.map(e => Math.round(e.getBoundingClientRect().height)));
      return {
        n: i + 1,
        que: (h ? h.innerText : s.tagName.toLowerCase() + '.' + (s.getAttribute('class') || '').split(' ')[0]).slice(0, 44),
        px,
        pantallas: +(px / vh).toFixed(2),
        unidades: u.length,
        unidadPx: uPx,
        unidadPantallas: +(uPx / vh).toFixed(2),
        tramoPx: tramoSinParada(s),
        tramoPantallas: +(tramoSinParada(s) / vh).toFixed(2),
        ctas: [...s.querySelectorAll(CTA)].filter(seVe).length,
        ...listadoDe(s, u),
      };
    })
    .filter(b => b.px > 40);

  // 🔴 14-nov-2026 · EL ALTO DE LA PAGINA, DE LO QUE SE DESPLAZA. En Horizon (Shopify) html y body van a 100dvh con
  // overflow:hidden y se mueve .page-wrapper: body.scrollHeight daba una pantalla en una pagina de diez, y el techo de
  // pantallas no podia caer nunca (memoria shopify-horizon-scroll-y-fondo-hermano). Se toma el mayor entre el body y
  // el primer antepasado de <main> que se desplaza. Caso f29 del banco.
  let caja = main.parentElement;
  while (caja && caja !== document.body && caja !== document.documentElement &&
    !(caja.scrollHeight > caja.clientHeight + 50 && /(auto|scroll|overlay)/.test(getComputedStyle(caja).overflowY))) caja = caja.parentElement;
  const alto = Math.round(Math.max(document.body.scrollHeight,
    caja && caja !== document.body && caja !== document.documentElement ? caja.scrollHeight : 0));
  // 🔴 18-ago-2026 (segunda vuelta del mismo dia) · EL VEREDICTO PASA A SER EL TRAMO.
  //  La medida de la UNIDAD -de esta misma manana- quito 8 acusaciones falsas de
  //  los moldes, pero produjo CINCO nuevas en la web de prueba: dependia de que el
  //  hijo mas alto pasara del 55% del bloque, y una seccion normalita
  //  -h2 + subtitulo + parrafo + lista de 4 tarjetas + CTA- deja la lista en el 52%.
  //  Por tres puntos declaraba «el bloque entero es la unidad» sobre una seccion
  //  cuya pieza mas alta son 136 px. Un umbral inventado por mi.
  //
  //  Comparadas las dos sobre el MISMO parque antes de cambiar nada:
  //    · 5 fixtures   identicas (los 3 muros caen, los 2 buenos pasan)
  //    · 19 moldes    todos por debajo de 1 con las dos
  //    · 12 paginas   la nueva quita 4 falsas y encuentra UNA de verdad
  //                   (/contact/, 1036 px seguidos de formulario sin una parada)
  //  Estrictamente mejor: menos falsas y una verdadera mas. Por eso sustituye.
  //  `unidadPantallas` se sigue publicando, como informacion, no como veredicto.
  const desbordan = bloques.filter(b => b.tramoPantallas > 1);
  // El contenedor tiene su propio tope: una seccion de mas de 3 pantallas en
  // movil es una pagina dentro de la pagina. Anclado a site-d, el unico sitio
  // que paso este gate a la primera: su pagina ENTERA son 3,2 pantallas.
  //  26-dic-2026: menos el listado con un boton en cada unidad (ver listadoDe, arriba).
  const esListado = b => b.listado && b.tramoPantallas <= 1 && b.restoPx <= 3 * vh;
  const gigantes = bloques.filter(b => b.pantallas > 3 && !esListado(b));
  const listadosLargos = bloques.filter(b => b.pantallas > 3 && esListado(b));
  const sinCTA = bloques.filter(b => b.ctas === 0);
  const totalCTA = bloques.reduce((a, b) => a + b.ctas, 0);

  // La distancia mas larga que recorre alguien sin encontrar nada que pulsar.
  let racha = 0, peorRacha = 0, pxRacha = 0, peorPx = 0;
  for (const b of bloques) {
    if (b.ctas === 0) { racha++; pxRacha += b.px; if (pxRacha > peorPx) { peorPx = pxRacha; peorRacha = racha; } }
    else { racha = 0; pxRacha = 0; }
  }

  // -- EL LIMITE DE ALTURA CUENTA PALABRAS (19-ago-2026) ---------------------
  //  Era un 6 fijo, y ese 6 estaba anclado a la portada de site-d, que
  //  tiene 206 PALABRAS. Medido el 19-ago a 390px sobre paginas vivas:
  //
  //      pagina                          px   palabras   px/palabra
  //      site-d /tratamientos        1353         39        34,7
  //      site-d /                    3417        206        16,6
  //      climentmedia /                5612        519        10,8
  //      site-c /tarot       11217       1157         9,7
  //
  //  O sea: la pagina de site-c que FALLABA es la MAS DENSA de las cuatro. El 6
  //  fijo no medía maqueta, medía cuanto texto trae la pagina -y eso es una
  //  decision editorial del cliente, no un defecto nuestro-. Y no habia forma de
  //  arreglarlo: ninguna reordenacion quita texto.
  //
  //  El coste marginal de una palabra se saca de DOS paginas del MISMO sitio, que
  //  comparten tipografia: site-d 12,4 px/palabra (68 por pantalla) y site-c 8,8
  //  (96 por pantalla). Se toma 80 por pantalla, que deja a los dos dentro de un
  //  20%. El techo fisico -una pantalla de movil LLENA de texto- son ~195, asi que
  //  80 es holgado a proposito: una pagina real alterna texto con titulares,
  //  imagenes y aire.
  //
  //  Las primeras 400 palabras van dentro del colchon de 6 pantallas, que es lo
  //  que cuestan cabecera, hero y pie mas algo de contenido.
  //
  //  Se cuentan las palabras VISIBLES (innerText): lo que esta plegado en un
  //  acordeon no ocupa alto, asi que tampoco compra allowance.
  //
  //  🔴 1-nov-2026 · Y EL PRESUPUESTO TIENE TECHO. Sin el, el limite crecia una
  //  pantalla por cada 80 palabras SIN FIN: una pagina de 2.000 palabras tenia
  //  derecho a 26 pantallas, y una web de reservas paso este gate con paginas en
  //  las que el boton quedaba a muchas pantallas de cualquier visitante. Que el
  //  texto sea decision del cliente justifica no castigar la densidad; no
  //  justifica una pagina que nadie recorre. El techo es el DOBLE del colchon (12):
  //  a partir de ahi lo que sobra no es maqueta que se aprieta, es una pagina que
  //  se parte en dos (o un acordeon, que no ocupa alto y tampoco compra
  //  presupuesto, ver arriba).
  const PALABRAS_GRATIS = 400;
  const PALABRAS_POR_PANTALLA = 80;
  const TOPE_PANTALLAS = 12;
  const raizTexto = document.querySelector("main") || document.body;
  const textoVisible = (raizTexto.innerText || "").replace(/\s+/g, " ").trim();
  const palabras = textoVisible ? textoVisible.split(" ").length : 0;
  const limiteSinTope = 6 + Math.max(0, palabras - PALABRAS_GRATIS) / PALABRAS_POR_PANTALLA;
  // 🔴 14-nov-2026 · EL TECHO NO VA CON UNA PAGINA LEGAL. Una politica de privacidad a 12,0 pantallas a 390, a la que la
  //  ley le sigue pidiendo texto (novedades, registro), solo podia caber recortando texto legal publicado. El techo existe
  //  para la pagina que vende y que nadie recorre hasta el boton; una politica no vende ni tiene boton (las reglas de CTA
  //  ya no van con ella, ver abajo). Lo que la sigue midiendo es el presupuesto POR PALABRAS, que caza el aire (f33), y la
  //  densidad: unidades y contenedor. El tipo se lee como abajo: declarado en <main>, o la ruta.
  const esLegal = ((document.querySelector("main") || { getAttribute: () => null }).getAttribute("data-tipo")
    || (/legal|privac|cookie|condi|terms|mentions|aviso/.test(location.pathname.toLowerCase()) ? "legal" : "")) === "legal";
  const limitePantallas = esLegal ? limiteSinTope : Math.min(TOPE_PANTALLAS, limiteSinTope);
  // 🔴 26-dic-2026 · Y EL LISTADO CUENTA PARA EL TECHO COMO 3 PANTALLAS, NO ENTERO. El techo existe para la pagina que nadie
  //  recorre hasta el boton (1-nov, arriba). En un listado que ya queda fuera del tope del contenedor (cada unidad con su
  //  boton, tramo <= 1 pantalla, ver esListado) el boton esta en cada tarjeta. Contado entero, la tienda caia por el techo
  //  con una fila mas de producto: un catalogo de 53 modelos a 390 eran 12,2 pantallas, 9,8 de ellas de rejilla, y cada
  //  par de modelos nuevo suma una fila (~0,35 pantallas). Para pasar habia que paginar o partir el catalogo por el gate,
  //  no por quien llega [trap:design-E4]. Cada listado asi cuenta como el tope del contenedor, 3 pantallas; lo demas de
  //  la pagina cuenta entero, y el presupuesto por palabras no cambia. Banco: f46 FALLA con el techo de antes y PASA
  //  ahora; f47 (la misma rejilla y 10 pantallas de contenido debajo) FALLA. pantallasDeScroll sigue siendo el alto real.
  const pxListadoDescontado = listadosLargos.reduce((a, b) => a + Math.max(0, b.px - 3 * vh), 0);
  const altoTecho = alto - pxListadoDescontado;

  const fallos = [];
  if (desbordan.length) fallos.push(`${desbordan.length} bloque(s) con mas de una pantalla SIN UNA PARADA`);
  if (gigantes.length) fallos.push(`${gigantes.length} bloque(s) de mas de 3 pantallas (limite del contenedor)`);
  if (altoTecho / vh > limitePantallas) fallos.push(`la pagina son ${(altoTecho / vh).toFixed(1)} pantallas de scroll` +
    (pxListadoDescontado ? ` contando cada listado con su boton como 3 (${(alto / vh).toFixed(1)} sin descontar)` : '') + ` (limite ${limitePantallas.toFixed(1)} para sus ${palabras} palabras visibles` +
    (limiteSinTope > TOPE_PANTALLAS ? `: el presupuesto por palabras daria ${limiteSinTope.toFixed(1)}, y el techo es ${TOPE_PANTALLAS}` : '') + `)`);
  // 1-nov-2026 · LAS REGLAS DE CTA NO VAN CON TODAS LAS PAGINAS. Unas condiciones
  // generales con `data-tipo="legal"` caian por «solo 0 CTA», a 390 y a 1298, y como
  // el sello ?v= del CSS las cambia en cada subida, paraban todas las de esa web.
  // Una politica o unas condiciones no llevan llamada a la accion. El tipo se lee
  // como en mobile-gate (SIN_CTA_OBLIGATORIO): declarado en <main>, o, si no, la ruta.
  // La densidad (unidades, contenedor, presupuesto por palabras) sigue valiendo para ellas; el techo de 12, no (14-nov).
  const mainTipo = (document.querySelector("main") || {}).getAttribute
    ? document.querySelector("main").getAttribute("data-tipo") : null;
  const rutaMin = location.pathname.toLowerCase();
  const tipoPagina = mainTipo || (/legal|privac|cookie|condi|terms|mentions|aviso/.test(rutaMin) ? "legal"
    : /gracias|merci|thanks|bedankt/.test(rutaMin) ? "gracias" : "");
  const exigeCTA = !["legal", "gracias", "recurso", "copiar", "copy"].includes(tipoPagina);  // copiar: 19-dic-2026, como en mobile-gate
  if (exigeCTA && peorPx > vh * 2.5) fallos.push(`se recorren ${(peorPx / vh).toFixed(1)} pantallas seguidas sin un solo CTA (limite 2,5)`);
  // 🔴 6-nov-2026 · LA PAGINA-CONFIGURADOR, la unica excepcion declarada de 08-qa-final, que qa-master ya aplicaba
  //  (EST-06b) y este gate no [trap:design-E3]. Su interaccion principal son <button> que pinta su JS -elegir la forma,
  //  la medida, el paso- sin clase de CTA: la pagina a medida de una tienda daba «solo 0 CTA» con seis botones de
  //  eleccion en la primera pantalla, y la nota de diseno lo copiaba. Se cuentan como qa-master (visibles, con texto, sin
  //  disabled), y SIN los que el selector de arriba deja fuera a proposito: los conmutadores de un acordeon o un menu
  //  (aria-expanded), las pestanas (role=tab) y los de submit, que ya son CTA. Solo quita el umbral de «>= 2 CTA»: el
  //  tramo sin CTA sigue contando, como en qa-master.
  //  14-dic-2026: con texto, o sin texto si el boton DICE que es una eleccion: aria-pressed, o role radio/option/checkbox,
  //  y con su nombre en aria-label (tres cartas que se eligen, <button aria-pressed aria-label> con solo un <svg>, daban
  //  «solo 0 CTA»). Solo el aria-label no basta: las flechas y los puntos de un carrusel, un «reproducir» o un «cerrar» lo
  //  llevan y no son la conversion. Banco: f38 PASA; f39 (sin nombre) y f40 (carrusel con aria-label) FALLA.
  //  Lo que puede romper: un selector que se elige con botones sin texto y sin aria-pressed sigue en «0 CTA».
  const ELIGE = b => b.hasAttribute('aria-pressed') || /^(radio|option|checkbox|menuitemradio)$/.test(b.getAttribute('role') || '');
  const eleccion = [...main.querySelectorAll('button:not([disabled])')].filter(b =>
    b.getBoundingClientRect().height > 0 &&
    ((b.innerText || '').trim() || (ELIGE(b) && (b.getAttribute('aria-label') || '').trim())) &&
    !b.hasAttribute('aria-expanded') && b.getAttribute('role') !== 'tab' &&
    String(b.type || '').toLowerCase() !== 'submit' && !b.closest('nav,header,footer'));
  // 14-dic-2026 · Y LAS RESPUESTAS TIPO RADIO DE UN TEST. Un quiz que se contesta con <input type=radio> dentro de un
  //  <form> (el input oculto, la respuesta pintada en su <label>) daba «solo 0 CTA» con seis respuestas en la primera
  //  pantalla: es la misma pagina-configurador, elegida con radios en vez de con <button>. Cuenta cada respuesta que se
  //  ve (por su <label>); fuera de un <form> no cuenta (un filtro o una encuesta suelta). Banco: f36 PASA, f37 FALLA.
  const respuestas = [...main.querySelectorAll('form input[type=radio]:not([disabled])')]
    .map(r => (r.labels && r.labels[0]) || r.closest('label') || r)
    .filter(e => e.getBoundingClientRect().height > 0 && !e.closest('nav,header,footer'));
  eleccion.push(...respuestas.filter(e => !eleccion.includes(e)));
  const configurador = totalCTA < 2 && eleccion.length >= 3;
  if (exigeCTA && totalCTA < 2 && !configurador) fallos.push(`solo ${totalCTA} CTA en toda la pagina`);

  return JSON.stringify({
    url: location.hostname + location.pathname,
    viewport: `${vw}x${vh}`,
    VEREDICTO: fallos.length ? 'FALLA' : 'PASA',
    fallos,
    resumen: {
      pantallasDeScroll: +(alto / vh).toFixed(1),
      pantallasParaElTecho: +(altoTecho / vh).toFixed(1),
      limitePantallas: +limitePantallas.toFixed(1),
      techoPantallas: TOPE_PANTALLAS,
      palabrasVisibles: palabras,
      palabrasPorPantalla: palabras ? +(palabras / (alto / vh)).toFixed(0) : 0,
      bloques: bloques.length,
      queDesbordan: desbordan.map(b => `${b.que} — ${b.tramoPx}px seguidos sin una parada = ${b.tramoPantallas} pantallas (bloque ${b.px}px, unidad mayor ${b.unidadPx}px)`),
      contenedoresGigantes: gigantes.map(b => `${b.que} — ${b.px}px = ${b.pantallas} pantallas`),
      listadosFueraDelTope: listadosLargos.map(b => `${b.que} — ${b.pantallas} pantallas, ${b.unidades} unidades con su CTA, tramo ${b.tramoPantallas}, resto ${b.restoPx}px`),
      sinCTA: `${sinCTA.length}/${bloques.length}`,
      ctasTotales: totalCTA,
      reglasDeCTA: !exigeCTA ? `no se aplican: tipo «${tipoPagina}» (${mainTipo ? 'declarado en <main>' : 'por la ruta'})`
        : configurador ? `pagina-configurador: ${totalCTA} CTA y ${eleccion.length} opciones de eleccion (botones o respuestas tipo radio de un formulario); el minimo de 2 CTA no se aplica (la excepcion declarada, 08-qa-final; EST-06b en qa-master). El tramo sin CTA, si`
        : 'se aplican',
      mayorTramoSinCTA: `${peorRacha} bloques = ${(peorPx / vh).toFixed(1)} pantallas`,
    },
    detalle: bloques,
  }, null, 1);
})()

/* -----------------------------------------------------------------------------
 *  LOS UMBRALES, Y POR QUE ESOS
 * -----------------------------------------------------------------------------
 *  · Ninguna UNIDAD > 1 pantalla  Si no cabe de un vistazo, no se lee: se hojea.
 *                                 La unidad es la pieza REPETIDA Y ESTRUCTURADA
 *                                 (una fila, una tarjeta, un plan). Un parrafo
 *                                 nunca es unidad: ocho <p> seguidos son un muro,
 *                                 y el bloque entero pasa a ser la unidad.
 *  · Ningun bloque > 3 pantallas  Tope del CONTENEDOR. Anclado a site-d, el
 *                                 unico sitio que paso a la primera: su pagina
 *                                 ENTERA son 3,2 pantallas.
 *
 *  🔴 18-ago-2026 · POR QUE SE MIDE LA UNIDAD Y NO EL BLOQUE. Medidos los 19
 *  moldes de blueprint/moulds/ en el servidor a 390x844 (innerWidth 390 y
 *  coincide:true en los 19), DIEZ pasaban de una pantalla con su contenido de
 *  ejemplo: par-alterno 2,35 · rejilla 2,17 · galeria 2,03 · escalera 1,92 ·
 *  tabla-comparativa 1,53 · tabla-especificacion 1,26 · prueba-social 1,23 ·
 *  aparte-nota 1,23 · pasos-numerados 1,20 · cadena-de-flujo 1,17. Ninguna de
 *  sus UNIDADES llegaba: par-alterno son 3 filas de 0,74/0,69/0,66 pantallas.
 *  Lo que desbordaba era siempre la suma. Con la regla vieja, usar el
 *  repertorio que la skill OBLIGA a usar suspendia el gate que la misma skill
 *  OBLIGA a pasar — y quitar la primitiva para aprobar devuelve la pagina al
 *  defecto original. Ademas chocaba con 09-tipos-de-pagina §2.1, que manda una
 *  `oferta` de 3 a 6 elementos EN UNA SECCION: las dos reglas no podian
 *  cumplirse a la vez.
 *  Efecto medido del cambio en los 5 sitios vivos a 390: CERO veredictos
 *  cambian. En climentmedia.com/es/ desaparecen 2 acusaciones (eran listas) y
 *  queda la de verdad —2,7 pantallas sin un CTA—; en site-c.example se
 *  suma una acusacion NUEVA por el tope del contenedor. No afloja: afina.
 *  · Pagina <= 6 pantallas        BC cumple con 3,2 y no se queda corta. Site C
 *                                 tiene 17,9 y nadie llega al final.
 *  · <= 2,5 pantallas sin CTA     En site-a se recorren 7 pantallas seguidas sin
 *                                 nada que pulsar. El visitante que se convence
 *                                 en la seccion 6 no tiene donde hacerlo.
 *  · >= 2 CTA en la pagina        Uno arriba y uno al cierre, como minimo.
 *                                 Salvo una pagina-configurador (>= 3 botones de
 *                                 eleccion y < 2 CTA, 6-nov-2026): sus botones son
 *                                 la conversion. El tramo sin CTA si le cuenta.
 *
 *  ⚠️ SE MIDE EN LAS DOS ANCHURAS. En movil todo se apila y un bloque que cabe
 *  a 1280 puede ocupar tres pantallas a 390. Y ojo con la trampa conocida:
 *  Chrome headless en Windows CLAMPA --window-size a ~500px de ancho, asi que
 *  para movil o se usa el panel del navegador comprobando innerWidth, o se
 *  declara NO VERIFICADO. No se reporta como visto lo que no se ha visto.
 * -------------------------------------------------------------------------- */
