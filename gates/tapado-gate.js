// =============================================================================
//  GATE DE LO TAPADO Y LO ENCIMADO  ·  ¿se puede pulsar y leer cada boton?
//  30-dic-2026 · se corre con run-gate.js, a 390x844, 1024x768 y 1280x800
// =============================================================================
//
//  🔴 POR QUE EXISTE. El 30-dic se miraron nueve webs publicadas con el ojo y no con
//  la puerta: una tenia el telefono de la portada debajo del aviso de cookies a 1024 y
//  a 1280, otra el boton de pedir cita, otra la pagina mas ancha que la pantalla a 1024
//  y otra dos tarjetas de precio encimadas a 1024. La puerta decia 0 fallos en todas:
//  sus medidas van a 390, 1298 y 1366, y las de botones miran el estilo, no si se ve.
//
//    TA1  EL BOTON TAPADO. En la primera pantalla, recien cargada y con el aviso de
//         cookies puesto (asi llega quien viene por primera vez), en el centro de cada
//         boton hay otra cosa: el aviso, una barra fija u otra capa. FALLA. No cuenta el
//         boton de la cabecera, del menu ni del propio aviso, ni el que queda por debajo
//         del pliegue (se ve al bajar). Una opcion, un «copiar» o un enlace a otra web, AVISO.
//    TA2  LO QUE NO CABE. FALLA si la pagina se puede mover hacia un lado; si el menu de
//         la cabecera se parte en dos filas; si dos tarjetas o botones hermanos se pisan
//         mas de 4 px en los dos ejes; o si el texto de un boton o de una tarjeta se sale
//         de su caja por un lado. No cuentan lo absoluto o fijo (una insignia encima de
//         su tarjeta va asi a proposito), carruseles, dialogos ni lo oculto.
//    TA3  EL TEXTO DEL BOTON SE LEE (WCAG 1.4.3). El color de su texto sobre su fondo, en
//         TODA la pagina y en los menus cerrados: 4,5 de minimo, 3 si es grande (24 px, o 18,66 en negrita). Sobre
//         un degradado manda su mejor color: si ni ese llega, FALLA. Sobre una imagen, NO MEDIDO, y se dice cuantos. Los del aviso de
//         cookies, AVISO. structure-gate mide el texto a 1298 en las paginas de la puerta;
//         este mira el boton a los tres anchos.
//
//  Lo que NO mira: si el boton lleva a donde debe, ni lo que se tapa al bajar (el foco
//  tapado por lo fijo es VI2, de visible-gate.js).
// =============================================================================
(async () => {
  const CFG = Object.assign({ anchoPedido: null, esperaMs: 3500, pisaPx: 4 }, (typeof window !== 'undefined' && window.__GATE__) || {});
  const html = document.documentElement;
  html.style.scrollBehavior = 'auto';
  scrollTo(0, 0);
  await new Promise(r => setTimeout(r, CFG.esperaMs));      // el aviso de cookies suele entrar tarde
  const W = innerWidth, H = innerHeight;
  const fallos = [], avisos = [], notas = [];
  const txt = e => (e.innerText || e.value || (e.tagName === 'INPUT' ? '' : e.textContent) || (e.getAttribute && e.getAttribute('aria-label')) || '').replace(/\s+/g, ' ').trim();
  const corto = e => `«${txt(e).slice(0, 34)}»`;
  const sel = e => { if (!e || !e.tagName) return '?'; const s = e.tagName.toLowerCase(); if (e.id) return `${s}#${e.id}`;
                     const c = [...e.classList].slice(0, 2); return c.length ? `${s}.${c.join('.')}` : s; };
  // Sin «cmp»: una seccion comparadora con esa clase se quedaba sin medir (30-dic-2026). Un aviso fijo que se llame asi se reconoce por su texto.
  const RE_COOKIES = /cookie|consent|gdpr|rgpd|cmplz|onetrust|didomi|cookiebot|klaro|iubenda|axeptio|tarteaucitron/i;
  const aviso = el => { for (let n = el; n && n !== document.body && n !== html; n = n.parentElement)
      if (RE_COOKIES.test(`${n.id || ''} ${typeof n.className === 'string' ? n.className : ''} ${n.getAttribute('aria-label') || ''}`) ||
          (/^(fixed|sticky)$/.test(getComputedStyle(n).position) && /\bcookies?\b/i.test((n.innerText || '').slice(0, 300)))) return n;
    return null; };
  const fijo = el => { for (let n = el; n && n !== document.body && n !== html; n = n.parentElement)
      if (/^(fixed|sticky)$/.test(getComputedStyle(n).position)) return n;
    return null; };
  const visible = e => { if (e.checkVisibility && !e.checkVisibility({ opacityProperty: true, visibilityProperty: true })) return false;
    const r = e.getBoundingClientRect(); return r.width > 1 && r.height > 1; };
  const FUERA = '[aria-hidden="true"],[inert],[hidden],[role="dialog"],[aria-modal="true"],dialog,[aria-roledescription="carousel"],' +
    '[aria-roledescription="slide"],.swiper,.slick-slider,.splide,.glide,.carousel,.flickity-enabled,.owl-carousel,[data-carousel]';

  // ── color ────────────────────────────────────────────────────────────────
  const sonda = document.createElement('i'); sonda.style.display = 'none'; document.body.appendChild(sonda);
  const memo = new Map();
  const color = v => {                                    // -> {r,g,b,a} en sRGB 0..1; entiende oklch, lab, display-p3
    if (!v || v === 'transparent') return { r:0, g:0, b:0, a:0 };
    if (memo.has(v)) return memo.get(v);
    sonda.style.color = 'rgb(1, 2, 3)'; sonda.style.color = `color-mix(in srgb, ${v} 100%, transparent 0%)`;
    const c = getComputedStyle(sonda).color, n = (c.match(/-?[\d.]+(?:e[-+]?\d+)?/g) || []).map(Number), d = /^color\(/i.test(c) ? 1 : 255;
    const k = x => Math.min(1, Math.max(0, x / d));
    const r = n.length < 3 || c === 'rgb(1, 2, 3)' ? null : { r:k(n[0]), g:k(n[1]), b:k(n[2]), a: n.length > 3 ? n[3] : 1 };
    memo.set(v, r); return r;
  };
  const sobre = (f, b) => ({ r:f.r*f.a + b.r*(1-f.a), g:f.g*f.a + b.g*(1-f.a), b:f.b*f.a + b.b*(1-f.a), a:1 });
  const lum = c => { const f = x => x <= 0.03928 ? x/12.92 : Math.pow((x+0.055)/1.055, 2.4); return 0.2126*f(c.r) + 0.7152*f(c.g) + 0.0722*f(c.b); };
  const ratio = (a, b) => { const x = lum(a), y = lum(b); return (Math.max(x, y) + 0.05) / (Math.min(x, y) + 0.05); };
  const hex = c => '#' + [c.r, c.g, c.b].map(x => Math.round(x*255).toString(16).padStart(2, '0')).join('');

  // ── los botones: relleno o borde, y aire a los lados ─────────────────────
  const caja = e => { const c = getComputedStyle(e), b = color(c.backgroundColor);
    return !!(b && b.a > 0.05) || c.backgroundImage !== 'none' || ['Top', 'Right', 'Bottom', 'Left'].filter(l => parseFloat(c[`border${l}Width`]) > 0).length >= 3; };
  const todos = [...document.querySelectorAll('a,button,input[type=submit],input[type=button],[role=button]')]
    .filter(e => { const r = e.getBoundingClientRect(); return r.width > 30 && r.height > 18 && txt(e).length > 2 &&
                   caja(e) && parseFloat(getComputedStyle(e).paddingLeft) >= 8; });
  const botones = todos.filter(visible);                   // los de un menu cerrado (con caja, sin verse) solo entran en TA3

  // ── TA1 ──────────────────────────────────────────────────────────────────
  const propio = a => /^(tel|mailto|sms|whatsapp):/i.test(a.href) || a.host === location.host ||
    /(^|\.)(wa\.me|whatsapp\.com|calendly\.com|cal\.com|m\.me|t\.me)$|calendar\.(app\.)?google/i.test(a.hostname);
  // Una lista de fichas iguales (4 o mas, cada una con el mismo boton) sigue hacia abajo: la que cae debajo del aviso al llegar
  // es la siguiente que se ve, no la llamada de la pagina. Solo avisa.
  const enLista = e => { for (let n = e; n.parentElement && n !== document.body; n = n.parentElement) {
      if (n.tagName === 'SECTION' || n.getBoundingClientRect().height > H * 0.9) return false;
      const t = txt(e), k = [...n.parentElement.children].filter(x => x.tagName === n.tagName && x.className === n.className &&
        (x === e || x.matches('a,button') ? txt(x) === t : [...x.querySelectorAll('a,button')].some(b => txt(b) === t)));
      if (k.length >= 4) return true; }
    return false; };
  let primera = 0, cortados = 0;
  for (const e of botones) {
    if (aviso(e) || e.closest('header,nav,' + FUERA) || getComputedStyle(e).pointerEvents === 'none') continue;
    const r = e.getBoundingClientRect(), x = r.left + r.width / 2, y = r.top + r.height / 2;
    if (r.bottom <= 0 || r.top >= H || x <= 0 || x >= W) continue;
    if (y >= H) { cortados++; continue; }
    primera++;
    const t = document.elementFromPoint(x, y);
    if (!t || e.contains(t) || t.contains(e)) continue;
    const a = aviso(t), f = fijo(t);
    // Un camino de lead o de compra FALLA: un enlace de esta web, el telefono, el correo, WhatsApp o una agenda, y el envio de un
    // formulario. Una opcion, un «copiar» o un enlace a otra web solo avisa: tapados al llegar, no cuestan un lead.
    const camino = e.matches('a[href]') ? propio(e) : e.matches('input[type=submit]') || (e.tagName === 'BUTTON' && e.type === 'submit' && !!e.form);
    (camino && !(enLista(e) && !fijo(e)) ? fallos : avisos).push(`TA1 · ${corto(e)} (${sel(e)}) esta tapado en la primera pantalla por ${a ? `el aviso de cookies (${sel(a)})` : f ? `algo fijo (${sel(f)})` : sel(t)}`);
  }

  // ── TA2 ──────────────────────────────────────────────────────────────────
  const recorta = e => /^(hidden|clip)$/.test(getComputedStyle(e).overflowX);
  const ancho = html.scrollWidth;
  if (ancho > W + 1 && !recorta(html) && !recorta(document.body)) {
    const culpa = [...document.body.querySelectorAll('*')].filter(e => visible(e) && !fijo(e) && e.getBoundingClientRect().right > W + 1)
      .filter((e, i, l) => !l.some(o => o !== e && e.contains(o))).slice(0, 3).map(e => `${sel(e)} ${corto(e)}`);
    fallos.push(`TA2 · la pagina mide ${ancho} px de ancho en una pantalla de ${W}: se mueve hacia un lado. Lo que sobresale: ${culpa.join(' · ') || 'no lo he sabido nombrar'}`);
  }
  const enFila = l => l.some((a, i) => l.some((b, j) => j > i && Math.min(a.bottom, b.bottom) - Math.max(a.top, b.top) > 4 && (a.right <= b.left + 1 || b.right <= a.left + 1)));
  for (const p of document.querySelectorAll('header nav, header nav *')) {
    const h = [...p.children].filter(e => visible(e) && txt(e) && !/^(absolute|fixed)$/.test(getComputedStyle(e).position));
    if (h.length < 3 || p.closest(FUERA) || !h.every(e => e.matches('a,button,li') )) continue;
    const r = h.map(e => e.getBoundingClientRect()), alto = Math.min(...r.map(x => x.height));
    if (Math.max(...r.map(x => x.top)) - Math.min(...r.map(x => x.top)) > Math.max(18, alto * 0.8) && enFila(r))
      fallos.push(`TA2 · el menu de la cabecera (${sel(p)}) se parte en dos filas: ${corto(h[0])} arriba y ${corto(h[h.length - 1])} abajo`);
  }
  // Una tarjeta o boton: caja propia, texto propio y en el flujo. Se comparan los hermanos, y los que son el unico hijo de un hermano.
  const enFlujo = e => { for (let n = e; n && n !== document.body; n = n.parentElement) if (/^(absolute|fixed)$/.test(getComputedStyle(n).position)) return false; return true; };
  const cajas = [...document.querySelectorAll('a,button,label,li,article,div,section')]
    .filter(e => visible(e) && caja(e) && txt(e).length > 1 && !e.closest(FUERA + ',[role=tablist],ul.tabs') && !aviso(e) && enFlujo(e));
  const casa = new Map();
  for (const e of cajas) { let p = e.parentElement; while (p && p.children.length === 1) p = p.parentElement; if (p) casa.set(p, (casa.get(p) || []).concat([e])); }
  const vistos = new Set(); let pisadas = 0;
  for (const l of casa.values()) for (let i = 0; i < l.length; i++) for (let j = i + 1; j < l.length; j++) {
    if (l[i].contains(l[j]) || l[j].contains(l[i])) continue;
    // hermanos DE VERDAD: misma etiqueta y alguna clase en comun. Una tarjeta que monta sobre la seccion siguiente es un adorno a proposito.
    if (l[i].tagName !== l[j].tagName || (l[i].classList.length && ![...l[i].classList].some(c => l[j].classList.contains(c)))) continue;
    const a = l[i].getBoundingClientRect(), b = l[j].getBoundingClientRect();
    const dx = Math.min(a.right, b.right) - Math.max(a.left, b.left), dy = Math.min(a.bottom, b.bottom) - Math.max(a.top, b.top);
    // Dos cajas del mismo tamano en el mismo sitio son una capa a proposito (un comparador de antes y despues): solo avisa.
    if (dx > CFG.pisaPx && dy > CFG.pisaPx && Math.abs(a.left - b.left) + Math.abs(a.top - b.top) + Math.abs(a.width - b.width) + Math.abs(a.height - b.height) < 8) {
      const k = `=${sel(l[i])}`; if (!vistos.has(k)) { vistos.add(k); avisos.push(`TA2 · ${corto(l[i])} y ${corto(l[j])} (${sel(l[i])}) ocupan el mismo sitio: bien si es un comparador`); } continue; }
    if (dx > CFG.pisaPx && dy > CFG.pisaPx) { pisadas++; const k = sel(l[i]);
      if (!vistos.has(k)) { vistos.add(k); fallos.push(`TA2 · ${corto(l[i])} y ${corto(l[j])} (${k}) se pisan ${Math.round(dx)} x ${Math.round(dy)} px`); } }
  }
  let salidas = 0; const vs = new Set();
  for (const e of cajas) {
    const b = e.getBoundingClientRect(), cs = getComputedStyle(e);
    if (/^(hidden|clip|auto|scroll)$/.test(cs.overflowX) || b.width < 20) continue;
    const w = document.createTreeWalker(e, NodeFilter.SHOW_TEXT);
    for (let t = w.nextNode(); t; t = w.nextNode()) {
      if (!t.nodeValue.trim() || !t.parentElement || !visible(t.parentElement)) continue;
      let otra = false;
      for (let n = t.parentElement; n && n !== e; n = n.parentElement) { const c = getComputedStyle(n);
        if (caja(n) || /^(absolute|fixed)$/.test(c.position) || c.overflowX !== 'visible') { otra = true; break; } }
      if (otra) continue;
      const g = document.createRange(); g.selectNodeContents(t);
      const r = [...g.getClientRects()].filter(x => x.width > 1), d = r.length ? Math.max(...r.map(x => Math.max(x.right - b.right, b.left - x.left))) : 0;
      if (d > 2) { salidas++; const k = sel(e);
        if (!vs.has(k)) { vs.add(k); fallos.push(`TA2 · el texto «${t.nodeValue.replace(/\s+/g, ' ').trim().slice(0, 34)}» se sale ${Math.round(d)} px de su caja (${k})`); } break; }
    }
  }

  // ── TA3 ──────────────────────────────────────────────────────────────────
  let medidos = 0, sinMedir = 0; const flojos = new Map();
  for (const e of todos) {
    if (e.disabled || e.getAttribute('aria-disabled') === 'true') continue;
    let el = e;                                            // el que lleva el texto
    if (e.tagName !== 'INPUT') { const w = document.createTreeWalker(e, NodeFilter.SHOW_TEXT);
      for (let t = w.nextNode(); t; t = w.nextNode()) if (t.nodeValue.trim().length > 1 && !t.parentElement.closest('svg,style,script') && t.parentElement.getClientRects().length) { el = t.parentElement; break; } }
    const cs = getComputedStyle(el), f0 = color(cs.webkitTextFillColor || cs.color);
    const capas = []; let sabe = !!f0 && f0.a > 0.02, tope = false, paradas = null;
    for (let n = el; n && sabe && !tope; n = n.parentElement) {
      const c = getComputedStyle(n), b = color(c.backgroundColor), op = parseFloat(c.opacity);
      // una aparicion (a 0 o a medias) no es su color de verdad
      const velo = op > 0 && op < 0.99 && !n.getAnimations().some(x => x.playState === 'running');
      if (!b) { sabe = false; break; }
      if (c.backgroundImage !== 'none') {                  // un solo degradado de colores opacos: se miden sus colores
        const g = /^(?:repeating-)?(?:linear|radial|conic)-gradient\((?!.*url\()/.test(c.backgroundImage) && !/\),\s*[a-z-]+\(.*gradient/.test(c.backgroundImage)
          ? (c.backgroundImage.match(/(?:rgba?|color|oklch|oklab|lab|lch|hsla?)\([^()]*\)/g) || []).map(color) : [];
        if (velo || g.length < 2 || g.some(x => !x || x.a < 0.98)) { sabe = false; break; }
        paradas = g; tope = true; break;
      }
      if (b.a > 0.02) capas.push(b);
      if (velo) capas.push({ velo: op }); else if (b.a > 0.98) tope = true;
      if (!tope && /^(absolute|fixed)$/.test(c.position)) sabe = false;   // lo de debajo no es su antecesor
    }
    if (!sabe) { sinMedir++; continue; }
    // Sobre un degradado manda su MEJOR color: si ni ahi llega, no llega en ningun punto. Si solo falla en una punta, depende
    // de donde caiga la letra: NO MEDIDO (structure-gate lo mide punto a punto).
    const pinta = (k, base) => { if (k < 0) return { fo: base, ti: sobre(f0, base) };   // de fuera adentro; un velo mezcla todo lo que lleva dentro
      const c = capas[k]; if (!c.velo) return pinta(k - 1, sobre(c, base));
      const d = pinta(k - 1, base); return { fo: sobre({ ...d.fo, a: c.velo }, base), ti: sobre({ ...d.ti, a: c.velo }, base) }; };
    const mide = base => { const x = pinta(capas.length - 1, base); return { ...x, cr: ratio(x.ti, x.fo) }; };
    const ms = (paradas || [{ r:1, g:1, b:1, a:1 }]).map(mide).sort((x, y) => y.cr - x.cr), { fo: fondo, ti: tinta, cr } = ms[0];
    const px = parseFloat(cs.fontSize), min = px >= 24 || (px >= 18.66 && (parseInt(cs.fontWeight, 10) || 400) >= 700) ? 3 : 4.5;
    if (cr >= min && ms[ms.length - 1].cr < min) { sinMedir++; continue; }
    medidos++;
    if (cr < min) { const k = `${hex(tinta)} sobre ${hex(fondo)}, ${Math.floor(cr * 100) / 100}${paradas ? ' en el mejor punto de su degradado' : ''} (minimo ${min})`, g = flojos.get(k) || { n:0, e, cookies:true, cerrados:0 };
      g.n++; if (!visible(e)) g.cerrados++; g.cookies = g.cookies && !!aviso(e); flojos.set(k, g); }
  }
  // UN mensaje con la cuenta de toda la pagina: es la que compara D-057 con lo publicado (uno por color dejaria pasar un color nuevo).
  const flojo = (l, d) => { if (l.length) d.push(`TA3 · el texto de ${l.reduce((s, [, g]) => s + g.n, 0)} boton(es) no se lee: ` + l.slice(0, 4).map(([k, g]) =>
    `${k} · ${corto(g.e)} (${sel(g.e)})${g.n > 1 ? ` y ${g.n - 1} mas` : ''}${g.cerrados === g.n ? ', en algo que ahora no se ve (un menu cerrado)' : ''}`).join(' | ') + (l.length > 4 ? ` | y ${l.length - 4} colores mas` : '')); };
  flojo([...flojos].filter(([, g]) => !g.cookies), fallos); flojo([...flojos].filter(([, g]) => g.cookies), avisos);
  if (sinMedir) notas.push(`TA3 · ${sinMedir} boton(es) sobre una imagen, una capa flotante o un degradado que solo falla en una punta: contraste NO MEDIDO`);
  if (cortados) notas.push(`TA1 · ${cortados} boton(es) cortados por el pliegue: no cuentan`);
  if (!primera) notas.push('TA1 · ningun boton del contenido en la primera pantalla: no hay nada que mirar');
  sonda.remove();
  return JSON.stringify({
    VEREDICTO: fallos.length ? 'FALLA' : 'PASA', innerWidth: W, coincide: CFG.anchoPedido ? W === +CFG.anchoPedido : true,
    fallos, avisos, notas,
    resumen: { botones: botones.length, enMenusCerrados: todos.length - botones.length, enLaPrimeraPantalla: primera, cajas: cajas.length, anchoDeLaPagina: ancho, pisadas, salidas, contrasteMedidos: medidos, contrasteNoMedidos: sinMedir }
  }, null, 1);
})()
