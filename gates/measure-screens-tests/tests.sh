#!/bin/sh
# =============================================================================
#  Banco de measure-screens.js — densidad y CTAs
# =============================================================================
#  🔴 SE MIDE EN EL SERVIDOR, SIEMPRE. Chrome headless en Windows clampa
#  --window-size a ~500 px de ancho: una medida «a 390» sale recortada y el
#  numero es basura. `run-gate.js` imprime innerWidth y `coincide`, y aqui
#  una corrida con coincide:false NO cuenta como resultado -- cuenta como MAL.
#
#  ⚠️ Y el HOME remoto se resuelve UNA vez, en una variable. Dentro de comillas
#  simples `$HOME` no se expande: la primera version mandaba `file://$HOME/...`
#  literal y Chrome devolvia ERR_INVALID_URL en las 24 corridas. Salieron 24 MAL,
#  que al menos es ruidoso -- pero si el banco hubiera contado eso como «no se
#  pudo medir» habria sido un cero con cara de aprobado.
#
#  Que fija este banco:
#   1 · los moldes de blueprint/moulds/ PASAN la regla de la unidad.
#       (Eran 19 en references/moldes/. Al pasar las rutas a ingles la carpeta
#       cambio de sitio y este banco siguio buscando en la vieja: el bucle no
#       encontraba nada y media un unico «caso» llamado `[0-9]*`. Nadie lo vio
#       porque el banco salia NO MEDIDO por el host marcador. 21-sep-2026.)
#       Es la contradiccion del 18-ago (07-trampas §47): diez de ellos pasan de
#       una pantalla como SECCION y ninguno como UNIDAD. Si alguien vuelve a
#       medir el contenedor, esto se pone rojo en diez moldes a la vez.
#   2 · los cuatro muros que TIENEN que seguir cayendo.
#   3 · una lista bien hecha, que tiene que pasar.
# =============================================================================
set -u
DIR="$(cd "$(dirname "$0")" && pwd)"
REF="$(dirname "$DIR")"
MOLDES="$REF/../blueprint/moulds"
# 21-sep-2026 · el host sale de ../nav-host.sh, como en la puerta (ver su cabecera).
. "$REF/nav-host.sh"
HOST="$(nav_host "$REF")"
if [ -z "$HOST" ]; then
  echo "BANCO · measure-screens.js (densidad y CTAs)"
  echo
  echo "  NO VERIFICADO · NAV_HOST sin configurar: ni el entorno ni"
  echo "  $(nav_host_conf "$REF") dicen desde donde medir."
  echo; echo "  NO MEDIDO (NAV_HOST sin configurar)"; exit 3
fi
SUB="pruebas-densidad"
OK=0; MAL=0

echo "BANCO · measure-screens.js (densidad y CTAs) · medido en $HOST"
echo

HOME_R="$(ssh -o ConnectTimeout=10 -o BatchMode=yes "$HOST" 'echo $HOME' </dev/null 2>/dev/null)"
if [ -z "$HOME_R" ] || [ ! -f "$REF/run-gate.js" ]; then
  echo "  NO VERIFICADO · no se llega a $HOST, o falta $REF/run-gate.js"
  echo "  Esto NO es un aprobado: sin navegador no se ha medido nada."
  echo
  # exit 3 = NO MEDIDO, la convencion de run-all.sh. NO es 1: un hueco declarado
  # y un defecto medido son cosas distintas, y contarlos igual gasta la senal.
  echo "  NO MEDIDO (sin navegador)"
  exit 3
fi

ssh "$HOST" "mkdir -p $HOME_R/$SUB" </dev/null >/dev/null 2>&1
scp -q "$DIR/fixtures/"*.html "$HOST:$HOME_R/$SUB/" </dev/null
scp -q "$MOLDES/"*.html "$MOLDES/"_*.css "$HOST:$HOME_R/$SUB/" </dev/null
# 🔴 El corredor se empuja igual que el gate: vive en la skill, no en el servidor.
# Verificado el 18-ago borrandolo de ~/webtools: sin esta linea el banco da
# OK 0 · MAL 24, y con ella lo repone y vuelve a 24 de 24.
scp -q "$REF/run-gate.js" "$HOST:$HOME_R/webtools/run-gate.js" </dev/null
scp -q "$REF/measure-screens.js" "$HOST:$HOME_R/webtools/gates/measure-screens.js" </dev/null

