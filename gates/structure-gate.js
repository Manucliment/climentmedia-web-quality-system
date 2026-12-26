/* =============================================================================
 *  structure-gate.js — GATE de MAQUETA: caza la pagina-prosa antes de desplegar
 * =============================================================================
 *  Se pega en la consola del navegador, o se ejecuta con el javascript_tool del
 *  panel. Devuelve VEREDICTO: PASA o FALLA. Hermano de `measure-screens.js`
 *  (densidad y CTAs) y del gate de CPL de `11-medidas.md §7`. NO los sustituye:
 *  aquel mide CUANTO ocupa, este mide SI ESTA MAQUETADO.
 *
 *  POR QUE EXISTE
 *  --------------
 *  Manuel, 10-ago-2026: «no sabes que secciones tiene que tener cada tipo de
 *  pagina, incluso cuando las disenas muchas veces LO HACES EN TEXTO PLANO COMO
 *  SI FUERA UN ARTICULO DE BLOG».
 *
 *  Medido antes de escribir nada (censo de 35 paginas de climentmedia.com):
 *    · 33 de 35 paginas sin ni un <section>/<article>          (94,3 %)
 *    · longitud de linea mediana 109 caracteres                (rango legible 45-90)
 *    · 34 de 35 paginas fuera de ese rango
 *    · % del texto en <p> sueltos: 0,692 nuestro vs 0,303 en molde ajeno
 *
 *  Y EL PUNTO CIEGO QUE ESTE GATE TAPA (09-tipos-de-pagina.md §6.3):
 *  `measure-screens.js` mide los hijos DIRECTOS de <main>. En una pagina-prosa
 *  cada <p> es un hijo directo, asi que ningun «bloque» supera nunca una
 *  pantalla: una guia de 36 parrafos reporta «0 bloques desbordan» y PASA.
 *  El fallo mas grave era tambien el mas invisible para el gate que ya habia.
 *
 *  COMO SE USA
 *  -----------
 *    window.__GATE__ = { tipo:'guia' };   // opcional; si no, se infiere de la URL
 *    <pegar este fichero>
 *
 *  Parametros (todos opcionales), en `window.__GATE__`:
 *    tipo       home|servicio|ciudad|producto|hub|guia|comparativa|precios|
 *               contacto|gracias|legal|404|landing|nosotros|empleo
 *               (si falta, se lee `data-tipo`; y si tampoco, se infiere de la ruta)
 *    ruta       ruta a usar para inferir el tipo (para medir una copia local)
 *    origen     origen a considerar «interno» (para medir una copia local)
 *    ecommerce  true  -> el hero puede navegar al catalogo (excepcion 09 §3.1)
 *    sitemap    lista de URLs del sitio, en lugar de leer <origen>/sitemap.xml
 *               (para medir una copia local; ver ENLACES en la seccion 3)
 *    hostsReserva  plataformas de reserva de la web, ademas de las conocidas: un
 *               enlace a ellas CONVIERTE (bloque CONVIERTE). La puerta las pasa
 *               desde HOSTS_RESERVA= de deploy.conf
 * ========================================================================== */
