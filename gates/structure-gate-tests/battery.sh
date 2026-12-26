#!/usr/bin/env bash
set -u
D="$(cd "$(dirname "$0")" && pwd)"

# =============================================================================
#  🔴 18-ago-2026 · RECUENTO. Este banco existia SIN CABLEAR y sin numero:
#  imprimia catorce lineas y salia 0 pasara lo que pasara, asi que ningun runner
#  podia saber si habia ido bien. Un banco escrito y descolgado parece cobertura
#  y no lo es.
#
#  P2, P3 y F3 dan REVISAR desde el 10-ago-2026 y NO es por el gate: miden
#  paginas VIVAS que se bajan con curl, o sea reglas viejas sobre HTML nuevo
#  (verificado entonces reconstruyendo el gate sin los cambios de ese dia: ya
#  fallaban los tres). Se congelan por nombre. Lo que este recuento vigila no es
#  que sean cero, es que **no aparezca uno nuevo** -- y que no desaparezca
#  ninguno, porque un REVISAR que se cura solo suele significar que el gate ha
#  dejado de mirar.
# 27-oct-2026 · vacio: los tres REVISAR conocidos (P2, P3 y F3) eran de copias congeladas de webs de clientes, que no se
#    publican y salian NO MEDIDOS. Los sustituyen copias de las webs propias de Manuel Climent, medidas el 27-oct.
CONOCIDOS=" "
OK=0; MAL=0; NM=0; VISTOS=""; NM_IDS=""

res(){
  local id="$1" f="$2" b="$3" c="$4" esp="$5"
  #  🔴 A CASE WHOSE FIXTURE IS NOT HERE IS NOT A PASS AND NOT A FAILURE.
  #     Eight of the fixtures this battery was written against are frozen copies
  #     of real client pages, and they are deliberately not published. Counting
  #     them as failures would send somebody hunting a defect that does not
  #     exist; counting them as passes would let a hole read as coverage — which
  #     is the single failure mode this whole repository is about.
  #     They are counted separately and the battery exits 3 (NOT MEASURED) if any
  #     of them was skipped and nothing else failed. Regenerate one against a
  #     site you own with `../qa-master-tests/freeze-fixture.pl`, or point this
  #     case at a page of your own.
  if [ ! -f "$D/$f" ]; then
    NM=$((NM+1)); NM_IDS="$NM_IDS $id"
    printf "%-16s | esp %-5s | NOT MEASURED — fixture %s is not published\n" "$id" "$esp" "$f"
    return
  fi
  local j; j=$("$D/run-gate.sh" "$id" "$D/$f" "$b" "$c" 2>/dev/null)
  local v iw tipo prosa
  v=$(echo "$j"     | grep '"VEREDICTO"' | grep -o 'PASA\|FALLA' | head -1)
  iw=$(echo "$j"    | grep '"innerWidth"' | grep -o '[0-9]\+' | head -1)
  tipo=$(echo "$j"  | grep '"tipo"' | head -1 | sed 's/.*: "//; s/",*$//')
  prosa=$(echo "$j" | grep '"esPaginaProsa"' | grep -o 'true\|false')
  local estado
  if [ "${v:-x}" = "$esp" ]; then estado=OK; else estado=REVISAR; fi
  # 🔴 innerWidth SIEMPRE: Chrome clampa el ancho y una medida que no coincide
  # con lo pedido no es un resultado, es basura. No cuenta como OK.
  if [ "$estado" = OK ] && [ -n "$iw" ]; then
    OK=$((OK+1))
  elif [ "$estado" = REVISAR ]; then
    case "$CONOCIDOS" in
      *" $id "*) OK=$((OK+1)); VISTOS="$VISTOS $id" ;;   # REVISAR congelado y esperado
      *)         MAL=$((MAL+1)) ;;
    esac
  else
    MAL=$((MAL+1))
  fi
  printf "%-16s | esp %-5s | obt %-5s | %-7s | prosa=%-5s | iw=%s | %s\n" \
         "$id" "$esp" "${v:-ERROR}" "$estado" "$prosa" "$iw" "$tipo"
}

# --- se regenera el control positivo antes de medirlo -----------------------
# El orden cubre la anatomia de `home` de 09 §2 (hero·prueba·oferta·proceso·
# cierre) y mete 16-galeria para que la pagina tenga medios, como los tiene una
# home de verdad. `fill-hrefs.awk` da destinos reales a los href="#".
# 🔴 27-sep-2026 · `work/` no se versiona, y en un clon limpio NO EXISTE. Sin esta
#    linea `mk-mould.sh` no podia escribir, salia 0 igualmente, y el `awk` de
#    abajo TRUNCABA A CERO BYTES el `mould-home-fixed.html` versionado: P1 en rojo
#    y un fichero del repo destrozado en cada clon nuevo. Medido extrayendo HEAD
#    con `git archive` y corriendo este banco: exactamente eso.
mkdir -p "$D/work" || exit 1
"$D/mk-mould.sh" "$D/work/mh-arr-raw.html" 01 06 03 02 16 09 05 08 11 >/dev/null || exit 1
awk -f "$D/fill-hrefs.awk" "$D/work/mh-arr-raw.html" > "$D/mould-home-fixed.html"