# correr <fichero> -> "<coincide>|<VEREDICTO>|<los fallos en una linea>"
correr () {
  ssh "$HOST" "cd $HOME_R/webtools && node run-gate.js file://$HOME_R/$SUB/$1 390 844 gates/measure-screens.js" </dev/null 2>&1 |
  awk '/"coincide"/ { c = (/"coincide":true/) ? "true" : "false" }
       /"VEREDICTO"/ { v = (/PASA/) ? "PASA" : "FALLA" }
       /pantalla|contenedor|CTA|scroll/ { f = f " " $0 }
       END { printf "%s|%s|%s\n", c, v, f }'
}

espera () {                      # espera <fichero> <PASA|FALLA> <trozo del fallo> <titulo>
  fich="$1"; quiero="$2"; motivo="$3"; titulo="$4"
  linea="$(correr "$fich")"
  coin="${linea%%|*}"; resto="${linea#*|}"; ver="${resto%%|*}"; fallos="${resto#*|}"
  if [ "$coin" != "true" ]; then
    printf "  MAL   %-46s innerWidth no coincide: la medida es basura\n" "$titulo"; MAL=$((MAL+1)); return
  fi
  if [ "$ver" != "$quiero" ]; then
    printf "  MAL   %-46s esperaba %s y salio %s\n" "$titulo" "$quiero" "${ver:-sin-veredicto}"; MAL=$((MAL+1)); return
  fi
  if [ -n "$motivo" ]; then
    case "$fallos" in
      *"$motivo"*) : ;;
      *) printf "  MAL   %-46s %s pero no por «%s»\n" "$titulo" "$ver" "$motivo"; MAL=$((MAL+1)); return ;;
    esac
  fi
  printf "  ok    %-46s %s\n" "$titulo" "$ver"
  OK=$((OK+1))
}

echo "== LOS MUROS QUE TIENEN QUE CAER"
espera f1-muro-prosa.html      FALLA "SIN UNA PARADA" "seis parrafos seguidos son un muro"
espera f2-prosa-con-hijos.html FALLA "SIN UNA PARADA" "y con enlace y negrita dentro, tambien"
espera f3-unidad-enorme.html   FALLA "SIN UNA PARADA" "una sola unidad de 1628 px"
espera f4-seccion-gigante.html FALLA "limite del contenedor"         "doce unidades que suman 5 pantallas"
# 3-nov-2026 · bajar a un envoltorio no puede apagar el tope: el mismo <div id="product">
# que f19, con doce unidades en una seccion, sigue cayendo por su hijo.
espera f20-envoltorio-con-seccion-gigante.html FALLA "limite del contenedor" "envoltorio con una seccion gigante dentro"
# 5-nov-2026 · y con un hermano al lado del envoltorio, igual: sigue cayendo por su hijo.
espera f22-envoltorio-con-hermano-y-seccion-gigante.html FALLA "limite del contenedor" "envoltorio con hermano y seccion gigante"
# 20-ago-2026 (07-trampas §66). f8 y f9 llevan EXACTAMENTE el mismo texto
# visible: lo unico que cambia es si la pregunta es <p> o <h3>. Si alguien
# mete <p> en la lista de PARADA, f8 se pone verde y este par lo canta.
espera f8-faq-parrafos.html    FALLA "SIN UNA PARADA" "5 preguntas de FAQ en <p> son un muro"
# 27-sep-2026 (07-trampas §86). `blockquote` pasa a ser PARADA, y estos dos
# guardan lo que NO cambia: f11 lleva el mismo texto que f10 con la cita en un
# <p> con el mismo estilo -sigue siendo muro-, y en f12 la cita ENVUELVE el muro:
# su borde superior es una parada, lo de dentro sigue siendo un tramo.
espera f11-cita-en-parrafo.html           FALLA "SIN UNA PARADA" "la cita en un <p> con estilo sigue siendo muro"
espera f12-cita-que-envuelve-un-muro.html FALLA "SIN UNA PARADA" "una cita que envuelve un muro no lo tapa"
echo
echo "== LO QUE TIENE QUE PASAR"
espera f26-svg-sin-titular.html PASA  ""                              "un <svg> con class y sin titular entre los bloques: SVGAnimatedString no se parte"
espera f5-lista-buena.html     PASA  ""                              "tres unidades, dos CTA"
espera f9-faq-titulares.html   PASA  ""                              "el mismo texto con la pregunta en <h3>"
# 27-sep-2026 · el gemelo de f11: una cita en <blockquote> parte el tramo (1074 ->
# 575 px a 390). Visto en ROJO contra el gate anterior, que no la contaba.
espera f10-cita-en-medio.html  PASA  ""                              "una cita en <blockquote> es una parada"
# 3-nov-2026 · una ficha con la pagina entera en <main><div id="product"> (dos <section> y
# un contenedor dentro). El tope de 3 pantallas es para una seccion, no para la pagina.
# Visto en ROJO contra el gate anterior: «limite del contenedor».
espera f19-envoltorio-de-ficha.html PASA ""                          "un envoltorio de toda la ficha no es una seccion"
# 5-nov-2026 · la misma ficha con su bloque de texto propio FUERA del envoltorio (una ficha
# real cuya hidratacion pisaria lo de dentro). Visto en ROJO contra la regla del 3-nov.
espera f21-envoltorio-con-hermano.html PASA ""                        "el envoltorio no deja de serlo por tener un hermano"