(() => {
'use strict';
const CFG = Object.assign({ tipo:null, ruta:null, origen:null, ecommerce:false },
                          window.__GATE__ || {});

/* ---------------------------------------------------------------------------
 * 0 · Contexto: raiz del cuerpo, origen interno, tipo de pagina
 * ------------------------------------------------------------------------- */
const CROMO = 'nav,header,footer';
const esCromo = el => !!(el && el.closest && el.closest(CROMO));

const raiz = document.querySelector('main') ||
             document.querySelector('[role="main"]') || document.body;

const BASE   = (document.querySelector('base') || {}).href || location.href;
const ORIGEN = CFG.origen || (() => { try { return new URL(BASE).origin; }
                                      catch (e) { return location.origin; } })();
const RUTA = (CFG.ruta || (() => { try { return new URL(BASE).pathname; }
                                   catch (e) { return location.pathname; } })()).toLowerCase();

// El tipo decide QUE se exige. Un aviso legal es prosa a proposito; una guia no.
// La ruta de una pagina LEGAL, en una sola expresion: la usan el tipo inferido y
// el tope de ENLACES (seccion 3), y dos copias de una regla divergen (§60).
// 11-nov-2026 · «condition» (francés e inglés: /conditions-generales/, /conditions-of-use/): solo
// estaba «condicion», y la legal francesa de una web real salía como «servicio».
const RE_RUTA_LEGAL = /legal|privac|cookie|terms|termino|condicion|condition|mentions|rgpd|gdpr|impressum/;
function inferirTipo () {
  const h1 = document.querySelector('h1');
  const rotulo = ((document.title || '') + ' ' + (h1 ? h1.innerText : '')).toLowerCase();
  if (/(^|\D)404(\D|$)|not found|no encontrad|introuvable|pagina no existe/.test(rotulo)) return '404';
  if (RE_RUTA_LEGAL.test(RUTA))                                  return 'legal';
  if (/gracias|thank|merci|obrigad|danke/.test(RUTA))            return 'gracias';
  if (/contact|contacto|kontakt/.test(RUTA))                     return 'contacto';
  if (/pricing|precio|tarif|planes|plans/.test(RUTA))            return 'precios';
  if (/compare|comparativ|[-\/]vs[-\/]|versus/.test(RUTA))       return 'comparativa';
  if (/learn|blog|guia|guide|article|notes|recursos|insight|academy|docs|documentation|reference|manual|ayuda|soporte/.test(RUTA)) return 'guia';
  if (/^\/(index\.html?)?$/.test(RUTA))                          return 'home';
  return 'servicio';
}
/* 🔴 18-ago-2026 · LO DECLARADO GANA A LA RUTA, como en qa-master.pl.
 * Este gate NUNCA miraba `data-tipo`: inferia el tipo de la URL y auditaba la
 * pagina contra la anatomia equivocada. Medido en vivo sobre
 * climentmedia.com/agents/linkedin-engine/, que declara `ficha`: el gate la
 * tomaba por `servicio` y le reclamaba `calificacion` y `proceso`, que una ficha
 * no lleva. Acusacion falsa, y de las silenciosas -- el informe decia
 * «inferido de la ruta» en una linea que nadie lee.
 * La validacion del valor NO se hace aqui: `ANATOMIA` se declara mas abajo y
 * leerla antes seria un ReferenceError. Se hace donde se usa (bloque 5). */
function tipoDeclarado () {
  const el = document.querySelector('[data-tipo]');
  const t = el ? ((el.getAttribute('data-tipo') || '') + '').trim().toLowerCase() : '';
  return /^[a-z0-9-]+$/.test(t) ? t : '';
}
const TIPO_DECL = tipoDeclarado();
// 26-sep-2026 · la documentacion publica escribe `window.__GATE__ = { type: ... }`
// y aqui solo se leia `tipo`: la clave se ignoraba EN SILENCIO y el tipo se sacaba
// de la ruta. Ahora vale cualquiera de las dos; un valor que no esta en la tabla
// sigue cayendo en voz alta, mas abajo.
const TIPO_DADO = CFG.tipo || CFG.type || '';
const TIPO = TIPO_DADO || TIPO_DECL || inferirTipo();
const TIPO_FUENTE = TIPO_DADO ? 'dado' : (TIPO_DECL ? 'declarado en el marcado' : 'inferido de la ruta');

/* >>> ANATOMIA-GENERADA · sale de anatomy.tsv · no editar a mano
 * Regenerar:  perl anatomy.pl --regenerar-js
 * Comprobar:  perl anatomy.pl --gate   (lo corre run-all.sh)
 * La tabla humana es 09-tipos-de-pagina.md §2 */
const ANATOMIA = {
  home:         ['hero', 'prueba', 'oferta', 'proceso', 'cierre'],
  servicio:     ['hero', 'oferta', 'calificacion', 'proceso', 'objeciones', 'hermanos', 'cierre'],
  ciudad:       ['hero', 'mapa', 'oferta', 'objeciones', 'hermanos', 'cierre'],
  ficha:        ['hero', 'oferta', 'prueba', 'objeciones', 'hermanos', 'cierre'],
  hub:          ['hero', 'catalogo', 'calificacion', 'cierre'],
  guia:         ['hero', 'objeciones', 'hermanos', 'cierre'],
  comparativa:  ['hero', 'alternativas', 'objeciones', 'hermanos', 'cierre'],
  precios:      ['hero', 'oferta', 'prueba', 'proceso', 'objeciones', 'cierre'],
  contacto:     ['hero', 'prueba'],
  gracias:      ['hero', 'proceso', 'cierre'],
  landing:      ['hero', 'recurso'],
  nosotros:     ['hero', 'contexto', 'prueba', 'cierre'],
  empleo:       ['hero', 'catalogo', 'oferta'],
};
/* Sin anatomia, a proposito: 09 §2.11 */
const ANATOMIA_SIN = ['legal', '404'];
const ANATOMIA_ALIAS = { producto: 'ficha', quiz: 'landing', portada: 'home', zona: 'ciudad', pdp: 'ficha', blog: 'guia', articulo: 'guia', contact: 'contacto', 'thank-you': 'gracias', about: 'nosotros', careers: 'empleo' };
/* Validos en page-types.tsv y sin anatomia medida (09 §2): se aceptan y se dice */
const TIPOS_SIN_MEDIR = ['envios', 'devoluciones', 'garantia', 'politica-tienda', 'shipping', 'returns', 'plp', 'listado', 'categoria', 'pcp', 'categoria-padre', 'carrito', 'cart', 'checkout', 'pago', 'faq', 'preguntas', 'busqueda', 'search', 'resultados', 'perfil', 'autor', 'profile', 'copiar', 'copy'];
/* >>> FIN-ANATOMIA-GENERADA <<< */

/* Perfil por tipo. `estructura:false` = la pagina puede ser prosa legitimamente.
 * minPrim / minEnlaces: ver la tabla de umbrales al final del fichero.       */
// `lectura:false` = esta pagina NO tiene por que tener parrafos largos, y
// exigirselos es acusarla por ser lo que es. 24-ago-2026: /contacto/ de site-c
// arrastraba «mediana de cpl NO calculada: 0 parrafos de lectura (>=200
// caracteres), hacen falta 3» y, con el aviso de imagenes, ya sumaba los DOS
// que bastan para fallar. O sea que ninguna pagina de contacto podia aprobar
// este gate hiciera lo que hiciera, y eso es un gate que alguien acaba
// apagando. Es el mismo razonamiento que ya llevo a poner el suelo de 4
// bloques para las legales -ver la linea del aviso de imagenes-, aplicado a
// medias: /contacto/ tiene 5 bloques y le entraba igual.
const PERFIL = {
  home:        { estructura:true,  minPrim:4, minEnlaces:3, cierre:true,  hero:true,  lectura:true  },
  servicio:    { estructura:true,  minPrim:4, minEnlaces:3, cierre:true,  hero:true  },
  ciudad:      { estructura:true,  minPrim:4, minEnlaces:3, cierre:true,  hero:true  },
  producto:    { estructura:true,  minPrim:4, minEnlaces:3, cierre:true,  hero:true  },
  // 🔴 26-sep-2026 · `ficha` es el tipo CANONICO (anatomy.tsv) y `producto` su
  //    alias, pero aqui solo estaba el alias: una pagina con data-tipo="ficha"
  //    caia en el `|| {...}` del final. Coincidia por casualidad con el de
  //    producto; ahora es explicito, y anatomy.pl --gate (C2) exige que TODO
  //    tipo y todo alias del TSV tenga su linea en esta tabla.
  ficha:       { estructura:true,  minPrim:4, minEnlaces:3, cierre:true,  hero:true  },
  hub:         { estructura:true,  minPrim:3, minEnlaces:4, cierre:true,  hero:false },
  guia:        { estructura:true,  minPrim:4, minEnlaces:3, cierre:true,  hero:false },
  comparativa: { estructura:true,  minPrim:4, minEnlaces:3, cierre:true,  hero:false },
  precios:     { estructura:true,  minPrim:4, minEnlaces:2, cierre:true,  hero:true  },
  contacto:    { estructura:true,  minPrim:2, minEnlaces:0, cierre:false, hero:false, lectura:false },
  // 🔴 28-ago-2026 · `quiz` (lead magnet). Y esta linea existe por lo que pasa SIN
  //    ella: esta tabla NO se genera desde anatomy.tsv -- solo el bloque ANATOMIA
  //    de mas abajo-, y termina en un `|| {...}` que da el perfil de una pagina de
  //    SERVICIO a cualquier tipo que no este escrito aqui. Anadir un tipo al TSV
  //    lo deja, en silencio, midiendose contra un perfil que no es el suyo.
  //    Para una landing de captacion ese default es activamente malo: le exigiria
  //    `minEnlaces:3`, o sea TRES enlaces de cuerpo que sacan de la unica pagina
  //    cuyo trabajo es que no te vayas. `minEnlaces:0` es lo mismo que ya hace
  //    `contacto`, y por la misma razon.
  //    🔴 1-sep-2026 · `quiz` pasa a llamarse `landing`, y baja de 3 primitivas
  //    a 2 y de `cierre:true` a `cierre:false`. El tipo entero son tres cosas:
  //    H1, el porque, y el recurso (quiz, video, formulario o descarga).
  //    · `minPrim:2` porque eso es EXACTAMENTE lo que hay. Pedir 3 obliga a
  //      inventar una seccion, que es el defecto que este tipo existe para
  //      evitar.
  //    · `cierre:false` porque en una landing EL RECURSO ES LA LLAMADA. Un
  //      segundo CTA debajo compite con el unico que importa. Medido en las
  //      tres referencias del 1-sep: la accion esta sobre el pliegue y no se
  //      repite hasta miles de pixeles mas abajo, donde solo llega quien no ha
  //      decidido.
  //    ⚠️ Esto choca con la regla de 10 §6 «toda pagina empieza por hero y
  //    termina por closing-cta», y el choque es a proposito y esta declarado
  //    alli: esa regla garantiza >=2 CTAs en una pagina que se recorre. Una
  //    landing no se recorre.
  landing:     { estructura:true,  minPrim:2, minEnlaces:0, cierre:false, hero:true,  lectura:false },
  // `quiz` es el alias aceptado de `landing` (anatomy.tsv). Sin esta linea, una
  // pagina que se declarara `quiz` se media con el perfil de SERVICIO: justo lo
  // que el comentario de arriba llama «activamente malo» para una landing.
  quiz:        { estructura:true,  minPrim:2, minEnlaces:0, cierre:false, hero:true,  lectura:false },
  // 🔴 26-sep-2026 · `nosotros` y `empleo` (09 §2.13 y §2.14). Sin estas dos
  //    lineas caian en el `|| {...}` del final: el perfil de SERVICIO, en
  //    silencio -- el mismo defecto que el comentario de `quiz` avisa arriba.
  //    · nosotros: hero:false porque 0 de 4 referencias convierten en el hero (la
  //      vuelta a la conversion es el cierre, que SI es obligatorio) · minEnlaces:2
  //      = la oferta y la conversion, que es a donde una «a propos» tiene que
  //      devolver (acotado por el sitemap: ver ENLACES en la seccion 3).
  //      🔴 minPrim:3, no 4 (27-sep-2026). El 4 decia «son sus 4 roles OBL», y un
  //      ROL no es una CLASE de maqueta: el cierre canonico (molde 11) sale `otro`,
  //      que VARIEDAD no cuenta, y los moldes que la casa da a los otros roles solo
  //      producen tres clases -contexto: 02 par-alterno, y las dos salidas que el
  //      propio 02 nombra, 07 rejilla y 12 prosa; prueba: 06, 09 y 16, rejilla las
  //      tres-. Medido: la plantilla de la casa (01 + 02:contexto + 06 + 11, la de
  //      moulds/types/nosotros.html) da [hero, par-alterno, rejilla] y SUSPENDIA su
  //      propio tipo. Con 4, aprobar obligaba a anadir una seccion que la anatomia
  //      no pide, y la plantilla lo prohibe por escrito («Los roles que no salen
  //      aqui no se anaden porque quepan»). 3 = los roles que PUEDEN contar, la
  //      misma cuenta que dio hub:3 y gracias:2 (roles menos el cierre). Caso NV1
  //      y su rojo NV2 en el banco (07-trampas §86).
  //    · empleo: como `contacto`. La accion es la candidatura o el catalogo, no
  //      un cierre: cierre:false · minEnlaces:0 porque su trabajo es que el
  //      candidato no se vaya · lectura:false: es un listado y un formulario.
  //      🔴 hero:'accion', NO hero:true (corregido el mismo 26-sep). 3 de 4
  //      referencias ponen la primera accion en la primera pantalla, pero
  //      NINGUNA recibe la candidatura en la pagina: esa accion es un ENLACE a
  //      las ofertas, a una oficina o a un sistema externo (09 §2.14). hero:true
  //      exige un MECANISMO DE CONVERSION y suspendia a las cuatro referencias;
  //      lo destapo la primera pagina de empleo real que se midio. 'accion'
  //      exige lo que §2.14 pide -una accion en la primera pantalla, y como
  //      mucho una primaria- sin exigir que convierta. Ver E7.
  nosotros:    { estructura:true,  minPrim:3, minEnlaces:2, cierre:true,  hero:false, lectura:true  },
  empleo:      { estructura:true,  minPrim:3, minEnlaces:0, cierre:false, hero:'accion', lectura:false },
  gracias:     { estructura:false, minPrim:2, minEnlaces:0, cierre:true,  hero:false, lectura:false },
  legal:       { estructura:false, minPrim:0, minEnlaces:0, cierre:false, hero:false, lectura:true  },
  '404':       { estructura:false, minPrim:0, minEnlaces:3, cierre:false, hero:false, lectura:false },
  // 19-dic-2026 · `copiar` (alias `copy`): una pagina cuyo contenido es UN bloque de texto para copiar y pegar
  //    en un asistente de IA, y el boton que lo copia. No tiene secciones que juzgar: pedirle variedad, accion en
  //    el hero, cierre o enlaces de cuerpo es pedirle que invente una pagina (trap design-E4). A cambio, E6b le
  //    exige el bloque y el boton: sin ellos, declarar `copiar` seria una forma de saltarse la maqueta.
  copiar:      { estructura:false, minPrim:0, minEnlaces:0, cierre:false, hero:false, lectura:false },
  copy:        { estructura:false, minPrim:0, minEnlaces:0, cierre:false, hero:false, lectura:false },
}[ANATOMIA_ALIAS[TIPO] || TIPO] || { estructura:true, minPrim:4, minEnlaces:3, cierre:true, hero:true, lectura:true };

/* ---------------------------------------------------------------------------
 * 1 · BLOQUES — el paso que hace medible la pagina-prosa
 * ---------------------------------------------------------------------------
 * Cascada de tres niveles, y el tercero es el que importa:
 *   A. [data-sec]            la convencion de 09-tipos-de-pagina.md §1
 *   B. <section> / <article> lo que ya usan site-a y site-d
 *   C. FALLBACK POR <h2>     si hay titulares FUERA de toda seccion, se
 *      sintetiza un bloque por titular. Un <h2> es una etiqueta, NO un limite
 *      de seccion (09 §2.6) — pero para MEDIR hay que fabricar el limite, y
 *      entonces esos bloques salen clasificados como prosa, que es el hecho.
 * Sin C, una pagina de 36 <p> colgando de <main> tiene 0 secciones, 0 % de
 * secciones-prosa, y PASA. Con C tiene N bloques y el 100 % son prosa.
 * ------------------------------------------------------------------------- */
const SEL_SEC = 'section,article,[data-sec]';
const alto = el => { const r = el.getBoundingClientRect(); return r.height; };

let secciones = [...raiz.querySelectorAll(SEL_SEC)]
  .filter(el => !esCromo(el))
  .filter(el => !(el.parentElement && el.parentElement.closest(SEL_SEC)))
  .filter(el => alto(el) > 40 || (el.innerText || '').trim().length > 40);

const titulares = [...raiz.querySelectorAll('h1,h2')]
  .filter(el => !esCromo(el))
  .filter(h => !secciones.some(s => s.contains(h)));

// Sube el titular hasta el hijo directo de la raiz, que es donde se puede cortar.
const subir = el => { let n = el; while (n.parentElement && n.parentElement !== raiz) n = n.parentElement; return n; };

const bloques = [];
secciones.forEach(s => bloques.push({ els:[s], fuente: s.hasAttribute('data-sec') ? 'data-sec' : 'section',
                                      rol: s.getAttribute('data-sec') || null }));

if (titulares.length) {
  const anclas = [];
  titulares.forEach(h => { const top = subir(h); if (!anclas.includes(top)) anclas.push(top); });
  const hijos = [...raiz.children];
  anclas.forEach((top, i) => {
    const desde = hijos.indexOf(top);
    if (desde < 0) return;                       // el titular no cuelga de la raiz
    const hasta = i + 1 < anclas.length ? hijos.indexOf(anclas[i + 1]) : hijos.length;
    const els = hijos.slice(desde, hasta < 0 ? hijos.length : hasta)
                     .filter(e => !e.matches(CROMO) && !e.querySelector(CROMO));
    if (els.length) bloques.push({ els, fuente:'h2-sintetico', rol:null });
  });
}
if (!bloques.length) bloques.push({ els:[raiz], fuente:'pagina-entera', rol:null });

/* PREAMBULO — lo que va ANTES del primer bloque no puede quedar huerfano.
 * ---------------------------------------------------------------------------
 * Los bloques sinteticos empiezan en el primer titular, y los <section> en la
 * primera seccion: todo lo anterior no pertenecia a NINGUN bloque y el gate lo
 * declaraba inexistente. Medido en la home de site-c (10-ago-2026, 1422x804):
 *   · <p class="cta-inline"> con el boton CONTACTA -> wa.me  en Y=724
 *   · primer <h2>, donde arrancaba `bloques[0]`,            en Y=841
 *   · pliegue (innerHeight)                                  en 804
 * El boton esta SOBRE EL PLIEGUE y el gate reportaba «HERO · sin ninguna accion
 * sobre el pliegue» con `heroAcciones: 0`. Ese es el falso positivo que mas
 * papeletas tiene de que alguien apague el gate: acusa de faltar algo que se ve
 * en pantalla.
 */
(() => {
  const hijos = [...raiz.children];
  const cubierto = new Set();
  bloques.forEach(b => b.els.forEach(e => { const t = subir(e); if (t) cubierto.add(t); }));
  const previos = [];
  for (const h of hijos) {
    if (cubierto.has(h)) break;
    if (h.matches(CROMO) || h.querySelector(CROMO)) continue;
    previos.push(h);
  }
  if (previos.length) bloques.unshift({ els:previos, fuente:'preambulo', rol:null });
})();

bloques.sort((a, b) => (a.els[0].compareDocumentPosition(b.els[0]) & 4) ? -1 : 1);

// Consulta acotada AL BLOQUE. El barrido del diagnostico se salia de la seccion
// y devolvia la repeticion de la pagina entera (34/49/21 identicos): por eso
// aqui nada consulta `document`.
const q = (b, sel) => b.els.reduce((acc, e) => {
  if (e.matches && e.matches(sel)) acc.push(e);
  acc.push(...e.querySelectorAll(sel));
  return acc;
}, []);
const texto = b => b.els.map(e => e.innerText || '').join(' ').replace(/\s+/g, ' ').trim();

/* ---------------------------------------------------------------------------
 * 2 · La firma de una PAGINA-PROSA, bloque a bloque
 * ---------------------------------------------------------------------------
 * Es PROSA si se cumplen LAS CUATRO a la vez:
 *   1. no hay grupo de hermanos repetido (>=3)
 *   2. no hay NINGUNA estructura (2D, tabla, acordeon, dl)
 *   3. hay al menos un <p>
 *   4. >=50 % del texto vive en <p> sueltos
 * ------------------------------------------------------------------------- */

// (1) Grupo repetido. Se excluyen <p> y titulares A PROPOSITO: una tirada de
// parrafos hermanos es la senal de prosa, no evidencia de maqueta. Y un grupo de
// <div> sin clase tampoco cuenta: sin clase no hay componente, hay envoltorio.
const IGNORA_GRUPO = /^(P|H1|H2|H3|H4|H5|H6|BR|HR|SCRIPT|STYLE|TEMPLATE)$/;
const TAG_ESTRUCTURAL = /^(LI|ARTICLE|FIGURE|DETAILS|DT|DD|TR|BLOCKQUOTE)$/;
function grupoRepetido (b) {
  let max = 0;
  const padres = new Set();
  b.els.forEach(e => { padres.add(e); e.querySelectorAll('*').forEach(x => padres.add(x)); });
  for (const p of padres) {
    // 2-dic-2026 · UN DIBUJO NO ES UNA REJILLA. Los <text>, <rect> y <path> con clase de un SVG en linea se contaban
    // como unidades repetidas: un cierre de texto con su dibujo al lado (7 <text class="t">) pasaba de par-alterno a
    // rejilla, y un indice que ya tenia rejillas se quedaba en 2 primitivas (VARIEDAD). Dentro de un <svg> no hay
    // componentes de maqueta: no se cuenta como padre de un grupo. El <figure> que lo lleva sigue contando (FRONTERA
    // 8-bis: H1 pasa, H1b con tres figuras sigue siendo rejilla). Propuesto por el chat de la web que lo sufria; lo
    // decide y aplica quien lleva el gate.
    if (p.closest && p.closest('svg')) continue;
    const cuenta = {};
    for (const c of p.children) {
      if (IGNORA_GRUPO.test(c.tagName)) continue;
      const cls = (c.getAttribute && c.getAttribute('class')) || '';
      if (!cls && !TAG_ESTRUCTURAL.test(c.tagName)) continue;
      const k = c.tagName + '.' + cls;
      cuenta[k] = (cuenta[k] || 0) + 1;
      if (cuenta[k] > max) max = cuenta[k];
    }
  }
  return max;
}

// (2) Estructura. ⚠️ `wrappers == 0` NO significa prosa: los moldes 04, 08, 15 y
// 18 dan CERO contenedores grid/flex en escritorio y son maqueta pura. Una
// <table> real es display:table y un grupo de <details> no es ni grid ni flex.
// (10-vocabulario-de-maqueta.md §9.1 — esta correccion evita marcar como
// pagina-prosa la primitiva mas honesta del catalogo.)
function contenedor2D (el) {
  const d = getComputedStyle(el).display;
  if (!/(^|-)(grid|flex)$/.test(d)) return false;
  const cs = [...el.children].filter(c => { const r = c.getBoundingClientRect(); return r.width > 0 && r.height > 0; });
  if (cs.length < 2) return false;
  // COLUMNAS de verdad. Un `flex-direction:column` apilando h2+p+p da 1 columna
  // y NO es maqueta 2D: si se contara, media web moderna quedaria exonerada.
  const xs = new Set(cs.map(c => Math.round(c.getBoundingClientRect().left)));
  return xs.size >= 2;
}
// Cuantas COLUMNAS tiene una maqueta 2D. Es `contenedor2D` devolviendo el numero
// en vez de un si/no, porque el si/no no basta: ver enCeldaDeRejilla.
function columnasDe (el) {
  const d = getComputedStyle(el).display;
  if (!/(^|-)(grid|flex)$/.test(d)) return 0;
  const cs = [...el.children].filter(c => { const r = c.getBoundingClientRect(); return r.width > 0 && r.height > 0; });
  if (cs.length < 2) return 0;
  return new Set(cs.map(c => Math.round(c.getBoundingClientRect().left))).size;
}
// Un <p> dentro de una celda de una rejilla de >=3 COLUMNAS no es una columna de
// lectura: su ancho lo decide la maqueta y ronda los 280px por diseno.
//
// 🔴 EL UMBRAL DE COLUMNAS NO ES DECORATIVO, y la primera version no lo tenia:
//    excluia CUALQUIER celda, y un par-alterno -texto a un lado, imagen al
//    otro- es exactamente eso. Medido en la pagina que motivo el arreglo, los
//    parrafos de lectura pasaron de 12 a CERO: el aviso desaparecio, pero no
//    porque la pagina estuviera bien, sino porque el gate habia dejado de
//    mirar. Es el mismo modo de fallo que ANCHO-MIN el 24-ago por la manana.
//    Con >=3 columnas, el <p> de 493px del par-alterno SIGUE contando -que es
//    lo que hay que medir- y las 10 tarjetas de testimonio de 286px no.
function enCeldaDeRejilla (el) {
  for (let n = el.parentElement; n && n !== raiz; n = n.parentElement) {
    if (n.parentElement && columnasDe(n.parentElement) >= 3) return true;
  }
  return false;
}
function estructura (b) {
  const ev = [];
  if (b.els.some(e => contenedor2D(e)) || q(b, '*').some(e => contenedor2D(e))) ev.push('2D');
  if (q(b, 'table').some(t => t.rows.length >= 2 && t.rows[0].cells.length >= 2)) ev.push('tabla');
  const padres = new Set(q(b, 'details').map(d => d.parentElement));
  if ([...padres].some(p => p && p.querySelectorAll(':scope > details').length >= 3)) ev.push('acordeon');
  if (q(b, 'dl').some(d => d.querySelectorAll(':scope > dt').length >= 3)) ev.push('dl');
  return ev;
}

// (4) Texto en <p> sueltos — fuera de li/figure/blockquote/details/table/dl.
function ratioProsa (b) {
  const t = texto(b).length; if (!t) return 0;
  const sueltos = q(b, 'p').filter(p => !p.closest('li,figure,blockquote,details,table,dl'));
  const tp = sueltos.map(p => (p.innerText || '')).join(' ').replace(/\s+/g, ' ').trim().length;
  return tp / t;
}

/* Etiqueta gruesa de primitiva. NO pretende distinguir las 19 del vocabulario:
 * distingue CLASES de maqueta, que es lo que mide variedad real.             */
function primitiva (b, i) {
  const ev = estructura(b), grp = grupoRepetido(b);
  const medias = q(b, 'img,svg,video,picture,canvas').length;
  const acciones = accionesDe(b).length;
  if (i === 0 && q(b, 'h1').length && acciones) return 'hero';
  if (q(b, 'form').length)            return 'formulario';
  if (ev.includes('tabla'))           return 'tabla';
  if (ev.includes('acordeon'))        return 'acordeon';
  if (ev.includes('dl'))              return 'definiciones';
  if (ev.includes('2D') && grp >= 3)  return 'rejilla';
  if (ev.includes('2D'))              return 'par-alterno';
  if (grp >= 3 && medias >= 3)        return 'galeria';
  if (grp >= 3)                       return 'lista-estructurada';
  if (medias >= 1 && texto(b).length < 400) return 'media';
  if (esProsa(b))                     return 'prosa';
  return 'otro';
}
/* Un bloque CORTO no es prosa, por mucho que sea texto.
 * ---------------------------------------------------------------------------
 * Sin este suelo, el hero y el cierre —los dos bloques que 10-vocabulario §6
 * declara OBLIGATORIOS en TODA pagina («toda pagina empieza por 01 y acaba por
 * 11»)— se contaban como prosa. En una pagina de 7 bloques eso es un 28,6 %
 * regalado, pegado al umbral del 30 %: el gate habria acusado a cualquier
 * pagina bien construida. Lo cazo el control frontera F2.
 *
 * Los dos suelos salen del hueco MEDIDO en los 6 controles, no de mi criterio:
 *   bloques legitimos cortos : 84, 125, 169, 191, 198, 231, 235, 256, 264,
 *                              303, 317, 329, 341, 446 caracteres · 0-2 <p>
 *   bloques de prosa de verdad: 802, 896, 901, 903, 904, 1113, 1229, 1431,
 *                              1437, 1637, 1792, 3523 caracteres  · 4-25 <p>
 * El hueco 446 -> 802 y el hueco 2 -> 4 son limpios. 600 y 3 caen dentro.
 *
 * ⚠️ Coste asumido: una pagina de 8 secciones de DOS parrafos cortos no la coge
 * PROSA-3. La cogen PROSA-1, PROSA-2 y VARIEDAD, que no dependen de esto.
 */
const PROSA_MIN_CHARS = 600, PROSA_MIN_PS = 3;
function esProsa (b) {
  const sueltos = q(b, 'p').filter(p => !p.closest('li,figure,blockquote,details,table,dl'));
  if (texto(b).length < PROSA_MIN_CHARS || sueltos.length < PROSA_MIN_PS) return false;
  return grupoRepetido(b) < 3 && estructura(b).length === 0 && ratioProsa(b) >= 0.5;
}

/* ---------------------------------------------------------------------------
 * 3 · Acciones, hero y enlaces
 * ------------------------------------------------------------------------- */
const SEL_ACC = 'a[href],button,input[type=submit],input[type=button]';
const visible = el => { const r = el.getBoundingClientRect(); return r.width > 0 && r.height > 0; };
const accionesDe = b => q(b, SEL_ACC).filter(visible);

// ── CONVIERTE · que accion es un mecanismo de conversion ──────────────────────
//  🔴 BLOQUE IDENTICO en structure-gate.js y mobile-gate.js, de la linea de arriba
//  a la de cierre: el banco de mobile-gate (CONVIERTE-COPIA) los compara byte a
//  byte. Dos copias de una regla divergen (07-trampas §68); hasta que haya una
//  sola fuente, la copia que se aparte de la otra pone el banco en rojo.
//  1-nov-2026 · RESERVAR FUERA ES CONVERTIR. Una barberia que reserva en una
//  plataforma externa tenia su «Reservar» contado como un enlace mas, y su hero
//  como «un hero que ENLAZA»: la regla solo conocia tel:, mailto:, WhatsApp y
//  cuatro agendas. HOSTS_RESERVA_BASE son las plataformas conocidas; cada web
//  anade las suyas con HOSTS_RESERVA= en deploy.conf (llega en __GATE__.hostsReserva).
//  Una palabra sin punto casa con una etiqueta del host (treatwell -> treatwell.nl,
//  widget.treatwell.es); con punto, con ese host o un subdominio suyo.
//  Y LA HOJA DE RESERVA PROPIA: un ancla (#reservar) o un boton que abre un panel
//  (aria-controls, popovertarget, data-target) convierte si lo que abre recoge el
//  dato: un formulario, o un enlace o un iframe que convierten por si mismos.
const RE_CONVIERTE = /^tel:|^mailto:|wa\.me|whatsapp|calendly|cal\.com|typeform|hubspot|^https?:\/\/[^\/]*(book|meet)/i;
const RE_RUTA_CONV = /contact|contacto|audit|auditor|presupuesto|cita|reserv|book|boek|afspraak|offerte|rendez|demo|devis|rdv|quote|empez|start|signup|sign-up|registro|register|checkout|carrito|cart|comprar|apply|candidat|trial|prueba|merci|gracias/i;
const HOSTS_RESERVA_BASE = ['bjootify', 'treatwell', 'salonized', 'fresha', 'planity', 'booksy', 'setmore',
  'simplybook', 'timify', 'acuityscheduling', 'youcanbook', 'doctolib', 'vagaro', 'mindbodyonline',
  'phorest', 'uala', 'zenoti'];
const HOSTS_RESERVA = HOSTS_RESERVA_BASE.concat(
  (Array.isArray(CFG.hostsReserva) ? CFG.hostsReserva : String(CFG.hostsReserva || '').split(/[\s,]+/))
    .map(h => String(h).trim().toLowerCase().replace(/^https?:\/\//, '').replace(/\/.*$/, ''))
    .filter(Boolean));
function esHostReserva (href) {
  let u; try { u = new URL(href, BASE); } catch (e) { return false; }
  if (!/^https?:$/.test(u.protocol)) return false;
  const host = u.hostname.toLowerCase(), etiquetas = host.split('.');
  return HOSTS_RESERVA.some(h => h.includes('.') ? (host === h || host.endsWith('.' + h)) : etiquetas.includes(h));
}
// 1-nov-2026 · «la misma web» es el mismo SITIO, no el mismo origen: el alta de una aplicacion vive en
// app.<dominio>, y el barrido de las webs publicadas la daba por «otra web» (hero que ENLAZA, en falso).
// Dominio registrable aproximado: las dos ultimas etiquetas, o tres tras un sufijo corto de pais (co.uk).
function sitioDe (host) {
  const e = String(host || '').toLowerCase().split('.');
  const n = (e.length > 2 && e[e.length - 1].length === 2 && /^(co|com|org|net|gob|gov|ac|edu)$/.test(e[e.length - 2])) ? 3 : 2;
  return e.slice(-n).join('.');
}
function mismoSitio (u) {
  if (u.origin === ORIGEN) return true;
  let o; try { o = new URL(ORIGEN); } catch (e) { return false; }
  return /^https?:$/.test(u.protocol) && sitioDe(u.hostname) === sitioDe(o.hostname);
}
function convierteSolo (el) {
  if (el.tagName === 'IFRAME') return esHostReserva(el.src || '') || RE_CONVIERTE.test(el.getAttribute('src') || '');
  if (el.tagName === 'BUTTON' || el.tagName === 'INPUT') return !!el.closest('form');
  const h = el.getAttribute('href') || '';
  if (RE_CONVIERTE.test(h) || esHostReserva(h)) return true;
  if (h.charAt(0) === '#') return false;
  // en el mismo origen cuenta la ruta; en un subdominio hermano, tambien la consulta (?entrar=registro)
  try { const u = new URL(el.href, BASE);
        return mismoSitio(u) && RE_RUTA_CONV.test(u.pathname + (u.origin === ORIGEN ? '' : u.search)); }
  catch (e) { return RE_RUTA_CONV.test(h); }
}
function abreA (el) {
  const h = el.getAttribute('href') || '';
  let id = /^#./.test(h) ? h.slice(1) : '';
  if (!id) id = el.getAttribute('aria-controls') || el.getAttribute('popovertarget') ||
                (el.getAttribute('data-target') || el.getAttribute('data-bs-target') || '').replace(/^#/, '');
  if (!id) return null;
  try { return document.getElementById(decodeURIComponent(id.split(/\s+/)[0])); } catch (e) { return null; }
}
function convierte (el) {
  if (convierteSolo(el)) return true;
  const d = abreA(el);
  if (!d || d === el || d.contains(el)) return false;
  return !!(d.matches('form') || d.querySelector('form') ||
            [...d.querySelectorAll('a[href],iframe[src]')].some(convierteSolo));
}
// ── /CONVIERTE ────────────────────────────────────────────────────────────────
// «Primaria» = accion con relleno propio. Dos rellenas del mismo peso es el
// hero-que-enlaza descrito en 09 §3: el visitante elige la opcion mas barata,
// que es irse.
function primaria (el) {
  const s = getComputedStyle(el);
  const bg = s.backgroundColor || '';
  const m = bg.match(/rgba?\(([^)]+)\)/);
  if (!m) return false;
  const p = m[1].split(',').map(Number);
  if (p.length > 3 && p[3] < 0.5) return false;
  const claro = p[0] > 240 && p[1] > 240 && p[2] > 240;   // blanco = fantasma
  return !claro;
}

const enlacesInternos = (() => {
  const vistos = new Set();
  bloques.forEach(b => q(b, 'a[href]').filter(visible).forEach(a => {
    const h = a.getAttribute('href') || '';
    if (/^(#|javascript:|mailto:|tel:)/i.test(h)) return;
    let u; try { u = new URL(a.href, BASE); } catch (e) { return; }
    if (u.origin !== ORIGEN) return;
    const dest = u.pathname.replace(/\/index\.html?$/, '/');
    if (dest === RUTA.replace(/\/index\.html?$/, '/')) return;   // a si misma
    vistos.add(dest);
  }));
  return [...vistos];
})();

/* ENLACES tiene un TOPE: no se pueden exigir mas destinos de los que existen.
 * ---------------------------------------------------------------------------
 * 🔴 27-sep-2026 · Dos webs de UNA sola pagina de contenido (mas privacidad y
 *    cookies, a proposito) suspendian «ENLACES · 0 enlaces internos de cuerpo
 *    (minimo 2)». No habia a donde enlazar: ningun diseno las aprobaba sin
 *    inventar paginas. Y la razon del minimo de su tipo -«la oferta y la
 *    conversion»- la cumplian: la oferta vive en otro dominio y la conversion es
 *    un mailto, que este recuento no cuenta a proposito.
 * Cuantos destinos hay lo dice el SITIO, no una declaracion que envejece: su
 * sitemap, menos esta pagina y menos las legales (RE_RUTA_LEGAL, la misma del
 * tipo). El minimo pasa a ser min(el del tipo, las OTRAS paginas de contenido).
 * Con un sitemap de 3 URLs y 2 legales, 0; con una pagina hermana, 1. Si el
 * sitio crece, el minimo vuelve solo.
 * Tres cautelas, las tres a favor de la regla entera:
 *   · sin sitemap legible (404, un indice de sitemaps, CORS en una copia local)
 *     no hay tope: la regla se aplica como siempre, y la nota dice por que;
 *   · si ESTA pagina enlaza -nav y pie incluidos- a una pagina de contenido que
 *     el sitemap no lista, el sitemap esta incompleto y tampoco hay tope. Si no,
 *     un sitemap que olvida paginas apagaria la regla en el sitio entero;
 *   · solo cuentan los <url><loc> del espacio de nombres del sitemap: los
 *     <image:loc> son imagenes, no paginas.
 * La lectura es SINCRONA a proposito: el gate devuelve su JSON en la misma
 * vuelta, y asi lo llaman el banco, la consola y run-gate.js. */
const normRuta = p => (p || '/').replace(/\/index\.html?$/, '/');
const RUTA_PROPIA = normRuta(RUTA);
const esPagina = d => !/\.(?!html?$|php$)[a-z0-9]{2,5}$/i.test(d);   // un .pdf o un .webp no es una pagina
const SITEMAP = (() => {
  let locs = null, fuente = '', motivo = '';
  if (Array.isArray(CFG.sitemap)) { locs = CFG.sitemap.map(String); fuente = '__GATE__.sitemap'; }
  // Una copia local no puede leer el sitemap de su origen (CORS), y pedirlo
  // saldria a la red en cada corrida del banco: se dice y no se pide.
  else if (location.protocol === 'file:') motivo = 'copia local (file://): la lista va en __GATE__.sitemap';
  else {
    const url = ORIGEN + '/sitemap.xml';
    try {
      const x = new XMLHttpRequest();
      x.open('GET', url, false);
      x.send(null);
      if (x.status !== 200) motivo = `${url} respondio ${x.status}`;
      else {
        const doc = new DOMParser().parseFromString(x.responseText || '', 'application/xml');
        const r = doc.documentElement, nombre = r ? r.localName : '';
        if (nombre === 'sitemapindex') motivo = `${url} es un indice de sitemaps`;
        else if (nombre !== 'urlset') motivo = `${url} no es un sitemap (raiz «${nombre || 'ninguna'}»)`;
        else {
          locs = [...r.children].filter(u => u.localName === 'url')
            .map(u => [...u.children].find(c => c.localName === 'loc' && c.namespaceURI === r.namespaceURI))
            .filter(Boolean).map(l => l.textContent.trim());
          fuente = url;
        }
      }
    } catch (e) { motivo = `${url} no se pudo leer (${(e && e.name) || e})`; }
  }
  if (!locs) return { leido: false, motivo };
  const rutas = new Set();
  for (const l of locs) {
    let u; try { u = new URL(l, ORIGEN + '/'); } catch (e) { continue; }
    if (u.origin === ORIGEN) rutas.add(normRuta(u.pathname));
  }
  const otras = [...rutas].filter(d => d !== RUTA_PROPIA && !RE_RUTA_LEGAL.test(d));
  return { leido: true, fuente, urls: rutas.size, otras };
})();
const faltanEnSitemap = !SITEMAP.leido ? [] : (() => {
  const d = new Set();
  document.querySelectorAll('a[href]').forEach(a => {
    if (/^(#|javascript:|mailto:|tel:)/i.test(a.getAttribute('href') || '')) return;
    let u; try { u = new URL(a.href, BASE); } catch (e) { return; }
    if (u.origin !== ORIGEN) return;
    const r = normRuta(u.pathname);
    if (r !== RUTA_PROPIA && !RE_RUTA_LEGAL.test(r) && esPagina(r) && !SITEMAP.otras.includes(r)) d.add(r);
  });
  return [...d];
})();
const TOPE_ENLACES = (SITEMAP.leido && !faltanEnSitemap.length) ? SITEMAP.otras.length : Infinity;
const MIN_ENLACES  = Math.min(PERFIL.minEnlaces, TOPE_ENLACES);

/* ---------------------------------------------------------------------------
 * 4 · Medidas (H3 «lo del ancho») y escala
 * ------------------------------------------------------------------------- */
/* MEDIDA REAL DE LA LINEA, no la teorica.
 * ---------------------------------------------------------------------------
 * El metodo de canvas (ancho / ancho medio de caracter) da los caracteres que
 * CABRIAN. La linea real rompe en un espacio, asi que siempre es mas corta.
 * Verificado a mano en 13 parrafos de 3 paginas: canvas 89-90 donde la linea
 * real era 77-87, y canvas 84-85 donde era 73-83. Hasta 13 caracteres de mas,
 * SIEMPRE al alza — es decir, acusando de mas.
 * Aqui se busca por biseccion el caracter en el que cambia la coordenada Y:
 * ~9 llamadas por parrafo y el numero es el que se ve en pantalla.
 * (El gate de 11-medidas §7 usa canvas: sus cifras son el techo, no la linea.)
 */
function cplReal (p) {
  const nodo = [...p.childNodes].find(n => n.nodeType === 3 && n.textContent.trim().length > 60);
  if (!nodo) return null;
  const t = nodo.textContent, r = document.createRange();
  const yDe = i => { r.setStart(nodo, i - 1); r.setEnd(nodo, i);
                     const c = r.getBoundingClientRect(); return c.height ? c.top : null; };
  const xDe = i => { r.setStart(nodo, i - 1); r.setEnd(nodo, i);
                     const c = r.getBoundingClientRect(); return c.height ? c.left : null; };
  // 🔴 20-ago-2026 · SE MIDE DESDE EL PRINCIPIO DE UNA LINEA, NO DEL NODO.
  //    Este bloque cogia el primer nodo de texto suelto y media desde su primer
  //    caracter. Si el parrafo empieza con un elemento en linea -- `<strong>`,
  //    `<a>`, `<em>` -- ese nodo arranca A MITAD DE LINEA, y lo que se medi­a era
  //    el TROZO que quedaba hasta el salto: no una linea.
  //    Medido en la portada de climentmedia: un parrafo de 544px de ancho, con
  //    ~73 cpl reales, devolvia **2**. Con tres parrafos asi, la mediana bajaba
  //    a 43 y el gate acusaba de "linea demasiado corta" a una pagina correcta.
  //    Y el falso positivo NO es simetrico: hunde la mediana, nunca la sube, o
  //    sea que siempre acusa de lo mismo. Fixture: `cpl-strong-inicial.html`,
  //    que es `guia-maquetada.html` con el mismo texto envuelto en <strong>.
  const cs = getComputedStyle(p), pr = p.getBoundingClientRect();
  const izquierda = pr.left + parseFloat(cs.paddingLeft || 0) + parseFloat(cs.borderLeftWidth || 0);
  const TOL = 4;
  let i0 = 1, x0 = null;
  while (i0 < t.length) { x0 = xDe(i0); if (x0 !== null && x0 <= izquierda + TOL) break; i0++; }
  if (i0 >= t.length || x0 === null) return null;   // el nodo no llega a empezar ninguna linea
  const y0 = yDe(i0);
  if (y0 === null) return null;
  const tope = Math.min(t.length, 2000);
  const yFin = yDe(tope);
  if (yFin === null || yFin <= y0 + 2) return null;      // cabe en una linea: no mide nada
  let lo = i0, hi = tope;
  while (lo + 1 < hi) { const mid = (lo + hi) >> 1; const y = yDe(mid);
                        if (y === null || y <= y0 + 2) lo = mid; else hi = mid; }
  // ⚠️ `lo` es un indice en el texto FUENTE, y el HTML lleva saltos de linea e
  // indentacion que en pantalla colapsan a UN espacio. Contarlos daba 90
  // caracteres a un parrafo que solo tiene 95 en total. Se cuenta el texto
  // RENDERIZADO, que es el unico que ve el lector.
  return t.slice(i0 - 1, lo).replace(/\s+/g, ' ').trim().length;
}

const cvs = document.createElement('canvas'), ctx = cvs.getContext('2d');
const cpls = [];
// ⚠️ SOLO BLOQUES DE TEXTO HOJA. Un <li> que CONTIENE <p> no es una linea de
// texto, es un envoltorio: medir su ancho contra el texto concatenado de sus
// hijos da un numero inventado. Medido: `li.hito` del molde 17 daba 97 cpl
// mientras su <p> de dentro, que es lo que se lee, estaba en 52ch. Falso
// positivo del instrumento, no defecto de la pagina.
const BLOQUE_DENTRO = 'p,div,ul,ol,li,table,figure,blockquote,section,article,h1,h2,h3,h4,h5,h6';
for (const p of raiz.querySelectorAll('p,li')) {
  const t = (p.innerText || '').trim();
  if (t.length < 90 || esCromo(p)) continue;
  if (p.querySelector(BLOQUE_DENTRO)) continue;
  const r = p.getBoundingClientRect(); if (r.width < 60) continue;
  const s = getComputedStyle(p);
  ctx.font = `${s.fontStyle} ${s.fontWeight} ${s.fontSize} ${s.fontFamily}`;
  const m = t.replace(/\s+/g, ' ').slice(0, 400);
  const anchoMedio = ctx.measureText(m).width / m.length;
  if (!anchoMedio) continue;
  const real = cplReal(p);
  cpls.push({ cpl: real !== null ? real : Math.round(r.width / anchoMedio),
              metodo: real !== null ? 'linea real' : 'canvas (estimado, techo)',
              enCelda: enCeldaDeRejilla(p),
              em: +(r.width / parseFloat(s.fontSize)).toFixed(1),
              tag: p.tagName, len: t.length,
              sel: p.tagName.toLowerCase() + '.' + ((p.getAttribute('class') || '—').split(' ')[0]),
              txt: t.slice(0, 40) });
}
const mediana = a => { if (!a.length) return null; const s = [...a].sort((x, y) => x - y);
                       return s.length % 2 ? s[(s.length - 1) / 2] : (s[s.length / 2 - 1] + s[s.length / 2]) / 2; };
// La MEDIANA se calcula solo sobre COLUMNAS DE LECTURA. El rango 45-90 gobierna
// texto corrido, NO celdas de rejilla: una celda de `pasos-numerados` a 4
// columnas da 33 cpl y esta bien, es una etiqueta (10-vocabulario §3).
// Mezclarlas hundia la mediana de una pagina correcta a 34,5.
//
// 🔴 24-ago-2026 · EL FILTRO ERA `len >= 200`, QUE ES UNA PROXY Y SE ROMPE.
//    Daba por hecho que una celda de rejilla lleva texto corto. Un TESTIMONIO
//    no: son 200-400 caracteres dentro de una tarjeta de 286px, y por ahi se
//    colaban 10 de los 12 "parrafos de lectura" de una pagina.
//    Medido en site-c.example/hipnosis-para-recuperar-a-tu-pareja-en-san-diego
//    a 1298px: cplMediana 34 y aviso de "linea demasiado corta", cuando el
//    UNICO parrafo de prosa real medi­a 493px a 17px = ~65 cpl, que esta bien.
//    Mismo aviso en las 5 paginas de ciudad y en /recuperar-el-amor/: seis
//    paginas acusadas, cinco de ellas destino de sus anuncios.
//    El discriminador no es cuanto texto tiene: es DONDE VIVE. `contenedor2D`
//    ya sabe distinguir una rejilla con columnas de verdad, y es un hecho de
//    la maqueta, no una suposicion sobre la longitud.
//    (la funcion enCeldaDeRejilla vive junto a contenedor2D, que es de donde
//    sale su criterio.)
// 🔴 19-dic-2026 · UN PARRAFO DE LECTURA SE CUENTA EN LINEAS, NO EN CARACTERES. Los 200 caracteres son un filtro de la
//    MUESTRA (que la mediana salga de parrafos que de verdad llenan lineas), no una exigencia de contenido. A 1200 px, 200
//    caracteres son ~3 lineas; a 390 son ~5, y la nota de diseno (p7, «se escanea») pide que ningun parrafo pase de 6
//    lineas a 390. Entre las dos reglas quedaba un hueco de 200 a ~250 caracteres: oliverservices partio 13 muros por una
//    frase y la pagina cayo a menos de 3 parrafos «de lectura» y dio 4 FALLA (aviso de cpl + otro aviso), 7-dic.
//    Primera version (e15e5c2): contaba un parrafo con su linea real medida que llegaba a su tercera linea (len > 2 x cpl).
//    19-dic, tarde (oliverservices, AL-PARRAFOS 41bfbc3): con la regla de 3 lineas, un parrafo de 3 lineas a 390 tiene ~1,5
//    a 1366 y la misma pagina volvia a dar «NO calculada» en ordenador (bureaux 1, fin de chantier 2, vitres 0) y FALLA con
//    el aviso de imagenes. La muestra no necesita 3 lineas: cplReal da null si el parrafo cabe en una, y si da un numero es
//    el de una linea ENTERA medida en pantalla. Cuenta, pues, todo parrafo con su linea real medida, en cualquier ancho.
const esLectura = c => c.tag === 'P' && !c.enCelda && (c.len >= 200 || c.metodo === 'linea real');
const lectura = cpls.filter(esLectura).map(c => c.cpl);
const cplMediana = mediana(lectura);
const cplMalos = cpls.filter(c => c.cpl > 80).sort((a, b) => b.cpl - a.cpl);

const textoPropio = el => [...el.childNodes].some(n => n.nodeType === 3 && n.textContent.trim().length > 1);
// 🔴 30-nov-2026 · LA LETRA DE UN DIBUJO SVG SE CUENTA COMO SE PINTA. Un <text> de un SVG con viewBox se pinta a su
//    font-size POR la escala del viewBox, y getComputedStyle da el font-size sin escalar. El dibujo de una guia declara
//    15, 16 y 21 px y a 1298 se pinta a 17,7, 18,9 y 24,8 (escala 1,18), tamanos que la pagina no escribe: el censo contaba
//    15, 16 y 21, veia 4 saltos ciegos que nunca se pintan y no veia los tres niveles de mas. Aqui cuenta lo pintado
//    (font-size x sqrt|det| de getScreenCTM(), la misma medida que M5 de mobile-gate), y lo que no esta en la escala se
//    nombra aparte (abajo, fueraDeEscala).
const fuentes = new Set(), fuentesHtml = new Set(), espaciados = new Set(), letraDibujo = [];
for (const el of raiz.querySelectorAll('*')) {
  if (esCromo(el) || !visible(el)) continue;
  const s = getComputedStyle(el);
  if (textoPropio(el)) {
    const css = parseFloat(s.fontSize);
    let px = css;
    if (typeof SVGElement !== 'undefined' && el instanceof SVGElement && el.getScreenCTM) {
      const m = el.getScreenCTM();
      const escala = m ? Math.sqrt(Math.abs(m.a * m.d - m.b * m.c)) : 1;
      if (escala > 0) px = css * escala;
      letraDibujo.push({ txt: el.textContent.trim().replace(/\s+/g, ' ').slice(0, 40), css, px: Math.round(px * 10) / 10, escala });
    } else fuentesHtml.add(Math.round(css * 10) / 10);
    fuentes.add(Math.round(px * 10) / 10);
  }
  ['marginTop', 'marginBottom', 'paddingTop', 'paddingBottom', 'rowGap'].forEach(k => {
    const v = Math.round(parseFloat(s[k]) || 0); if (v > 0) espaciados.add(v);
  });
}
// Solo la BANDA DE TEXTO (11-28px): es donde el ojo distingue ~4-5 niveles.
// Un h1 de 44px y un pie de 10px no compiten entre si.
const banda = [...fuentes].filter(v => v >= 11 && v <= 28).sort((a, b) => a - b);
let saltosCiegos = 0;
for (let i = 1; i < banda.length; i++) if (banda[i] / banda[i - 1] < 1.08) saltosCiegos++;
// La letra pintada de un dibujo, en la banda, que no es ninguno de los tamanos que la pagina escribe en HTML (a mas de
// 0,5 px de todos): un nivel que la escala no tiene. company-brain a 1298 (30-nov): el dibujo declara 15, 16 y 21 y se
// pinta a 17,7, 18,9 y 24,8; la pagina escribe 11,8 · 12 · 14 · 16 · 22,4. Por debajo de 11 px no es escala: es letra
// chica, y la mide M5 de mobile-gate.
const fueraDeEscala = [];
const escalaHtml = [...fuentesHtml].filter(v => v >= 11 && v <= 28).sort((a, b) => a - b);
{
  const vistos = new Set();
  for (const d of letraDibujo) {
    if (d.px < 11 || d.px > 28 || !escalaHtml.length || vistos.has(d.px)) continue;
    const cerca = escalaHtml.reduce((a, b) => Math.abs(b - d.px) < Math.abs(a - d.px) ? b : a);
    if (Math.abs(cerca - d.px) > 0.5) { vistos.add(d.px); fueraDeEscala.push({ ...d, cerca }); }
  }
}

/* ---------------------------------------------------------------------------
 * 4b · ANCHO-MIN — el contenedor REAL contra el declarado, y la celda
 * ---------------------------------------------------------------------------
 * POR QUE SE ANADIO (control positivo F2, 10-ago-2026):
 * `molde-home-roto.html` (fixture congelado) daba `VEREDICTO: PASA · fallos: [] · cplMediana: null`
 * estando VISIBLEMENTE rota: 4 de sus 7 secciones a 568px en vez de 1120, y la
 * rejilla en columnas de 188,7px. La causa es que los 19 moldes comparten el
 * nombre de clase `.sec__in` y al concatenar sus <style> gana el ultimo, que la
 * fija a `var(--texto)` (62ch = 568,172px) en vez de `var(--ancho)` (1120px).
 *
 * El gate no lo veia porque SOLO MEDIA LINEAS DEMASIADO LARGAS. Ningun parrafo
 * de esa pagina llega a 200 caracteres, asi que `cplMediana` salio `null`: la
 * unica medida de anchura que habia NO LLEGO A EJECUTARSE. Un control positivo
 * que aprueba en vacio no calibra el gate, lo exime.
 *
 * Se mide lo contrario de lo que ya se medía: no que la linea sea larga, sino
 * que el CONTENEDOR sea estrecho — que es como se ve el mismo defecto cuando el
 * texto es corto.
 * ------------------------------------------------------------------------- */
const VIEWPORT_ANCHO = 1200;   // por debajo NO se juzga anchura: manda el aparato
const RATIO_WRAP     = 0.75;   // 🟡 PROVISIONAL — ver tabla de umbrales
const CELDA_MIN      = 240;    // px · MEDIDO — ver tabla de umbrales
const juzgaAncho     = innerWidth >= VIEWPORT_ANCHO;

// Sonda unica: resuelve longitudes CSS (px, rem, ch, vw...) y colores usando el
// motor del navegador, sin reimplementar ninguna conversion a mano.
const sonda = document.createElement('div');
sonda.style.cssText = 'position:absolute;left:-9999px;top:0;visibility:hidden;height:0';
document.body.appendChild(sonda);
function resolverPx (valor) {
  sonda.style.width = ''; sonda.style.width = valor;
  const w = sonda.getBoundingClientRect().width;
  return w > 0 ? w : null;
}

// El ancho declarado por el sitio. NO se infiere de las medidas: si no hay token,
// se dice que no se ha comprobado. Un cero de busqueda es un no-match, no una
// ausencia — inventar aqui un `wrap` a partir del maximo medido convertiria un
// diseno legitimo de hero ancho + cuerpo estrecho en un fallo.
const WRAP = (() => {
  const cs = getComputedStyle(document.documentElement);
  for (const n of ['--ancho', '--wrap', '--contenedor', '--container',
                   '--max-ancho', '--maxw', '--medida', '--content-width']) {
    const v = (cs.getPropertyValue(n) || '').trim();
    if (!v) continue;
    const px = resolverPx(v);
    if (px && px >= 600) return { token:n, valor:v, px:Math.round(px) };
  }
  return null;
})();

const mote = el => el.tagName.toLowerCase() + '.' +
                   ((el.getAttribute('class') || '—').split(' ')[0]);

// Contenedor del bloque = el descendiente MAS ANCHO con `max-width` distinto de
// `none`. Es el elemento que decide hasta donde llega la seccion.
function contenedorDe (b) {
  let mejor = null, w = 0;
  b.els.forEach(e => [e, ...e.querySelectorAll('*')].forEach(x => {
    if (!visible(x) || getComputedStyle(x).maxWidth === 'none') return;
    const r = x.getBoundingClientRect();
    if (r.width > w) { w = r.width; mejor = x; }
  }));
  return mejor ? { w: Math.round(w), sel: mote(mejor) } : null;
}

/* CELDA DE CIFRA — la banda de datos no es una rejilla de tarjetas.
 * ---------------------------------------------------------------------------
 * 🔴 27-sep-2026 · El suelo de 240px se midio sobre celdas de TARJETA (titular y
 *    parrafo), y una banda de cifras entraba por la misma puerta: su etiqueta
 *    pasa el filtro de 20 caracteres. Dos webs de una pagina salian acusadas con
 *    celdas de 236 y 196px en las que TODAS las cifras cabian en una linea y las
 *    etiquetas iban a 22-31 cpl. El molde 06 de la casa limita su etiqueta a 22ch
 *    (196px a 14px) a cualquier ancho, y en movil vive en celdas de 167px por
 *    diseno: lo que una cifra necesita no es 240px, es LEERSE DE UN VISTAZO. Por
 *    eso su «que la rompe» es la cifra que deja de barrerse, no la celda estrecha.
 * Celda de cifra = su texto MAYOR lleva un digito, mide <=12 caracteres y es
 * >=2x la letra menor de la celda, y la celda NO lleva titular ni parrafo. Medido
 * a 1422px sobre los 20 moldes, los fixtures de rejilla y las dos webs:
 *   cifra:   06 (x4,0) · home rota «datos» (x3,38) · las dos webs (x2,27 y x2,4),
 *            ninguna con <p> ni titular
 *   tarjeta: 10-precios tiene cifra (x3,43) pero lleva titular y parrafo; 05, 03,
 *            07, 09, 14 y 16 no tienen cifra, y sus letras van de x1,14 a x1,75
 * Una celda de cifra no se mide contra 240px: se mide su cifra ENTERA, que tiene
 * que ir en una linea y dentro de la celda. Y sigue contando como rejilla para el
 * suelo del CONTENEDOR: una banda estrujada por una colision sigue saltando. */
function cifraDe (c) {
  if (c.querySelector('p,h1,h2,h3,h4,h5,h6')) return null;
  const propio = e => [...e.childNodes].filter(n => n.nodeType === 3)
                        .map(n => n.textContent).join('').replace(/\s+/g, ' ').trim();
  const textos = [c, ...c.querySelectorAll('*')].filter(e => visible(e) && propio(e))
                   .map(e => ({ e, px: parseFloat(getComputedStyle(e).fontSize), t: propio(e) }));
  if (textos.length < 2) return null;
  const mayor = textos.reduce((a, x) => (x.px > a.px ? x : a));
  const menor = Math.min(...textos.filter(x => x !== mayor).map(x => x.px));
  if (!/\d/.test(mayor.t) || mayor.t.length > 12 || mayor.px < 2 * menor) return null;
  const r = document.createRange(); r.selectNodeContents(mayor.e);
  const lineas = new Set([...r.getClientRects()].filter(x => x.height > 0)
                           .map(x => Math.round(x.top))).size;
  const cs = getComputedStyle(c);
  const util = c.clientWidth - (parseFloat(cs.paddingLeft) || 0) - (parseFloat(cs.paddingRight) || 0);
  return { texto: mayor.t, lineas, desborda: r.getBoundingClientRect().width > util + 1 };
}

// 6-nov-2026 · UNA FILA DE FORMULARIO NO ES UNA REJILLA DE TARJETAS. Dos campos
// lado a lado (`.fila-2`) pasaban por dos celdas: el innerText de un campo con un
// <select> lleva TODAS sus opciones, y con eso llega a los 20 caracteres. Medido
// el 5-nov en una web nuestra: «1 seccion CON REJILLA ... a 704px» en su pagina de
// empleo, y su contacto, con el mismo formulario y el mismo ancho, PASABA porque
// sus opciones eran mas cortas. Un campo = la celda ES un control o lo lleva, y no
// lleva titular: una tarjeta con su <h3> y un <input> sigue siendo tarjeta (lo
// caza `grid-squeezed-input.html`; su pareja que pasa es `form-row.html`).
const CONTROL = 'input:not([type=hidden]):not([type=submit]):not([type=button]),select,textarea';
const esCampo = c => (c.matches(CONTROL) || !!c.querySelector(CONTROL)) &&
                     !c.querySelector('h1,h2,h3,h4,h5,h6');

// Celda de rejilla = hijo directo de un contenedor 2D de >=2 COLUMNAS que lleva
// texto propio. Se exige texto (>=20 caracteres) a proposito: una tira de logos
// o una fila de iconos son legitimamente estrechas y no son celdas de tarjeta.
function celdasDe (b) {
  const out = [];
  b.els.forEach(e => [e, ...e.querySelectorAll('*')].forEach(x => {
    if (!/(^|-)(grid|flex)$/.test(getComputedStyle(x).display)) return;
    // 24-ago-2026 · UNA FILA DE BOTONES NO ES UNA REJILLA, y ANCHO-MIN la
    // acusaba como tal. El filtro de «>=20 caracteres» existe para excluir
    // logos e iconos, pero un CTA LLEVA TEXTO -«Escribirme por WhatsApp» son
    // 23 caracteres-, asi que dos botones en un flex pasaban por dos celdas de
    // tarjeta y su contenedor -510px- salia acusado de estrecho. Es estrecho A
    // PROPOSITO: unos botones centrados no deben medir 1120px.
    // Medido en site-c.example: ANCHO-MIN saltaba en /recuperar-el-amor/ y
    // /vidente-.../ señalando «bloque 7, p.banda-btns a 510px» en las dos, y
    // ninguna de las dos tenia una rejilla ahi. Es el falso positivo que apaga
    // un gate: acusa de algo que esta bien y no se puede arreglar sin empeorar.
    const hijos = [...x.children].filter(visible)
                                 // Solo se excluye el hijo que ES una accion, NO el que CONTIENE
                                 // una. La primera version anadio ademas
                                 // !c.querySelector(SEL_ACC + ':only-child'), y eso se llevaba por
                                 // delante las tarjetas de verdad: una tarjeta cuyo titulo es un
                                 // enlace lo cumple. Con eso `celdasDe` devolvia vacio, `conRejilla`
                                 // salia false y ANCHO-MIN DEJABA DE MIRAR — el arreglo del falso
                                 // positivo se habia comido la regla entera, y en produccion parecia
                                 // funcionar. Lo caza `rejilla-estrujada.html`: para eso existe un
                                 // caso rojo y no solo casos que tienen que pasar.
                                 .filter(c => !c.matches(SEL_ACC))
                                 .filter(c => !esCampo(c))
                                 .filter(c => (c.innerText || '').trim().length >= 20);
    if (hijos.length < 2) return;
    const xs = new Set(hijos.map(c => Math.round(c.getBoundingClientRect().left)));
    if (xs.size < 2) return;                    // 1 columna apilada: no es rejilla
    // 26-dic-2026 · UNA COLUMNA CENTRADA TAMPOCO ES UNA REJILLA. Bordes izquierdos
    // distintos no prueban columnas: en un flex en columna con align-items:center cada
    // hijo empieza donde le deja su ancho, y una linea corta salia como «celda de
    // 200px» (una pagina de gracias: «p.g2-bien a 200px», sin rejilla). Columnas de
    // verdad son dos hijos LADO A LADO: que compartan altura. Lo caza
    // stacked-centered.html; su rojo sigue siendo grid-squeezed.html.
    const rs = hijos.map(c => c.getBoundingClientRect());
    const enFila = rs.some((r, i) => rs.some((q, j) => j > i &&
      Math.min(r.bottom, q.bottom) - Math.max(r.top, q.top) > 4 &&
      (r.right <= q.left + 1 || q.right <= r.left + 1)));
    if (!enFila) return;                        // todo apilado: no es rejilla
    hijos.forEach(c => out.push({ w: Math.round(c.getBoundingClientRect().width), sel: mote(c),
                                  cifra: cifraDe(c) }));
  }));
  return out;
}

const anchoBloques = bloques.map((b, i) => {
  const c = contenedorDe(b), todas = celdasDe(b);
  // Las celdas de CIFRA no entran en el suelo de 240px; SI cuentan como rejilla
  // para el suelo del contenedor (ver cifraDe).
  const cel = todas.filter(x => !x.cifra).sort((x, y) => x.w - y.w);
  const cif = todas.filter(x => x.cifra);
  return { n:i + 1, contW: c ? c.w : null, contSel: c ? c.sel : null,
           conRejilla: todas.length > 0,
           celdaMin: cel.length ? cel[0].w : null,
           celdaSel: cel.length ? cel[0].sel : null,
           cifras: cif.length,
           cifraMin: cif.length ? Math.min(...cif.map(x => x.w)) : null,
           partidas: cif.filter(x => x.cifra.lineas > 1 || x.cifra.desborda)
                        .map(x => ({ w: x.w, sel: x.sel, cifra: x.cifra.texto,
                                     lineas: x.cifra.lineas, desborda: x.cifra.desborda })) };
});

/* ---------------------------------------------------------------------------
 * 4c · CONTRASTE — texto sobre COLOR PLANO, AA 4,5:1
 * ---------------------------------------------------------------------------
 * Sin canvas: el canvas solo hace falta para leer el pixel de una FOTO. Sobre
 * color plano basta componer los fondos y aplicar WCAG 2.1 SC 1.4.3.
 * ⚠️ `getComputedStyle` NO devuelve rgb() cuando el autor escribio el color en
 * oklch/oklab/lab/display-p3: devuelve el mismo espacio de origen
 * (`oklch(0.62 0.21 258)`). Comparar cadenas o hacer parseInt ahi da basura.
 * Se resuelve con `color-mix(in srgb, VALOR 100%, transparent 0%)`, que obliga
 * al navegador a convertir a sRGB y devuelve `color(srgb r g b)`.
 * Verificado en este Chrome con los 7 sintaxis: hex, rgb, hsl, oklch, oklab,
 * lab y display-p3 — los 7 salen en `color(srgb ...)`.
 * ------------------------------------------------------------------------- */
const memoColor = new Map();
function aSRGB (valor) {
  const v = String(valor || '').trim();
  if (!v || v === 'transparent' || v === 'none') return null;
  if (memoColor.has(v)) return memoColor.get(v);
  sonda.style.color = 'rgb(1, 2, 3)';                       // centinela
  sonda.style.color = `color-mix(in srgb, ${v} 100%, transparent 0%)`;
  const c = getComputedStyle(sonda).color;
  let r = null;
  if (c !== 'rgb(1, 2, 3)') {
    const n = (c.match(/-?[\d.]+(?:e[-+]?\d+)?/g) || []).map(Number);
    if (n.length >= 3) {
      const k = x => Math.min(1, Math.max(0, x));           // fuera de gama -> recorta
      r = /^color\(/i.test(c)
        ? { r:k(n[0]), g:k(n[1]), b:k(n[2]), a: n.length > 3 ? n[3] : 1 }
        : { r:k(n[0]/255), g:k(n[1]/255), b:k(n[2]/255), a: n.length > 3 ? n[3] : 1 };
    }
  }
  memoColor.set(v, r);
  return r;
}
const BLANCO = { r:1, g:1, b:1, a:1 };
const componer = (frente, fondo) => ({
  r: frente.r * frente.a + fondo.r * (1 - frente.a),
  g: frente.g * frente.a + fondo.g * (1 - frente.a),
  b: frente.b * frente.a + fondo.b * (1 - frente.a), a:1 });
const luminancia = c => { const f = x => x <= 0.03928 ? x / 12.92 : Math.pow((x + 0.055) / 1.055, 2.4);
                          return 0.2126 * f(c.r) + 0.7152 * f(c.g) + 0.0722 * f(c.b); };
const contraste = (a, b) => { const L1 = luminancia(a), L2 = luminancia(b);
                              return (Math.max(L1, L2) + 0.05) / (Math.min(L1, L2) + 0.05); };
// 🔴 6-nov-2026 · SIN REDONDEAR ANTES DE COMPARAR. Devolvia toFixed(2): todo lo que cae entre
// 4,495 y 4,4999 salia 4,5 y pasaba el minimo de 4,5, y WCAG no deja redondear hacia arriba. Se vio
// al cuadrar un antetitulo de hero: 4,504 aqui y 4,49 en un detector de fuera (esa diferencia era el
// sitio del texto en el degradado, no esto; el agujero estaba igual). Se compara el valor entero; al
// informe va truncado (4,49), nunca subido. Banco: .malo-redondeo y .ok-justo de contrast-gradient.html.
const dosDec = x => Math.floor(x * 100) / 100;

/* 🔴 6-nov-2026 · UN DEGRADADO DE CSS NO ES UNA FOTO: SUS COLORES ESTAN EN EL CSS.
 * Hasta hoy cualquier background-image contaba como foto: NO MEDIBLE, una nota y
 * no un FALLO. Por ahi pasaron la puerta un boton de WhatsApp blanco sobre verde
 * a 2,1:1 (un CTA del lead) y un antetitulo a 4,49:1 sobre el degradado del hero,
 * en las 5 paginas de una web. Lo vio un detector de fuera, no la puerta.
 * Ahora se lee el degradado: en un linear-gradient, el color que cae debajo del
 * texto (9 puntos de la caja del texto, en su sitio de la linea del degradado);
 * en radial, conic, repeating, fixed o con un tamano propio, el peor de sus
 * colores. Se apila como un fondo mas (capas de arriba abajo, sobre el color de
 * fondo y los de debajo) y se queda el PEOR punto, no la media.
 * Sigue siendo NO MEDIBLE: una url() (o image-set, o lo que no se sabe leer) y
 * el texto pintado con su fondo (background-clip:text, o un relleno transparente).
 * Banco: structure-gate-tests/contrast-gradient.html (y sus mutantes, en el README). */
function trocear (s) {                 // comas de nivel 0: las de rgb(...) no cortan
  const out = []; let d = 0, cur = '';
  for (const ch of s) {
    if (ch === '(') d++; else if (ch === ')') d--;
    if (ch === ',' && d === 0) { out.push(cur.trim()); cur = ''; } else cur += ch;
  }
  if (cur.trim()) out.push(cur.trim());
  return out;
}
// Una parada «color [pos [pos]]» -> { c, pos:[...], raras } o null si no empieza por un color.
function leerParada (arg) {
  const m = arg.match(/^([a-z-]+\([^()]*\)|#[0-9a-f]{3,8}\b|[a-z]+\b)\s*(.*)$/i);
  if (!m) return null;
  const c = aSRGB(m[1]); if (!c) return null;
  const pos = m[2] ? m[2].trim().split(/\s+/) : [];
  return { c, pos, raras: pos.some(p => !/^-?[\d.]+(?:%|px)?$/.test(p)) };
}
const LADO = { top:[0, -1], bottom:[0, 1], left:[-1, 0], right:[1, 0] };
// Una capa de background-image -> { tipo:'lineal'|'peor', ... } o null (no se sabe leer).
function leerCapa (capa, talla, fija) {
  const m = capa.match(/^(repeating-)?(linear|radial|conic)-gradient\(([\s\S]*)\)$/i);
  if (!m) return null;
  const args = trocear(m[3]);
  const paradas = [];
  let dir = null;
  args.forEach((a, i) => {
    const p = leerParada(a);
    if (p) paradas.push(p);
    else if (i === 0) dir = a;          // direccion, forma o «from … at …»; si no, es una pista de color
  });
  if (paradas.length < 1) return null;
  const peor = { tipo:'peor', colores: paradas.map(p => p.c) };
  if (m[1] || m[2].toLowerCase() !== 'linear' || fija || paradas.some(p => p.raras) ||
      !/^(?:auto|auto auto|100% 100%|cover|contain)$/.test(talla)) return peor;
  let ang = 180, esquina = null;
  if (dir) {
    const a = dir.match(/^(-?[\d.]+)(deg|rad|turn|grad)\b/i);
    const t = dir.match(/^to\s+([a-z]+)(?:\s+([a-z]+))?/i);
    if (a) ang = +a[1] * ({ deg:1, rad:180 / Math.PI, turn:360, grad:0.9 })[a[2].toLowerCase()];
    else if (t) {
      const v = [t[1], t[2]].filter(Boolean).map(w => LADO[w.toLowerCase()]);
      if (v.some(x => !x)) return peor;
      if (v.length === 1) ang = ({ '0,-1':0, '1,0':90, '0,1':180, '-1,0':270 })[v[0].join()];
      else esquina = [v[0][0] + v[1][0], v[0][1] + v[1][1]];
    } else if (!/^in\s/i.test(dir)) return peor;
  }
  return { tipo:'lineal', ang, esquina, paradas };
}
// El color de un linear-gradient en el punto P (coordenadas de la ventana).
function colorLineal (g, caja, P) {
  const W = caja.w, H = caja.h;
  let dx, dy;
  if (g.esquina) { const L = Math.hypot(W, H) || 1; dx = g.esquina[0] * H / L; dy = g.esquina[1] * W / L; }
  else { const a = g.ang * Math.PI / 180; dx = Math.sin(a); dy = -Math.cos(a); }
  const len = Math.abs(W * dx) + Math.abs(H * dy) || 1;
  const x = len / 2 + (P.x - (caja.x + W / 2)) * dx + (P.y - (caja.y + H / 2)) * dy;
  // Paradas en px a lo largo de la linea, con el arreglo de la especificacion:
  // primera sin sitio = 0, ultima = largo, nunca hacia atras, las de en medio a partes iguales.
  const L = [];
  for (const s of g.paradas) {
    if (!s.pos.length) L.push({ c:s.c, p:null });
    for (const v of s.pos) L.push({ c:s.c, p: v.endsWith('%') ? parseFloat(v) / 100 * len : parseFloat(v) });
  }
  if (L[0].p === null) L[0].p = 0;
  if (L[L.length - 1].p === null) L[L.length - 1].p = len;
  let max = -Infinity;
  for (const s of L) if (s.p !== null) { if (s.p < max) s.p = max; max = s.p; }
  for (let i = 1; i < L.length; i++) if (L[i].p === null) {
    let j = i; while (L[j].p === null) j++;
    for (let k = i; k < j; k++) L[k].p = L[i - 1].p + (L[j].p - L[i - 1].p) * (k - i + 1) / (j - i + 1);
    i = j;
  }
  if (x <= L[0].p) return L[0].c;
  if (x >= L[L.length - 1].p) return L[L.length - 1].c;
  let i = 0; while (i < L.length - 2 && x > L[i + 1].p) i++;
  const a = L[i], b = L[i + 1], f = b.p > a.p ? (x - a.p) / (b.p - a.p) : 1;
  const al = a.c.a + (b.c.a - a.c.a) * f;            // premultiplicado, como pinta Chrome
  const mez = k => al > 0 ? (a.c[k] * a.c.a + (b.c[k] * b.c.a - a.c[k] * a.c.a) * f) / al : 0;
  return { r:mez('r'), g:mez('g'), b:mez('b'), a:al };
}
// La caja del texto propio del elemento (sus nodos de texto, no su caja entera).
function cajaDelTexto (el) {
  let x0 = Infinity, y0 = Infinity, x1 = -Infinity, y1 = -Infinity;
  for (const n of el.childNodes) {
    if (n.nodeType !== 3 || !n.textContent.trim()) continue;
    const rg = document.createRange(); rg.selectNodeContents(n);
    for (const r of rg.getClientRects()) {
      if (r.width < 1 || r.height < 1) continue;
      x0 = Math.min(x0, r.left); y0 = Math.min(y0, r.top); x1 = Math.max(x1, r.right); y1 = Math.max(y1, r.bottom);
    }
  }
  if (x0 === Infinity) { const r = el.getBoundingClientRect(); return { x0:r.left, y0:r.top, x1:r.right, y1:r.bottom }; }
  return { x0, y0, x1, y1 };
}
const TOPE_CANDIDATOS = 64;
// ¿Hay debajo del texto algo pintado que no sea un antepasado del elemento flotante? Se mira con
// elementsFromPoint en 3 puntos de la caja del texto. Fuera de la ventana no se puede mirar, y
// entonces se deja la cadena como estaba (es lo que hacia el gate antes de esto).
function debajoHayOtro (el, flot) {
  const t = cajaDelTexto(el);
  for (const fx of [0.1, 0.5, 0.9]) {
    const P = { x: t.x0 + (t.x1 - t.x0) * fx, y: t.y0 + (t.y1 - t.y0) * 0.5 };
    if (P.x < 0 || P.y < 0 || P.x >= innerWidth || P.y >= innerHeight) continue;
    let visto = false;                         // de arriba abajo: lo de ENCIMA del flotante no cuenta
    for (const e of document.elementsFromPoint(P.x, P.y)) {
      if (flot.contains(e)) { visto = true; continue; }   // el flotante y lo suyo
      if (!visto) continue;
      if (e.contains(flot)) break;             // un antepasado: aqui la cadena dice la verdad
      return true;                             // otra cosa pintada debajo: el hero, una foto
    }
  }
  return false;
}

// Fondo efectivo: se sube apilando fondos hasta el primero opaco. Devuelve los
// fondos posibles debajo del texto (uno si es color plano; uno por punto, o por
// color de parada, si hay un degradado), o { foto:true } si no es medible — y no
// medible NO es aprobado: se cuenta aparte y se dice.
function fondosDe (el) {
  const cadena = [];
  let degradado = false, opaco = false;
  for (let n = el; n && n.nodeType === 1; n = n.parentElement) {
    const cs = getComputedStyle(n);
    const ent = { n, cs, capas:[], bg: aSRGB(cs.backgroundColor) };
    if (cs.backgroundImage && cs.backgroundImage !== 'none') {
      if (/\btext\b/.test(cs.backgroundClip + ' ' + (cs.webkitBackgroundClip || ''))) return { foto:true };
      const tallas = trocear(cs.backgroundSize || 'auto');
      const fija = /\bfixed\b/.test(cs.backgroundAttachment || '');
      const capas = trocear(cs.backgroundImage);
      for (let i = 0; i < capas.length; i++) {
        if (capas[i] === 'none') continue;
        const g = leerCapa(capas[i], (tallas[i % tallas.length] || 'auto').trim(), fija);
        if (!g) return { foto:true };
        ent.capas.push(g);
      }
      if (ent.capas.length) degradado = true;
    }
    cadena.push(ent);
    if (ent.bg && ent.bg.a >= 0.99) { opaco = true; break; }
    if (ent.capas.some(g => g.tipo === 'lineal'
          ? g.paradas.every(p => p.c.a >= 0.99) : g.colores.every(c => c.a >= 0.99))) { opaco = true; break; }
  }
  // Algo de la cadena fuera del flujo (fixed o absolute) ANTES del primer fondo opaco: lo que
  // hay detras puede no ser su padre (una cabecera transparente encima del hero, un texto encima
  // de una <img> hermana). Se mira lo que de verdad hay debajo del texto; si es otra cosa que
  // sus antepasados, NO MEDIBLE: no se supone el blanco del body.
  const iFlota = cadena.findIndex(e => /^(?:fixed|absolute)$/.test(e.cs.position));
  if (iFlota >= 0 && !(opaco && cadena.length - 1 <= iFlota) && debajoHayOtro(el, cadena[iFlota].n))
    return { foto:true, flota:true };
  const apilar = lista => {           // lista de arriba abajo -> color sobre el lienzo blanco
    let f = BLANCO;
    for (let i = lista.length - 1; i >= 0; i--) if (lista[i] && lista[i].a > 0.02) f = componer(lista[i], f);
    return f;
  };
  // 🔴 6-nov-2026 · LA OPACIDAD APAGA LA LETRA. Entre el texto y el que pone su fondo, un
  // `opacity` pinta la letra a medias: la miga de una tienda, tinta oscura con opacity 0,55-0,7
  // sobre crema, se media 13,9:1 y se ve 3,6:1. Se multiplica en el alfa de la letra. La del que
  // pone el fondo, o la de mas arriba, apaga fondo y letra a la vez y no se cuenta aqui.
  // ⚠️ Solo la opacidad QUIETA. La de una aparicion (una seccion a opacity:0 que se revela al
  // bajar, con su transition o su animation) no es poco contraste: es que aun no se ha visto, y
  // contarla dio 42 elementos «a 1:1» en una portada sana. Esa se toma como revelada (1), y una
  // quieta por debajo de 0,5 tambien (texto escondido o decorativo: lo de antes de esto).
  let alfa = 1;
  for (let i = 0; i < (opaco ? cadena.length - 1 : cadena.length); i++) {
    const cs = cadena[i].cs, op = parseFloat(cs.opacity);
    if (!(op < 0.99)) continue;
    const anima = (cs.animationName && cs.animationName !== 'none') ||
                  (/\b(?:opacity|all)\b/.test(cs.transitionProperty || '') &&
                   (cs.transitionDuration || '').split(',').some(d => parseFloat(d) > 0));
    if (!anima) alfa *= op;
  }
  if (alfa < 0.5) alfa = 1;
  if (!degradado) return { colores:[apilar(cadena.map(e => e.bg))], degradado:false, alfa };
  const t = cajaDelTexto(el), puntos = [];
  for (const fx of [0.1, 0.5, 0.9]) for (const fy of [0.15, 0.5, 0.85])
    puntos.push({ x: t.x0 + (t.x1 - t.x0) * fx, y: t.y0 + (t.y1 - t.y0) * fy });
  const colores = [];
  for (const P of puntos) {
    let cands = [[]];
    for (const e of cadena) {
      let caja = null;
      for (const g of e.capas) {
        let vals;
        if (g.tipo === 'lineal') {
          if (!caja) {               // la caja de pintura: background-origin (padding-box por defecto)
            const r = e.n.getBoundingClientRect(), px = k => parseFloat(e.cs[k]) || 0;
            const o = e.cs.backgroundOrigin || 'padding-box';
            const bl = o === 'border-box' ? 0 : px('borderLeftWidth') + (o === 'content-box' ? px('paddingLeft') : 0);
            const br = o === 'border-box' ? 0 : px('borderRightWidth') + (o === 'content-box' ? px('paddingRight') : 0);
            const bt = o === 'border-box' ? 0 : px('borderTopWidth') + (o === 'content-box' ? px('paddingTop') : 0);
            const bb = o === 'border-box' ? 0 : px('borderBottomWidth') + (o === 'content-box' ? px('paddingBottom') : 0);
            caja = { x: r.left + bl, y: r.top + bt, w: Math.max(1, r.width - bl - br), h: Math.max(1, r.height - bt - bb) };
          }
          vals = [colorLineal(g, caja, P)];
        } else vals = g.colores;
        cands = cands.flatMap(c => vals.map(v => c.concat([v])));
        if (cands.length > TOPE_CANDIDATOS) return { foto:true };
      }
      cands = cands.map(c => c.concat([e.bg]));
    }
    for (const c of cands) colores.push(apilar(c));
  }
  return { colores, degradado:true, alfa };
}

// Un elemento con texto propio -> null (no se mira), { foto:true } (NO MEDIBLE) o su medida.
function medirContraste (el, cs) {
  const t = [...el.childNodes].filter(n => n.nodeType === 3)
                              .map(n => n.textContent).join(' ').replace(/\s+/g, ' ').trim();
  if (t.length < 3) return null;
  const r = el.getBoundingClientRect();
  if (r.height < 6 || r.width < 12) return null;          // sr-only / recortado
  // Lo que pinta la letra es -webkit-text-fill-color si esta puesto, no `color`.
  const relleno = aSRGB(cs.webkitTextFillColor);
  const fg0 = relleno || aSRGB(cs.color); if (!fg0) return null;
  if (fg0.a < 0.02) return { foto:true };                 // letra transparente: la pinta su fondo
  const f = fondosDe(el);
  if (f.foto) return { foto:true };
  const px = parseFloat(cs.fontSize), peso = parseInt(cs.fontWeight, 10) || 400;
  // WCAG 2.1 SC 1.4.3: texto grande (>=24px, o >=18,66px en negrita) baja a 3:1.
  const min = (px >= 24 || (px >= 18.66 && peso >= 700)) ? 3 : 4.5;
  let cr = Infinity;
  const fgA = { r:fg0.r, g:fg0.g, b:fg0.b, a: fg0.a * (f.alfa === undefined ? 1 : f.alfa) };
  for (const fondo of f.colores) {
    const fg = fgA.a >= 0.99 ? fgA : componer(fgA, fondo);
    cr = Math.min(cr, contraste(fg, fondo));
  }
  return { cr, min, px:Math.round(px), sel:mote(el), txt:t.slice(0, 32), degradado:f.degradado };
}

const malContraste = [];
let contrasteSobreFoto = 0, contrasteMedidos = 0, contrasteSobreDegradado = 0;
for (const el of raiz.querySelectorAll('*')) {
  if (esCromo(el) || !visible(el) || !textoPropio(el)) continue;
  const cs = getComputedStyle(el);
  if (parseFloat(cs.opacity) < 0.5) continue;
  const m = medirContraste(el, cs);
  if (!m) continue;
  if (m.foto) { contrasteSobreFoto++; continue; }
  contrasteMedidos++;
  if (m.degradado) contrasteSobreDegradado++;
  if (m.cr < m.min) malContraste.push({ ratio:dosDec(m.cr), min:m.min, px:m.px, sel:m.sel, txt:m.txt,
                                        degradado:m.degradado });
}
malContraste.sort((a, b) => a.ratio - b.ratio);

/* 🔴 6-nov-2026 · EL CROMO TAMBIEN ES TEXTO. Arriba se mide el cuerpo (<main> menos su
 * nav, header y footer); la cabecera, la miga y el pie no los media nadie en el navegador.
 * Se vio en una tienda: la pagina en la que estas, en la miga de pan, a 3,6:1 en sus 4
 * paginas, fuera de <main>. Aqui se mide todo texto dentro de un nav, header o footer de
 * la pagina, con la misma regla y el mismo fondo, y tres cuidados que el cuerpo no necesita:
 *   · solo lo que se VE ahora: visibility y la opacidad heredada (un submenu cerrado va a
 *     opacity:0 o visibility:hidden en su padre; medirlo seria blanco sobre blanco);
 *   · una cabecera transparente fija o absoluta encima del hero no tiene detras a su
 *     padre: NO MEDIBLE (fondosDe), nunca «blanco»;
 *   · un mismo fallo sale en cada pagina (es el mismo pie): el arreglo es uno.
 * Banco: structure-gate-tests/contrast-chrome.html. */
const seVeAhora = el => {
  if (getComputedStyle(el).visibility !== 'visible') return false;
  let op = 1;
  for (let n = el; n && n.nodeType === 1; n = n.parentElement) {
    op *= parseFloat(getComputedStyle(n).opacity);
    if (op < 0.5) return false;
  }
  return true;
};
const malCromo = [];
let cromoMedidos = 0, cromoNoMedibles = 0;
for (const el of document.body.querySelectorAll('*')) {
  if (!esCromo(el) || !visible(el) || !textoPropio(el) || !seVeAhora(el)) continue;
  const m = medirContraste(el, getComputedStyle(el));
  if (!m) continue;
  if (m.foto) { cromoNoMedibles++; continue; }
  cromoMedidos++;
  if (m.cr < m.min) malCromo.push({ ratio:dosDec(m.cr), min:m.min, px:m.px, sel:mote(el), txt:m.txt,
                                    degradado:m.degradado,
                                    en: (el.closest(CROMO).tagName || '').toLowerCase() });
}
malCromo.sort((a, b) => a.ratio - b.ratio);
sonda.remove();

const rolesDeclarados = bloques.map(b => b.rol).filter(Boolean);
const TIPO_ANAT = ANATOMIA_ALIAS[TIPO] || TIPO;
const anatomiaEsperada = ANATOMIA[TIPO_ANAT] || null;
/* Un `data-tipo` que no existe en la tabla no se acepta en silencio: si se
 * aceptara, cualquiera esquiva la anatomia que le moleste escribiendo una
 * palabra nueva. `legal` y `404` son validos y no llevan roles. */
const TIPO_SIN_MEDIR = TIPOS_SIN_MEDIR.includes(TIPO_ANAT);
const TIPO_RARO = (TIPO_DECL && !ANATOMIA[TIPO_ANAT] && !ANATOMIA_SIN.includes(TIPO_ANAT) && !TIPO_SIN_MEDIR) ? TIPO_DECL : '';
const rolesFaltan = (rolesDeclarados.length && anatomiaEsperada)
  ? anatomiaEsperada.filter(r => !rolesDeclarados.includes(r)) : [];

/* ---------------------------------------------------------------------------
 * 6 · Recuento y VEREDICTO
 * ------------------------------------------------------------------------- */
const ficha = bloques.map((b, i) => ({
  n: i + 1,
  fuente: b.fuente,
  rol: b.rol || null,
  que: ((q(b, 'h1,h2,h3')[0] || {}).innerText || b.els[0].tagName.toLowerCase()).slice(0, 44),
  primitiva: primitiva(b, i),
  prosa: esProsa(b),
  grupoMax: grupoRepetido(b),
  estructura: estructura(b),
  medias: q(b, 'img,svg,video,picture').length,
  ctas: accionesDe(b).length,
  chars: texto(b).length,
  psSueltos: q(b, 'p').filter(p => !p.closest('li,figure,blockquote,details,table,dl')).length,
  ratioP: +ratioProsa(b).toFixed(2),
}));

let maxHermanosP = 0;
const padres = new Set([raiz, ...raiz.querySelectorAll('*')]);
for (const p of padres) {
  if (esCromo(p)) continue;
  const n = [...p.children].filter(c => c.tagName === 'P').length;
  if (n > maxHermanosP) maxHermanosP = n;
}

const nProsa      = ficha.filter(f => f.prosa).length;
const pctProsa    = bloques.length ? nProsa / bloques.length : 0;
const primitivas  = [...new Set(ficha.map(f => f.primitiva).filter(p => p !== 'prosa' && p !== 'otro'))];
const conEstruct  = ficha.filter(f => f.estructura.length || f.grupoMax >= 3).length;
const sinMedia    = ficha.filter(f => f.medias === 0).length;
const hero        = ficha[0];
const ultimo      = ficha[ficha.length - 1];

/* EL HEROE ES LA PRIMERA ALTURA DE VIEWPORT, NO `bloques[0]`.
 * ---------------------------------------------------------------------------
 * «Sobre el pliegue» es una medida de PANTALLA. Medirla sobre el primer bloque
 * del arbol es medir otra cosa: en site-c el primer bloque empieza en Y=841 y el
 * pliegue esta en 804, asi que el boton de Y=724 caia fuera de los dos.
 * Ahora se toma TODA accion visible de la raiz cuyo borde superior cae dentro
 * de la primera altura de viewport.
 * Se excluyen `position:fixed|sticky` a proposito: un boton flotante de
 * WhatsApp acompana toda la pagina, no es la propuesta del heroe — contarlo
 * exoneraria a cualquier sitio que lleve uno.
 */
const fijo = el => { for (let n = el; n && n.nodeType === 1; n = n.parentElement) {
                       const p = getComputedStyle(n).position;
                       if (p === 'fixed' || p === 'sticky') return true; } return false; };
/* 14-dic-2026 · UN TEST DE RESPUESTAS TIPO RADIO ES UNA ACCION, Y UNA SOLA.
 * SEL_ACC no mira <input type=radio>: un quiz cuyo primer paso son seis respuestas dentro de un <form>, sin boton hasta
 * el ultimo paso, daba «HERO · sin ninguna accion» en una landing (la primera pregunta ES la conversion: lo que se
 * marca viaja en el envio). Cada grupo (mismo <form> y mismo name) cuenta como UNA accion de conversion y nunca como
 * primaria: seis respuestas con fondo no son seis botones rellenos compitiendo. Se ve por su <label> (el input suele ir
 * oculto y pintado por CSS). Fuera de un <form> no cuenta: un filtro o una encuesta suelta no convierten.
 * Banco: Q1 (landing con el test en el hero, PASA) y Q1b (el mismo test sin <form>, FALLA). */
const GRUPOS_RADIO = new Set();
{
  const vistos = new Map();
  [...raiz.querySelectorAll('form input[type=radio]:not([disabled])')].forEach(r => {
    const caja = (r.labels && r.labels[0]) || r.closest('label') || r;
    if (!visible(caja) || esCromo(caja) || fijo(caja)) return;
    if (caja.getBoundingClientRect().top + scrollY >= innerHeight) return;
    const clave = r.form ? r.form : r.closest('form');
    const k = (clave ? [...document.forms].indexOf(clave) : -1) + '|' + (r.name || r.id);
    if (vistos.has(k)) return;
    const rep = r.closest('[role=radiogroup],fieldset') || caja;
    vistos.set(k, rep); GRUPOS_RADIO.add(rep);
  });
}
const accHero = [...raiz.querySelectorAll(SEL_ACC)]
  .filter(visible).filter(el => !esCromo(el)).filter(el => !fijo(el))
  .filter(el => el.getBoundingClientRect().top + scrollY < innerHeight)
  .concat([...GRUPOS_RADIO]);
const accBloque1 = bloques.length ? accionesDe(bloques[0]) : [];

const fallos = [], avisos = [];

/* ⚠️ EN MOVIL NO SE JUZGA LA ESTRUCTURA, Y NO ES UNA CONCESION.
 * `contenedor2D` exige >=2 COLUMNAS. A 390px un par-alterno correcto colapsa a
 * una columna por diseno, asi que su estructura desaparece de la medida: medido,
 * la pagina compuesta de moldes baja de 4 primitivas a 3 (par-alterno deja de
 * detectarse) solo por cambiar la anchura. Juzgar PROSA-2/PROSA-3/VARIEDAD a 390
 * seria acusar a una pagina por hacer bien el movil.
 * Lo que SI se juzga a 390, porque no depende de la anchura: PROSA-1 (parrafos
 * hermanos), ANCHO, HERO, ANATOMIA y ENLACES. */
const MOVIL = innerWidth < 640;
const avisosMovil = [];   // se informan aparte y NO cuentan para la regla de 2 avisos
const estructural = (msg) => {
  if (MOVIL) avisosMovil.push(msg + ' [no cuenta: medido a <640px, la maqueta 2D colapsa por diseno]');
  else fallos.push(msg);
};

/* --- E1 · PROSA-1 · tirada de <p> hermanos ------------------------------- */
if (PERFIL.estructura && maxHermanosP >= 8)
  fallos.push(`PROSA-1 · ${maxHermanosP} <p> hermanos bajo un mismo padre (limite 8). ` +
              `Es la firma literal del articulo de blog`);

/* --- E2 · PROSA-3 · proporcion de bloques que son prosa ------------------ */
if (PERFIL.estructura && pctProsa >= 0.30)
  estructural(`PROSA-3 · ${(pctProsa * 100).toFixed(1)} % de los bloques son prosa pura ` +
              `(${nProsa}/${bloques.length}, limite 30 %)`);

/* --- E3 · PROSA-2 (corregido) · ni una estructura en toda la pagina ------ */
if (PERFIL.estructura && conEstruct === 0 && bloques.length >= 4)
  estructural(`PROSA-2 · ${bloques.length} bloques y NINGUNO tiene estructura ` +
              `(ni rejilla, ni tabla, ni acordeon, ni grupo repetido)`);

/* --- E4 · variedad de maqueta -------------------------------------------- */
if (primitivas.length < PERFIL.minPrim)
  estructural(`VARIEDAD · ${primitivas.length} primitivas distintas [${primitivas.join(', ') || '—'}], ` +
              `minimo ${PERFIL.minPrim} para tipo «${TIPO}»`);

/* --- E5 · longitud de linea (H3, «lo del ancho») ------------------------- */
if (cplMalos.length)
  fallos.push(`ANCHO · ${cplMalos.length} parrafo(s) por encima de 80 caracteres por linea ` +
              `(peor: ${cplMalos[0].cpl} cpl = ${cplMalos[0].em} em, ${cplMalos[0].sel})`);

/* --- E5b · ANCHO-MIN · contenedor estrecho y celda estrecha -------------- */
if (juzgaAncho && WRAP) {
  // Solo se juzga la seccion que LLEVA REJILLA. Una seccion de solo texto puede
  // ser estrecha a proposito y debe serlo: el molde 08 (acordeon-faq) lo dice
  // por escrito — «un FAQ a 1120px da lineas de 140 caracteres». Acusarla seria
  // el falso positivo que apaga el gate.
  const angostos = anchoBloques.filter(a => a.conRejilla && a.contW !== null &&
                                            a.contW < RATIO_WRAP * WRAP.px);
  if (angostos.length)
    fallos.push(`ANCHO-MIN · ${angostos.length} seccion(es) CON REJILLA cuyo contenedor no llega al ` +
                `${Math.round(RATIO_WRAP * 100)} % del ancho que declara el propio sitio ` +
                `(${WRAP.token}: ${WRAP.px}px, suelo ${Math.round(RATIO_WRAP * WRAP.px)}px). ` +
                `Peor: bloque ${angostos[0].n}, ${angostos[0].contSel} a ${angostos[0].contW}px`);
}
if (juzgaAncho) {
  const celdasMalas = anchoBloques.filter(a => a.celdaMin !== null && a.celdaMin < CELDA_MIN)
                                  .sort((a, b) => a.celdaMin - b.celdaMin);
  if (celdasMalas.length)
    fallos.push(`ANCHO-MIN · ${celdasMalas.length} rejilla(s) con celdas por debajo de ${CELDA_MIN}px ` +
                `(peor: bloque ${celdasMalas[0].n}, ${celdasMalas[0].celdaSel} a ${celdasMalas[0].celdaMin}px). ` +
                `La celda mas estrecha de los 19 moldes son 250px`);
  // Las celdas de CIFRA (ver cifraDe): su regla es la cifra entera en una linea.
  const conPartidas = anchoBloques.filter(a => a.partidas.length);
  if (conPartidas.length) {
    const p = conPartidas[0].partidas[0];
    fallos.push(`ANCHO-MIN · ${conPartidas.reduce((s, a) => s + a.partidas.length, 0)} cifra(s) partida(s) ` +
                `en su celda (peor: bloque ${conPartidas[0].n}, «${p.cifra}» en ${p.sel} a ${p.w}px: ` +
                `${p.lineas} linea(s)${p.desborda ? ' y se sale de la celda' : ''}). Una cifra tiene que ` +
                `leerse de un vistazo (molde 06, «que la rompe»)`);
  }
}

/* --- E9 · CONTRASTE (AA) -------------------------------------------------- */
if (malContraste.length)
  fallos.push(`CONTRASTE · ${malContraste.length} elemento(s) de texto por debajo de AA ` +
              `(peor: ${malContraste[0].ratio}:1 en ${malContraste[0].sel}${malContraste[0].degradado ? ' sobre un degradado' : ''}, ` +
              `${malContraste[0].px}px, minimo ${malContraste[0].min}:1, «${malContraste[0].txt}»)`);
/* --- E9b · CONTRASTE DEL CROMO (6-nov-2026) --------------------------------
 * AVISO aparte (no cuenta para la regla de 2 avisos) hasta que la web pida
 * cromo:'para' en la config del gate, como los botones y el aviso de cookies:
 * una regla nueva que mira el pie de todas las paginas no para todas las
 * subidas el dia que entra. Fecha para pasarla a FALLO: 20-nov-2026. */
const avisosCromo = [];
if (malCromo.length) {
  const w = malCromo[0];
  const msg = `CONTRASTE-CROMO · ${malCromo.length} elemento(s) de texto de la cabecera, la miga o el pie ` +
              `por debajo de AA (peor: ${w.ratio}:1 en ${w.sel} dentro de <${w.en}>${w.degradado ? ' sobre un degradado' : ''}, ` +
              `${w.px}px, minimo ${w.min}:1, «${w.txt}»)`;
  if (CFG.cromo === 'para') fallos.push(msg);
  else avisosCromo.push(msg + ' · solo avisa hasta cromo:"para" (20-nov-2026)');
}

/* --- E6 · anatomia -------------------------------------------------------- */
if (rolesFaltan.length)
  fallos.push(`ANATOMIA · faltan roles obligatorios de «${TIPO}»: ${rolesFaltan.join(', ')}`);
if (TIPO_RARO)
  fallos.push(`ANATOMIA · data-tipo="${TIPO_RARO}" no esta en la tabla (gates/anatomy.tsv): ` +
              `no se ha comprobado NINGUNA anatomia`);
/* --- E6b · una pagina «copiar» tiene que llevar lo que la hace serlo -------
 * 19-dic-2026 · su perfil la libra de VARIEDAD, HERO, CIERRE y ENLACES. Sin esta
 * comprobacion, escribir data-tipo="copiar" en cualquier pagina apagaria esas
 * reglas. Se pide el bloque (pre, textarea o [data-copiar], >= 300 caracteres)
 * y un boton para copiarlo. */
if ((ANATOMIA_ALIAS[TIPO] || TIPO) === 'copiar' || TIPO === 'copy') {
  const bloquesCopia = [...document.querySelectorAll('pre, textarea, [data-copiar]')]
    .filter(e => ((e.value !== undefined && e.tagName === 'TEXTAREA' ? e.value : e.textContent) || '').trim().length >= 300);
  const botonCopia = document.querySelector('button, [role="button"]');
  if (!bloquesCopia.length || !botonCopia)
    fallos.push(`COPIAR · data-tipo="${TIPO}" sin ` + (!bloquesCopia.length ? 'un bloque de texto para copiar (pre, textarea o [data-copiar] con >= 300 caracteres)' : '') +
                (!bloquesCopia.length && !botonCopia ? ' ni ' : '') + (!botonCopia ? 'un boton para copiarlo' : '') +
                `: el tipo libra de la maqueta solo a la pagina que es eso`);
}
/* 🔴 26-sep-2026 · este mensaje decia «obligatorio en las 11 anatomias», escrito
 * a mano, y era falso: `cierre` lo piden 9 de 11 (contacto y landing no lo
 * llevan a proposito). Ahora se cuenta de la tabla incrustada, que es la que el
 * gate usa para decidir: un recuento que nadie re-deriva envejece solo. */
const N_CON_CIERRE = Object.values(ANATOMIA).filter(r => r.includes('cierre')).length;
if (PERFIL.cierre && ultimo && ultimo.ctas === 0)
  fallos.push(`ANATOMIA · el ultimo bloque («${ultimo.que}») no tiene ninguna accion: ` +
              `falta el rol «cierre», obligatorio en ${N_CON_CIERRE} de las ${Object.keys(ANATOMIA).length} anatomias`);

/* --- E7 · hero que convierte, no que enlaza ------------------------------ */
//  hero:true     = 09 §3: >=1 accion, >=1 de conversion, <=1 primaria.
//  hero:'accion' = 09 §2.14 (empleo): >=1 accion y <=1 primaria, SIN exigir que
//                  convierta: la primera accion de una pagina de empleo es un
//                  enlace a las ofertas, y en las cuatro referencias la
//                  candidatura vive en otra pagina o en otro sistema.
//  hero:false    = no se juzga el hero.
if (PERFIL.hero) {
  if (!accHero.length) {
    fallos.push(`HERO · sin ninguna accion en la primera altura de viewport ` +
                `(pliegue en ${innerHeight}px; ${accBloque1.length} accion(es) en el bloque 1)`);
  } else {
    const conv = accHero.filter(el => GRUPOS_RADIO.has(el) || convierte(el));
    const prim = accHero.filter(el => !GRUPOS_RADIO.has(el) && primaria(el));
    if (PERFIL.hero === true && !conv.length && !CFG.ecommerce)
      fallos.push(`HERO · ${accHero.length} accion(es) y ninguna es mecanismo de conversion: ` +
                  `es un hero que ENLACA, no que convierte`);
    if (prim.length >= 2)
      fallos.push(`HERO · ${prim.length} acciones primarias del mismo peso visual (maximo 1)`);
  }
}

/* --- E8 · enlaces internos contextuales ---------------------------------- */
// El minimo es el del tipo ACOTADO por las otras paginas de contenido que lista
// el sitemap (seccion 3). Si el tope no se aplico, el mensaje dice el minimo
// entero y, en `notas`, por que no se acoto.
if (enlacesInternos.length < MIN_ENLACES)
  fallos.push(`ENLACES · ${enlacesInternos.length} enlace(s) internos de CUERPO ` +
              `(minimo ${MIN_ENLACES} para «${TIPO}»` +
              (MIN_ENLACES < PERFIL.minEnlaces
                 ? `, acotado a las ${TOPE_ENLACES} otra(s) pagina(s) de contenido del sitemap` : '') +
              `). El nav no cuenta`);

/* --- AVISOS · 2 o mas hacen FALLA ---------------------------------------- */
if (banda.length > 12)    avisos.push(`${banda.length} tamanos de fuente en la banda de texto 11-28px (aviso >12; el contrato son 6)`);
// >2, no >0: en las 12 referencias medidas la mediana es 0 pero basecamp tiene 1
// y anthropic 2. Avisar a partir de 1 marcaria sitios mejores que el nuestro.
// Nuestra mediana es 7 y site-b llega a 15, asi que >2 separa igual.
if (saltosCiegos > 2)     avisos.push(`${saltosCiegos} saltos tipograficos <1,08x: imperceptibles y hay que mantenerlos (aviso >2)`);
if (espaciados.size > 20) avisos.push(`${espaciados.size} valores de espaciado distintos (aviso >20; el contrato son los 8 tokens de 11 §6)`);
// El suelo de 45 cpl es una regla de ESCRITORIO. A 390px la columna la fija el
// aparato: medido, una guia correcta da 40 cpl en movil y eso no es un defecto,
// es un telefono. En movil solo se vigila el techo.
if (cplMediana !== null && lectura.length >= 3 && (cplMediana > 90 || (!MOVIL && cplMediana < 45)))
  avisos.push(`longitud de linea mediana ${cplMediana} cpl en ${lectura.length} parrafos de lectura, ` +
              `fuera del rango ${MOVIL ? '(techo 90, movil)' : '45-90'}`);
// ⚠️ NO MEDIDO NO ES APROBADO. Antes esto era una `nota` y no dejaba rastro en
// el veredicto: `molde-home-roto.html` salia PASA con `cplMediana: null` estando
// rota, porque ningun parrafo suyo llega a 200 caracteres y la unica medida de
// anchura que habia no llego a correr. Una pagina no supera la medida de H3 por
// esquivarla. Es AVISO y no FALLO a proposito: hay paginas legitimamente sin
// columna de lectura (una home de tarjetas), y ahi ANCHO-MIN es quien mide.
// `legal` se queda en `lectura:true` a proposito: una politica de privacidad
// SI es prosa larga, y si no tiene parrafos de lectura es que esta a medias.
if (PERFIL.lectura !== false && lectura.length < 3)
  avisos.push(`mediana de cpl NO calculada: ${lectura.length} parrafo(s) de lectura (>=200 caracteres, o con una linea entera medida en pantalla), ` +
              `hacen falta 3. El techo de 80 cpl si se ha medido, sobre ${cpls.length} bloque(s) de texto` +
              (cpls.length === 0
                 ? ' — es decir, sobre NINGUNO: la pagina no ha superado la medida de H3, se la ha esquivado entera'
                 : ''));
// bloques>=4: con 1 o 2 bloques el cociente es 100 % por construccion y no
// informa de nada. Sin este suelo, TODA pagina de un solo bloque (un aviso
// legal) arrancaba con un aviso regalado — y con el aviso nuevo de arriba
// sumaba 2 y fallaba sin tener un solo defecto.
// 11-nov-2026 · Y en una legal o una 404 (ANATOMIA_SIN) no cuenta nunca: no se espera
// imagen, igual que no se espera anatomia. El suelo de 4 bloques no bastaba: una legal
// larga partida en hero + 3 para pasar measure-screens (un bloque de >3 pantallas a 390)
// daba «4/4 bloques sin imagen», y con el de «cpl no calculada» sumaba los 2 avisos que
// bastan para fallar. Los dos gates no se podian pasar a la vez (medido el 2-nov en una
// web real). Una guia o una ficha con 4/4 sin imagen SIGUE avisando.
if (!ANATOMIA_SIN.includes(ANATOMIA_ALIAS[TIPO] || TIPO) && bloques.length >= 4 && sinMedia / bloques.length >= 0.75)
  avisos.push(`${sinMedia}/${bloques.length} bloques sin una sola imagen ni svg (aviso >=75 %)`);
if (primitivas.length <= 2 && PERFIL.estructura)
  avisos.push(`variedad efectiva de ${primitivas.length} primitivas`);

if (avisos.length >= 2) fallos.push(`AVISOS · ${avisos.length} avisos simultaneos (2 bastan para fallar)`);

// NOTAS: se informan, NO cuentan para el veredicto. Un aviso que salta en el
// 100 % de la poblacion no aporta informacion, solo ruido — y hoy NINGUNA
// pagina nuestra declara `data-sec` (09 §«pendiente»). Si contase, el gate
// fallaria por eso solo en todas partes y se desactivaria en una semana.
const notas = [];
if (PERFIL.estructura && !rolesDeclarados.length)
  notas.push('sin `data-sec`: la anatomia por ROL no se ha comprobado (solo el cierre). ' +
             'Es informativo, no cuenta para el veredicto');
if (document.querySelector('main') === null) notas.push('la pagina no tiene <main>: se ha medido <body> menos nav/header/footer');
{
  const coma = x => String(Math.round(x * 10) / 10).replace('.', ',');
  // NOTA, no aviso: es nueva (30-nov) y aqui 2 avisos hacen FALLA. Se sube a aviso cuando se haya visto en las webs.
  const escalado = fueraDeEscala.some(d => Math.abs(d.escala - 1) > 0.02);
  if (fueraDeEscala.length) notas.push(`ESCALA · la letra de un dibujo SVG se pinta a ${fueraDeEscala.length} tamano(s) que la pagina ` +
    `no tiene (escribe ${escalaHtml.map(coma).join(' · ')} px): ` + fueraDeEscala.slice(0, 4).map(d => `«${d.txt}» a ${coma(d.px)} px ` +
    `(${coma(d.css)} px x ${d.escala.toFixed(2).replace('.', ',')} del viewBox; el mas cercano, ${coma(d.cerca)})`).join(' · ') +
    (escalado ? '. Arreglo probable: el SVG a escala 1 (el viewBox del ancho en que se ve y un max-width igual), o la letra del dibujo en HTML'
              : '. Arreglo probable: el font-size del dibujo a uno de los de la pagina'));
  // La que se pinta por debajo de 11 px sale de la banda (no es escala, es letra chica). Hasta el 30-nov su font-size SIN
  // escalar entraba en la banda y daba saltos ciegos: company-brain FALLABA por 4 saltos entre tamanos que nunca se
  // pintan. Ya no cuentan, y el defecto de verdad (letra de 7 a 10 px a 390) lo mide M5 de mobile-gate: se dice aqui
  // para que un FALLA que desaparece no se lea como un arreglo.
  const chicas = letraDibujo.filter(d => d.px < 11);
  if (chicas.length) notas.push(`ESCALA · ${chicas.length} texto(s) de un dibujo SVG se pintan a menos de 11 px ` +
    `(de ${coma(Math.min(...chicas.map(d => d.px)))} a ${coma(Math.max(...chicas.map(d => d.px)))} px; declaran ` +
    `${[...new Set(chicas.map(d => coma(d.css)))].join(' · ')}): fuera de la banda de la escala. La letra chica la mide M5 de mobile-gate`);
}
// TODA regla que NO se ejecuta se dice. Ese fue el defecto que trajo ANCHO-MIN:
// una comprobacion que no corre se lee igual que una que aprueba.
if (!juzgaAncho)
  notas.push(`ANCHO-MIN NO comprobado: innerWidth ${innerWidth} < ${VIEWPORT_ANCHO}px. ` +
             `A esta anchura una rejilla correcta ya ha colapsado y la celda estrecha es el aparato`);
else if (!WRAP)
  notas.push('ANCHO-MIN (contenedor) NO comprobado: el sitio no declara ningun token de ancho ' +
             '(--ancho/--wrap/--contenedor/...). La regla de CELDA si se ha comprobado');
const nCifras = anchoBloques.reduce((s, a) => s + a.cifras, 0);
if (juzgaAncho && nCifras)
  notas.push(`ANCHO-MIN: ${nCifras} celda(s) de CIFRA (la mas estrecha a ` +
             `${Math.min(...anchoBloques.filter(a => a.cifras).map(a => a.cifraMin))}px) se juzgan por su ` +
             `cifra entera en una linea, no por el suelo de ${CELDA_MIN}px de las tarjetas`);
if (contrasteSobreDegradado)
  notas.push(`CONTRASTE: ${contrasteSobreDegradado} elemento(s) sobre un degradado de CSS, medidos con el color ` +
             `del degradado debajo de su texto (el peor de 9 puntos; en radial o conic, el peor de sus colores)`);
if (contrasteSobreFoto)
  notas.push(`CONTRASTE: ${contrasteSobreFoto} elemento(s) sobre una imagen (o un fondo que no se sabe leer, o letra pintada por su fondo), NO MEDIBLES sin ` +
             `leer el pixel (measure-contrast-on-photo.py). No medible NO es aprobado`);
// ENLACES: un minimo acotado se DICE, con la lista que lo acoto; y si fallo sin
// acotar, se dice por que no se acoto. Un tope que no deja rastro se lee como
// una regla que aprueba.
if (MIN_ENLACES < PERFIL.minEnlaces)
  notas.push(`ENLACES acotado a ${MIN_ENLACES} de ${PERFIL.minEnlaces}: el sitemap (${SITEMAP.fuente}) lista ` +
             `${SITEMAP.urls} URL(s) y ${SITEMAP.otras.length} otra(s) de contenido` +
             (SITEMAP.otras.length ? ` [${SITEMAP.otras.slice(0, 5).join(', ')}]` : '') +
             `. No se puede exigir enlazar paginas que no existen; si el sitio crece, el minimo vuelve solo`);
else if (enlacesInternos.length < PERFIL.minEnlaces && PERFIL.minEnlaces > 0)
  notas.push('ENLACES con el minimo entero: ' + (!SITEMAP.leido
    ? `sitemap no leido (${SITEMAP.motivo})`
    : faltanEnSitemap.length
      ? `el sitemap no lista ${faltanEnSitemap.length} pagina(s) que esta enlaza [${faltanEnSitemap.slice(0, 5).join(', ')}], asi que no sirve de tope`
      : `el sitemap lista ${SITEMAP.otras.length} otra(s) pagina(s) de contenido, no menos que el minimo`));

/* ------------------------------------------------------------------------ */
return JSON.stringify({
  url: (location.protocol === 'file:' ? '(copia local) ' : '') + ORIGEN + RUTA,
  innerWidth,                      // ⚠️ COMPROBAR ESTE PRIMERO. Si no es el que
  innerHeight,                     //    se pidio, la medicion se tira entera.
  tipo: TIPO + ' (' + TIPO_FUENTE + ')' + (TIPO_SIN_MEDIR ? ' · sin anatomia medida: sus roles no se juzgan' : ''),
  VEREDICTO: fallos.length ? 'FALLA' : 'PASA',
  // La pregunta de Manuel («esto es un articulo de blog disfrazado de pagina»)
  // se contesta SOLA, sin leer la lista de fallos. Separarla importa: un aviso
  // legal a 85 cpl falla por ANCHO y NO es una pagina-prosa; una guia con la
  // columna perfecta y 36 parrafos sueltos SI lo es.
  // Solo PROSA-*. VARIEDAD queda FUERA a proposito: un repertorio pobre (3
  // primitivas) es otro defecto, no «un articulo de blog disfrazado de pagina».
  // Meterlas juntas hacia que la home de site-d saliera marcada como prosa
  // sin tener un solo bloque de prosa.
  esPaginaProsa: !!(PERFIL.estructura &&
                    (maxHermanosP >= 8 || pctProsa >= 0.30 ||
                     (conEstruct === 0 && bloques.length >= 4))),
  fallos,
  avisos,
  avisosMovil,
  avisosCromo,
  notas,
  resumen: {
    bloques: bloques.length,
    comoSeDetectaron: bloques.reduce((a, b) => (a[b.fuente] = (a[b.fuente] || 0) + 1, a), {}),
    bloquesProsa: `${nProsa}/${bloques.length} = ${(pctProsa * 100).toFixed(1)} %`,
    maxHermanosP,
    primitivas,
    bloquesConEstructura: `${conEstruct}/${bloques.length}`,
    bloquesSinMedia: `${sinMedia}/${bloques.length}`,
    cplMediana, parrafosDeLectura: lectura.length, parrafosMedidos: cpls.length,
    parrafosSobre80: cplMalos.length, peoresCPL: cplMalos.slice(0, 3),
    anchoDeclarado: WRAP ? `${WRAP.token}: ${WRAP.valor} = ${WRAP.px}px` : null,
    anchoSuelo: (juzgaAncho && WRAP) ? Math.round(RATIO_WRAP * WRAP.px) : null,
    contenedoresPorBloque: anchoBloques.map(a => a.contW),
    celdaMasEstrecha: anchoBloques.reduce((m, a) => a.celdaMin !== null &&
                                    (m === null || a.celdaMin < m) ? a.celdaMin : m, null),
    celdasDeCifra: nCifras,
    cifrasPartidas: anchoBloques.reduce((s, a) => s + a.partidas.length, 0),
    contrasteMedidos, contrasteSobreFoto, contrasteSobreDegradado, contrasteFallan: malContraste.length,
    cromoMedidos, cromoNoMedibles, cromoFallan: malCromo.length, peoresCromo: malCromo.slice(0, 3),
    peoresContrastes: malContraste.slice(0, 3),
    tamanosDeFuenteEnBanda: banda.length, saltosCiegos, valoresDeEspaciado: espaciados.size,
    // la letra de los dibujos SVG, pintada (cuenta en la banda asi), y la que se pinta a un tamano que la pagina no tiene
    letraDibujo: { textos: letraDibujo.length, fueraDeEscala: fueraDeEscala.map(d => ({ txt: d.txt, px: d.px, css: d.css, cerca: d.cerca })) },
    pliegue: innerHeight,
    heroAcciones: accHero.length, accionesDelBloque1: accBloque1.length,
    heroConversion: accHero.filter(convierte).map(a => a.getAttribute('href') || a.tagName),
    enlacesInternosDeCuerpo: enlacesInternos.length,
    enlacesMinimo: MIN_ENLACES,
    sitemap: SITEMAP.leido
      ? { fuente: SITEMAP.fuente, urls: SITEMAP.urls, otrasDeContenido: SITEMAP.otras.length,
          noListadasQueEnlaza: faltanEnSitemap.length }
      : { leido: false, motivo: SITEMAP.motivo },
    rolesDeclarados,
  },
  bloques: ficha,
}, null, 1);
})()

/* =============================================================================
 *  LOS UMBRALES, Y DE DONDE SALE CADA UNO
 * =============================================================================
 *  Un umbral inventado convierte el gate en una opinion con autoridad falsa.
 *  Los que son juicio mio van marcados PROVISIONAL, no disfrazados de medida.
 *
 *  | id       | umbral                        | de donde sale                     |
 *  |----------|-------------------------------|-----------------------------------|
 *  | PROSA-1  | <8 <p> hermanos               | MEDIDO. Paginas-prosa: 55 y 36    |
 *  |          |                               | (climentmedia /learn/, site-c).     |
 *  |          |                               | Maquetadas: 1, 2, 3, 4 y 7. El    |
 *  |          |                               | hueco entre 7 y 36 es la frontera |
 *  | PROSA-3  | <30 % de bloques-prosa,       | MEDIDO. site-c 53,8 · learn-roas    |
 *  |          | contando como prosa solo los  | 37,5 · site-a-services 28,6 · site-a- |
 *  |          | bloques de >=600 caracteres   | home 27,3 · cm-home 0 · cm-ads 0  |
 *  |          | Y >=3 <p> sueltos             | · mob-home 0. El 30 % cae en el   |
 *  |          |                               | hueco 28,6→37,5. Deja pasar a     |
 *  |          |                               | site-a A PROPOSITO: un gate que     |
 *  |          |                               | falla todo se desactiva.          |
 *  |          |                               | ⚠️ Los suelos 600/3 se anadieron  |
 *  |          |                               | tras el control F2: sin ellos el  |
 *  |          |                               | hero y el cierre —OBLIGATORIOS en |
 *  |          |                               | toda pagina— contaban como prosa  |
 *  |          |                               | y regalaban un 28,6 % a cualquier |
 *  |          |                               | pagina bien hecha. Hueco medido:  |
 *  |          |                               | legitimos 84-446 car. / 0-2 <p> · |
 *  |          |                               | prosa real 802-3523 / 4-25        |
 *  | PROSA-2  | >=1 bloque con estructura     | MEDIDO. ads-assistant 0/4 y       |
 *  |          |   si hay >=4 bloques          | learn-roas 0/8 wrappers.          |
 *  |          |                               | ⚠️ CORREGIDO: cuentan tambien     |
 *  |          |                               | <table> 2x2, >=3 <details> y <dl> |
 *  |          |                               | de >=3 — si no, los moldes 04,    |
 *  |          |                               | 08, 15 y 18 (maqueta pura) darian |
 *  |          |                               | falso positivo                    |
 *  | VARIEDAD | >=4 primitivas distintas      | 🟡 PROVISIONAL. Es la regla       |
 *  |          |   (2-3 en tipos textuales)    | escrita en 10-vocabulario §2.3.   |
 *  |          |                               | El DATO que la sostiene es que    |
 *  |          |                               | prosa+grid-tarjetas = 44 % de     |
 *  |          |                               | nuestras secciones y la variedad  |
 *  |          |                               | efectiva era 2 en 5 de 7 paginas. |
 *  |          |                               | Que el suelo sea 4 y no 3 o 5 es  |
 *  |          |                               | JUICIO MIO, no una medicion.      |
 *  |          |                               | ⚠️ Se usa solo como SUELO, nunca  |
 *  |          |                               | como exoneracion: site-c-home tiene |
 *  |          |                               | 6 primitivas y es la peor del     |
 *  |          |                               | lote. Por eso VARIEDAD no puede   |
 *  |          |                               | cancelar PROSA-1 ni PROSA-3       |
 *  |          |                               | 🔴 27-sep: el suelo de un TIPO no |
 *  |          |                               | puede pasar de los roles que      |
 *  |          |                               | pueden contar: el cierre (11) es  |
 *  |          |                               | `otro`. `nosotros` tenia 4 con 3  |
 *  |          |                               | contables y su propia plantilla   |
 *  |          |                               | suspendia: ahora 3 (ver PERFIL).  |
 *  |          |                               | Y la clase es gruesa a proposito: |
 *  |          |                               | 03, 05, 06, 07, 09, 10, 13, 14 y  |
 *  |          |                               | 16 salen todos `rejilla`         |
 *  | ANCHO    | 0 parrafos >80 cpl,           | NORMA. WCAG 2.1 SC 1.4.8 (AAA):   |
 *  |          | midiendo la LINEA REAL        | «no more than 80 characters».     |
 *  |          | (biseccion sobre el salto de  | Butterick: 45-90. Mismo UMBRAL    |
 *  |          | linea), no la teorica         | que el gate de 11-medidas §7,     |
 *  |          |                               | a proposito — pero MEJOR METODO:  |
 *  |          |                               | aquel usa canvas (ancho / ancho   |
 *  |          |                               | medio de caracter), que da los    |
 *  |          |                               | caracteres que CABRIAN. La linea  |
 *  |          |                               | real rompe en un espacio y es mas |
 *  |          |                               | corta: verificado en 13 parrafos  |
 *  |          |                               | de 3 paginas, canvas daba hasta   |
 *  |          |                               | 13 caracteres de mas, SIEMPRE al  |
 *  |          |                               | alza. Las cifras de 11-medidas    |
 *  |          |                               | §7 son el TECHO, no la linea      |
 *  |          |                               | ⚠️ Hay que contar el texto        |
 *  |          |                               | RENDERIZADO: los saltos de linea  |
 *  |          |                               | e indentacion del HTML colapsan   |
 *  |          |                               | en pantalla pero cuentan en el    |
 *  |          |                               | indice del nodo de texto (daban   |
 *  |          |                               | 90 caracteres a un parrafo de 95) |
 *  | ANCHO-MIN| celda de rejilla >=240px       | MEDIDO. Se midio la celda mas    |
 *  | (celda)  |   con innerWidth >=1200px      | estrecha de LOS 19 MOLDES a      |
 *  |          |                               | 1422px, contando como celda solo  |
 *  |          |                               | la que lleva >=20 caracteres de   |
 *  |          |                               | texto (una tira de logos es       |
 *  |          |                               | legitimamente estrecha):          |
 *  |          |                               |   250 (05-pasos, 4 col)           |
 *  |          |                               |   250 (06-banda, 4 col)           |
 *  |          |                               |   256 (11-cierre)                 |
 *  |          |                               |   357 (09, 10, 16 · 3 col)        |
 *  |          |                               |   372-373 (03, 14, 01)            |
 *  |          |                               |   528-540 (02, 07 · 2 col)        |
 *  |          |                               | y la rota `molde-home-roto`:      |
 *  |          |                               |   173 (li.tj) y 189 (article.cel) |
 *  |          |                               | El hueco 189 -> 250 es limpio y   |
 *  |          |                               | 240 cae dentro. La aritmetica del |
 *  |          |                               | contrato coincide: a --wrap 1120  |
 *  |          |                               | con gap --e3 24px, 4 columnas dan |
 *  |          |                               | (1120-72)/4 = 262px, y el         |
 *  |          |                               | repertorio no pasa de 4 columnas  |
 *  |          |                               | en escritorio.                    |
 *  |          |                               | ⚠️ MARGEN CORTO: solo 10px por    |
 *  |          |                               | debajo del suelo legitimo. Si     |
 *  |          |                               | algun molde futuro baja de 250,   |
 *  |          |                               | hay que volver a medir, no subir  |
 *  |          |                               | el umbral a ojo                   |
 *  | ANCHO-MIN| celda de CIFRA: la cifra      | 🔴 27-sep. El molde 06 dice lo    |
 *  | (cifra)  |   entera en UNA linea y       | que rompe una banda de datos: la  |
 *  |          |   dentro de su celda          | cifra que deja de barrerse. Limita|
 *  |          |                               | su etiqueta a 22ch (196px) y en   |
 *  |          |                               | movil vive a 167px: el 240 de las |
 *  |          |                               | tarjetas no es su medida. Frontera|
 *  |          |                               | medida en cifraDe (x2,27-x4 contra|
 *  |          |                               | x1,14-x1,75 y sin titular/parrafo)|
 *  | ANCHO-MIN| contenedor >=75 % del ancho    | 🟡 PROVISIONAL EN EL RATIO.       |
 *  | (contene-|   que declara el propio sitio, | MEDIDO: la home rota da 568px de  |
 *  |  dor)    |   y SOLO en secciones con      | contenedor contra 1120 declarados  |
 *  |          |   rejilla                     | = 0,507. Correcta: 1,00. Cualquier|
 *  |          |                               | corte entre 0,51 y 1,00 separa    |
 *  |          |                               | los dos casos, asi que QUE SEA    |
 *  |          |                               | 0,75 ES JUICIO MIO, no una        |
 *  |          |                               | medicion.                         |
 *  |          |                               | Dos cautelas deliberadas:         |
 *  |          |                               | (a) exige un TOKEN declarado      |
 *  |          |                               | (--ancho/--wrap/...). Sin token   |
 *  |          |                               | se dice «no comprobado»: inferir  |
 *  |          |                               | el ancho del maximo medido        |
 *  |          |                               | convertiria en fallo el diseno    |
 *  |          |                               | legitimo de hero ancho + cuerpo   |
 *  |          |                               | estrecho.                         |
 *  |          |                               | (b) solo juzga secciones CON      |
 *  |          |                               | REJILLA. Una seccion de solo      |
 *  |          |                               | texto debe ser estrecha: el molde |
 *  |          |                               | 08 lo dice por escrito («un FAQ   |
 *  |          |                               | a 1120px da lineas de 140         |
 *  |          |                               | caracteres»). Verificado: en la   |
 *  |          |                               | home arreglada el FAQ se queda a  |
 *  |          |                               | 544px y NO se le acusa            |
 *  | CONTRASTE| >=4,5:1 texto normal,         | NORMA. WCAG 2.1 SC 1.4.3 (AA),    |
 *  |          | >=3:1 texto grande            | incluida la excepcion de texto    |
 *  |          | (>=24px, o >=18,66px negrita) | grande. Solo sobre COLOR PLANO:   |
 *  |          |                               | sobre foto o degradado se cuenta  |
 *  |          |                               | aparte como NO MEDIBLE, que no    |
 *  |          |                               | es lo mismo que aprobado.         |
 *  |          |                               | VERIFICADO contra valores         |
 *  |          |                               | publicados en                     |
 *  |          |                               | `contraste-control.html`:         |
 *  |          |                               | #999999/blanco = 2,85:1 y         |
 *  |          |                               | #6b7280/blanco = 4,83:1 (gray-500 |
 *  |          |                               | de Tailwind). Los dos coinciden.  |
 *  |          |                               | ⚠️ El control tiene los 4 casos   |
 *  |          |                               | que DEBEN fallar y los 4 que      |
 *  |          |                               | DEBEN pasar, y se ha visto en     |
 *  |          |                               | ROJO: una regla que solo se ha    |
 *  |          |                               | visto en verde no prueba nada     |
 *  | ESCALA   | aviso >12 tamanos en banda,   | MEDIDO. Mediana de 12 sitios de   |
 *  |          | aviso >20 espaciados,         | referencia: 5 escalones y 0       |
 *  |          | aviso >2 saltos <1,08x        | saltos ciegos, PERO basecamp      |
 *  |          |                               | tiene 1 y anthropic 2: avisar a   |
 *  |          |                               | partir de 1 marcaria sitios       |
 *  |          |                               | mejores que el nuestro.           |
 *  |          |                               | Nuestra mediana: 10,5 y 7.        |
 *  |          |                               | site-b: 18 y 15.                 |
 *  |          |                               | El contrato de `_tokens.css` son  |
 *  |          |                               | 6 y 6; el gate avisa a 12 y 20    |
 *  |          |                               | (aviso, no falla) porque la       |
 *  |          |                               | cuenta en runtime incluye         |
 *  |          |                               | defaults del navegador y no es    |
 *  |          |                               | comparable 1:1 con la del CSS     |
 *  | ANATOMIA | roles OBL de 09 §2            | DOCUMENTADO. Solo se comprueba    |
 *  |          |                               | si la pagina declara `data-sec`;  |
 *  |          |                               | si no, se dice que NO se ha       |
 *  |          |                               | comprobado (hoy no lo declara     |
 *  |          |                               | ninguna pagina nuestra). Lo que   |
 *  |          |                               | SI se comprueba siempre: que el   |
 *  |          |                               | ultimo bloque tenga accion        |
 *  | HERO     | >=1 accion, >=1 de conversion,| DOCUMENTADO + MEDIDO. 09 §3 con   |
 *  |          | <=1 primaria                  | los 5 heroes: cm ✅ · bc ✅ ·      |
 *  |          |                               | site-c ✅ · site-a ⚠️ · site-b ❌     |
 *  |          |                               | (sus dos acciones son navegacion).|
 *  |          |                               | `ecommerce:true` exime, y         |
 *  |          |                               | entonces la obligacion la hereda  |
 *  |          |                               | el catalogo (09 §3, excepcion 1)  |
 *  |          | empleo (hero:'accion'): >=1   | 09 §2.14: la primera accion de una|
 *  |          | accion y <=1 primaria, SIN    | pagina de empleo ENLAZA a las     |
 *  |          | exigir conversion             | ofertas (4 de 4 referencias)      |
 *  | ENLACES  | >=3 internos de cuerpo        | 🟡 PROVISIONAL, y DELIBERADAMENTE |
 *  |          |                               | POR DEBAJO del modelo. 12-enlazado|
 *  |          |                               | pide 1 al hub + 2-5 hermanos + 1  |
 *  |          |                               | a conversion = 4-7. El gate exige |
 *  |          |                               | 3 porque es un SUELO, no el       |
 *  |          |                               | objetivo. `web-page-standard      |
 *  |          |                               | §PASO 0.3` («minimo dos, el nav   |
 *  |          |                               | no cuenta») habla de ENTRANTES,   |
 *  |          |                               | que este gate no puede ver: una   |
 *  |          |                               | sola pagina no sabe quien la      |
 *  |          |                               | enlaza. Eso lo mide               |
 *  |          |                               | `linking-gate.pl`                |
 *  |          | ...ACOTADO por las otras      | 🔴 27-sep. ARITMETICA, no juicio: |
 *  |          |   paginas de contenido del    | no se exigen mas destinos de los  |
 *  |          |   sitemap (sin las legales)   | que existen. Sin sitemap legible, |
 *  |          |                               | o si la pagina enlaza a una que el|
 *  |          |                               | sitemap no lista, minimo entero   |
 *  | AVISOS   | 2 avisos = FALLA              | MEDIDO (marco del diagnostico).   |
 *  |          |                               | Ninguno basta solo: los seis son  |
 *  |          |                               | senales debiles y cualquiera da   |
 *  |          |                               | falsos positivos por su cuenta    |
 *
 *  QUE SE JUZGA A 390px Y QUE NO
 *  -----------------------------
 *  Con `innerWidth < 640`, PROSA-2, PROSA-3 y VARIEDAD pasan a `avisosMovil` y
 *  NO cuentan para el veredicto (ni para la regla de los 2 avisos). Motivo
 *  medido, no prudencia: `contenedor2D` exige >=2 COLUMNAS, y a 390 un
 *  par-alterno correcto colapsa a una — la pagina compuesta de moldes baja de 4
 *  primitivas a 3 solo por estrechar la ventana. Juzgar ahi seria penalizar
 *  hacer bien el movil.
 *  SI se juzgan a 390, porque no dependen de la anchura: PROSA-1, ANCHO,
 *  ANATOMIA, HERO y ENLACES. Verificado: la pagina-prosa fabricada FALLA
 *  tambien a 390 (33 <p> hermanos), y las tres bien maquetadas PASAN.
 *  El suelo de 45 cpl no se aplica en movil: a 390 una guia correcta da 40 cpl
 *  y eso es el aparato, no un defecto. En movil solo se vigila el techo de 90.
 *
 *  EXIMIR POR TIPO NO ES UNA CONCESION, ES EL DISENO
 *  -------------------------------------------------
 *  `legal` y `404` tienen `estructura:false`: un aviso legal es prosa a
 *  proposito (09 §2.11 — «sin anatomia y sin CTAs»). Acusarlo de ser prosa
 *  seria el falso positivo que desactiva un gate para siempre.
 *  Lo que NO se exime a nadie es el ANCHO: la legibilidad no depende del tipo,
 *  y un aviso legal a 110 cpl es igual de ilegible que una guia.
 *
 *  LO QUE ESTE GATE NO VE, DICHO
 *  -----------------------------
 *  · Enlaces ENTRANTES y huerfanas → `crawl-links.pl` + `linking-gate.pl`.
 *  · Cuanto ocupa y donde caen los CTAs → `measure-screens.js`.
 *  · Contraste SOBRE FOTO O DEGRADADO: hay que leer el pixel
 *    (`measure-contrast-on-photo.py`). Aqui se cuentan y se declaran NO
 *    MEDIBLES en `notas` — no medible NO es aprobado. Sobre color plano SI se
 *    mide (§4c), resolviendo el color con `color-mix(in srgb, ...)` porque
 *    `getComputedStyle` devuelve el espacio de origen (`oklch(...)`) cuando el
 *    autor no escribio el color en rgb/hex.
 *  · Si lo que pone TIENE SENTIDO. El gate dice donde mirar, no si esta bien.
 *  · Paginas que montan el cuerpo con JS (shop.site-b.example): si se mide el HTML
 *    servido, las rejillas salen vacias y la pagina parece prosa. Medir el DOM
 *    renderizado, o declararlo no medible. Un cero puede ser del instrumento.
 *
 *  ⚠️ SE MIDE EN LAS DOS ANCHURAS, y `innerWidth` va lo primero en la salida a
 *  proposito. Chrome headless en Windows CLAMPA `--window-size` a ~500px: para
 *  medir a 390 hay que cargar la pagina en un <iframe width=390> (con
 *  `--allow-file-access-from-files`) o declararlo NO VERIFICADO.
 * ========================================================================== */