echo "=========== CONTROLES POSITIVOS (deben PASAR) ==========="
res P1-molde     mould-home-fixed.html -                                                        '{"tipo":"home","ruta":"/"}' PASA
# ⚠️ P2 y P3 dan REVISAR desde el 10-ago-2026, y NO es por el gate.
# Las paginas reales no estan versionadas aqui (se bajan con curl y cambian).
# Comprobado con el gate RECONSTRUIDO SIN los cambios de ese dia (ANCHO-MIN,
# CONTRASTE, aviso de cplMediana, heroe sobre el pliegue, bloque de preambulo):
#   P2 ya FALLABA por  ANCHO · 1 parrafo a 86 cpl
#   P3 ya FALLABA por  VARIEDAD · 3 primitivas [hero, rejilla, par-alterno]
#   F3 ya FALLABA por  ANCHO · 20 parrafos a 86 cpl
# Es decir: los tres fallan por reglas VIEJAS sobre HTML NUEVO. La expectativa
# «PASA» se fijo contra una copia que ya no es la que sirve el sitio.
# Se deja en PASA a proposito: es lo que esas paginas DEBEN hacer, y ponerlas en
# FALLA seria dar por bueno el defecto. Lo que hay que arreglar es la pagina.
# 🔴 Ademas, con CONTRASTE ya medido, P2 y P3 tienen un defecto REAL que nadie
#    habia medido nunca: el boton primario `a.btn` de site-d.example esta a
#    4,02:1 (AA exige 4,5:1) — texto oklch(0.99 0.005 210) sobre fondo
#    oklch(0.58 0.09 210). Se arregla bajando la L del fondo, no el gate.
# 🔴 27-oct-2026 · P2 y P3 ya NO son las copias de site-d (no se publican: salian NO MEDIDOS). Son copias CONGELADAS de
#    paginas propias de Manuel Climent, con su CSS dentro (un cambio del CSS vivo no mueve el banco), que PASAN hoy.
#    Lo de arriba queda como historia de por que los REVISAR de entonces no eran del gate.
res P2-propia-pag  own-page.html         https://manucliment.com/about/                             '{}'                         PASA
res P3-propia-home own-home.html         https://manucliment.com/                                   '{}'                         PASA
echo
echo "=========== CONTROLES NEGATIVOS (deben FALLAR) =========="
res N1-cm-learn   cm-learn.html        https://climentmedia.com/learn/what-is-a-good-roas/           '{}'                         FALLA
# 27-oct-2026 · N1 es la misma pagina de entonces, congelada de nuevo con su CSS dentro (sigue fallando: AVISOS). N2 y N3
#    sustituyen a las copias de site-a y site-c (no se publican) por dos paginas propias que fallan EN ESTE ARNES: lineas de
#    mas de 80 caracteres (ANCHO) y avisos simultaneos. ⚠️ Este arnes abre el Chrome local a ~1422 px de ancho, no a los
#    1298 del servidor de la puerta: la de N2 da PASA a 1298 (medido el 27-oct), porque con menos ancho caben menos
#    caracteres por linea. Que falle AQUI es lo que el caso prueba (que el gate cae sobre lineas largas); no es un defecto
#    de esa web. Un defecto de una web se mide en el servidor, a 1298, antes de decirlo.
res N2-propia-serv own-service-wide.html https://manucliment.com/google-ads-freelancer/             '{}'                         FALLA
res N3-propia-audi own-audit.html        https://climentmedia.com/ad-account-audit/                 '{}'                         FALLA
res N4-fabric    prose-fabricated.html https://climentmedia.com/learn/guia-roas/                     '{}'                         FALLA
echo
echo "=========== ANCHO-MIN · la home rota que APROBABA EN VACIO ======"
# `mould-home-broken.html` es la home compuesta ANTES de que los moldes pasaran a
# `_base.css`: 4 de 7 secciones a 568px y celdas de 173-189px. El gate la daba
# por buena con `fallos: []` y `cplMediana: null`. Es un fixture CONGELADO: no
# se regenera, existe para que ese fallo no pueda volver sin que salte.
res A1-mh-roto   mould-home-broken.html -                                                             '{"tipo":"home","ruta":"/"}' FALLA
echo
echo "=========== CONTRASTE · control positivo Y negativo en la misma pagina ==="
# 4 casos que DEBEN fallar (uno en oklch, uno con alfa) y 4 que DEBEN pasar
# (uno en oklch oscuro, uno por texto grande). Una regla que solo se ha visto en
# verde no prueba nada.
res C1-contraste contrast-control.html https://climentmedia.com/control-contraste/                 '{"tipo":"guia"}'            FALLA
echo
echo "=========== CONTRASTE SOBRE UN DEGRADADO DE CSS (6-nov-2026) ==="
# Un degradado ya no es una foto: se mide el color que cae debajo del texto.
# 4 que DEBEN fallar (verde claro de WhatsApp; el que solo falla a un lado; un
# azul plano a 4,4973:1 que redondeado daba 4,50; la tinta con opacity:.55, que
# se ve gris), 6 que deben pasar MIDIENDOSE (verde oscuro; banda partida; tarjeta
# sobre seccion oscura; dos capas con velo; un verde plano a 4,5004:1) y 2 que
# siguen NO MEDIBLES (letra pintada por su degradado; una url()). Se cuentan los
# tres numeros, no el veredicto: un FALLA por otra regla no prueba nada de esta.
# Rojos vistos el 6-nov (con 3 que fallaban; la opacidad entro despues): el gate
# viejo (SobreFoto=9, sin Fallan), el peor color de las paradas (Fallan=5), solo
# el punto del centro (2), las capas apiladas al reves (5), redondear antes de
# comparar (2) y comparar con <= (4). Y sin la opacidad, Fallan=3; contando la de
# una aparicion pendiente (con transition o animation), 5; y la quieta por debajo de 0,5
# (una seccion que revelara un JS), 5: esas dos daban 42 «1:1» en una portada sana.
cuenta(){
  local id="$1" f="$2" esp="$3" campos="${4:-contraste(SobreFoto|SobreDegradado|Fallan)}" j obt
  j=$("$D/run-gate.sh" "$id" "$D/$f" - '{"tipo":"guia"}' 2>/dev/null)
  if ! printf '%s' "$j" | grep -q '"innerWidth"'; then
    MAL=$((MAL+1)); printf "  REVISAR %-16s el gate no ha corrido (sin innerWidth)\n" "$id"; return
  fi
  obt=$(printf '%s' "$j" | grep -oE '"('"$campos"')": *[0-9]+' \
        | sed -E 's/^"(contraste|cromo)//; s/": */=/' | tr '\n' ' ' | sed 's/ $//')
  if [ "$obt" = "$esp" ]; then OK=$((OK+1)); printf "  OK      %-16s %s\n" "$id" "$obt";
  else MAL=$((MAL+1)); printf "  REVISAR %-16s %s y se esperaba %s\n" "$id" "${obt:-(nada)}" "$esp"; fi
}
cuenta G1-degradado contrast-gradient.html "SobreFoto=2 SobreDegradado=7 Fallan=4"
# EL CROMO (6-nov-2026): cabecera, miga y pie, que el cuerpo no mide. 2 que DEBEN fallar
# (la miga a 3,6:1 fuera de <main>, tinta con opacity:.55 como la encontrada; un enlace del pie
# a 1,9:1), 3 que pasan midiendose y 3
# NO MEDIBLES: la cabecera transparente va encima de un hero oscuro y su padre es el body
# blanco. El submenu cerrado no se cuenta. Rojos vistos el 6-nov: sin mirar lo que hay debajo
# (Medidos=8 NoMedibles=0 Fallan=5), sin mirar si se ve (6, 3, 3), sin la opacidad (5, 3, 1) y el
# gate de antes (nada).
# Es AVISO hasta que la web pida cromo:"para": G2b y G2c, con `regla`, mas abajo.
cuenta G2-cromo contrast-chrome.html "Medidos=5 NoMedibles=3 Fallan=2" 'cromo(Medidos|NoMedibles|Fallan)'
echo
echo "=========== FRONTERA (textual legitima: NO acusar) ======"
# 27-oct-2026 · la legal es la privacidad de una web propia (la de site-d no se publica), congelada con su CSS.
res F1-legal     own-legal.html           https://manucliment.com/privacy/                          '{}'                         PASA
res F1b-forzad   own-legal.html           https://manucliment.com/privacy/                          '{"tipo":"servicio"}'        FALLA
# 11-nov-2026 · una legal larga partida en 4 bloques sin imagen: su ruta francesa la reconoce como legal y el
#   aviso de imagenes no cuenta en una legal (antes: «servicio» y FALLA). Y la misma pagina forzada a guia SIGUE fallando.
res F1c-legal4   legal-split-4.html       https://ejemplo.test/conditions-generales/                '{}'                         PASA
res F1d-guia4    legal-split-4.html       https://ejemplo.test/guia-x/                              '{"tipo":"guia"}'            FALLA
res F2-guialar   guide-laid-out.html  https://climentmedia.com/learn/guia-roas-maquetada/           '{}'                         PASA
# 🔴 20-ago-2026 · El MISMO fichero de arriba con las primeras palabras de cada
# parrafo envueltas en <strong>: mismo texto visible, mismo ancho, misma
# maqueta. Salia FALLA con `cplMediana: 17` porque `cplReal` media desde el
# primer nodo de texto SUELTO, que en un parrafo que empieza con un elemento en
# linea arranca a mitad de linea. En la portada de climentmedia un parrafo de
# 544px con ~73 cpl reales devolvia **2**. El falso positivo solo hunde la
# mediana, nunca la sube: siempre acusa de "linea demasiado corta".
res F4-strong    cpl-leading-strong.html https://climentmedia.com/learn/guia-roas-maquetada/        '{}'                         PASA
echo
echo "=========== FRONTERA 2 · politica de privacidad REAL y larga ============"
# 27-oct-2026 · la de site-c no se publica: la politica de cookies de una web propia, congelada con su CSS.
res F3-cookies   own-cookies.html       https://manucliment.com/cookies/                            '{}'                         PASA
res F3b-forzad   own-cookies.html       https://manucliment.com/cookies/                            '{"tipo":"guia"}'            FALLA