# 19-ago-2026 - EL LIMITE DE ALTURA CUENTA PALABRAS. Antes era un 6 fijo anclado
#   a una portada de 206 palabras, y por eso suspendia a la pagina MAS DENSA del
#   parque solo por traer mas texto del cliente. Estos dos casos son los que
#   sostienen la regla nueva, y el segundo es el que la pone a prueba de verdad:
#   con el umbral viejo salia FALLA.
espera f6-alto-sin-texto.html  FALLA "pantallas de scroll"          "mucho alto y 48 palabras: es aire"
espera f7-largo-pero-denso.html PASA  ""                            "mismo alto, pero lo compra el texto"
# 1-nov-2026 · el presupuesto por palabras tiene techo (12): f7 sigue pasando por debajo
# de el, y f15 -que sin techo tendria derecho a 78 pantallas y PASA con la regla vieja (medido)- cae por el techo.
espera f15-techo-de-pantallas.html FALLA "el techo es 12"           "mucho texto no compra pantallas sin fin"
# 14-nov-2026 · el techo de 12 no va con una pagina legal (la politica de una web propia, a 12,0 a 390, y la ley le pide mas
# texto): f32 es f15 declarada legal y PASA (con la regla de antes, FALLA por el techo). El presupuesto por palabras sigue: f33,
# f6 declarada legal, sigue cayendo por aire.
espera f32-legal-larga.html PASA  ""                              "una pagina legal no tiene techo de 12"
espera f33-legal-aire.html  FALLA "pantallas de scroll"          "pero el aire sigue cayendo en una legal"
echo
echo "== LOS BOTONES QUE NO SE LLAMAN btn (27-oct-2026, trampa de diseno E1)"
#   «btn» no es subcadena de «button»: con CTA de clase `button` (Shopify) el gate contaba
#   cero y acusaba en falso. El espejo: la misma pagina con un solo boton tiene que seguir
#   cayendo, o el arreglo habria apagado la regla en vez de afinarla.
espera f13-botones-de-shopify.html PASA  ""                         "CTA de clase button, cada 2 bloques"
espera f14-sin-cta-de-verdad.html  FALLA "sin un solo CTA"          "la misma pagina con un boton al principio"
# 26-dic-2026 · un <button> con clase de boton que abre el formulario en el sitio es un CTA; un conmutador, no.
espera f46-boton-que-abre-formulario.html PASA  ""                "button.*btn que abre el formulario, cada 2 bloques"
espera f47-conmutador-de-clase-btn.html   FALLA "sin un solo CTA" "los mismos botones con aria-expanded no son CTA"
echo
echo "== UNA PAGINA LEGAL NO LLEVA CTA (1-nov-2026, caja 3)"
#   Unas condiciones generales con `data-tipo="legal"` caian por «solo 0 CTA» y «pantallas
#   sin CTA», a 390 y a 1298, y como el sello ?v= del CSS las cambia en cada subida, paraban
#   todas las de esa web. mobile-gate ya las eximia (SIN_CTA_OBLIGATORIO). El espejo: el MISMO
#   texto sin tipo y con una ruta neutra sigue cayendo, o el arreglo habria apagado la regla.
espera f16-tipo-declarado.html        PASA  ""                      "legal declarada: sin CTA y bien"
espera f17-condiciones-generales.html PASA  ""                      "legal por la ruta, como en mobile-gate"
espera f18-texto-sin-tipo.html        FALLA "CTA en toda la pagina" "el mismo texto sin tipo sigue cayendo"
echo
echo "== LA PAGINA-CONFIGURADOR (6-nov-2026, la excepcion declarada de 08-qa-final)"
#   La pagina a medida de una tienda pinta con JS sus pasos como <button class="choice">: «solo 0 CTA» aqui y en
#   la nota de diseno, con seis botones de eleccion en la primera pantalla. qa-master ya la eximia (EST-06b).
#   f23 sale FALLA con el gate de antes (medido el 6-nov en el servidor). Los espejos: los mismos botones como
#   acordeon (aria-expanded) o como pestanas (role=tab) no son la conversion y siguen cayendo.
espera f23-configurador.html       PASA  ""                      "cinco botones de eleccion y 0 CTA"
espera f24-acordeon-sin-cta.html   FALLA "CTA en toda la pagina" "un acordeon no es un configurador"
espera f25-pestanas-sin-cta.html   FALLA "CTA en toda la pagina" "unas pestanas tampoco"
#   14-dic-2026 � y con respuestas tipo radio: un quiz cuyo primer paso son seis <input type=radio> dentro de un <form>
#   (el input oculto, la respuesta en su <label>) daba �solo 0 CTA�. f36 FALLA con el gate de antes; f37, el mismo test
#   sin <form>, sigue cayendo: un grupo de radios suelto no es la conversion.
espera f36-test-de-radios.html      PASA  ""                      "seis respuestas tipo radio en un form y 0 CTA"
espera f37-radios-sin-form.html     FALLA "CTA en toda la pagina" "las mismas respuestas sin form, no"
#   Y una eleccion sin texto visible pero con nombre (tres <button aria-pressed aria-label> con solo un dibujo dentro): f38 FALLA con el
#   gate de antes; f39, los mismos botones sin aria-label, sigue cayendo.
espera f38-iconos-con-nombre.html   PASA  ""                      "tres botones con nombre en aria-label y 0 CTA"
espera f39-iconos-sin-nombre.html   FALLA "CTA en toda la pagina" "los mismos sin nombre, no"
#   Y con nombre pero sin decir que son una eleccion (las flechas y los puntos de un carrusel, aria-label sin aria-pressed):
#   f40 FALLA con el gate de antes, PASABA mal con el primer arreglo (revisor-web, 14-dic) y FALLA ahora.
espera f40-carrusel-con-nombre.html FALLA "CTA en toda la pagina" "un carrusel con aria-label no es un configurador"
echo
echo "== LO QUE SE VE Y LO QUE SE DESPLAZA (14-nov-2026, casos de una tienda Shopify)"
#   Cada uno, visto en ROJO contra el gate de antes en el servidor (14-nov): f26 PASA, f27 FALLA, f29 FALLA, f30 PASA.
#   f27 · dos botones ocultos por seccion contaban como CTA. f28/f29 · un enlace-boton en un <div> es una parada, y el
#   mismo dentro de un <p> no (una web de cliente, 10-nov). f30/f31 · Horizon: se desplaza .page-wrapper, no la ventana; las fotos
#   lazy miden 0 hasta cargar (run-gate) y el alto de la pagina es el del contenedor (measure-screens).
espera f27-cta-oculto.html             FALLA "CTA en toda la pagina" "un CTA oculto no cuenta"
espera f28-boton-entre-tramos.html     PASA  ""                      "un enlace-boton parte el tramo"
espera f29-boton-en-parrafo.html       FALLA "SIN UNA PARADA"        "dentro de un parrafo, no"
espera f30-fotos-lazy-en-contenedor.html PASA ""                     "Horizon: las fotos lazy cargan"
espera f31-alto-en-contenedor.html     FALLA "pantallas de scroll"   "Horizon: el alto es el del contenedor"
# 7-dic-2026 · un constructor de paginas mete las secciones cuatro envoltorios abajo. f34 FALLA con el gate de antes
#   (bajaba un nivel: el bloque era el contenedor entero); f35 cae antes y despues.
espera f34-secciones-en-envoltorios-anidados.html PASA ""           "secciones bajo cuatro envoltorios"
espera f35-envoltorios-anidados-con-seccion-gigante.html FALLA "limite del contenedor" "y la gigante no se esconde"
# 26-dic-2026 · el tope del contenedor no va con un listado en el que cada unidad lleva su boton (una rejilla de producto
#   de una tienda de cliente). f41 FALLA con el gate de antes y PASA ahora. f42 (la mitad sin boton) y f43 (dos tarjetas con
#   boton al final de un texto largo, en la misma seccion) FALLAN antes y despues; f43 PASARIA sin la condicion del resto
#   (lo que no son unidades, hasta 3 pantallas).
espera f41-rejilla-con-boton.html       PASA  ""                      "24 tarjetas, cada una con su boton"
espera f42-rejilla-boton-a-medias.html  FALLA "limite del contenedor" "la mitad sin boton, no"
espera f43-dos-tarjetas-y-texto.html    FALLA "limite del contenedor" "dos tarjetas tras un texto largo, no"
#   f44 · la tarjeta que es entera un enlace y pinta su boton en un <span> lleva su CTA: FALLA sin esa lectura, PASA con ella.
#   f45 · un <a> a secas, sin boton pintado, no: FALLA con las tres versiones.
espera f44-rejilla-con-tarjeta-enlace.html PASA ""                 "tarjeta-enlace con su boton en un span"
espera f45-rejilla-de-enlaces-sin-boton.html FALLA "limite del contenedor" "tarjetas-enlace sin boton, no"
# 26-dic-2026 (segunda) · el techo de 12 pantallas cuenta ese listado como 3. f46 (64 modelos y una guia corta, 15,3 pantallas)
#   FALLA con el techo de antes y PASA ahora; f47 (la misma rejilla y 10 pantallas de contenido debajo) FALLA con los dos.
espera f46-tienda-larga-por-la-rejilla.html PASA ""              "la rejilla cuenta como 3 pantallas para el techo"
espera f47-rejilla-y-pagina-larga.html   FALLA "pantallas de scroll" "lo que no es rejilla sigue contando entero"
echo
# 🔴 Se CUENTAN antes de medir. Con la carpeta equivocada, el patron no casaba,
#    `sh` dejaba el literal `[0-9]*.html` y el bucle media UN caso inexistente --
#    un «MAL» que parecia un problema de ancho. Cero moldes no es un repertorio
#    que pasa: es un repertorio que no se ha encontrado, y se dice con ese nombre.
N_MOLDES="$(ls "$MOLDES"/[0-9]*.html 2>/dev/null | wc -l | tr -dc '0-9')"
echo "== EL REPERTORIO: los ${N_MOLDES:-0} moldes de blueprint/moulds, por la regla de la UNIDAD (07-trampas §47)"
if [ "${N_MOLDES:-0}" -eq 0 ]; then
  printf "  MAL   %-46s no hay ni un molde en %s\n" "repertorio" "$MOLDES"; MAL=$((MAL+1))
