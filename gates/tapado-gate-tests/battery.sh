#!/usr/bin/env bash
# =============================================================================
#  BANCO DE `tapado-gate.js`  ·  30-dic-2026
# =============================================================================
#
#  Se mide en el servidor, como el de `visible-gate.js` (en Windows Chrome clampa el
#  ancho), y en modo CANDIDATO de `run-gate.js`: las fixturas se sirven del disco.
#
#  QUE CUBRE: cada regla en rojo y en verde, y lo que impide que se ensanche hasta no
#  decir nada o se apague sin que se vea:
#    TA1  el enlace, el envio y el telefono fijo debajo del aviso (FALLA) · el aviso que
#         entra a los 2 s y el que no lleva «cookie» en su nombre (FALLA) · otra barra
#         fija encima (FALLA) · una opcion, un enlace a otra web y una ficha de
#         una lista larga (AVISO) · la llamada que se repite en cada seccion (FALLA) · el aviso que
#         no tapa nada, el boton de debajo del pliegue y el de la cabecera (PASA)
#    TA2  la pagina mas ancha que la pantalla (FALLA; recortada, PASA) · el menu en dos
#         filas a 1024 (FALLA; a 1280 cabe, y en columna es a proposito: PASA) · dos
#         tarjetas encimadas (FALLA) · bien puestas, con una insignia, una caja que monta
#         sobre la seccion siguiente, unas pestanas que se pegan
#         y un comparador de antes y despues (PASA) · el texto que se
#         sale de su boton (FALLA) y el que baja de linea (PASA)
#    TA3  texto blanco sobre verde claro, liso, en degradado, en oklch y a media opacidad
#         (FALLA) · dentro de un menu cerrado (FALLA) · el mismo verde con letra grande
#         (PASA) y con letra normal (FALLA) · un degradado que solo falla en una punta y
#         una imagen (PASA, NO MEDIDO dicho) · el que aparece al bajar, aun a opacidad 0
#         (PASA) · el boton flojo del propio aviso (AVISO)
# =============================================================================
set -u
D="$(cd "$(dirname "$0")" && pwd)"
REF="$(cd "$D/.." && pwd)"
. "$REF/nav-host.sh"
HOST="${GATE_MOVIL_HOST:-$(nav_host "$REF")}"
if [ -z "$HOST" ]; then
  echo "  NO SE PUEDE MEDIR: NAV_HOST sin configurar (ni GATE_MOVIL_HOST, ni el"
  echo "  entorno, ni $(nav_host_conf "$REF")). Esto NO es un aprobado."
  exit 3
fi
REMOTO="/tmp/gate-tapado-fixtures"
SITIO="https://tapado.invalid"
OK=0; MAL=0

ssh "$HOST" "rm -rf $REMOTO && mkdir -p $REMOTO" >/dev/null 2>&1 || {
  echo "  NO SE PUEDE MEDIR: sin acceso a $HOST. Esto NO es un aprobado."; exit 3; }
scp -q "$D/fixtures/"* "$HOST:$REMOTO/" || { echo "  fallo al copiar fixtures"; exit 2; }
# El gate va a una carpeta propia del banco: ~/webtools/gates/ es la copia que usa la puerta.
ssh "$HOST" "mkdir -p ~/webtools/banco-tapado-bat" >/dev/null 2>&1
# GATE_TAPADO=<fichero> mide otra copia del gate (un mutante, para ver en rojo lo que el banco dice
# proteger); SOLO=<regex> corre solo los casos cuyo id casa.
scp -q "${GATE_TAPADO:-$REF/tapado-gate.js}" "$HOST:webtools/banco-tapado-bat/tapado-gate.js" || { echo "  fallo al copiar el gate"; exit 2; }
scp -q "$REF/run-gate.js" "$HOST:webtools/run-gate.js" || { echo "  fallo al copiar el corredor"; exit 2; }

# res <id> <fixtura> <VEREDICTO esperado> [subcadena que DEBE aparecer] [subcadena que NO debe aparecer]
# El tamano es 1280x800 salvo que se pida otro delante:  TAM="390 844" res ...
res() {
  local id="$1" fx="$2" esp="$3" debe="${4:-}" nodebe="${5:-}"
  local j v iw n
  [ -n "${SOLO:-}" ] && ! printf '%s' "$id" | grep -qE "$SOLO" && return 0
  j=$(ssh -n "$HOST" "cd ~/webtools && GATE_CANDIDATO='$REMOTO' GATE_SITIO='$SITIO' node run-gate.js '$SITIO/$fx' ${TAM:-1280 800} banco-tapado-bat/tapado-gate.js" 2>/dev/null)
  n=$(printf '%s' "$j" | head -1 | grep -o '"candidato":[0-9]*' | grep -o '[0-9]*$')
  j=$(printf '%s' "$j" | tail -n +2)
  v=$(printf '%s' "$j"  | grep -o '"VEREDICTO": "[A-Z]*"' | grep -o 'PASA\|FALLA')
  iw=$(printf '%s' "$j" | grep -o '"coincide": [a-z]*' | grep -o 'true\|false')
  local estado="OK" motivo=""
  if [ "${n:-0}" = 0 ]; then estado="MAL"; motivo="no se sirvio del disco (candidato=0): lo medido no es la fixtura"
  elif [ "${iw:-x}" != "true" ]; then estado="MAL"; motivo="coincide=$iw (ancho clampado o pagina no cargada)"
  elif [ "${v:-x}" != "$esp" ]; then estado="MAL"; motivo="esperaba $esp, obtuvo ${v:-SIN-VEREDICTO}"
  elif [ -n "$debe" ] && ! printf '%s' "$j" | grep -qF -- "$debe"; then estado="MAL"; motivo="falta en el informe: «$debe»"
  elif [ -n "$nodebe" ] && printf '%s' "$j" | grep -qF -- "$nodebe"; then estado="MAL"; motivo="sobra en el informe: «$nodebe»"
  fi
  if [ "$estado" = OK ]; then OK=$((OK+1)); else MAL=$((MAL+1)); printf '%s\n' "$j" | grep -A6 '"fallos"\|"avisos"' | head -10 | sed 's/^/        /'; fi
  printf "  %-20s | esp %-5s | obt %-5s | %-3s | iw=%-5s %s\n" "$id" "$esp" "${v:-—}" "$estado" "${iw:-—}" "$motivo"
}