echo
echo "=========== FRONTERA 3 - ANCHO-MIN: rejilla SI, fila de botones NO ======="
# 24-ago-2026. Los dos fixtures tienen una seccion cuyo contenedor mide 510px,
# por debajo del suelo de 840. La UNICA diferencia es que hay dentro:
#   fila-de-botones   -> dos <a class="btn">     NO es una rejilla. No debe acusar.
#   rejilla-estrujada -> tres tarjetas de texto  SI lo es.         Debe acusar.
#
# `res` no sirve aqui: los dos dan FALLA por otras reglas (anatomia, variedad),
# asi que comparar el VEREDICTO no distingue. Se mira la regla concreta, que es
# lo unico que prueba lo que dice probar.
#
# 🔴 EL ROJO ES EL QUE VALE. El primer intento de arreglar el falso positivo
# excluia tambien los hijos que CONTIENEN una accion, y eso se llevaba por
# delante las tarjetas de verdad -una tarjeta cuyo titulo es un enlace lo
# cumple-: `celdasDe` devolvia vacio y ANCHO-MIN dejaba de mirar del todo. La
# bateria de 879 casos paso en verde con esa version dentro. Lo caza este par.
ancho_min(){
  local id="$1" f="$2" esp="$3"
  local n; n=$("$D/run-gate.sh" "$id" "$D/$f" - '{"tipo":"servicio","ruta":"/x/"}' 2>/dev/null | grep -c "ANCHO-MIN")
  local hay=no; [ "${n:-0}" -gt 0 ] && hay=si
  if [ "$hay" = "$esp" ]; then OK=$((OK+1)); printf "  OK      %-14s ANCHO-MIN=%s (esperado %s)\n" "$id" "$hay" "$esp";
  else MAL=$((MAL+1)); printf "  REVISAR %-14s ANCHO-MIN=%s y se esperaba %s\n" "$id" "$hay" "$esp"; fi
}
ancho_min G1-btnfila  button-row.html    no
# 26-dic-2026 · una columna centrada (flex en columna) no es una rejilla: G1c visto en ROJO
# contra el gate anterior («p.corto a 184px»). Sus parejas rojas, G2 y G2b.
ancho_min G1c-colcentro stacked-centered.html no
ancho_min G2-rejmala  grid-squeezed.html  si
# 6-nov-2026 · la fila de formulario (dos campos lado a lado, un <select> con sus
# opciones) no es una rejilla: G1b visto en ROJO contra el gate anterior. G2b es su
# pareja que TIENE que fallar: tarjetas con titular y un <input>, en ROJO con un
# mutante que saca de la rejilla toda celda con un control.
ancho_min G1b-formfila form-row.html            no
ancho_min G2b-rejcampo grid-squeezed-input.html si