fi
for f in "$MOLDES"/[0-9]*.html; do
  [ -f "$f" ] || continue
  n="$(basename "$f")"
  linea="$(correr "$n")"
  coin="${linea%%|*}"; resto="${linea#*|}"; fallos="${resto#*|}"
  if [ "$coin" != "true" ]; then
    printf "  MAL   %-46s innerWidth no coincide\n" "${n%.html}"; MAL=$((MAL+1)); continue
  fi
  case "$fallos" in
    # Se aceptan las DOS redacciones a proposito: la nueva («UNIDAD») y la
    # vieja («ocupan mas de una pantalla»). Si alguien revierte el gate a medir
    # el contenedor, este banco tiene que ponerse rojo en diez moldes a la vez
    # -- y con solo la redaccion nueva se quedaba ciego y los daba por buenos.
    *"SIN UNA PARADA"*|*"UNIDAD de mas de una pantalla"*|*"ocupan mas de una pantalla"*|*"limite del contenedor"*)
      printf "  MAL   %-46s desborda con su propio ejemplo\n" "${n%.html}"; MAL=$((MAL+1)) ;;
    *)
      printf "  ok    %-46s ninguna unidad pasa de una pantalla\n" "${n%.html}"; OK=$((OK+1)) ;;
  esac
done

echo
printf "  OK %d · MAL %d\n" "$OK" "$MAL"
[ "$MAL" -eq 0 ] || exit 1