echo "=========== TA1 · el boton tapado en la primera pantalla ==========="
res LIMPIA             limpia.html             PASA  '"enLaPrimeraPantalla": 1' 'TA1 · «'
TAM="390 844" res LIMPIA-390 limpia.html       PASA  '"enLaPrimeraPantalla": 1' 'TA1 · «'
res AVISO-TAPA         aviso-tapa.html         FALLA '(a.btn) esta tapado en la primera pantalla por el aviso de cookies'
TAM="390 844" res AVISO-TAPA-390 aviso-tapa.html FALLA 'por el aviso de cookies'
res AVISO-SIN-NOMBRE   aviso-sin-nombre.html   FALLA 'por el aviso de cookies (div#cc)'
res AVISO-TARDE        aviso-tarde.html        FALLA 'por el aviso de cookies'
res FIJO-TAPADO        fijo-tapado.html        FALLA '«Llamar»'
res ENVIO-TAPADO       envio-tapado.html       FALLA '«Enviar»'
res BARRA-TAPA         barra-tapa.html         FALLA 'por algo fijo (div.barra)'
res OPCION-TAPADA      opcion-tapada.html      PASA  '«26 pulgadas» (button.btn) esta tapado'
res OTRA-WEB-TAPADA    opcion-tapada.html      PASA  '«Ver en otra web» (a.btn) esta tapado'
res BAJO-EL-PLIEGUE    bajo-el-pliegue.html    PASA  '"enLaPrimeraPantalla": 0' 'esta tapado'
res LISTA-DE-FICHAS    lista-de-fichas.html    PASA  "«Ver la bici» (a.btn) esta tapado"
res CTA-REPETIDA       cta-repetida.html       FALLA "«Pedir cita» (a.btn) esta tapado"
res DE-CABECERA        boton-de-cabecera.html  PASA  '' 'esta tapado'
echo
echo "=========== TA2 · lo que no cabe ==========="
res ANCHA              ancha.html              FALLA 'px de ancho en una pantalla de 1280'
res ANCHA-RECORTADA    ancha-recortada.html    PASA  '' 'px de ancho en una pantalla'
TAM="1024 768" res MENU-PARTIDO menu-partido.html FALLA 'se parte en dos filas: «Servicios» arriba y «Contacto» abajo'
res MENU-EN-COLUMNA    menu-en-columna.html    PASA  '' 'dos filas'
res ENCIMADAS          tarjetas-encimadas.html FALLA '(a.tar) se pisan 25 x 140 px'
TAM="1024 768" res ENCIMADAS-1024 tarjetas-encimadas.html FALLA 'se pisan 25 x 140 px'
res TARJETAS-BIEN      tarjetas-bien.html      PASA  '"pisadas": 0'
res INSIGNIA           insignia.html           PASA  '"pisadas": 0'
res MONTA              monta-a-proposito.html  PASA  '"pisadas": 0'
res PESTANAS           pestanas.html           PASA  '"pisadas": 0'
res COMPARADOR         comparador.html         PASA  "ocupan el mismo sitio"
res TEXTO-FUERA        texto-fuera.html        FALLA 'de su caja (a.btn)'
res TEXTO-DENTRO       texto-dentro.html       PASA  '"salidas": 0'
echo
echo "=========== TA3 · el texto del boton se lee ==========="
res FLOJO              contraste-flojo.html    FALLA '#ffffff sobre #25d366, 1.98 (minimo 4.5)'
res BUENO              contraste-bueno.html    PASA  '"contrasteNoMedidos": 0' 'no se lee'
res GRANDE             contraste-mediano.html  PASA  '"contrasteNoMedidos": 0' 'no se lee'
res NORMAL             contraste-normal.html   FALLA '(minimo 4.5)'
res DEGRADADO-FLOJO    degradado-flojo.html    FALLA 'en el mejor punto de su degradado'
res DEGRADADO-PUNTA    degradado-punta.html    PASA  '"contrasteNoMedidos": 1' 'no se lee'
res DEGRADADO-BUENO    degradado-bueno.html    PASA  '"contrasteNoMedidos": 0' 'no se lee'
res SOBRE-IMAGEN       sobre-imagen.html       PASA  '"contrasteNoMedidos": 1' 'no se lee'
res MENU-CERRADO       en-menu-cerrado.html    FALLA 'en algo que ahora no se ve (un menu cerrado)'
res APARICION          aparicion.html          PASA  '"contrasteNoMedidos": 0' 'no se lee'
res APAGADO            apagado.html            FALLA 'no se lee'
res VELO-BUENO         velo-bueno.html         PASA  '"contrasteMedidos": 1'
res OKLCH              oklch.html              FALLA 'no se lee'
res AVISO-FLOJO        aviso-flojo.html        PASA  '«Rechazar» (button.btn)'
echo
ssh "$HOST" "rm -rf $REMOTO ~/webtools/banco-tapado-bat" >/dev/null 2>&1
echo "  $OK OK · $MAL MAL"
[ "$MAL" = 0 ] && exit 0 || exit 1