echo
echo "=========== FRONTERA 4 - cpl no se le exige a quien no es prosa =========="
# Una pagina de contacto legitima no tiene parrafos de 200+ caracteres, y no
# debe tenerlos. Antes del 24-ago el aviso de cpl saltaba igual y, con el de
# «bloques sin imagen», ya sumaba los DOS que bastan para fallar: NINGUNA
# pagina de contacto podia aprobar este gate. El forzado a `guia` es el rojo:
# una guia sin un solo parrafo de lectura SI es un defecto, y si alguien pone
# `lectura:false` en todos los perfiles «para que deje de molestar», salta.
res G3-contacto  contact-real.html   -   '{"tipo":"contacto","ruta":"/contacto/"}'  PASA
res G3b-forzad   contact-real.html   -   '{"tipo":"guia","ruta":"/contacto/"}'      FALLA

echo
echo "=========== FRONTERA 5 - cpl: la rejilla NO es columna de lectura ========"
# 24-ago-2026. Los dos fixtures tienen parrafos de 200+ caracteres a ~285px.
# La UNICA diferencia es donde viven:
#   cpl-testimonios-rejilla -> en celdas de una rejilla de 3 columnas. NO avisa.
#   cpl-prosa-estrecha      -> prosa corrida en una columna de 285px. SI avisa.
#
# El filtro era `len >= 200`, una PROXY que da por hecho que una celda lleva
# texto corto. Un TESTIMONIO no: 10 de los 12 "parrafos de lectura" de
# /hipnosis-para-recuperar-a-tu-pareja-en-san-diego/ eran testimonios en
# tarjetas de 286px, y hundian la mediana a 34. Seis paginas de esa web salian
# acusadas de "linea demasiado corta" sin tenerla, cinco de ellas destino de
# los anuncios que paga la clienta.
#
# 🔴 EL ROJO ES EL QUE VALE, y aqui hizo falta de verdad: la primera version
# excluia CUALQUIER celda sin mirar cuantas columnas habia. Un par-alterno es
# una celda, asi que se llevo tambien la prosa buena y los parrafos de lectura
# de esa pagina pasaron de 12 a CERO. El aviso desaparecio porque el gate dejo
# de mirar, no porque la pagina mejorase. Con >=3 columnas quedo bien.
#
# `res` no sirve: los dos dan FALLA por otras reglas. Se mira la regla concreta.
aviso_cpl(){
  local id="$1" f="$2" esp="$3"
  local n; n=$("$D/run-gate.sh" "$id" "$D/$f" - '{"tipo":"servicio","ruta":"/x/"}' 2>/dev/null | grep -c "longitud de linea mediana")
  local hay=no; [ "${n:-0}" -gt 0 ] && hay=si
  if [ "$hay" = "$esp" ]; then OK=$((OK+1)); printf "  OK      %-16s aviso-cpl=%s (esperado %s)\n" "$id" "$hay" "$esp";
  else MAL=$((MAL+1)); printf "  REVISAR %-16s aviso-cpl=%s y se esperaba %s\n" "$id" "$hay" "$esp"; fi
}
aviso_cpl H1-testis   cpl-testimonial-grid.html  no
aviso_cpl H2-estrecha cpl-narrow-prose.html       si

echo
echo "=========== FRONTERA 6 - el hero de EMPLEO enlaza, y no por eso esta mal ==="
# 26-sep-2026. `empleo` (09 §2.14) tenia hero:true, que exige un MECANISMO DE
# CONVERSION en la primera pantalla. Ninguna de las cuatro referencias recibe la
# candidatura en la pagina: su primera accion ENLAZA a las ofertas. La primera
# pagina de empleo real que se midio salio con «HERO · ninguna es mecanismo de
# conversion». Ahora es hero:'accion': una accion en la primera pantalla y como
# mucho una primaria, SIN exigir que convierta.
# Cuatro casos, y los tres ultimos existen para que «ya no acusa» no pueda ser
# «ya no mira»:
#   E1 una accion que enlaza, tipo empleo          -> ninguna linea HERO
#   E2 dos primarias iguales, tipo empleo          -> SIGUE contando primarias
#   E3 ninguna accion en la primera pantalla       -> SIGUE exigiendo una accion
#   E4 la de E1 medida como SERVICIO (hero:true)   -> SIGUE exigiendo conversion
# `res` no sirve: se mira la regla concreta. Y un «no aparece» solo vale si el
# gate ha corrido: sin innerWidth en la salida es REVISAR, no OK.
hero_regla(){
  local id="$1" f="$2" conf="$3" patron="$4" esp="$5"
  local j; j=$("$D/run-gate.sh" "$id" "$D/$f" https://example.com/emplois/ "$conf" 2>/dev/null)
  if ! printf '%s' "$j" | grep -q '"innerWidth"'; then
    MAL=$((MAL+1)); printf "  REVISAR %-16s el gate no ha corrido (sin innerWidth)\n" "$id"; return
  fi
  local n; n=$(printf '%s' "$j" | grep -c "$patron")
  local hay=no; [ "${n:-0}" -gt 0 ] && hay=si
  if [ "$hay" = "$esp" ]; then OK=$((OK+1)); printf "  OK      %-16s «%s»=%s (esperado %s)\n" "$id" "$patron" "$hay" "$esp";
  else MAL=$((MAL+1)); printf "  REVISAR %-16s «%s»=%s y se esperaba %s\n" "$id" "$patron" "$hay" "$esp"; fi
}
hero_regla E1-emp-enlaza careers-hero-link.html        '{}'                   'HERO ·'                             no
hero_regla E2-emp-2prim  careers-hero-two-primary.html '{}'                   'acciones primarias del mismo peso'  si
hero_regla E3-emp-nada   careers-hero-no-action.html   '{}'                   'sin ninguna accion en la primera'   si
hero_regla E4-servicio   careers-hero-link.html        '{"tipo":"servicio"}'  'ninguna es mecanismo de conversion' si

# `regla` es `hero_regla` sin la URL fija: <id> <fichero> <base|-> <conf> <texto> <si|no>.
# Busca el TEXTO literal (grep -F) en la salida, y un «no aparece» solo vale si
# el gate ha corrido.
regla(){
  local id="$1" f="$2" base="$3" conf="$4" patron="$5" esp="$6"
  local j; j=$("$D/run-gate.sh" "$id" "$f" "$base" "$conf" 2>/dev/null)
  if ! printf '%s' "$j" | grep -q '"innerWidth"'; then
    MAL=$((MAL+1)); printf "  REVISAR %-16s el gate no ha corrido (sin innerWidth)\n" "$id"; return
  fi
  local n; n=$(printf '%s' "$j" | grep -F -c -- "$patron")
  local hay=no; [ "${n:-0}" -gt 0 ] && hay=si
  if [ "$hay" = "$esp" ]; then OK=$((OK+1)); printf "  OK      %-16s «%s»=%s (esperado %s)\n" "$id" "$patron" "$hay" "$esp";
  else MAL=$((MAL+1)); printf "  REVISAR %-16s «%s»=%s y se esperaba %s\n" "$id" "$patron" "$hay" "$esp"; fi
}

echo
echo "=========== LECTURA EN LINEAS, NO EN CARACTERES (19-dic-2026) ==="
# oliverservices partio sus muros para la p7 de nota-diseno (nada de mas de 6 lineas a 390) y la pagina se quedo sin
# 3 parrafos de 200 caracteres: aviso «NO calculada» y FALLA. Un parrafo de 3 lineas reales ya da muestra.
# `regla390` es `regla` a 390 px reales (run-gate-390.sh).
regla390(){
  local id="$1" f="$2" conf="$3" patron="$4" esp="$5"
  local j; j=$("$D/run-gate-390.sh" "$id" "$f" - "$conf" 2>/dev/null)
  if ! printf '%s' "$j" | grep -q '"innerWidth": 390'; then
    MAL=$((MAL+1)); printf "  REVISAR %-16s el gate no ha corrido a 390 (innerWidth)\n" "$id"; return
  fi
  local n; n=$(printf '%s' "$j" | grep -F -c -- "$patron")
  local hay=no; [ "${n:-0}" -gt 0 ] && hay=si
  if [ "$hay" = "$esp" ]; then OK=$((OK+1)); printf "  OK      %-16s «%s»=%s (esperado %s)\n" "$id" "$patron" "$hay" "$esp";
  else MAL=$((MAL+1)); printf "  REVISAR %-16s «%s»=%s y se esperaba %s\n" "$id" "$patron" "$hay" "$esp"; fi
}
# 19-dic, tarde: y en ordenador, un parrafo de 3 lineas a 390 tiene ~1,5 (AL-PARRAFOS de oliverservices). Cuenta todo
# parrafo con una linea entera medida (cplReal); no cuenta lo que no llega a medirse (frases de menos de 90 caracteres).
regla390 L1-4lin-390   "$D/lectura-movil-4-lineas.html" '{"tipo":"servicio","ruta":"/x/"}' 'mediana de cpl NO calculada' no
regla390 L2-2lin-390   "$D/lectura-movil-2-lineas.html" '{"tipo":"servicio","ruta":"/x/"}' 'mediana de cpl NO calculada' no
regla    L3-4lin-1200  "$D/lectura-movil-4-lineas.html" - '{"tipo":"servicio","ruta":"/x/"}' 'mediana de cpl NO calculada' no
regla    L4-2lin-1200  "$D/lectura-movil-2-lineas.html" - '{"tipo":"servicio","ruta":"/x/"}' 'mediana de cpl NO calculada' no
regla390 L5-sueltas-390 "$D/lectura-frases-sueltas.html" '{"tipo":"servicio","ruta":"/x/"}' 'mediana de cpl NO calculada' si
regla    L6-sueltas-1200 "$D/lectura-frases-sueltas.html" - '{"tipo":"servicio","ruta":"/x/"}' 'mediana de cpl NO calculada' si

echo
echo "=========== CONTRASTE DEL CROMO: AVISO hasta cromo:\"para\" (6-nov-2026) ==="
# En fallos el mensaje acaba en «…»)" ; como aviso sigue con « · solo avisa hasta…».
regla G2b-cromo-para  "$D/contrast-chrome.html" - '{"tipo":"guia","cromo":"para"}' '«Enlace del pie apagado»)"' si
regla G2c-cromo-avisa "$D/contrast-chrome.html" - '{"tipo":"guia"}'                '«Enlace del pie apagado»)"' no

echo
echo "=========== FRONTERA 7 - un test de respuestas tipo radio es UNA accion (14-dic-2026) ==="
# Una landing cuyo primer paso es un test de seis <input type=radio> dentro de un <form>, sin boton hasta el ultimo
# paso, daba «HERO · sin ninguna accion» (SEL_ACC no mira los radios). Ahora cada grupo cuenta como UNA accion de
# conversion y nunca como primaria. Q1 FALLA con el gate de antes (medido el 14-dic en este arnes); Q1b, el mismo test
# sin <form>, sigue cayendo: que «ya no acusa» no pueda ser «ya no mira».
res   Q1-quiz-radios   quiz-radios-landing.html  https://example.test/quiz/x/ '{}' PASA
regla Q1b-radios-suelt "$D/quiz-radios-sin-form.html" https://example.test/quiz/x/ '{}' 'sin ninguna accion en la primera' si

echo
echo "=========== FRONTERA 7 - ENLACES: no se exigen paginas que no existen ======"
# 27-sep-2026 (07-trampas §86). Una web de UNA pagina de contenido, mas sus
# legales, suspendia «ENLACES · 0 enlaces internos (minimo 2)»: no tenia a donde
# enlazar. El minimo se acota con las OTRAS paginas de contenido del sitemap.
# Los tres rojos existen para que «ya no acusa» no pueda ser «ya no mira»:
#   EN1 sitemap: la portada y dos legales                  -> sin ENLACES
#   EN2 el mismo con UNA pagina hermana                    -> ENLACES (minimo 1)
#   EN3 sin sitemap (una copia local no lo lee)            -> ENLACES (minimo entero)
#   EN4 sitemap de legales, y el nav enlaza /servicios/    -> ENLACES: el sitemap
#       olvida una pagina que la propia pagina enlaza, y no sirve de tope
# EN1 se vio en ROJO contra el gate anterior (el minimo no se acotaba).
SM_LEGALES='["https://example.com/","https://example.com/privacidad/","https://example.com/cookies/"]'
SM_HERMANA='["https://example.com/","https://example.com/servicios/","https://example.com/privacidad/"]'
perl -pe 's{<nav>}{<nav><a href="/servicios/">Servicios</a> }' "$D/one-page-about.html" > "$D/work/one-page-about-nav.html"
regla EN1-legales  "$D/one-page-about.html"          https://example.com/ "{\"tipo\":\"nosotros\",\"sitemap\":$SM_LEGALES}" 'ENLACES ·' no
regla EN2-hermana  "$D/one-page-about.html"          https://example.com/ "{\"tipo\":\"nosotros\",\"sitemap\":$SM_HERMANA}" 'minimo 1 para «nosotros»' si
regla EN3-sin-smap "$D/one-page-about.html"          https://example.com/ '{"tipo":"nosotros"}'                              'minimo 2 para «nosotros»' si
regla EN4-nav-miente "$D/work/one-page-about-nav.html" https://example.com/ "{\"tipo\":\"nosotros\",\"sitemap\":$SM_LEGALES}" 'minimo 2 para «nosotros»' si

echo
echo "=========== FRONTERA 8 - VARIEDAD: el suelo de un tipo cabe en su plantilla ==="
# 27-sep-2026 (07-trampas §86). «nosotros» pedia 4 primitivas «por sus 4 roles»,
# y su propia plantilla (01 + 02:contexto + 06 + 11, moulds/types/nosotros.html)
# da 3: el cierre sale `otro`, que no cuenta. Se compone AQUI, de los moldes, para
# que un cambio en un molde o en el suelo se vea en la siguiente corrida.
#   NV1 la plantilla de la casa                      -> sin VARIEDAD
#   NV2 la misma con el contexto en prosa (12)       -> VARIEDAD: 2 clases no son 3
# NV1 se vio en ROJO contra el gate anterior (minimo 4).
"$D/mk-mould.sh" "$D/work/nos-plantilla.html" 01 02:contexto 06 11 >/dev/null || exit 1
"$D/mk-mould.sh" "$D/work/nos-prosa.html"     01 12:contexto 06 11 >/dev/null || exit 1
regla NV1-nos-plant "$D/work/nos-plantilla.html" - '{"tipo":"nosotros","ruta":"/nosotros/"}' 'VARIEDAD ·' no
regla NV2-nos-prosa "$D/work/nos-prosa.html"     - '{"tipo":"nosotros","ruta":"/nosotros/"}' 'VARIEDAD ·' si

echo
echo "=========== FRONTERA 8-bis - un dibujo SVG no es una rejilla (2-dic-2026) ==="
# Un indice con cuatro rejillas y un cierre de texto con su dibujo al lado: los 7
# <text class="t"> del SVG contaban como unidades repetidas, el cierre salia
# «rejilla» y el indice se quedaba en 2 primitivas (VARIEDAD). H1 vio FALLA con el
# gate del 30-nov y PASA con el arreglo. H1b es su pareja que TIENE que fallar: el
# mismo cierre con tres <figure> con dibujo sigue siendo una rejilla (FALLA con los
# dos gates). Fixtures generados por mk-hub (propuesta del 2-dic).
res H1-hub-dibujo  hub-cierre-dibujo.html  -  '{"tipo":"hub","ruta":"/es/guias/"}'  PASA
res H1b-hub-figs   hub-cierre-figuras.html -  '{"tipo":"hub","ruta":"/es/guias/"}'  FALLA

echo
echo "=========== FRONTERA 9 - ANCHO-MIN: una banda de cifras no es una rejilla de tarjetas ==="
# 27-sep-2026 (07-trampas §86). El suelo de 240px se midio sobre TARJETAS. Una
# banda de datos (molde 06) tiene otra regla: su cifra entera en una linea.
#   K1 banda de 4 cifras a ~196px, todas en una linea    -> sin ANCHO-MIN
#   K2 la misma clase de banda estrujada: cifras partidas -> ANCHO-MIN por la CIFRA
#   K3 tarjetas con cifra, titular y parrafo a ~196px    -> ANCHO-MIN por el SUELO:
#      la excepcion no se traga una tarjeta por llevar un numero grande
# K1 se vio en ROJO contra el gate anterior; K2 tambien, porque el anterior no
# sabia nombrar la cifra partida. G2 (arriba) sigue siendo la rejilla estrujada.
# ⚠️ K1 busca «ANCHO-MIN ·», con el punto: las NOTAS tambien dicen «ANCHO-MIN»
#    (el contenedor no comprobado, las celdas de cifra), y la primera version de
#    este caso salio en rojo por ellas con el gate bien. Un fallo lleva el punto.
regla K1-cifras-ok    "$D/figure-band-narrow.html"  - '{"tipo":"servicio","ruta":"/x/"}' 'ANCHO-MIN ·'                no
regla K2-cifras-rotas "$D/figure-band-broken.html"  - '{"tipo":"servicio","ruta":"/x/"}' 'cifra(s) partida(s)'         si
regla K3-tarjetas     "$D/figure-cards-narrow.html" - '{"tipo":"servicio","ruta":"/x/"}' 'celdas por debajo de 240px' si

echo
echo "=========== FRONTERA 10 - RESERVA FUERA: reservar en su plataforma es convertir ==="
# 1-nov-2026 (traps §89). Un hero cuyo unico boton reserva en la plataforma de
# citas de la web (otro dominio) salia «ninguna es mecanismo de conversion». Con
# HOSTS_RESERVA= en deploy.conf la puerta pasa la lista como __GATE__.hostsReserva.
#   R1 reserva en una plataforma que ninguna lista conoce   -> SIGUE acusando
#   R2 la misma, declarada en hostsReserva                   -> no acusa
#   R3 una plataforma de la lista base, sin declarar nada    -> no acusa
# R1 existe para que «ya no acusa» no pueda ser «ya no mira»: la lista dice
# DONDE se reserva, no convierte cualquier enlace de fuera. R2 y R3 se vieron en
# ROJO contra el gate anterior.
FX="$D/../mobile-gate-tests/fixtures"
regla R1-reserva-ajena  "$FX/m1-reserva-propia.html"        https://www.ejemplo.test/x/ '{"tipo":"servicio"}'                                  'ninguna es mecanismo de conversion' si
regla R2-reserva-propia "$FX/m1-reserva-propia.html"        https://www.ejemplo.test/x/ '{"tipo":"servicio","hostsReserva":["mijnsalon.example"]}' 'ninguna es mecanismo de conversion' no
regla R3-reserva-base   "$FX/m1-reserva-externa-verde.html" https://www.ejemplo.test/x/ '{"tipo":"servicio"}'                                  'ninguna es mecanismo de conversion' no

# 8-nov-2026 · el vocabulario de data-tipo es page-types.tsv, también aquí. qa-master aceptaba plp, faq y envios (con su
# aviso) y este gate los daba por inventados: un FALLO por obedecer al otro gate. Se aceptan y se dice que no hay anatomía
# medida, pero un tipo inventado sigue fallando y escribir «plp» no libra de las reglas generales.
tipo_fx(){ mkdir -p "$D/work"; sed "s/@@/$1/" "$D/tipo-declarado.tpl" > "$D/work/tipo-$1.src.html"; printf '%s' "$D/work/tipo-$1.src.html"; }
TB=https://www.ejemplo.test/x/
for t in plp faq envios; do regla "T-$t-vale" "$(tipo_fx $t)" $TB '{}' 'no esta en la tabla' no; done
regla T-plp-lo-dice     "$(tipo_fx plp)"             $TB '{}' 'sin anatomia medida' si
regla T-plp-juzga       "$(tipo_fx plp)"             $TB '{}' 'VARIEDAD'            si
regla T-inventado       "$(tipo_fx inventado)"       $TB '{}' 'no esta en la tabla' si
regla T-alias-blog      "$(tipo_fx blog)"            $TB '{}' 'no esta en la tabla' no
regla T-alias-guion     "$(tipo_fx politica-tienda)" $TB '{}' 'sin anatomia medida' si
regla T-servicio-medido "$(tipo_fx servicio)"        $TB '{}' 'sin anatomia medida' no

echo

echo
echo "=========== COPIAR · una pagina que es un bloque de texto para pegar en una IA (19-dic-2026) ==="
# Una pagina /copy/ es un bloque largo de texto y un boton de copiar: sin rejilla, sin lista, sin cierre. Antes de
# este dia ningun data-tipo le encajaba: con uno inventado salia ANATOMIA (no esta en la tabla), y con cualquiera de los
# que hay, VARIEDAD, HERO y ENLACES. `copiar` (alias `copy`) la libra de esas reglas y a cambio le exige el bloque y el
# boton (E6b), para que el tipo no sirva para saltarse la maqueta en una pagina que no es eso.
#   K1 la pagina real, declarada en <main>          -> PASA   (FALLA contra el gate anterior: visto en rojo)
#   K2 lo dice: sin anatomia medida                  -> si
#   K3 la misma pagina medida como guia              -> FALLA  (el tipo no cambia lo que mide una guia)
#   K4 una pagina sin bloque que se declara copiar   -> COPIAR · si   (cierra la puerta trasera)
#   K5 el alias `copy` es valido                     -> «no esta en la tabla» no
res   K1-copiar        copy-page.html  https://ejemplo.test/agents/kit/copy/  '{}'                PASA
regla K2-copiar-dice   "$D/copy-page.html" https://ejemplo.test/agents/kit/copy/ '{}'           'sin anatomia medida' si
res   K3-copiar-guia   copy-page.html  https://ejemplo.test/agents/kit/copy/  '{"tipo":"guia"}'   FALLA
regla K4-copiar-vacia  "$(tipo_fx copiar)" $TB '{}'                                             'COPIAR ·'            si
regla K5-copy-alias    "$(tipo_fx copy)"   $TB '{}'                                             'no esta en la tabla' no
echo "=========== ESCALA · la letra de un dibujo SVG se cuenta como se PINTA (30-nov-2026) ==="
# The census read getComputedStyle, which gives an SVG <text> its font-size WITHOUT the viewBox scale. A guide drew at
# 17,7 / 18,9 / 24,8 px at 1298 and the census counted 15 / 16 / 21: it saw blind jumps that are never painted, and missed
# three sizes the page does not have. Same page scale in all four (12, 16, 20, 25 px); the drawing declares 12, 16 and 20.
# S1-S3 and S6 are red against the old census (no ESCALA line, 0 jumps); S4-S5 are the scale-1 mirror, the same in both.
regla S1-dib-cerca   "$D/svg-text-off-scale.html" - '{}' 'ESCALA · la letra de un dibujo SVG se pinta a 3 tamano(s)' si
regla S2-dib-saltos  "$D/svg-text-off-scale.html" - '{}' '3 saltos tipograficos'                                    si
regla S3-dib-lejos   "$D/svg-text-far-scale.html" - '{}' 'ESCALA · la letra de un dibujo SVG se pinta a 3 tamano(s)' si
regla S4-dib-esc1    "$D/svg-text-scale1.html"    - '{}' 'ESCALA ·'                                                 no
regla S5-esc1-saltos "$D/svg-text-scale1.html"    - '{}' 'saltos tipograficos'                                      no
regla S6-dib-chica   "$D/svg-text-small.html"     - '{}' 'ESCALA · 3 texto(s) de un dibujo SVG se pintan a menos de 11 px' si

# --- el numero, que es lo que faltaba ---------------------------------------
echo
for c in $CONOCIDOS; do
  #  A frozen REVISAR whose fixture was never measured cannot have "stopped
  #  giving REVISAR" — nobody asked it. Without this it would be reported as a
  #  gate that went quiet, which is a real and serious finding, and inventing one
  #  is how a battery teaches people to ignore it.
  case "$NM_IDS" in *" $c"*) continue ;; esac
  case "$VISTOS" in
    *" $c"*) : ;;
    *) echo "  🔴 $c ya NO da REVISAR. Puede ser bueno -- o puede ser que el gate"
       echo "     haya dejado de mirar. Se comprueba a mano y se saca de CONOCIDOS."
       MAL=$((MAL+1)) ;;
  esac
done
printf "  OK %d · MAL %d · NO MEDIDOS %d   (%d REVISAR congelados:%s)\n" \
       "$OK" "$MAL" "$NM" "$(echo $CONOCIDOS | wc -w)" "$CONOCIDOS"
if [ "$NM" -gt 0 ]; then
  echo
  echo "  🔎 NOT MEASURED:$NM_IDS"
  echo "     Their fixtures are frozen copies of real client pages and are not"
  echo "     published. This battery therefore did NOT cover those cases. Freeze"
  echo "     equivalents from a site you own to close the gap:"
  echo "         perl ../qa-master-tests/freeze-fixture.pl <URL> <name>.html"
fi
[ "$MAL" -eq 0 ] || exit 1
[ "$NM" -eq 0 ] || exit 3
