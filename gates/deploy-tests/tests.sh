#!/usr/bin/env bash
# =============================================================================
#  BANCO DE LA PUERTA · el bloque 4-bis (lo que se retiro, ¿sigue servido?)
#                       y, desde el 1-nov-2026, nav_decide (el 1-quater: ¿para
#                       la subida lo que los gates de navegador dicen del candidato?)
# =============================================================================
#  POR QUE EXISTE, y por que no existia antes:
#
#  Los subidores de este sistema extraen un `tar` ENCIMA del docroot: anaden y
#  sobrescriben, y NUNCA borran. Un fichero retirado del repo SIGUE SERVIDO.
#  G11 no lo ve por construccion -comprueba que lo del recibo se sirva, no que
#  no sobre nada-, asi que durante meses una limpieza se podia reportar como
#  hecha estando viva. Medido en un sitio real el 9-sep-2026: 13 ficheros
#  retirados del arbol, G11 en verde, y los 13 devolviendo 200.
#
#  4-bis contesta la otra mitad. Este banco existe para que no se apague sola:
#  lo que decide un rojo es la clasificacion del codigo HTTP, y eso solo se
#  prueba pidiendo de verdad.
#
#  🔑 SE EJECUTAN LOS BYTES REALES DE deploy.sh, extraidos entre dos marcas. No
#     una copia: una copia se queda atras y el banco pasaria midiendo su propio
#     doble, que es la enfermedad que este repositorio lleva documentada. Si las
#     marcas desaparecen, el banco NO pasa en silencio: da MAL y lo dice.
#
#  Servidor propio en 127.0.0.1 con centinela, como el banco de qa-master: sin
#  el, un puerto ocupado por otra sesion mide OTRA cosa y las pruebas pasan por
#  el motivo equivocado. Cero webs de cliente: este repositorio es publico.
#
#  uso:  bash tests.sh
# =============================================================================
set -u
cd "$(dirname "${BASH_SOURCE[0]}")"

ok=0; ko=0
PUERTA="${PUERTA:-../deploy.sh}"   # otra puerta: para medir un arreglo en una copia mientras alguien corre la de verdad

# ── el bloque real, extraido entre sus dos marcas ────────────────────────────
BLOQUE="$(mktemp -t bloque4bis-XXXXXXXX)"
A=$(grep -n 'linea; echo "  4-bis' "$PUERTA" | head -1 | cut -d: -f1)
B=$(grep -n '^# La lista de ESTE despliegue' "$PUERTA" | head -1 | cut -d: -f1)
if [ -z "${A:-}" ] || [ -z "${B:-}" ] || [ "$A" -ge "$B" ]; then
  echo "  MAL   no encuentro el bloque 4-bis en $PUERTA (marcas movidas o borradas)"
  echo "        Esto NO es un banco en verde: es un banco que no ha podido medir."
  exit 1
fi
sed -n "${A},$((B-1))p" "$PUERTA" > "$BLOQUE"

# ── servidor local con centinela ─────────────────────────────────────────────
DIR="$(mktemp -d -t docroot-XXXXXXXX)"
CENT="centinela-$$-$(date +%s)"
printf '%s\n' "$CENT" > "$DIR/_sentinel.txt"
printf 'body{}\n'     > "$DIR/viva.css"
P=$(( 8900 + ($$ % 300) ))
perl "../receipt-tests/test-server.pl" "$DIR" "$P" >/dev/null 2>&1 &
SRV=$!
trap 'kill $SRV 2>/dev/null; rm -rf "$DIR" "$BLOQUE"' EXIT
sleep 1
if [ "$(curl -sS --max-time 5 "http://127.0.0.1:$P/_sentinel.txt" 2>/dev/null)" != "$CENT" ]; then
  echo "  MAL   no arranco mi servidor en el puerto $P · nada de lo de abajo mide nada"
  exit 1
fi

# el bloque usa estas: `linea` es decoracion, REF/REPO solo para la anotacion
linea(){ :; }
SITIO="http://127.0.0.1:$P"
REF="$(cd .. && pwd)"
REPO="$DIR"
export QA_RECIBOS_DIR="$DIR/.recibos"   # el 4-bis anota: que no sea en el historial de verdad de esta maquina

TMP="$(mktemp -t salida-XXXXXXXX)"
espera() { # nombre · lo que TIENE que salir · lo que NO puede salir
  local n="$1" si="$2" no="$3"
  ( . "$BLOQUE" ) > "$TMP" 2>&1
  local bien=1
  [ -n "$si" ] && ! grep -q -- "$si" "$TMP" && bien=0
  [ -n "$no" ] &&   grep -q -- "$no" "$TMP" && bien=0
  if [ "$bien" = 1 ]; then ok=$((ok+1)); printf '  PASA  %s\n' "$n"
  else ko=$((ko+1)); printf '  MAL   %s\n' "$n"; sed 's/^/        /' "$TMP"; fi
}

VACIO="$(mktemp -t vacio-XXXXXXXX)"; : > "$VACIO"
ANT="$(mktemp -t ant-XXXXXXXX)";     echo "viva.css" > "$ANT"
RET="$(mktemp -t ret-XXXXXXXX)"

# 🔴 EL CASO QUE MAS IMPORTA. Sin lista anterior no se puede comparar, y eso NO
#    es «no sobra nada»: es «nadie ha mirado». Un instrumento que calla cuando no
#    puede medir se lee como un aprobado, y ese es el fallo que este sistema
#    persigue en todas partes.
LISTA_ANT="/no/existe/esta/lista"; RETIRADAS="$VACIO"
espera "sin lista anterior dice NO MEDIDO, no 'limpio'" "NO MEDIDO" "ningun fichero se ha retirado"

LISTA_ANT="$ANT"; RETIRADAS="$VACIO"
espera "con lista y nada retirado, lo dice" "ningun fichero se ha retirado" "SIGUEN SERVIDOS"

# POSITIVO: retirado del arbol y el servidor sigue dandolo -> rojo
LISTA_ANT="$ANT"; RETIRADAS="$RET"; echo "viva.css" > "$RET"
espera "un retirado que SIGUE servido sale en rojo" "SIGUEN SERVIDOS" "El destino cuadra"

# NEGATIVO: retirado y ya no esta -> no puede dar rojo, o el aviso no valdria nada
RETIRADAS="$RET"; echo "borrada-de-verdad.css" > "$RET"
espera "un retirado ya borrado NO da falso rojo" "El destino cuadra" "SIGUEN SERVIDOS"

# Y que CUENTE, no que solo avise: 1 de 2, no 2 de 2 ni 1 de 1.
RETIRADAS="$RET"; printf 'viva.css\nborrada-de-verdad.css\n' > "$RET"
espera "cuenta solo los vivos: 1 de 2" "1 de 2 SIGUEN SERVIDOS" ""

# 11-nov-2026 · lo vivo se APUNTA en _deploy/.retirar.txt para `deploy.sh --retirar`: solo
#    lo vivo, una vez aunque se repita, y nunca lo ya borrado. Sin esto, el siguiente
#    despliegue reescribe la lista de lo desplegado y lo que sobra se olvida para siempre.
rm -f "$DIR/_deploy/.retirar.txt"
RETIRADAS="$RET"; printf 'viva.css\nborrada-de-verdad.css\n' > "$RET"
( . "$BLOQUE" ) > /dev/null 2>&1; ( . "$BLOQUE" ) > /dev/null 2>&1
apunta="$(cat "$DIR/_deploy/.retirar.txt" 2>/dev/null)"
if [ "$apunta" = "viva.css" ]; then ok=$((ok+1)); echo "  PASA  apunta lo vivo en .retirar.txt, una vez, y no lo ya borrado"
else ko=$((ko+1)); echo "  MAL   .retirar.txt tenia que ser «viva.css» y es: «$apunta»"; fi
rm -f "$DIR/_deploy/.retirar.txt"

# =============================================================================
#  EL BLOQUE nav_decide (1-quater, 1-nov-2026): los gates de navegador sobre el
#  CANDIDATO, ¿paran la subida? Los mismos bytes de la puerta, entre sus marcas.
#  Sin red y sin servidor: la decision es pura (entra lo medido, sale el si o el no).
# =============================================================================
DEC="$(mktemp -t navdecide-XXXXXXXX)"
A2=$(grep -n '^# >>> nav_decide' "$PUERTA" | head -1 | cut -d: -f1)
B2=$(grep -n '^# <<< nav_decide' "$PUERTA" | head -1 | cut -d: -f1)
if [ -z "${A2:-}" ] || [ -z "${B2:-}" ] || [ "$A2" -ge "$B2" ]; then
  ko=$((ko+1)); echo "  MAL   no encuentro el bloque nav_decide en $PUERTA (marcas movidas o borradas)"
else
  sed -n "${A2},${B2}p" "$PUERTA" > "$DEC"
  # shellcheck disable=SC1090
  . "$DEC"
  decide() { # nombre · rc esperado · lo que TIENE que salir · lo que NO puede salir
    local n="$1" rc_esp="$2" si="$3" no="$4" rc bien=1
    ( nav_decide; r=$?; printf '\nNOTA=%s\n' "$NAVC_NOTA"; exit $r ) > "$TMP" 2>&1; rc=$?
    [ "$rc" = "$rc_esp" ] || bien=0
    [ -n "$si" ] && ! grep -qF -- "$si" "$TMP" && bien=0
    [ -n "$no" ] &&   grep -qF -- "$no" "$TMP" && bien=0
    if [ "$bien" = 1 ]; then ok=$((ok+1)); printf '  PASA  %s\n' "$n"
    else ko=$((ko+1)); printf '  MAL   %s (rc %s, esperaba %s)\n' "$n" "$rc" "$rc_esp"; sed 's/^/        /' "$TMP"; fi
  }
  NAVC_EXIGE=1; NAVC_HUECOS=""

  NAVC_ROJOS="mobile-gate structure-gate"; AUN_ASI=""; SUBIR=1
  decide "FALLA sin --aun-asi: NO sube"                      1 "EN ROJO EN EL NAVEGADOR NO SE SUBE" ""
  SUBIR=0
  decide "FALLA en ensayo: avisa y no para el ensayo"        0 "con --subir, esto para la subida" "NO SE DESPLIEGA"
  SUBIR=1; AUN_ASI="mobile-gate: el cliente quiere el hero asi"
  decide "el motivo nombra uno de dos: NO sube"              1 "no nombra: structure-gate" ""
  AUN_ASI="mobile-gate y structure-gate: decision del cliente, con fecha"
  decide "nombra los dos: sube y deja la nota"               0 "NOTA=NAVEGADOR-ROJO [mobile-gate structure-gate]" "NO SE DESPLIEGA"
  # 🔴 EL CASO QUE ORIGINO ESTO: el hueco se firmo con «lo contestan G11 y el navegador»
  #    y el navegador ya habia dicho FALLA. Aunque nombre el gate, ese motivo no vale.
  NAVC_ROJOS="mobile-gate"; AUN_ASI="mobile-gate firmado; EST-06 lo contestan G11 y el navegador"
  decide "motivo «lo contesta el navegador» con FALLA: NO"   1 "Y EL NAVEGADOR YA HA CONTESTADO" "NOTA=NAVEGADOR-ROJO"
  AUN_ASI="mobile-gate: the browser covers it after upload"
  decide "lo mismo en ingles: tambien NO"                    1 "Y EL NAVEGADOR YA HA CONTESTADO" ""
  # El espejo: nombrar el navegador sin apoyarse en el no es motivo de rechazo.
  AUN_ASI="mobile-gate: decision del cliente; en su oficina no hay navegador movil para probarlo"
  decide "nombrar el navegador sin decir que contesta: sube" 0 "NOTA=NAVEGADOR-ROJO [mobile-gate]" "YA HA CONTESTADO"
  # mobile-menu-gate no contiene «mobile-gate»: nombrar uno no firma el otro.
  NAVC_ROJOS="mobile-gate mobile-menu-gate"; AUN_ASI="mobile-menu-gate: el menu se rehace la semana que viene"
  decide "nombrar mobile-menu-gate no firma mobile-gate"     1 "no nombra: mobile-gate" ""

  # Lo que NO se pudo medir
  NAVC_ROJOS=""; NAVC_HUECOS="todo (sin host-de-prueba)"; AUN_ASI=""; SUBIR=1; NAVC_EXIGE=1
  decide "web con URLS_NAVEGADOR sin medir: NO sube"         1 "NO MEDIDO NO ES UN APROBADO" ""
  AUN_ASI="sin navegador: servidor de medida caido, arreglo urgente del formulario"
  decide "firmado con «navegador»: sube y lo anota"          0 "NOTA=NAVEGADOR-CANDIDATO no medido [todo (sin host-de-prueba)]" "NO SE DESPLIEGA"
  AUN_ASI="lo comprueba el navegador despues de subir"
  decide "«lo comprueba el navegador» sin medir: NO"         1 "NO HA MEDIDO EL CANDIDATO" ""
  AUN_ASI=""; NAVC_EXIGE=0
  decide "web sin URLS_NAVEGADOR sin medir: sube y anota"    0 "NOTA=NAVEGADOR-CANDIDATO no medido" "NO SE DESPLIEGA"
  NAVC_HUECOS=""; NAVC_EXIGE=1
  decide "todo verde y medido: sube sin nota"                0 "NOTA=" "NAVEGADOR"
fi
rm -f "$DEC"

# =============================================================================
#  LAS PAGINAS QUE CAMBIA LA SUBIDA (1-nov-2026): el 1-quater y el 6 miden las
#  declaradas Y las altas y las cambiadas. Dos casos del 31-oct: una guia nueva
#  servida con FALLA porque no estaba en URLS_NAVEGADOR, y una portada que se
#  rompio por una tarjeta mas. Los bytes de la puerta entre sus marcas; el arbol
#  se finge redefiniendo arbol_huellas, que es lo unico que toca receipt.pl.
# =============================================================================
PC="$(mktemp -t pagcamb-XXXXXXXX)"; RP="$(mktemp -d -t repo-XXXXXXXX)"
A3=$(grep -n '^# >>> paginas-cambiadas' "$PUERTA" | head -1 | cut -d: -f1)
B3=$(grep -n '^# <<< paginas-cambiadas' "$PUERTA" | head -1 | cut -d: -f1)
if [ -z "${A3:-}" ] || [ -z "${B3:-}" ] || [ "$A3" -ge "$B3" ]; then
  ko=$((ko+1)); echo "  MAL   no encuentro el bloque paginas-cambiadas en $PUERTA (marcas movidas o borradas)"
else
  sed -n "${A3},${B3}p" "$PUERTA" > "$PC"
  mkdir -p "$RP/_deploy"
  cambia() { # nombre · URLS_NAVEGADOR · tope · lo que TIENE que dar: `urls_navegador` (en una linea)|la medida corta|fuera|la nota
    local n="$1" got   # CMAX: el tope de la medida corta (sin el, el de la puerta)
    ( REPO="$RP"; URLS_NAVEGADOR="$2"; URLS_CAMBIADAS_MAX="$3"; URLS_CAMBIADAS_CORTA_MAX="${CMAX:-}"; . "$PC"
      arbol_huellas() { cat "$RP/hoy"; }
      paginas_cambiadas; printf '%s|%s|%s|%s\n' "$(urls_navegador | tr '\n' ' ' | sed 's/ $//')" "${URLS_CAMBIADAS_CORTA:-}" "$CAMBIADAS_FUERA" "$CAMBIADAS_NOTA" ) > "$TMP" 2>&1
    got="$(cat "$TMP")"
    if [ "$got" = "$4" ]; then ok=$((ok+1)); printf '  PASA  %s\n' "$n"
    else ko=$((ko+1)); printf '  MAL   %s\n        sale:     %s\n        esperaba: %s\n' "$n" "$got" "$4"; fi
  }
  V2="# huellas-v2 (html sin sellos ?v=)"
  printf '%s\n' "$V2" "aaaaaaaa 10 index.html" "bbbbbbbb 10 contact.html" "cccccccc 10 guias/index.html" "dddddddd 10 404.html" \
    "eeeeeeee 10 estilo.css" > "$RP/_deploy/.desplegado-huellas.txt"
  printf '%s\n' "aaaaaaaa 10 index.html" "bbbbbbbb 10 contact.html" "cccccccc 10 guias/index.html" "dddddddd 10 404.html" \
    "eeeeeeee 10 estilo.css" > "$RP/hoy"
  cambia "nada cambia: solo las declaradas"                "/ /contact" 8 "/ /contact||0|"
  # 🔴 EL CASO DE LA GUIA NUEVA: una guia nueva, que no esta en URLS_NAVEGADOR, se mide.
  printf '%s\n' "aaaaaaaa 10 index.html" "bbbbbbbb 10 contact.html" "c2c2c2c2 11 guias/index.html" "dddddddd 10 404.html" \
    "e2e2e2e2 10 estilo.css" "ffffffff 10 guias/reembolso.html" "11111111 10 _og/x.html" "22222222 10 google0a1b2c.html" > "$RP/hoy"
  cambia "un alta y su hub cambiado entran; ni CSS, ni _, ni 404, ni la de Google" "/ /contact" 8 "/ /contact /guias/reembolso /guias/||0|"
  cambia "lo ya declarado no se repite (con o sin barra)"  "/ /contact /guias" 8 "/ /contact /guias /guias/reembolso||0|"
  # 13-dic-2026 · EL REPRODUCTOR EN IFRAME (climentmedia, 7-dic): un .html noindex bajo assets/ no es
  #    una pagina y no se mide como tal. El rojo: sin noindex bajo assets/, y una gracias noindex fuera
  #    de assets/ (con los atributos al reves), se siguen midiendo.
  mkdir -p "$RP/assets/video" "$RP/gracias"
  printf '<!doctype html><html><head><meta name="robots" content="noindex"></head><body><video></video></body></html>\n' > "$RP/assets/video/vsl.html"
  printf '<!doctype html><html><head></head><body><video></video></body></html>\n' > "$RP/assets/video/demo.html"
  printf '<!doctype html><html><head><meta content="noindex" name="robots"></head><body>gracias</body></html>\n' > "$RP/gracias/index.html"
  HOY_ANTES="$(cat "$RP/hoy")"
  printf '%s\n' "aaaaaaaa 10 index.html" "bbbbbbbb 10 contact.html" "cccccccc 10 guias/index.html" "dddddddd 10 404.html" \
    "eeeeeeee 10 estilo.css" "33333333 10 assets/video/vsl.html" "44444444 10 assets/video/demo.html" "55555555 10 gracias/index.html" > "$RP/hoy"
  cambia "reproductor noindex bajo assets/ fuera; sin noindex, o fuera de assets/, dentro" "/" 8 "/ /assets/video/demo /gracias/||0|"
  # y el cierre sigue mirando que se sirva: entra en CAMBIADAS_TODAS
  got="$( ( REPO="$RP"; URLS_NAVEGADOR="/"; . "$PC"; arbol_huellas() { cat "$RP/hoy"; }; paginas_cambiadas; printf '%s' "$CAMBIADAS_TODAS" ) 2>&1 )"
  case " $got " in *" assets/video/vsl.html "*) ok=$((ok+1)); printf '  PASA  %s\n' "el reproductor fuera de la medida sigue en CAMBIADAS_TODAS (el cierre mira que se sirva)" ;;
    *) ko=$((ko+1)); printf '  MAL   %s\n        sale: %s\n' "el reproductor fuera de la medida sigue en CAMBIADAS_TODAS" "$got" ;; esac
  rm -rf "$RP/assets" "$RP/gracias"; printf '%s\n' "$HOY_ANTES" > "$RP/hoy"
  # 🔴 7-nov-2026 · LA MEDIDA CORTA: una subida de 28 paginas midio 8 y subio 20 sin medir,
  #    una con un FALLA nuevo. Pasado el tope, la medida corta; fuera, solo pasados los dos.
  cambia "pasado el tope, la medida corta (altas primero)" "/" 1 "/ /guias/reembolso|/guias/|0|"
  CMAX=0 cambia "sin medida corta, fuera y contada"           "/" 1 "/ /guias/reembolso||1|"
  printf '%s\n' "aaaaaaaa 10 index.html" "b2b2b2b2 10 contact.html" "c2c2c2c2 11 guias/index.html" "dddddddd 10 404.html" \
    "ffffffff 10 guias/reembolso.html" "12121212 10 guias/plazos.html" > "$RP/hoy"
  CMAX=1 cambia "pasados los dos topes, fuera y contada"      "/" 1 "/ /guias/plazos|/guias/reembolso|2|"
  printf '%s\n' "aaaaaaaa 10 index.html" "bbbbbbbb 10 contact.html" "c2c2c2c2 11 guias/index.html" "dddddddd 10 404.html" \
    "e2e2e2e2 10 estilo.css" "ffffffff 10 guias/reembolso.html" "11111111 10 _og/x.html" "22222222 10 google0a1b2c.html" > "$RP/hoy"
  printf '%s\n' "index.html" "contact.html" "guias/index.html" > "$RP/_deploy/.desplegado.txt"
  # Unas huellas de la version vieja (sin cabecera, con el ?v= dentro) no se comparan.
  sed -i 1d "$RP/_deploy/.desplegado-huellas.txt"
  cambia "huellas de otra version: solo las altas"         "/" 8 "/ /guias/reembolso||0|sin huellas (de esta version) de la subida anterior: solo las altas (las cambiadas, desde la proxima subida)"
  rm -f "$RP/_deploy/.desplegado-huellas.txt"
  cambia "sin huellas: solo las altas, y lo dice"          "/" 8 "/ /guias/reembolso||0|sin huellas (de esta version) de la subida anterior: solo las altas (las cambiadas, desde la proxima subida)"
  rm -f "$RP/_deploy/.desplegado.txt"
  cambia "sin ninguna lista: las declaradas, y lo dice"    "/" 8 "/||0|sin lista de la subida anterior: solo URLS_NAVEGADOR"
  # 🔴 EL SELLO ?v= (1-nov): cambiar el CSS reescribe `styles.css?v=` en todas las paginas.
  #    arbol_huellas de verdad (no la fingida), con un receipt.pl de mentira que solo lista.
  HREF="$(mktemp -d -t ref-XXXXXXXX)"
  printf '%s\n' 'print "aaaaaaaa 10 a.html\naaaaaaaa 10 b.html\naaaaaaaa 10 c.html\n"; exit 0;' > "$HREF/receipt.pl"
  printf '<link href="/styles.css?v=161204fb"><p>uno</p>\n' > "$RP/a.html"
  printf '<link href="/styles.css?v=aead9fbc4b"><p>uno</p>\n' > "$RP/b.html"
  printf '<link href="/styles.css?v=161204fb"><p>dos</p>\n' > "$RP/c.html"
  huella() { ( REPO="$RP"; REF="$HREF"; . "$PC"; arbol_huellas | awk -v f="$1" '$3 == f { print $1 }' ); }
  hA="$(huella a.html)"; hB="$(huella b.html)"; hC="$(huella c.html)"
  if [ -n "$hA" ] && [ "$hA" = "$hB" ] && [ "$hA" != "$hC" ]; then ok=$((ok+1)); printf '  PASA  %s\n' "un ?v= nuevo no cambia la huella; un texto nuevo si"
  else ko=$((ko+1)); printf '  MAL   %s (a=%s b=%s c=%s)\n' "un ?v= nuevo no cambia la huella; un texto nuevo si" "$hA" "$hB" "$hC"; fi
  rm -rf "$HREF"
fi
rm -rf "$PC" "$RP"

# =============================================================================
#  EL SELLO JUSTO ANTES DE SUBIR (3-ter, 1-nov-2026). Medido el 31-oct: el repo
#  se toco durante la puerta y subio un arbol que ningun recibo habia sellado.
#  Los bytes de la puerta entre sus marcas; receipt.pl se finge con un REF propio
#  (que receipt.pl detecta el cambio lo prueba su banco, receipt-tests).
# =============================================================================
SEL="$(mktemp -t sello-XXXXXXXX)"; FREF="$(mktemp -d -t ref-XXXXXXXX)"
A4=$(grep -n '^# >>> sello-antes-de-subir' "$PUERTA" | head -1 | cut -d: -f1)
B4=$(grep -n '^# <<< sello-antes-de-subir' "$PUERTA" | head -1 | cut -d: -f1)
if [ -z "${A4:-}" ] || [ -z "${B4:-}" ] || [ "$A4" -ge "$B4" ]; then
  ko=$((ko+1)); echo "  MAL   no encuentro el bloque sello-antes-de-subir en $PUERTA (marcas movidas o borradas)"
else
  sed -n "${A4},${B4}p" "$PUERTA" > "$SEL"
  sella() { # nombre · rc que da el receipt.pl fingido · rc esperado de la puerta · lo que TIENE que salir · lo que NO
    local n="$1" rc bien=1
    printf 'my $v = grep { $_ eq "--verificar" } @ARGV; if ($v && %s) { print "  el arbol ha CAMBIADO desde el QA\\n     CAMBIADO  estilo.css\\n"; exit 1 } exit 0;\n' "$2" > "$FREF/receipt.pl"
    ( REF="$FREF"; REPO="$DIR"; CMD="echo SUBIDOR-EJECUTADO"; . "$SEL"; exit "$RC" ) > "$TMP" 2>&1; rc=$?
    [ "$rc" = "$3" ] || bien=0
    [ -n "$4" ] && ! grep -qF -- "$4" "$TMP" && bien=0
    [ -n "$5" ] &&   grep -qF -- "$5" "$TMP" && bien=0
    if [ "$bien" = 1 ]; then ok=$((ok+1)); printf '  PASA  %s\n' "$n"
    else ko=$((ko+1)); printf '  MAL   %s (rc %s, esperaba %s)\n' "$n" "$rc" "$3"; sed 's/^/        /' "$TMP"; fi
  }
  sella "el arbol cambio despues del recibo: NO se ejecuta el subidor" 1 1 "NO se sube" "SUBIDOR-EJECUTADO"
  sella "y dice que fichero"                                           1 1 "CAMBIADO  estilo.css" ""
  sella "el arbol es el del recibo: sube"                              0 0 "SUBIDOR-EJECUTADO" "NO se sube"
  # 🔴 5-nov-2026 · EL CASO DE ESA NOCHE: a media puerta otro qa-master, sobre otro
  #    commit, reescribio el recibo en FALLA; aqui solo se comparaba el arbol con el
  #    recibo (el nuevo: cuadraba) y subio. Contra la puerta de antes, los dos «NO
  #    sube» de aqui salen en rojo: subia.
  RREC="$(mktemp -d -t recibo-XXXXXXXX)"
  printf 'SELLO: bbbb\nVEREDICTO: FALLA\nFECHA: 2026-11-05T22:17:00\n' > "$RREC/.qa-recibo"
  recibo() { # nombre · SELLO que leyo el paso 1 · condicion perl de «no vale» · rc esperado · TIENE · NO
    local n="$1" rc bien=1
    printf 'if (%s) { print "  VEREDICTO: FALLA - EN ROJO NO SE DESPLIEGA\\n"; exit 1 } exit 0;\n' "$3" > "$FREF/receipt.pl"
    ( REF="$FREF"; REPO="$RREC"; RECIBO_SELLO_1="$2"; CMD="echo SUBIDOR-EJECUTADO"; . "$SEL"; exit "$RC" ) > "$TMP" 2>&1; rc=$?
    [ "$rc" = "$4" ] || bien=0
    [ -n "$5" ] && ! grep -qF -- "$5" "$TMP" && bien=0
    [ -n "$6" ] &&   grep -qF -- "$6" "$TMP" && bien=0
    if [ "$bien" = 1 ]; then ok=$((ok+1)); printf '  PASA  %s\n' "$n"
    else ko=$((ko+1)); printf '  MAL   %s (rc %s, esperaba %s)\n' "$n" "$rc" "$4"; sed 's/^/        /' "$TMP"; fi
  }
  PARA_DESP='grep { $_ eq "--para-desplegar" } @ARGV'
  recibo "el recibo cambio a media puerta: NO sube"          "SELLO: aaaa" 0 1 "EL RECIBO YA NO ES EL QUE DEJO PASAR EL PASO 1" "SUBIDOR-EJECUTADO"
  recibo "y dice el veredicto y la hora del recibo nuevo"    "SELLO: aaaa" 0 1 "VEREDICTO: FALLA · FECHA: 2026-11-05T22:17:00" ""
  recibo "el mismo recibo del paso 1: sube"                  "SELLO: bbbb" 0 0 "SUBIDOR-EJECUTADO" "YA NO ES"
  recibo "vuelto a verificar ENTERO: en FALLA no sube"       "SELLO: bbbb" "$PARA_DESP" 1 "ya no deja subir: NO se sube" "SUBIDOR-EJECUTADO"
  recibo "y ensena el veredicto que lo para"                 "SELLO: bbbb" "$PARA_DESP" 1 "VEREDICTO: FALLA" ""
  # 🔴 6-nov-2026 · D-057: si el paso 1 dejo pasar un FALLA por viejo (d057.pl), el
  #    veredicto ya esta decidido y aqui se vuelve a verificar todo lo demas. Sin la
  #    marca, el mismo recibo en FALLA sigue sin subir.
  SIN_SALVO='(grep { $_ eq "--para-desplegar" } @ARGV) && !(grep { $_ eq "--salvo-veredicto" } @ARGV)'
  RECIBO_SALVO=--salvo-veredicto \
  recibo "D-057 en el paso 1: lo demas vale, sube"           "SELLO: bbbb" "$SIN_SALVO" 0 "SUBIDOR-EJECUTADO" "NO se sube"
  RECIBO_SALVO= \
  recibo "sin D-057, ese mismo recibo en FALLA no sube"      "SELLO: bbbb" "$SIN_SALVO" 1 "ya no deja subir: NO se sube" "SUBIDOR-EJECUTADO"
  rm -rf "$RREC"
fi
rm -rf "$SEL" "$FREF"

# =============================================================================
#  EL CERROJO DE SUBIDA (3-ter-0, 5-nov-2026). Medido el 19-oct: dos sesiones con
#  permiso para la misma subida la hicieron dos veces, con 11 s de diferencia.
#  Los bytes de la puerta entre sus marcas; el directorio central, uno de prueba.
# =============================================================================
CER="$(mktemp -t cerrojo-XXXXXXXX)"; CDIR="$(mktemp -d -t recibos-XXXXXXXX)"
A5=$(grep -n '^# >>> cerrojo-de-subida' "$PUERTA" | head -1 | cut -d: -f1)
B5=$(grep -n '^# <<< cerrojo-de-subida' "$PUERTA" | head -1 | cut -d: -f1)
if [ -z "${A5:-}" ] || [ -z "${B5:-}" ] || [ "$A5" -ge "$B5" ]; then
  ko=$((ko+1)); echo "  MAL   no encuentro el bloque cerrojo-de-subida en $PUERTA (marcas movidas o borradas)"
else
  sed -n "${A5},${B5}p" "$PUERTA" > "$CER"
  T0=100000
  cerrojo() { # nombre · sesion que sube · OTRA_VEZ · cerrojo que ya hay («» = ninguno) · rc esperado · TIENE · NO
    local n="$1" rc bien=1
    rm -rf "$CDIR/subidas"
    ( QA_RECIBOS_DIR="$CDIR"; CLAUDE_CODE_SESSION_ID="$2"; OTRA_VEZ="$3"
      SITIO="https://www.ejemplo.test/"; REPO="/repo/ejemplo"; . "$CER"
      if [ -n "$4" ]; then mkdir -p "$CERROJO_DIR"; printf '%b' "$4" > "$(cerrojo_fichero)"; fi
      cerrojo_decide "$T0"; r=$?; printf '\nNOTA=%s\n' "$CERROJO_NOTA"; exit $r ) > "$TMP" 2>&1; rc=$?
    [ "$rc" = "$5" ] || bien=0
    [ -n "$6" ] && ! grep -qF -- "$6" "$TMP" && bien=0
    [ -n "$7" ] &&   grep -qF -- "$7" "$TMP" && bien=0
    if [ "$bien" = 1 ]; then ok=$((ok+1)); printf '  PASA  %s\n' "$n"
    else ko=$((ko+1)); printf '  MAL   %s (rc %s, esperaba %s)\n' "$n" "$rc" "$5"; sed 's/^/        /' "$TMP"; fi
  }
  HACE5="$((T0-300))\tsesion-otra\t/repo/otro\n"
  cerrojo "sin cerrojo: sube, sin nota"                          sesion-yo "" ""                                      0 "NOTA=" "SE SUBIO"
  # 🔴 EL CASO DEL 19-OCT: otra sesion acaba de subir el mismo sitio.
  cerrojo "otra sesion hace 5 min: NO sube"                      sesion-yo "" "$HACE5"                                1 "SE SUBIO HACE 5 MIN DESDE OTRA SESION" ""
  cerrojo "y dice como repetir a sabiendas"                      sesion-yo "" "$HACE5"                                1 "--otra-vez" ""
  cerrojo "con --otra-vez: sube y deja la nota con el motivo"    sesion-yo "la otra se paro a medias" "$HACE5"        0 "NOTA=SUBIDA REPETIDA a los 5 min de otra sesion: la otra se paro a medias" "SE SUBIO HACE"
  cerrojo "la misma sesion repite: sube"                         sesion-otra "" "$HACE5"                              0 "esta misma sesion" "SE SUBIO HACE"
  cerrojo "otra sesion hace 20 min: sube"                        sesion-yo "" "$((T0-1200))\tsesion-otra\t/repo/otro\n" 0 "NOTA=" "SE SUBIO"
  cerrojo "a los 14 min aun para"                                sesion-yo "" "$((T0-840))\tsesion-otra\t/repo/otro\n"  1 "HACE 14 MIN" ""
  cerrojo "un cerrojo ilegible no para (no es una medida)"       sesion-yo "" "basura\tsin\tfecha\n"                  0 "NOTA=" "SE SUBIO"
  # La escritura y la lectura casan, y el fichero es del SITIO, con o sin barra final.
  rm -rf "$CDIR/subidas"
  ( QA_RECIBOS_DIR="$CDIR"; CLAUDE_CODE_SESSION_ID="sesion-a"; SITIO="https://www.ejemplo.test"; REPO="/repo/a"; . "$CER"; cerrojo_escribe "$T0" )
  ( QA_RECIBOS_DIR="$CDIR"; CLAUDE_CODE_SESSION_ID="sesion-b"; OTRA_VEZ=""; SITIO="https://www.ejemplo.test/"; REPO="/repo/b"; . "$CER"; cerrojo_decide "$((T0+30))" ) > "$TMP" 2>&1; rc=$?
  if [ "$rc" = 1 ]; then ok=$((ok+1)); printf '  PASA  %s\n' "lo que escribe una sesion lo ve la otra (con y sin barra)"
  else ko=$((ko+1)); printf '  MAL   %s (rc %s)\n' "lo que escribe una sesion lo ve la otra (con y sin barra)" "$rc"; sed 's/^/        /' "$TMP"; fi
  ( QA_RECIBOS_DIR="$CDIR"; CLAUDE_CODE_SESSION_ID="sesion-b"; OTRA_VEZ=""; SITIO="https://otra-web.test/"; REPO="/repo/b"; . "$CER"; cerrojo_decide "$((T0+30))" ) > "$TMP" 2>&1; rc=$?
  if [ "$rc" = 0 ]; then ok=$((ok+1)); printf '  PASA  %s\n' "el cerrojo de un sitio no para otro"
  else ko=$((ko+1)); printf '  MAL   %s (rc %s)\n' "el cerrojo de un sitio no para otro" "$rc"; sed 's/^/        /' "$TMP"; fi
fi
# Y la puerta lo escribe ANTES del subidor y DESPUES del sello (un sello que para no ha subido nada).
LE=$(grep -n 'cerrojo_escribe "\${AHORA_SUBE' "$PUERTA" | head -1 | cut -d: -f1)
LS=$(grep -n '^if ! SELLO_SAL=' "$PUERTA" | head -1 | cut -d: -f1)
LC=$(grep -n '^eval "\$CMD"$' "$PUERTA" | head -1 | cut -d: -f1)
if [ -n "${LE:-}" ] && [ -n "${LS:-}" ] && [ -n "${LC:-}" ] && [ "$LS" -lt "$LE" ] && [ "$LE" -lt "$LC" ]; then
  ok=$((ok+1)); printf '  PASA  %s\n' "el cerrojo se escribe entre el sello y el subidor"
else ko=$((ko+1)); printf '  MAL   %s (sello %s · cerrojo %s · subidor %s)\n' "el cerrojo se escribe entre el sello y el subidor" "${LS:-?}" "${LE:-?}" "${LC:-?}"; fi
rm -rf "$CER" "$CDIR"

# =============================================================================
#  UNA PUERTA QUE SE PARA DE VERDAD (0-ter, 5-nov-2026). Medido esa noche: el chat
#  paro la puerta con TaskStop a las 22:12 («parada, produccion sin cambiar») y
#  subio a las 22:25: en Windows TaskStop mata la orden, no a la puerta. Los bytes
#  de la puerta entre sus marcas; procesos de verdad (uno vivo, uno muerto).
# =============================================================================
PEC="$(mktemp -t encurso-XXXXXXXX)"; PDIR="$(mktemp -d -t recibos-XXXXXXXX)"
A7=$(grep -n '^# >>> puerta-en-curso' "$PUERTA" | head -1 | cut -d: -f1)
B7=$(grep -n '^# <<< puerta-en-curso' "$PUERTA" | head -1 | cut -d: -f1)
if [ -z "${A7:-}" ] || [ -z "${B7:-}" ] || [ "$A7" -ge "$B7" ]; then
  ko=$((ko+1)); echo "  MAL   no encuentro el bloque puerta-en-curso en $PUERTA (marcas movidas o borradas)"
else
  sed -n "${A7},${B7}p" "$PUERTA" > "$PEC"
  sleep 120 & VIVO=$!
  ( exit 0 ) & MUERTO=$!; wait "$MUERTO" 2>/dev/null
  AHORA="$(date +%s)"
  SUB="$PDIR/subidas"; ENC="$SUB/www.ejemplo.test.en-curso"; PAR="$SUB/www.ejemplo.test.parar"
  encurso() { local t; t="$(date +%s)"; mkdir -p "$SUB"; printf '%s\t1\tsesion-otra\t%s\t%s\t%s\n' "$1" "$((t-600))" "$2" "$((t-${3:-60}))" > "$ENC"; }
  pc() { # nombre · rc esperado · TIENE · NO · orden (tras cargar el bloque)
    local n="$1" want="$2" tiene="$3" no="$4" rc bien=1; shift 4
    ( QA_RECIBOS_DIR="$PDIR"; SITIO="https://www.ejemplo.test/"; . "$PEC"; eval "$*" ) > "$TMP" 2>&1; rc=$?
    [ "$rc" = "$want" ] || bien=0
    [ -n "$tiene" ] && ! grep -qF -- "$tiene" "$TMP" && bien=0
    [ -n "$no" ]    &&   grep -qF -- "$no" "$TMP" && bien=0
    if [ "$bien" = 1 ]; then ok=$((ok+1)); printf '  PASA  %s\n' "$n"
    else ko=$((ko+1)); printf '  MAL   %s (rc %s, esperaba %s)\n' "$n" "$rc" "$want"; sed 's/^/        /' "$TMP"; fi
  }
  hay() { # nombre · 0|1 (se espera que la condicion se cumpla) · condicion
    if eval "$3"; then r=1; else r=0; fi
    if [ "$r" = "$2" ]; then ok=$((ok+1)); printf '  PASA  %s\n' "$1"; else ko=$((ko+1)); printf '  MAL   %s\n' "$1"; fi
  }
  # --parar: dice la verdad en los cinco estados
  rm -rf "$SUB"
  pc "--parar sin puerta ni subida: 4, y lo dice"            4 "no hay ninguna puerta de https://www.ejemplo.test/ en curso" "YA SUBIO" 'puerta_parar "m"'
  mkdir -p "$SUB"; printf '%s\tsesion-otra\t/repo/x\n' "$(( $(date +%s) - 180 ))" > "$SUB/www.ejemplo.test"
  # 🔴 EL CASO DE ESA NOCHE, visto desde quien para: la puerta ya habia acabado.
  pc "--parar tarde: ninguna en curso, y que la ultima subida fue hace 3 min" 4 "fue hace 3 min" "" 'puerta_parar "m"'
  rm -f "$SUB/www.ejemplo.test"
  encurso "$VIVO" MIDIENDO
  pc "--parar una puerta viva midiendo: 0, NO subira"        0 "NO subira" "YA SUBIO" 'puerta_parar "el revisor dijo VUELVE"'
  hay "y la orden de parar es para ESE proceso, con su motivo" 1 '[ "$(cut -f1,3 "$PAR" 2>/dev/null)" = "$VIVO$(printf "\t")el revisor dijo VUELVE" ]'
  rm -f "$PAR"; encurso "$VIVO" SUBIENDO 20
  pc "--parar mientras sube: 3, produccion YA esta cambiando" 3 "ESTA SUBIENDO desde hace 2" "NO subira" 'puerta_parar "m"'
  rm -f "$PAR"; encurso "$VIVO" "SUBIDO rc=0" 120
  pc "--parar cuando ya subio: 3, y lo dice"                 3 "YA SUBIO hace 2 min" "NO subira" 'puerta_parar "m"'
  rm -f "$PAR"; encurso "$MUERTO" MIDIENDO
  pc "--parar una puerta que ya no existe: 4"                4 "ya no existe" "produccion ha cambiado" 'puerta_parar "m"'
  hay "y borra su fichero" 0 '[ -e "$ENC" ]'
  encurso "$MUERTO" SUBIENDO
  pc "muerta tras empezar a subir: 4, y que produccion cambio" 4 "produccion ha cambiado" "" 'puerta_parar "m"'
  # la puerta, justo antes del subidor
  rm -rf "$SUB"
  pc "con la orden de parar para ESTA puerta: no sube"       1 "PUERTA PARADA con --parar" "" 'mkdir -p "$SUB"; printf "%s\tsesion-x\tel revisor dijo VUELVE\n" "$$" > "$PAR"; puerta_sigue'
  pc "y dice el motivo de quien la paro"                     1 "el revisor dijo VUELVE" "" 'mkdir -p "$SUB"; printf "%s\tsesion-x\tel revisor dijo VUELVE\n" "$$" > "$PAR"; puerta_sigue'
  pc "una orden de parar para OTRA puerta no la para"        0 "" "PARADA" 'mkdir -p "$SUB"; printf "%s\tsesion-x\tm\n" "$VIVO" > "$PAR"; puerta_sigue'
  rm -rf "$SUB"
  # 🔴 EL CASO DE ESA NOCHE, visto desde la puerta: la orden que la lanzo murio (TaskStop).
  pc "huerfana (la orden que la lanzo murio): no sube"       1 "LA ORDEN QUE LANZO ESTA PUERTA YA NO EXISTE" "" "PUERTA_PADRE=$MUERTO; puerta_sigue"
  pc "con la orden que la lanzo viva: sube"                  0 "" "YA NO EXISTE" "PUERTA_PADRE=$VIVO; puerta_sigue"
  pc "padre 1 (no es de esta shell): no se puede mirar, no para" 0 "" "YA NO EXISTE" "PUERTA_PADRE=1; puerta_sigue"
  # de punta a punta: lo que escribe --parar lo ve la puerta
  pc "--parar escribe y la puerta en curso lo ve: no sube"   1 "PUERTA PARADA" "" 'PUERTA_PADRE=1; en_curso_escribe MIDIENDO; puerta_parar "a mano" >/dev/null; puerta_sigue'
  rm -rf "$SUB"
  pc "al salir se borra lo suyo"                             0 "" "" 'en_curso_escribe MIDIENDO; en_curso_fin; [ ! -e "$ENC" ]'
  encurso "$VIVO" MIDIENDO
  pc "y no lo de otra puerta"                                0 "" "" 'en_curso_fin; [ -e "$ENC" ]'
  kill "$VIVO" 2>/dev/null; wait "$VIVO" 2>/dev/null
fi
# Y en la puerta, el orden: SUBIENDO antes de mirar la orden de parar, las dos antes
# del subidor; el recibo del paso 1 apuntado tras el paso 1; --parar antes de medir nada.
L_SUB=$(grep -n '^declare -F en_curso_escribe >/dev/null && en_curso_escribe SUBIENDO$' "$PUERTA" | head -1 | cut -d: -f1)
L_SIG=$(grep -n '^if declare -F puerta_sigue >/dev/null && ! puerta_sigue; then$' "$PUERTA" | head -1 | cut -d: -f1)
L_EVA=$(grep -n '^eval "\$CMD"$' "$PUERTA" | head -1 | cut -d: -f1)
L_GAT=$(grep -n '^GATE=\$?$' "$PUERTA" | head -1 | cut -d: -f1)
L_PIN=$(grep -n '^RECIBO_SELLO_1=' "$PUERTA" | head -1 | cut -d: -f1)
L_REV=$(grep -n '^RECIBO_SELLO_AHORA=' "$PUERTA" | head -1 | cut -d: -f1)
L_PAR=$(grep -n '^  puerta_parar "\$PARAR"; exit \$?$' "$PUERTA" | head -1 | cut -d: -f1)
L_PA1=$(grep -n '^linea; echo "  1 · el recibo"; linea$' "$PUERTA" | head -1 | cut -d: -f1)
hay "en la puerta: SUBIENDO, despues la orden de parar, despues el subidor" 1 '[ -n "$L_SUB" ] && [ -n "$L_SIG" ] && [ -n "$L_EVA" ] && [ "$L_SUB" -lt "$L_SIG" ] && [ "$L_SIG" -lt "$L_EVA" ]'
hay "el recibo del paso 1 se apunta tras el paso 1 y se compara antes de subir" 1 '[ -n "$L_GAT" ] && [ -n "$L_PIN" ] && [ -n "$L_REV" ] && [ "$L_GAT" -lt "$L_PIN" ] && [ "$L_PIN" -lt "$L_REV" ] && [ "$L_REV" -lt "$L_EVA" ]'
hay "--parar se atiende antes de medir nada" 1 '[ -n "$L_PAR" ] && [ -n "$L_PA1" ] && [ "$L_PAR" -lt "$L_PA1" ]'
hay "la trampa de salida de 3-bis no pisa la de la puerta en curso" 1 'grep -q "^trap .*en_curso_fin.* EXIT$" "$PUERTA"'
# D-057 (6-nov): d057.pl solo decide sobre un recibo de CANDIDATO que vale en todo lo
# demas (--salvo-veredicto), y lo hace despues del paso 1 y antes de su «NO SE DESPLIEGA».
L_SAL=$(grep -n -- '--para-desplegar --salvo-veredicto --horas "\$HORAS" >/dev/null 2>&1; then$' "$PUERTA" | head -1 | cut -d: -f1)
L_D57=$(grep -n '^  if d057_corre; then$' "$PUERTA" | head -1 | cut -d: -f1)
L_STO=$(grep -n '^if \[ "\$GATE" != 0 \]; then$' "$PUERTA" | head -1 | cut -d: -f1)
hay "D-057: tras el paso 1, con el recibo valido salvo el veredicto, antes de parar" 1 '[ -n "$L_GAT" ] && [ -n "$L_SAL" ] && [ -n "$L_D57" ] && [ -n "$L_STO" ] && [ "$L_GAT" -lt "$L_SAL" ] && [ "$L_SAL" -lt "$L_D57" ] && [ "$L_D57" -lt "$L_STO" ]'
hay "D-057: solo sobre un recibo de CANDIDATO" 1 'grep -q "^if \[ \"\$GATE\" != 0 \] && \[ \"\$MEDIDO\" = CANDIDATO \]" "$PUERTA"'
# y le pasa el DOM de produccion del deploy.conf, que se lee en sus dos nombres y
# relativo al repo (sin el, lo del DOM sale NO MEDIDO en d057.pl)
hay "D-057: el DOM de produccion llega a d057.pl" 1 'grep -q -- "--dom-produccion \"\$D057_DOM_PRODUCCION\"" "$PUERTA" && grep -q "^D057_DOM_PRODUCCION=\"\${D057_DOM_PRODUCCION:-\${D057_PRODUCTION_DOM:-}}\"$" "$PUERTA" && grep -q "D057_DOM_PRODUCCION=\"\$REPO/\$D057_DOM_PRODUCCION\"" "$PUERTA"'
rm -rf "$PEC" "$PDIR"

# =============================================================================
#  LAS PAGINAS DE ESTA SUBIDA, ¿SE SIRVEN? (4-0, 5-nov-2026). Medido ese dia: una
#  subida cerro «G11 lo ha verificado» con sus dos paginas NUEVAS en 404. G11 da
#  la lista entera (G11_NO_HALLADOS, su banco: recibo-404); aqui se cruza con
#  CAMBIADAS_TODAS. Los bytes de la puerta entre sus marcas.
# =============================================================================
ALT="$(mktemp -t altas-XXXXXXXX)"; ADIR="$(mktemp -d -t altas-XXXXXXXX)"
A6=$(grep -n '^# >>> altas-servidas' "$PUERTA" | head -1 | cut -d: -f1)
B6=$(grep -n '^# <<< altas-servidas' "$PUERTA" | head -1 | cut -d: -f1)
if [ -z "${A6:-}" ] || [ -z "${B6:-}" ] || [ "$A6" -ge "$B6" ]; then
  ko=$((ko+1)); echo "  MAL   no encuentro el bloque altas-servidas en $PUERTA (marcas movidas o borradas)"
else
  sed -n "${A6},${B6}p" "$PUERTA" > "$ALT"
  altas() { # nombre · CAMBIADAS_TODAS · lo que da G11 («-» = no dio fichero) · rc|FALLA|NO MEDIDO esperados
    local n="$1" got
    ( . "$ALT"; CAMBIADAS_TODAS="$2"; f="$ADIR/nohay.tsv"; rm -f "$f"
      [ "$3" = "-" ] || printf '%b' "$3" > "$f"
      altas_juzga "$f"; r=$?; printf '%s|%s|%s\n' "$r" "$ALTAS_FALLA" "$ALTAS_NM" ) > "$TMP" 2>&1
    got="$(cat "$TMP")"
    if [ "$got" = "$4" ]; then ok=$((ok+1)); printf '  PASA  %s\n' "$n"
    else ko=$((ko+1)); printf '  MAL   %s\n        sale:     %s\n        esperaba: %s\n' "$n" "$got" "$4"; fi
  }
  # 🔴 EL CASO DEL 5-NOV: dos altas en 404.
  altas "dos altas en 404: FALLA, y las nombra"          "guias/a.html guias/b.html" "guias/a.html\t404\nguias/b.html\t404\n" "1|guias/a.html (404), guias/b.html (404)|"
  altas "un 410 en una cambiada: FALLA"                  "index.html"                "index.html\t410\n"                     "1|index.html (410)|"
  altas "un 200 con otros bytes no es servido: FALLA"    "guias/a.html"              "guias/a.html\t200\n"                   "1|guias/a.html (200)|"
  altas "negado (403) no es ausente: NO MEDIDO"          "guias/a.html"              "guias/a.html\t403\n"                   "0||guias/a.html (403)"
  altas "sin respuesta (0) y 503: NO MEDIDO"             "a.html b.html"             "a.html\t0\nb.html\t503\n"              "0||a.html (0), b.html (503)"
  altas "pasado el tope de G11: NO MEDIDO"               "guias/a.html"              "guias/a.html\t-\n"                     "0||guias/a.html (pasado el tope de G11)"
  altas "uno falta y otro negado: FALLA y NO MEDIDO"     "a.html b.html"             "a.html\t404\nb.html\t403\n"            "1|a.html (404)|b.html (403)"
  # NEGATIVOS: sin estos, el aviso no valdria nada
  altas "un 404 en un fichero que NO cambio: no es de esta subida" "guias/a.html"    "viejo.html\t404\n"                     "0||"
  altas "la ruta entera, no un trozo"                    "a.html"                    "guias/a.html\t404\n"                   "0||"
  altas "lista vacia: todo servido"                      "guias/a.html"              ""                                      "0||"
  altas "sin paginas de esta subida: nada que mirar"     ""                          "-"                                     "0||"
  # 🔴 Sin lista de G11 no es «no falta nada»: es «nadie lo ha dicho».
  altas "G11 sin lista: NO MEDIDO, no verde"             "guias/a.html"              "-"                                     "0||G11 no dio su lista de no hallados"
fi
rm -rf "$ALT" "$ADIR"

# =============================================================================
#  EL CIERRE (5-nov-2026): una linea al final, que dice lo que se midio. Antes:
#  «El despliegue esta hecho y G11 lo ha verificado» con el navegador en NO
#  MEDIDO sobre las paginas nuevas. Los bytes de la puerta entre sus marcas.
# =============================================================================
CIE="$(mktemp -t cierre-XXXXXXXX)"
A7=$(grep -n '^# >>> cierre-de-la-subida' "$PUERTA" | head -1 | cut -d: -f1)
B7=$(grep -n '^# <<< cierre-de-la-subida' "$PUERTA" | head -1 | cut -d: -f1)
if [ -z "${A7:-}" ] || [ -z "${B7:-}" ] || [ "$A7" -ge "$B7" ]; then
  ko=$((ko+1)); echo "  MAL   no encuentro el bloque cierre-de-la-subida en $PUERTA (marcas movidas o borradas)"
else
  sed -n "${A7},${B7}p" "$PUERTA" > "$CIE"
  cierra() { # nombre · variables del paso (eval) · el CIERRE TIENE que empezar asi · y decir · y NO decir
    local n="$1" got bien=1
    ( unset ENL_RC ENL_NM NAV_FALLOS NAV_CORRIO NAV_BASURA NAV_NM_CAMB URLS_FORM ALTAS_NM REDIR SIN_NAVEGADOR CAMBIADAS_FUERA
      . "$CIE"; eval "$2"; cierre_dice; printf '%s\n' "$CIERRE" ) > "$TMP" 2>&1
    got="$(cat "$TMP")"
    case "$got" in "$3"*) ;; *) bien=0 ;; esac
    [ -n "$4" ] && ! grep -qF -- "$4" "$TMP" && bien=0
    [ -n "$5" ] &&   grep -qF -- "$5" "$TMP" && bien=0
    grep -qi 'verificado' "$TMP" && bien=0      # la palabra no sale nunca del cierre
    if [ "$bien" = 1 ]; then ok=$((ok+1)); printf '  PASA  %s\n' "$n"
    else ko=$((ko+1)); printf '  MAL   %s\n        sale:     %s\n        esperaba: %s… (%s)\n' "$n" "$got" "$3" "$4"; fi
  }
  VERDE="ENL_RC=0; NAV_CORRIO=1; NAV_FALLOS=0; NAV_BASURA=0; URLS_FORM=/contacto"
  cierra "todo medido y en verde: PASA"                          "$VERDE"                                   "PASA" "medido en lo servido" "formularios"
  cierra "sin formularios declarados: PASA, y lo dice"           "$VERDE; URLS_FORM="                       "PASA" "el repo no declara ninguno" ""
  # 🔴 EL CASO DEL 5-NOV: el navegador no midio las paginas nuevas.
  cierra "paginas de esta subida sin medir: NO MEDIDO, y las nombra" "$VERDE; NAV_BASURA=2; NAV_NM_CAMB='/guias/a /guias/b'" "NO MEDIDO" "paginas de esta subida: /guias/a /guias/b" "PASA"
  cierra "otra medida sin respuesta: NO MEDIDO"                  "$VERDE; NAV_BASURA=1"                     "NO MEDIDO" "1 medida(s) de navegador sin respuesta" "PASA"
  cierra "el navegador no corrio (sin host): NO MEDIDO"          "ENL_RC=0; URLS_FORM=/c"                   "NO MEDIDO" "(no corrio)" "PASA"
  cierra "SIN_NAVEGADOR=1: NO MEDIDO (un hueco declarado sigue siendo un hueco)" "ENL_RC=0; SIN_NAVEGADOR=1" "NO MEDIDO" "SIN_NAVEGADOR=1" "PASA"
  cierra "el enlazado no pudo rastrear: NO MEDIDO"               "$VERDE; unset ENL_RC; ENL_NM='enlazado (el rastreo fallo)'" "NO MEDIDO" "el rastreo fallo" ""
  cierra "G11 negado en una pagina nueva: NO MEDIDO"             "$VERDE; ALTAS_NM='guias/a.html (403)'"   "NO MEDIDO" "G11 no pudo mirar: guias/a.html (403)" ""
  cierra "cambiadas fuera del tope: NO MEDIDO"                   "$VERDE; CAMBIADAS_FUERA=3"                "NO MEDIDO" "3 pagina(s) cambiada(s) fuera del tope" ""
  cierra "el navegador en rojo: FALLA"                           "$VERDE; NAV_FALLOS=2"                     "FALLA" "2 medida(s) de navegador" ""
  cierra "el enlazado en rojo: FALLA"                            "$VERDE; ENL_RC=1"                         "FALLA" "el enlazado de lo servido" ""
  cierra "FALLA y sin medir: manda FALLA y dice lo otro"         "$VERDE; NAV_FALLOS=1; ALTAS_NM='a.html (0)'" "FALLA" "y sin medir: G11 no pudo mirar" ""
  cierra "arbol de redirecciones: PASA sin navegador ni enlazado" "REDIR=1"                                 "PASA" "redirecciones" "NO MEDIDO"
fi
rm -f "$CIE"
# =============================================================================
#  EL MENU QUE «NO ABRE» CON EL HOST CARGADO (6-nov-2026). El 5-nov la puerta paro una
#  subida por N3 de mobile-menu-gate con el servidor a carga 20 en 4 nucleos; la misma
#  medida con carga 1,9 dio 5 de 5 PASA. nav_mide repite UNA vez la medida con N3 y anota
#  la carga; nav_lee ensena la nota. Los bytes de la puerta, de nav_mide a nav_corre, con
#  un ssh de mentira que contesta en orden (y la carga, 19.8 en 4 nucleos).
# =============================================================================
NMD="$(mktemp -t navmide-XXXXXXXX)"; NDIR="$(mktemp -d -t navmide-XXXXXXXX)"
A8=$(grep -n '^nav_mide() {' "$PUERTA" | head -1 | cut -d: -f1)
B8=$(grep -n '^nav_corre() {' "$PUERTA" | head -1 | cut -d: -f1)
if [ -z "${A8:-}" ] || [ -z "${B8:-}" ] || [ "$A8" -ge "$B8" ]; then
  ko=$((ko+1)); echo "  MAL   no encuentro nav_mide y nav_corre en $PUERTA (renombradas o movidas)"
else
  sed -n "${A8},$((B8-1))p" "$PUERTA" > "$NMD"
  N3='{"VEREDICTO":"FALLA","fallos":["N3 · el boton de menu NO ABRE: tras pulsarlo y esperar 1500 ms no aparece ningun enlace nuevo"]}'
  N5='{"VEREDICTO":"FALLA","fallos":["N5 · con el menu cerrado, 4 enlace(s) que no se ven siguen en el orden de Tab"]}'
  BIEN='{"VEREDICTO":"PASA","fallos":[]}'
  menu() { # nombre · gate · respuestas del gate, en orden (separadas por |) · veredicto · medidas pedidas · la nota dice («» = ninguna)
    local n="$1" got veces
    rm -f "$NDIR"/*
    printf '%s\n' "$3" | tr '|' '\n' > "$NDIR/cola"
    ( NAV_HOST=h; NAV_ENV=""; . "$NMD"
      sleep() { :; }
      ssh() { local c="${!#}"
        case "$c" in *loadavg*) printf '19.8\n4\n'; return 0 ;; esac
        k=$(( $(cat "$NDIR/n" 2>/dev/null || echo 0) + 1 )); echo "$k" > "$NDIR/n"
        echo '{"coincide":true,"anchoPedido":390}'; sed -n "${k}p" "$NDIR/cola"; }
      nav_mide "$NDIR/out" "https://www.ejemplo.test/" "$2" 390 844
      nav_lee "$NDIR/out" "$2" / 390; echo "R=$NAV_R" ) > "$TMP" 2>&1
    veces="$(cat "$NDIR/n" 2>/dev/null || echo 0)"
    got="$(grep -o '^R=.*' "$TMP")|$veces|$(grep -o 'nota: .*' "$TMP" | head -1)"
    if [ "$got" = "R=$4|$5|$6" ]; then ok=$((ok+1)); printf '  PASA  %s\n' "$n"
    else ko=$((ko+1)); printf '  MAL   %s\n        sale:     %s\n        esperaba: %s\n' "$n" "$got" "R=$4|$5|$6"; sed 's/^/          /' "$TMP" | head -8; fi
  }
  # 🔴 EL CASO DEL 5-NOV, visto en ROJO contra la puerta de antes (FALLA, 1 medida).
  menu "N3 y luego abre: PASA, con la carga anotada"   mobile-menu-gate.js "$N3|$BIEN" PASA  2 "nota: la primera medida dio N3 con carga 19.8/4 (1 min/nucleos); repetida, abre"
  menu "N3 dos veces: FALLA, con la carga de las dos"  mobile-menu-gate.js "$N3|$N3"   FALLA 2 "nota: N3 dos veces; carga del host (1 min/nucleos): 19.8/4, luego 19.8/4"
  # NEGATIVOS: repetir no puede tapar otro fallo del menu, ni el N3 de otro gate.
  menu "N5 no se repite: FALLA a la primera"           mobile-menu-gate.js "$N5|$BIEN"  FALLA 1 ""
  menu "un PASA no se repite"                          mobile-menu-gate.js "$BIEN|$N3"  PASA  1 ""
  menu "el mismo texto en otro gate no se repite"      mobile-gate.js      "$N3|$BIEN"  FALLA 1 ""
  # 6-nov-2026 · EL CONTRASTE DEL CROMO. structure-gate lo deja en avisosCromo, fuera de su
  #    veredicto, mientras CROMO_GATE=avisa: si nav_lee no lo ensena, no lo ve nadie. Los dos
  #    primeros, en ROJO contra la puerta de antes (no salia ninguna linea «aviso:»).
  cromo() { # nombre · gate · salida del gate · veredicto · la linea «aviso:» («» = ninguna)
    local got
    rm -f "$NDIR"/*; printf '%s\n' "$3" > "$NDIR/sale"
    ( NAV_HOST=h; NAV_ENV=""; . "$NMD"; sleep() { :; }
      ssh() { echo '{"coincide":true,"anchoPedido":1440}'; cat "$NDIR/sale"; }
      nav_mide "$NDIR/out" "https://www.ejemplo.test/" "$2" 1440 900
      nav_lee "$NDIR/out" "$2" / 1440; echo "R=$NAV_R" ) > "$TMP" 2>&1
    got="$(grep -o '^R=.*' "$TMP")|$(grep -o 'aviso: .*' "$TMP" | head -1)"
    if [ "$got" = "R=$4|$5" ]; then ok=$((ok+1)); printf '  PASA  %s\n' "$1"
    else ko=$((ko+1)); printf '  MAL   %s\n        sale:     %s\n        esperaba: %s\n' "$1" "$got" "R=$4|$5"; sed 's/^/          /' "$TMP" | head -8; fi
  }
  C1='{"VEREDICTO":"PASA","fallos":[],"avisosCromo":["CONTRASTE-CROMO · 1 elemento(s) (peor: 3.57:1) · solo avisa hasta cromo:\"para\" (20-nov-2026)"]}'
  C2=$'{\n "VEREDICTO": "PASA",\n "fallos": [],\n "avisosCromo": [\n  "CONTRASTE-CROMO · 2 elemento(s) (peor: 4.1:1) · solo avisa hasta cromo:\\"para\\" (20-nov-2026)"\n ],\n "avisosMovil": []\n}'
  C0='{"VEREDICTO":"PASA","fallos":[],"avisosCromo":[]}'
  cromo "cromo que avisa: PASA y la linea «aviso:»"     structure-gate.js "$C1" PASA 'aviso: CONTRASTE-CROMO · 1 elemento(s) (peor: 3.57:1) · solo avisa hasta cromo:"para" (20-nov-2026)'
  cromo "el JSON en varias lineas, como lo da run-gate"  structure-gate.js "$C2" PASA 'aviso: CONTRASTE-CROMO · 2 elemento(s) (peor: 4.1:1) · solo avisa hasta cromo:"para" (20-nov-2026)'
  # NEGATIVOS: sin aviso no hay linea, y otro gate no la da.
  cromo "avisosCromo vacio: ninguna linea"               structure-gate.js "$C0" PASA ""
  cromo "el mismo texto en otro gate: ninguna linea"     mobile-gate.js    "$C1" PASA ""
fi
rm -rf "$NMD" "$NDIR"
# 7-nov-2026 · EL DISCO DEL SERVIDOR DE MEDIR. Llego al 100 %: el 1-quater copiaba el candidato
#    sin mirar df y lo borraba solo si acababa. Se ejecutan los bytes de navc_disco. En ROJO contra
#    la puerta de antes (no hay navc_disco: «no encuentro»).
NVD="$(mktemp -t navdisco-XXXXXXXX)"
A9=$(grep -n '^# >>> navc_disco' "$PUERTA" | head -1 | cut -d: -f1)
B9=$(grep -n '^# <<< navc_disco' "$PUERTA" | head -1 | cut -d: -f1)
if [ -z "${A9:-}" ] || [ -z "${B9:-}" ] || [ "$A9" -ge "$B9" ]; then
  ko=$((ko+1)); echo "  MAL   no encuentro el bloque navc_disco en $PUERTA (renombrado o movido)"
else
  sed -n "${A9},${B9}p" "$PUERTA" > "$NVD"
  sitio() { # nombre · MB libres · MB del candidato · entorno · codigo esperado · la frase dice («» = vacia)
    local got frase bien=0
    got="$( eval "$4"; NAV_HOST=h; . "$NVD"; navc_hay_sitio "$2" "$3"; c=$?; printf '%s|%s' "$c" "$NAVC_DISCO" )"
    frase="${got#*|}"
    if [ "${got%%|*}" = "$5" ]; then
      if [ -z "$6" ]; then [ -z "$frase" ] && bien=1; else printf '%s' "$frase" | grep -qF -- "$6" && bien=1; fi
    fi
    if [ "$bien" = 1 ]; then ok=$((ok+1)); printf '  PASA  %s\n' "$1"
    else ko=$((ko+1)); printf '  MAL   %s\n        sale:     %s\n        esperaba: %s|%s\n' "$1" "$got" "$5" "$6"; fi
  }
  sitio "el 7-nov: 3500 libres, 300 de candidato: se mide y avisa"  3500 300 ""                          0 "⚠ disco de h: 3500 MB libres"
  sitio "quedarian menos de 2 GB: no se copia"                      2500 300 ""                          1 "quedarian 1900, menos de CANDIDATO_LIBRE_MIN_MB=2048"
  sitio "con sitio de sobra: ni aviso"                              9000 300 ""                          0 ""
  sitio "df no contesta: NO MEDIDO dicho, y se copia"               ""   300 ""                          0 "NO MEDIDO (df no ha contestado)"
  sitio "el tope se cambia por el deploy.conf o el entorno"         2500 300 "CANDIDATO_LIBRE_MIN_MB=1000" 0 "⚠"
  # navc_limpia: borra en el servidor SOLO una ruta /tmp/wqs-candidato-*, y dos veces no hace nada.
  limpia() { # nombre · NAVC_R · ordenes ssh esperadas
    local got
    got="$( NAV_HOST=h; . "$NVD"; n=0; ssh() { n=$((n+1)); }; NAVC_DIR=""; NAVC_R="$2"; navc_limpia; navc_limpia; echo "$n" )"
    if [ "$got" = "$3" ]; then ok=$((ok+1)); printf '  PASA  %s\n' "$1"
    else ko=$((ko+1)); printf '  MAL   %s\n        sale:     %s ordenes ssh\n        esperaba: %s\n' "$1" "$got" "$3"; fi
  }
  limpia "la copia del candidato: una orden, aunque se llame dos veces"  "/tmp/wqs-candidato-web-12-34" 1
  limpia "una ruta que no es nuestra no se borra"                         "/tmp/otra-cosa"               0
  limpia "ni una que sale de /tmp con .."                                 "/tmp/wqs-candidato-x/../.."   0
  limpia "ni la vacia"                                                    ""                             0
fi
rm -f "$NVD"
# Y CROMO_GATE=para llega al gate: cromo_cfg anade "cromo":"para" a NAV_CFG, sin romper lo que
# ya llevaba (reservas, tienda). En ROJO contra la puerta de antes (no hay cromo_cfg).
CCF="$(mktemp -t cromocfg-XXXXXXXX)"
sed -n '/^cromo_cfg() {/,/^}/p' "$PUERTA" > "$CCF"
cfg() { # nombre · CROMO_GATE · NAV_CFG de antes · NAV_CFG esperado
  local got
  if [ ! -s "$CCF" ]; then ko=$((ko+1)); printf '  MAL   %s\n        no encuentro cromo_cfg en %s\n' "$1" "$PUERTA"; return; fi
  got="$( CROMO_GATE="$2"; NAV_CFG="$3"; . "$CCF"; cromo_cfg; printf '%s' "$NAV_CFG" )"
  if [ "$got" = "$4" ]; then ok=$((ok+1)); printf '  PASA  %s\n' "$1"
  else ko=$((ko+1)); printf '  MAL   %s\n        sale:     %s\n        esperaba: %s\n' "$1" "$got" "$4"; fi
}
cfg "CROMO_GATE=para sin otra configuracion"  para  ''                                          '{"cromo":"para"}'
cfg "CROMO_GATE=para con reservas y tienda"   para  '{"hostsReserva":"a.test","ecommerce":true}' '{"hostsReserva":"a.test","ecommerce":true,"cromo":"para"}'
cfg "CROMO_GATE=avisa no toca nada"           avisa '{"ecommerce":true}'                         '{"ecommerce":true}'
cfg "sin CROMO_GATE, avisa"                   ''    ''                                          ''
rm -f "$CCF"

# =============================================================================
#  D-057 EN EL 1-QUATER (6-nov-2026). Una pieza de 5 lineas en el <head> de 89 paginas
#  paso el paso 1-D057 y la paro el 1-quater: 5 FALLA en 4 paginas, iguales en produccion
#  y con su fila al 16/17-dic. Al navegador solo le quedaba el --aun-asi, que es de
#  Manuel. Primero d057.pl --navegador (las salidas de run-gate.js, de mentira, y una
#  web inventada con su BASE.md); luego los bytes de nav_d057_aplica entre sus marcas.
#  Todos, en ROJO contra la puerta y el d057.pl de antes (no conocian --navegador).
# =============================================================================
N57="$(mktemp -d -t d057nav-XXXXXXXX)"
CAB='| Capa | Que | Fuente | Estado | Fecha | Fila del plan |\n|---|---|---|---|---|---|\n'
F_OK='| 2 · Puerta | `structure-gate`, `/servicios/`: 3 avisos | medido | pendiente (grupo B) | 16/17-dic | x |\n'
jc() { printf '{"coincide":true,"candidato":12,\n "VEREDICTO": "FALLA",\n "fallos": [\n  %s\n ]}' "$1"; }
jp() { printf '{"coincide":true,"candidato":0,\n "VEREDICTO": "%s",\n "fallos": [\n  %s\n ]}' "${2:-FALLA}" "$1"; }
AV3='"AVISOS · 3 avisos simultaneos (2 bastan para fallar)"'
AV5='"AVISOS · 5 avisos simultaneos (2 bastan para fallar)"'
AV2='"AVISOS · 2 avisos simultaneos (2 bastan para fallar)"'
HERO='"HERO · sin ninguna accion en la primera altura de viewport"'
nav57() { # nombre · rc · literal que TIENE que salir · filas de BASE.md (printf %b) · gate · ruta · candidato · produccion («-» = sin fichero)
  local rc bien=1
  rm -rf "$N57/r"; mkdir -p "$N57/r/_seo"
  printf "%b%b" "$CAB" "$4" > "$N57/r/_seo/BASE.md"
  printf '%s\n' "$7" > "$N57/c.out"; rm -f "$N57/p.out"; [ "$8" = - ] || printf '%s\n' "$8" > "$N57/p.out"
  printf '%s %s 1298 720 %s %s\n' "$5" "$6" "$N57/c.out" "$N57/p.out" > "$N57/lista"
  perl ../d057.pl --repo "$N57/r" --navegador "$N57/lista" --hoy 2026-11-06 > "$TMP" 2>&1; rc=$?
  [ "$rc" = "$2" ] || bien=0
  grep -qF -- "$3" "$TMP" || bien=0
  if [ "$bien" = 1 ]; then ok=$((ok+1)); printf '  PASA  %s\n' "$1"
  else ko=$((ko+1)); printf '  MAL   %s (rc %s, esperaba %s y «%s»)\n' "$1" "$rc" "$2" "$3"; sed 's/^/          /' "$TMP" | head -8; fi
}
S1=structure-gate.js
# 🔴 EL CASO DEL 6-NOV: igual en produccion y con fila con fecha: no para.
nav57 "igual en produccion y con fila: D-057"                0 "D057-NAV: 1 D-057"  "$F_OK" $S1 /servicios/ "$(jc "$AV3")" "$(jp "$AV3")"
nav57 "arregla parte (2 avisos donde produccion tiene 3): D-057" 0 "D057-NAV: 1 D-057" "$F_OK" $S1 /servicios/ "$(jc "$AV2")" "$(jp "$AV3")"
nav57 "la fila nombra el gate con .js y la ruta sin barra"   0 "D057-NAV: 1 D-057"  '| 2 | `structure-gate.js` en `/servicios` | m | pendiente | 17-dic | x |\n' $S1 /servicios/ "$(jc "$AV3")" "$(jp "$AV3")"
nav57 "una fila de grupo nombra el trozo suelto: D-057"     0 "D057-NAV: 1 D-057"  '| 2 | `structure-gate`, guias (3: ai-max, servicios-web, faq): VARIEDAD | m | pendiente | 17-dic | x |\n' $S1 /guias/ai-max/ "$(jc "$AV3")" "$(jp "$AV3")"
nav57 "la portada se nombra «portada»: D-057"               0 "D057-NAV: 1 D-057"  '| 2 | `structure-gate`, la portada: 3 avisos | m | pendiente | 17-dic | x |\n' $S1 / "$(jc "$AV3")" "$(jp "$AV3")"
# 🔴 20-nov-2026 · LO QUE FALTA, al reves: en ENLACES y en «solo N CTA» mas es mejor. La
#    puerta paro una ficha con 2 enlaces de cuerpo donde produccion tenia 1.
EN1='"ENLACES · 1 enlace(s) internos de CUERPO (minimo 3 para «ficha»). El nav no cuenta"'
EN2='"ENLACES · 2 enlace(s) internos de CUERPO (minimo 3 para «ficha»). El nav no cuenta"'
EN0='"ENLACES · 0 enlace(s) internos de CUERPO (minimo 3 para «ficha»). El nav no cuenta"'
F_EN='| 2 | `structure-gate`, `/servicios/`: ENLACES | m | pendiente | 17-dic | x |\n'
nav57 "ENLACES: 2 donde produccion tiene 1 arregla parte: D-057" 0 "D057-NAV: 1 D-057" "$F_EN" $S1 /servicios/ "$(jc "$EN2")" "$(jp "$EN1")"
nav57 "ENLACES: igual que en produccion: D-057"             0 "D057-NAV: 1 D-057"  "$F_EN" $S1 /servicios/ "$(jc "$EN1")" "$(jp "$EN1")"
nav57 "ENLACES: 0 donde produccion tiene 1 es peor: PARA"   1 "D057-NAV: 1 PARA"   "$F_EN" $S1 /servicios/ "$(jc "$EN0")" "$(jp "$EN1")"
nav57 "«solo N CTA»: 1 donde produccion tiene 0: D-057"     0 "D057-NAV: 1 D-057"  '| 2 | `measure-screens`, `/servicios/` | m | pendiente | 17-dic | x |\n' measure-screens.js /servicios/ "$(jc '"solo 1 CTA en toda la pagina"')" "$(jp '"solo 0 CTA en toda la pagina"')"
nav57 "«solo N CTA»: 0 donde produccion tiene 1: PARA"      1 "D057-NAV: 1 PARA"   '| 2 | `measure-screens`, `/servicios/` | m | pendiente | 17-dic | x |\n' measure-screens.js /servicios/ "$(jc '"solo 0 CTA en toda la pagina"')" "$(jp '"solo 1 CTA en toda la pagina"')"
# 🔴 22-dic-2026 · VARIEDAD: la lista de primitivas y el tipo iban en la huella. Una primitiva
#    mas (una categoria a 1298, 22-dic: 3 frente a 2 en produccion) salia NUEVA y paraba.
VA2='"VARIEDAD · 2 primitivas distintas [hero, par-alterno], minimo 4 para tipo «servicio»"'
VA3='"VARIEDAD · 3 primitivas distintas [hero, par-alterno, lista-estructurada], minimo 4 para tipo «plp»"'
VA1='"VARIEDAD · 1 primitivas distintas [hero], minimo 4 para tipo «plp»"'
VB2='"VARIEDAD · 2 primitivas distintas [hero, rejilla], minimo 4 para tipo «servicio»"'
F_VA='| 2 | `structure-gate`, `/servicios/`: VARIEDAD | m | pendiente | 17-dic | x |\n'
nav57 "VARIEDAD: 3 donde produccion tiene 2, otra lista y otro tipo: D-057" 0 "D057-NAV: 1 D-057" "$F_VA" $S1 /servicios/ "$(jc "$VA3")" "$(jp "$VA2")"
nav57 "VARIEDAD: las mismas 2 con otra lista: D-057"        0 "D057-NAV: 1 D-057"  "$F_VA" $S1 /servicios/ "$(jc "$VB2")" "$(jp "$VA2")"
nav57 "VARIEDAD: 1 donde produccion tiene 2 es peor: PARA"  1 "D057-NAV: 1 PARA"   "$F_VA" $S1 /servicios/ "$(jc "$VA1")" "$(jp "$VA2")"
nav57 "VARIEDAD que produccion no tiene: PARA"              1 "D057-NAV: 1 PARA"   "$F_VA" $S1 /servicios/ "$(jc "$VA3")" "$(jp "$AV3")"
# 🔴 24-dic-2026 · P-20261224-3: LA HUELLA ES LA REGLA Y SU CUENTA, para todas, no un parche por
#    regla. marca-gate 18-dic: B4 con 2 de los 4 colores de produccion salio NUEVO, porque la lista
#    de colores iba en la huella; y el codigo «B4» daba la cuenta (4), no los colores. Los MAL con
#    la regla de antes: los tres D-057 de aqui abajo.
MB4='"B4 · 4 color(es) fuera de la paleta a 1366 px: #1a2b3c (3, color, p. ej. h1) · #ff0000 (1, fondo, p. ej. div) · #333333 (2, color, p. ej. p) · #e5e5e5 (1, borde, p. ej. hr)"'
MB2='"B4 · 2 color(es) fuera de la paleta a 1366 px: #ff0000 (1, fondo, p. ej. div) · #e5e5e5 (1, borde, p. ej. hr)"'
MB5='"B4 · 5 color(es) fuera de la paleta a 1366 px: #000001 (1, color, p. ej. a) · #1a2b3c (3, color, p. ej. h1)"'
MANI='"B2 · sin manifest (<link rel=\"manifest\">) con los iconos de 192 y 512"'
MICO='"B2 · el icono de 512 del manifest NO carga: /iconos/i-512.png"'
F_MA='| 2 | `marca-gate`, `/servicios/`: B4 | m | pendiente | 17-dic | x |\n'
nav57 "marca B4: 2 de los 4 colores de produccion: D-057"   0 "D057-NAV: 1 D-057"  "$F_MA" marca-gate.js /servicios/ "$(jc "$MB2")" "$(jp "$MB4")"
nav57 "marca B4: 5 colores donde produccion tiene 4: PARA"  1 "D057-NAV: 1 PARA"   "$F_MA" marca-gate.js /servicios/ "$(jc "$MB5")" "$(jp "$MB4")"
nav57 "marca B2 de otra clase que el de produccion: PARA"   1 "D057-NAV: 1 PARA"   "$F_MA" marca-gate.js /servicios/ "$(jc "$MANI")" "$(jp "$MICO")"
# structure-gate: la cuenta tras el codigo, y la frase fija separa las variantes del mismo codigo.
EN2T='"ENLACES · 2 enlace(s) internos de CUERPO (minimo 4 para «servicio»). El nav no cuenta"'
AMS='"ANCHO-MIN · 1 seccion(es) CON REJILLA cuyo contenedor mide menos de 900px"'
AMC='"ANCHO-MIN · 3 rejilla(s) con celdas por debajo de 250px (peor: bloque 2, .tarjeta a 210px). La celda mas estrecha de los 19 moldes son 250px"'
ANA1='"ANATOMIA · faltan roles obligatorios de «servicio»: cierre"'
ANA2='"ANATOMIA · faltan roles obligatorios de «servicio»: cierre, prueba"'
nav57 "ENLACES: 2 donde produccion tiene 1, con otro tipo: D-057" 0 "D057-NAV: 1 D-057" "$F_EN" $S1 /servicios/ "$(jc "$EN2T")" "$(jp "$EN1")"
nav57 "ANCHO-MIN de otra clase que el de produccion: PARA"  1 "D057-NAV: 1 PARA"   "$F_OK" $S1 /servicios/ "$(jc "$AMC")" "$(jp "$AMS")"
nav57 "ANATOMIA sin cuenta que falta en mas roles: PARA"    1 "D057-NAV: 1 PARA"   "$F_OK" $S1 /servicios/ "$(jc "$ANA2")" "$(jp "$ANA1")"
# 🔴 29-dic-2026 · la lista de roles que faltan: menos que en produccion es mejor, otro distinto es NUEVO.
#    El primero y el segundo, en MAL con la regla de antes.
ANA3='"ANATOMIA · faltan roles obligatorios de «servicio»: prueba"'
ANA4='"ANATOMIA · faltan roles obligatorios de «servicio»: cierre, faq"'
ANA5='"ANATOMIA · faltan roles obligatorios de «plp»: cierre"'
nav57 "ANATOMIA: falta cierre donde faltaban cierre y prueba: D-057" 0 "D057-NAV: 1 D-057" "$F_OK" $S1 /servicios/ "$(jc "$ANA1")" "$(jp "$ANA2")"
nav57 "ANATOMIA: falta prueba (la segunda de la lista): D-057" 0 "D057-NAV: 1 D-057" "$F_OK" $S1 /servicios/ "$(jc "$ANA3")" "$(jp "$ANA2")"
nav57 "ANATOMIA: lo mismo que en produccion: D-057"        0 "D057-NAV: 1 D-057"  "$F_OK" $S1 /servicios/ "$(jc "$ANA2")" "$(jp "$ANA2")"
nav57 "ANATOMIA: falta un rol que produccion tiene: PARA"  1 "D057-NAV: 1 PARA"   "$F_OK" $S1 /servicios/ "$(jc "$ANA3")" "$(jp "$ANA1")"
nav57 "ANATOMIA: quita uno y pierde otro: PARA"            1 "D057-NAV: 1 PARA"   "$F_OK" $S1 /servicios/ "$(jc "$ANA4")" "$(jp "$ANA2")"
nav57 "ANATOMIA de otro tipo de pagina: PARA"              1 "D057-NAV: 1 PARA"   "$F_OK" $S1 /servicios/ "$(jc "$ANA5")" "$(jp "$ANA2")"
nav57 "ANATOMIA: falta menos, pero sin fila: PARA"         1 "D057-NAV: 1 PARA"   '| 2 | `mobile-gate`, `/servicios/` | m | pendiente | 17-dic | x |\n' $S1 /servicios/ "$(jc "$ANA1")" "$(jp "$ANA2")"
nav57 "ANATOMIA que produccion no tiene: PARA"             1 "D057-NAV: 1 PARA"   "$F_OK" $S1 /servicios/ "$(jc "$ANA1")" "$(jp "$AV3")"
# NUEVO: nada nuevo pasa en rojo
nav57 "produccion PASA: es NUEVO, PARA"                      1 "D057-NAV: 1 PARA"   "$F_OK" $S1 /servicios/ "$(jc "$AV3")" "$(jp "" PASA)"
nav57 "un fallo que produccion no tiene: PARA"              1 "D057-NAV: 1 PARA"   "$F_OK" $S1 /servicios/ "$(jc "$AV3, $HERO")" "$(jp "$AV3")"
nav57 "mas que en produccion (5 avisos donde hay 3): PARA"   1 "D057-NAV: 1 PARA"   "$F_OK" $S1 /servicios/ "$(jc "$AV5")" "$(jp "$AV3")"
# LA FILA: abierta, con fecha y de ESA pagina y ESE gate
nav57 "fila vencida: PARA"                                   1 "su fila vencio"     '| 2 | `structure-gate`, `/servicios/` | m | pendiente | 1-nov | x |\n' $S1 /servicios/ "$(jc "$AV3")" "$(jp "$AV3")"
nav57 "fila cerrada que sigue fallando: PARA"                1 "su fila esta cerrada" '| 2 | `structure-gate`, `/servicios/` | m | hecho | 17-dic | x |\n' $S1 /servicios/ "$(jc "$AV3")" "$(jp "$AV3")"
nav57 "/servicios/precios/ no es /servicios/: PARA"          1 "D057-NAV: 1 PARA"   '| 2 | `structure-gate`, `/servicios/precios/` | m | pendiente | 17-dic | x |\n' $S1 /servicios/ "$(jc "$AV3")" "$(jp "$AV3")"
nav57 "/es/servicios/ no es /servicios/: PARA"               1 "D057-NAV: 1 PARA"   '| 2 | `structure-gate`, `/es/servicios/` | m | pendiente | 17-dic | x |\n' $S1 /servicios/ "$(jc "$AV3")" "$(jp "$AV3")"
nav57 "la fila de otro gate no vale: PARA"                   1 "D057-NAV: 1 PARA"   '| 2 | `mobile-gate`, `/servicios/` a 360 | m | pendiente | 17-dic | x |\n' $S1 /servicios/ "$(jc "$AV3")" "$(jp "$AV3")"
nav57 "el gate sin la pagina no vale: PARA"                  1 "ninguna fila"       '| 2 | `structure-gate`, 29 paginas | m | pendiente | 17-dic | x |\n' $S1 /servicios/ "$(jc "$AV3")" "$(jp "$AV3")"
nav57 "la ruta tachada no cuenta: PARA"                      1 "D057-NAV: 1 PARA"   '| 2 | `structure-gate`, ~~`/servicios/`~~ `/blog/` | m | pendiente | 17-dic | x |\n' $S1 /servicios/ "$(jc "$AV3")" "$(jp "$AV3")"
# SIN MEDIR: ni viejo ni nuevo
nav57 "produccion sin medida: NO MEDIDO"                     2 "D057-NAV: 1 NO-MEDIDO" "$F_OK" $S1 /servicios/ "$(jc "$AV3")" -
nav57 "produccion sospechosa (un muro): NO MEDIDO"           2 "D057-NAV: 1 NO-MEDIDO" "$F_OK" $S1 /servicios/ "$(jc "$AV3")" '{"coincide":true,"sospechoso":true,"VEREDICTO":"FALLA","fallos":[]}'
nav57 "produccion a otro ancho: NO MEDIDO"                   2 "D057-NAV: 1 NO-MEDIDO" "$F_OK" $S1 /servicios/ "$(jc "$AV3")" '{"coincide":false,"VEREDICTO":"FALLA","fallos":["AVISOS · 3 avisos simultaneos (2 bastan para fallar)"]}'
nav57 "«produccion» que sirvio el candidato: NO MEDIDO"     2 "D057-NAV: 1 NO-MEDIDO" "$F_OK" $S1 /servicios/ "$(jc "$AV3")" "$(jc "$AV3")"
# Y la puerta: un gate sale de NAVC_ROJOS solo si TODAS sus FALLA son D-057.
APL="$(mktemp -t navd057-XXXXXXXX)"
A9=$(grep -n '^# >>> nav_d057' "$PUERTA" | head -1 | cut -d: -f1)
B9=$(grep -n '^# <<< nav_d057' "$PUERTA" | head -1 | cut -d: -f1)
if [ -z "${A9:-}" ] || [ -z "${B9:-}" ] || [ "$A9" -ge "$B9" ]; then
  ko=$((ko+1)); echo "  MAL   no encuentro el bloque nav_d057 en $PUERTA (marcas movidas o borradas)"
else
  sed -n "${A9},${B9}p" "$PUERTA" > "$APL"
  aplica() { # nombre · NAVC_ROJOS de antes · NAVC_FALLOS de antes · rojas (printf %b) · salida de d057.pl (printf %b) · «ROJOS|FALLOS|N» esperado
    local got
    printf '%b' "$4" > "$N57/rojas"; printf '%b' "$5" > "$N57/d057.txt"
    got="$( . "$APL"; NAVC_ROJOS="$2"; NAVC_FALLOS="$3"; nav_d057_aplica "$N57/rojas" "$N57/d057.txt" >/dev/null
            printf '%s|%s|%s' "$NAVC_ROJOS" "$NAVC_FALLOS" "$NAVC_D057_N" )"
    if [ "$got" = "$6" ]; then ok=$((ok+1)); printf '  PASA  %s\n' "$1"
    else ko=$((ko+1)); printf '  MAL   %s\n        sale:     %s\n        esperaba: %s\n' "$1" "$got" "$6"; fi
  }
  R5='3 /a/ structure-gate.js 1298 720 c\n15 /a/ mobile-gate.js 360 740 c\n27 /a/b/ structure-gate.js 1298 720 c\n39 /c/ structure-gate.js 1298 720 c\n51 /d/ structure-gate.js 1298 720 c\n'
  # 🔴 EL CASO DEL 6-NOV: las cinco viejas y con fila: ningun gate en rojo, ni --aun-asi.
  aplica "las 5 FALLA viejas y con fila: nada en rojo"     "structure-gate mobile-gate" 5 "$R5" 'D057-NAV: 1 D-057\nD057-NAV: 2 D-057\nD057-NAV: 3 D-057\nD057-NAV: 4 D-057\nD057-NAV: 5 D-057\n' "|0|5"
  # NEGATIVOS: uno que no es viejo deja su gate en rojo, entero
  aplica "1 de 4 de structure-gate nueva: sigue en rojo"   "structure-gate mobile-gate" 5 "$R5" 'D057-NAV: 1 D-057\nD057-NAV: 2 D-057\nD057-NAV: 3 PARA\nD057-NAV: 4 D-057\nD057-NAV: 5 D-057\n' "structure-gate|4|1"
  aplica "NO MEDIDO no es viejo: sigue en rojo"            "mobile-gate" 1 '15 /a/ mobile-gate.js 360 740 c\n' 'D057-NAV: 1 NO-MEDIDO\n' "mobile-gate|1|0"
  aplica "d057.pl no contesto: todo sigue en rojo"         "structure-gate mobile-gate" 5 "$R5" '' "structure-gate mobile-gate|5|0"
  aplica "un gate sin medida en la lista (botones-sitio) sigue" "mobile-gate botones-sitio" 2 '15 /a/ mobile-gate.js 360 740 c\n' 'D057-NAV: 1 D-057\n' "botones-sitio|1|1"
fi
rm -rf "$APL" "$N57"
# Y en el 1-quater: produccion se mide DESPUES de quitar el candidato (NAV_ENV vacio), con
# la lista de las FALLA, y d057.pl --navegador decide antes de nav_decide.
L_ENV=$(grep -n '^      NAV_ENV=""$' "$PUERTA" | head -1 | cut -d: -f1)
L_PRO=$(grep -n '^        nav_corre "\$NAVC_DIR/prod" "\$NAVC_DIR/rojas"$' "$PUERTA" | head -1 | cut -d: -f1)
L_D5N=$(grep -n -- '--navegador "\$NAVC_DIR/d057-lista"' "$PUERTA" | head -1 | cut -d: -f1)
L_APL=$(grep -n '^        nav_d057_aplica "\$NAVC_DIR/rojas" "\$NAVC_DIR/d057-nav.txt"$' "$PUERTA" | head -1 | cut -d: -f1)
L_DEC=$(grep -n '^  nav_decide || exit 1$' "$PUERTA" | head -1 | cut -d: -f1)
hay "D-057 en el 1-quater: produccion sin el candidato, d057.pl y luego nav_decide" 1 '[ -n "$L_ENV" ] && [ -n "$L_PRO" ] && [ -n "$L_D5N" ] && [ -n "$L_APL" ] && [ -n "$L_DEC" ] && [ "$L_ENV" -lt "$L_PRO" ] && [ "$L_PRO" -lt "$L_D5N" ] && [ "$L_D5N" -lt "$L_APL" ] && [ "$L_APL" -lt "$L_DEC" ]'
# 6-bis (6-nov): la sonda de bots de IA sobre lo servido, despues de subir y antes del
# cierre, y anotada. En ROJO contra la puerta de antes (no la llamaba).
L_EVA2=$(grep -n '^eval "\$CMD"$' "$PUERTA" | head -1 | cut -d: -f1)
L_SON=$(grep -n -- 'ai-crawlers.pl" --url "\${SITIO%/}/" --probe --quiet' "$PUERTA" | head -1 | cut -d: -f1)
L_CIE=$(grep -n '^# >>> cierre-de-la-subida' "$PUERTA" | head -1 | cut -d: -f1)
hay "6-bis: la sonda de bots de IA, tras subir y antes del cierre, anotada" 1 '[ -n "$L_EVA2" ] && [ -n "$L_SON" ] && [ -n "$L_CIE" ] && [ "$L_EVA2" -lt "$L_SON" ] && [ "$L_SON" -lt "$L_CIE" ] && grep -q -- "--anotar \"\${SONDA_IA:-SONDA: NO MEDIDO}\"" "$PUERTA"'

# Y nadie mas en la puerta dice «verificado» de una subida (lo hacian tres lineas).
VER=$(grep -nE '^[[:space:]]*echo .*(G11 lo ha verificado|desplegado y verificado)' "$PUERTA" | head -3)
if [ -z "$VER" ]; then ok=$((ok+1)); printf '  PASA  %s\n' "ninguna linea de la puerta dice «verificado» de la subida"
else ko=$((ko+1)); printf '  MAL   %s\n' "ninguna linea de la puerta dice «verificado» de la subida"; printf '%s\n' "$VER" | sed 's/^/        /'; fi

# ── 2-septies (14-nov-2026): el marcado por tipo, AVISO y nunca parada ───────
#    Los bytes reales del bloque, entre sus marcas, sobre un arbol de prueba: una
#    portada buena, una con su FALLO (sin WebSite) y una ruta declarada que no esta
#    en el arbol. En ROJO contra la puerta de antes: no tenia el bloque (MAL abajo).
PT_A=$(grep -n '^# >>> marcado-por-tipo' "$PUERTA" | head -1 | cut -d: -f1)
PT_B=$(grep -n '^# <<< marcado-por-tipo' "$PUERTA" | head -1 | cut -d: -f1)
if [ -z "${PT_A:-}" ] || [ -z "${PT_B:-}" ] || [ "$PT_A" -ge "$PT_B" ]; then
  ko=$((ko+1)); printf '  MAL   %s\n' "2-septies: no encuentro el bloque marcado-por-tipo en $PUERTA"
else
  PT_BLOQUE="$(mktemp -t bloquept-XXXXXXXX)"; sed -n "${PT_A},${PT_B}p" "$PUERTA" > "$PT_BLOQUE"
  PT_ARBOL="$(mktemp -d -t arbolpt-XXXXXXXX)"; mkdir -p "$PT_ARBOL/sin-website"
  PT_WS='<script type="application/ld+json">{"@context":"https://schema.org","@type":"WebSite","name":"Tienda","url":"https://tienda.example/"}</script>'
  PT_ORG='<script type="application/ld+json">{"@context":"https://schema.org","@type":"Organization","@id":"https://tienda.example/#org","name":"Tienda","url":"https://tienda.example/","logo":"https://tienda.example/l.png"}</script>'
  pt_pagina() { printf '<!doctype html><html lang="es"><head><meta charset="utf-8"><title>Tienda</title><link rel="canonical" href="https://tienda.example/%s">%s%s</head><body><main data-tipo="home"><h1>Tienda de lamparas</h1></main></body></html>\n' "$1" "$2" "$PT_ORG"; }
  pt_pagina ""             "$PT_WS" > "$PT_ARBOL/index.html"
  pt_pagina "sin-website/" ""       > "$PT_ARBOL/sin-website/index.html"
  # 19-nov: con PT_SUBIR=1 el bloque corre como en --subir; receipt.pl es un doble que solo escribe lo que anotaria
  # (el de verdad escribe en el historial central). PT_RC, la salida del bloque: 1 si paro.
  PT_ANOTA="$(mktemp -t anotapt-XXXXXXXX)"
  # 19-nov (D-057): con PT_SITIO=http://prod.example la pagina publicada es un doble, el arbol PT_PROD.
  pt_corre() { : > "$PT_ANOTA"
               ( REPO="$PT_ARBOL"; REDIR="${PT_REDIR:-0}"; SUBIR="${PT_SUBIR:-0}"; URLS_NAVEGADOR="$1"; CAMBIADAS_TODAS="${2:-}"
                 SITIO="${PT_SITIO:-}"
                 no_aplica() { echo "  $1 · NO APLICA"; }
                 perl() { case "$1" in
                            */receipt.pl) shift; echo "ANOTA: $*" >> "$PT_ANOTA" ;;
                            */page-type-gate.pl) case "${2:-}" in
                                http://prod.example/*) local p="${2#http://prod.example/}"; case "$p" in ""|*/) p="${p}index.html" ;; esac
                                                       command perl "$1" "$PT_PROD/$p" "${@:3}" ;;
                                *) command perl "$@" ;; esac ;;
                            *) command perl "$@" ;; esac; }
                 . "$PT_BLOQUE" ) > "$TMP" 2>&1; PT_RC=$?; }
  pt_espera() { # nombre · TIENE que salir · NO puede salir
    local bien=1
    [ -n "$2" ] && ! grep -q -- "$2" "$TMP" && bien=0
    [ -n "$3" ] &&   grep -q -- "$3" "$TMP" && bien=0
    if [ "$bien" = 1 ]; then ok=$((ok+1)); printf '  PASA  %s\n' "$1"
    else ko=$((ko+1)); printf '  MAL   %s\n' "$1"; sed 's/^/        /' "$TMP"; fi
  }
  pt_corre "/"
  pt_espera "2-septies: una portada con WebSite y Organization, 1 medida y sin FALLO" "1 paginas medidas · 0 con FALLO · 0 aceptadas · 0 NO MEDIDO" "El marcado de esas"
  pt_corre "/ /sin-website/"
  pt_espera "2-septies: la portada sin WebSite sale con su PT-03" "sin-website/index.html · FALLO  PT-03" ""
  pt_espera "2-septies: y el recuento la cuenta" "2 paginas medidas · 1 con FALLO · 0 aceptadas · 0 NO MEDIDO" ""
  pt_espera "2-septies: en ensayo dice que pararia, y no para" "con --subir, la puerta pararia aqui" "NO SUBO"
  [ "$PT_RC" = 0 ] && { ok=$((ok+1)); printf '  PASA  %s\n' "2-septies: en ensayo sale 0"; } || { ko=$((ko+1)); printf '  MAL   %s\n' "2-septies: en ensayo sale 0 (sale $PT_RC)"; }
  # 🔴 19-nov · BLOQUEA (D-049): el mismo FALLO, con --subir y sin aceptar, PARA. Es el caso que DEBE parar.
  PT_SUBIR=1 pt_corre "/ /sin-website/"
  if [ "$PT_RC" = 1 ] && grep -q "NO SUBO: 1 pagina(s) con FALLO de marcado sin aceptar" "$TMP" && grep -q "ANOTA: --anotar MARCADO 2 medidas · 1 con FALLO (sin-website/index.html) · 0 aceptadas · 0 no medidas · PARA" "$PT_ANOTA"; then
    ok=$((ok+1)); printf '  PASA  %s\n' "2-septies: con --subir, un FALLO sin aceptar PARA (exit 1) y lo anota"
  else ko=$((ko+1)); printf '  MAL   %s\n' "2-septies: con --subir, un FALLO sin aceptar PARA (exit 1) y lo anota (sale $PT_RC)"; sed 's/^/        /' "$TMP"; fi
  # La caja 2: una entrada firmada para ESA pagina y ESA regla la deja subir, dicha con su firma y su fecha.
  mkdir -p "$PT_ARBOL/_deploy"
  pt_acepta() { printf '[ACCEPTED]\nCHECK:     %s\nFINDING:   DONDE=%s\nREASON:    la portada vieja, sin WebSite a proposito hasta la migracion\nACCEPTS:   Persona Que Firma\nDATE:      %s\nUNTIL:     %s\n' "$1" "$2" "$3" "$4" > "$PT_ARBOL/_deploy/accepted.conf"; }
  PT_HOY="$(date +%F)"; PT_LUEGO="$(date -d '+30 days' +%F 2>/dev/null || date -v+30d +%F)"
  pt_acepta PT-03 sin-website/index.html "$PT_HOY" "$PT_LUEGO"
  PT_SUBIR=1 pt_corre "/ /sin-website/"
  if [ "$PT_RC" = 0 ] && grep -q "sin-website/index.html · ACEPTADO PT-03 · hasta $PT_LUEGO · firma Persona Que Firma" "$TMP" && grep -q "2 paginas medidas · 0 con FALLO · 1 aceptadas" "$TMP" && ! grep -q "NO SUBO" "$TMP"; then
    ok=$((ok+1)); printf '  PASA  %s\n' "2-septies: aceptado por pagina y regla, firmado y vigente: sube, y lo dice"
  else ko=$((ko+1)); printf '  MAL   %s\n' "2-septies: aceptado por pagina y regla, firmado y vigente: sube, y lo dice (sale $PT_RC)"; sed 's/^/        /' "$TMP"; fi
  # Y lo que NO lo cubre: otra pagina, otra regla, o caducada. Las tres PARAN.
  pt_acepta PT-03 otra/index.html "$PT_HOY" "$PT_LUEGO"; PT_SUBIR=1 pt_corre "/ /sin-website/"; PT_R1=$PT_RC
  pt_acepta PT-09 sin-website/index.html "$PT_HOY" "$PT_LUEGO"; PT_SUBIR=1 pt_corre "/ /sin-website/"; PT_R2=$PT_RC
  pt_acepta PT-03 sin-website/index.html 2026-01-01 2026-03-01; PT_SUBIR=1 pt_corre "/ /sin-website/"; PT_R3=$PT_RC
  if [ "$PT_R1" = 1 ] && [ "$PT_R2" = 1 ] && [ "$PT_R3" = 1 ] && grep -q "su aceptacion CADUCO el 2026-03-01" "$TMP"; then
    ok=$((ok+1)); printf '  PASA  %s\n' "2-septies: una entrada de otra pagina, de otra regla o caducada no la cubre: PARA"
  else ko=$((ko+1)); printf '  MAL   %s\n' "2-septies: una entrada de otra pagina, de otra regla o caducada no la cubre: PARA ($PT_R1 $PT_R2 $PT_R3)"; sed 's/^/        /' "$TMP"; fi
  rm -rf "$PT_ARBOL/_deploy"
  # 🔴 19-nov · D-057 EN EL 2-SEPTIES. Un FALLO de marcado que la pagina publicada ya tiene igual, con
  #    una fila abierta con dueño y fecha que nombra la regla y la pagina, no para (el caso de las
  #    variantes de un quiz, 19-nov). El primero PASA y es ROJO contra la puerta de antes (paraba);
  #    los otros cuatro tienen que PARAR: nuevo, sin fila de esa pagina, fila vencida, produccion sin leer.
  PT_PROD="$(mktemp -d -t prodpt-XXXXXXXX)"; mkdir -p "$PT_PROD/sin-website" "$PT_ARBOL/_seo"
  cp "$PT_ARBOL/sin-website/index.html" "$PT_PROD/sin-website/index.html"
  pt_fila() { printf '| Que | Estado | Dueño | Fecha |\n|---|---|---|---|\n| %s | abierta | el chat de la web | %s |\n' "$1" "$2" > "$PT_ARBOL/_seo/BASE.md"; }
  pt_fila "PT-03 de /sin-website/: sin WebSite hasta la migracion" "$PT_LUEGO"
  PT_SITIO=http://prod.example PT_SUBIR=1 pt_corre "/ /sin-website/"
  if [ "$PT_RC" = 0 ] && grep -q "2 paginas medidas · 0 con FALLO · 0 aceptadas · 0 NO MEDIDO · 1 viejas por D-057 (no paran): sin-website/index.html PT-03" "$TMP" \
     && grep -q "D-057 .*PT-03 .*igual en produccion · fila _seo/BASE.md:3" "$TMP" \
     && grep -q "ANOTA: --anotar MARCADO 2 medidas · 0 con FALLO · 0 aceptadas · 0 no medidas · 1 viejas por D-057 (sin-website/index.html PT-03)" "$PT_ANOTA" && ! grep -q "NO SUBO" "$TMP"; then
    ok=$((ok+1)); printf '  PASA  %s\n' "2-septies · D-057: igual en produccion y con fila de esa regla y pagina: sube, nombrado en el recibo"
  else ko=$((ko+1)); printf '  MAL   %s\n' "2-septies · D-057: igual en produccion y con fila de esa regla y pagina: sube, nombrado en el recibo (sale $PT_RC)"; sed 's/^/        /' "$TMP"; cat "$PT_ANOTA" | sed 's/^/        /'; fi
  pt_d57_para() { # nombre · lo que TIENE que salir
    PT_SITIO=http://prod.example PT_SUBIR=1 pt_corre "/ /sin-website/"
    if [ "$PT_RC" = 1 ] && grep -q "NO SUBO: 1 pagina(s)" "$TMP" && grep -q -- "$2" "$TMP"; then ok=$((ok+1)); printf '  PASA  %s\n' "$1"
    else ko=$((ko+1)); printf '  MAL   %s\n' "$1 (sale $PT_RC)"; sed 's/^/        /' "$TMP"; fi
  }
  pt_pagina "sin-website/" "$PT_WS" > "$PT_PROD/sin-website/index.html"
  pt_d57_para "2-septies · D-057: produccion no tiene ese FALLO (es nuevo): PARA" "PT-03 no falla: es NUEVO"
  cp "$PT_ARBOL/sin-website/index.html" "$PT_PROD/sin-website/index.html"
  pt_fila "PT-03 de /otra/: lo mismo en otra pagina" "$PT_LUEGO"
  pt_d57_para "2-septies · D-057: la fila nombra otra pagina: PARA" "ninguna fila de _seo/BASE.md ni del plan nombra PT-03 y la pagina /sin-website/"
  pt_fila "PT-03 de /sin-website/: sin WebSite hasta la migracion" "2026-01-01"
  pt_d57_para "2-septies · D-057: la fila vencio: PARA" "su fila vencio"
  pt_fila "PT-03 de /sin-website/: sin WebSite hasta la migracion" "$PT_LUEGO"
  rm -f "$PT_PROD/sin-website/index.html"
  pt_d57_para "2-septies · D-057: produccion no se pudo leer: NO MEDIDO, y PARA" "NO-MEDIDO .*produccion no medida"
  rm -rf "$PT_PROD" "$PT_ARBOL/_seo"
  pt_corre "/ /no-existe/"
  pt_espera "2-septies: una ruta declarada sin fichero es NO MEDIDO, no un aprobado" "1 paginas medidas · 0 con FALLO · 0 aceptadas · 1 NO MEDIDO" ""
  pt_corre "/" "sin-website/index.html index.html"
  pt_espera "2-septies: las cambiadas tambien se miden, y una repetida, una vez" "2 paginas medidas · 1 con FALLO" ""
  PT_REDIR=1 pt_corre "/"
  pt_espera "2-septies: un arbol de redirecciones no aplica" "NO APLICA" "paginas medidas"
  # 26-dic-2026 · un noindex que decidimos nosotros se declara en _spec/site.json (seo.fuera_del_indice), con
  #    su motivo: no para, y se nombra en el recuento y en el recibo. Sin declarar, o sin motivo, PARA. Los dos
  #    primeros, ROJOS contra la puerta de antes (no pasaba la declaracion al gate: paraba).
  mkdir -p "$PT_ARBOL/podada" "$PT_ARBOL/_spec"
  # una pagina cuyo unico FALLO es PT-09: la portada buena, con noindex
  pt_pagina "podada/" "$PT_WS" | sed 's|<title>|<meta name="robots" content="noindex, follow"><title>|' > "$PT_ARBOL/podada/index.html"
  pt_decl() { printf '%s\n' "$1" > "$PT_ARBOL/_spec/site.json"; }
  pt_decl '{"seo":{"fuera_del_indice":[{"slug":"podada","por_que":"impresiones sin clics de busquedas que no se venden"}]}}'
  PT_SUBIR=1 pt_corre "/ /podada/"
  if [ "$PT_RC" = 0 ] && grep -q "podada/index.html · fuera del indice, declarado: _spec/site.json · podada: impresiones sin clics" "$TMP" \
     && grep -q "2 paginas medidas · 0 con FALLO · 0 aceptadas · 0 NO MEDIDO · 1 fuera del indice, declaradas en _spec/site.json (podada/index.html)" "$TMP" \
     && grep -q "ANOTA: --anotar MARCADO 2 medidas · 0 con FALLO · 0 aceptadas · 0 no medidas · 1 fuera del indice, declaradas en _spec/site.json (podada/index.html)" "$PT_ANOTA" && ! grep -q "PT-09" <(grep FALLO "$TMP"); then
    ok=$((ok+1)); printf '  PASA  %s\n' "2-septies: un noindex declarado con su motivo sube, nombrado en el recuento y en el recibo"
  else ko=$((ko+1)); printf '  MAL   %s\n' "2-septies: un noindex declarado con su motivo sube, nombrado en el recuento y en el recibo (sale $PT_RC)"; sed 's/^/        /' "$TMP"; sed 's/^/        /' "$PT_ANOTA"; fi
  pt_decl '{"seo":{"fuera_del_indice":[{"slug":"podada"}]}}'
  PT_SUBIR=1 pt_corre "/ /podada/"
  if [ "$PT_RC" = 1 ] && grep -q "podada/index.html · FALLO  PT-09 .*SIN MOTIVO" "$TMP" && grep -q "NO SUBO: 1 pagina(s)" "$TMP"; then
    ok=$((ok+1)); printf '  PASA  %s\n' "2-septies: declarado sin motivo: PARA"
  else ko=$((ko+1)); printf '  MAL   %s\n' "2-septies: declarado sin motivo: PARA (sale $PT_RC)"; sed 's/^/        /' "$TMP"; fi
  rm -f "$PT_ARBOL/_spec/site.json"
  PT_SUBIR=1 pt_corre "/ /podada/"
  if [ "$PT_RC" = 1 ] && grep -q "podada/index.html · FALLO  PT-09 .*tiene que salir en Google" "$TMP" && grep -q "se declara en" "$TMP" && ! grep -q "fuera del indice, declaradas" "$TMP"; then
    ok=$((ok+1)); printf '  PASA  %s\n' "2-septies: sin declarar: PARA, y dice donde se declara (no en el accepted.conf)"
  else ko=$((ko+1)); printf '  MAL   %s\n' "2-septies: sin declarar: PARA, y dice donde se declara (sale $PT_RC)"; sed 's/^/        /' "$TMP"; fi
  rm -rf "$PT_ARBOL/podada" "$PT_ARBOL/_spec"
  # Desde el 19-nov el bloque para, pero solo en un sitio: un exit, y solo con --subir.
  PT_EXITS="$(grep -vE '^[[:space:]]*#' "$PT_BLOQUE" | grep -cE '(^|[^_a-z])exit([^_a-z]|$)')"
  if [ "$PT_EXITS" = 1 ] && grep -B3 -E '^[[:space:]]*exit 1$' "$PT_BLOQUE" | grep -q 'if \[ "\$SUBIR" = 1 \]'; then
    ok=$((ok+1)); printf '  PASA  %s\n' "2-septies: un solo exit, dentro de --subir"
  else ko=$((ko+1)); printf '  MAL   %s\n' "2-septies: un solo exit, dentro de --subir ($PT_EXITS exits)"; fi
  rm -rf "$PT_BLOQUE" "$PT_ARBOL" "$PT_ANOTA"
fi

# ── 2-octies (14-nov-2026): la revision de lo que sube; desde el 21-nov un FALTA para el --subir ─
#    Los bytes reales del bloque. arbol_huellas y REVISION_CMD son dobles: el
#    doble del comando escribe la lista que recibe, y asi se ve que la puerta le
#    pasa lo que cambia y nada mas. En ROJO contra la puerta de antes: no tenia el
#    bloque (MAL abajo).
RV_A=$(grep -n '^# >>> revision-de-lo-que-sube' "$PUERTA" | head -1 | cut -d: -f1)
RV_B=$(grep -n '^# <<< revision-de-lo-que-sube' "$PUERTA" | head -1 | cut -d: -f1)
if [ -z "${RV_A:-}" ] || [ -z "${RV_B:-}" ] || [ "$RV_A" -ge "$RV_B" ]; then
  ko=$((ko+1)); printf '  MAL   %s\n' "2-octies: no encuentro el bloque revision-de-lo-que-sube en $PUERTA"
else
  RV_BLOQUE="$(mktemp -t bloquerv-XXXXXXXX)"; sed -n "${RV_A},${RV_B}p" "$PUERTA" > "$RV_BLOQUE"
  # La funcion real de los receptores (26-dic), si la puerta la tiene: la de antes no la tenia y sus casos salen MAL.
  RV_FUNC="$(mktemp -t funcrv-XXXXXXXX)"; sed -n '/^receptores_huellas() {/,/^}/p' "$PUERTA" > "$RV_FUNC"
  RV_DIR="$(mktemp -d -t revision-XXXXXXXX)"
  printf '%s\n' '# huellas-v2 (html sin sellos ?v=)' 'aaaa1111 10 index.html' 'bbbb2222 20 b.html' 'cccc3333 30 s.css' > "$RV_DIR/ant"
  RV_DOBLE="$RV_DIR/doble.sh"
  printf '%s\n' '#!/usr/bin/env bash' 'while [ $# -gt 0 ]; do case "$1" in --cambiados) cp "$2" "${RV_COPIA:?}"; shift ;; esac; shift; done' 'printf "%s\n" "${RV_DICE:-REVISOR: PASA · todo}"' > "$RV_DOBLE"
  rv_corre() { ( REPO="$RV_DIR"; REDIR="${RV_REDIR:-0}"; SUBIR="${RV_SUBIR:-0}"; CONF="deploy.conf"; SITIO="https://x.test"
                 HUELLAS_ANT="${RV_ANT-$RV_DIR/ant}"; HUELLAS_VERSION='# huellas-v2 (html sin sellos ?v=)'; REF="$RV_DIR"
                 arbol_huellas() { printf '%s\n' 'aaaa1111 10 index.html' 'bbbb9999 20 b.html' 'cccc3333 30 s.css' 'dddd4444 40 nueva.html'; }
                 no_aplica() { echo "  $1 · NO APLICA"; }
                 [ -s "$RV_FUNC" ] && . "$RV_FUNC"
                 export RV_COPIA="$RV_DIR/recibida" RV_DICE; . "$RV_BLOQUE" ) > "$TMP" 2>&1; RV_RC=$?; }
  rv_espera() {
    local bien=1
    [ -n "$2" ] && ! grep -q -- "$2" "$TMP" && bien=0
    [ -n "$3" ] &&   grep -q -- "$3" "$TMP" && bien=0
    if [ "$bien" = 1 ]; then ok=$((ok+1)); printf '  PASA  %s\n' "$1"
    else ko=$((ko+1)); printf '  MAL   %s\n' "$1"; sed 's/^/        /' "$TMP"; fi
  }
  REVISION_CMD="" rv_corre
  rv_espera "2-octies: sin REVISION_CMD es NO MEDIDO, dicho" "sin REVISION_CMD" "AVISO:"
  REVISION_CMD="bash $RV_DOBLE" RV_ANT="" rv_corre
  rv_espera "2-octies: sin huellas de la subida anterior es NO MEDIDO" "sin huellas" "fichero(s) cambian"
  rm -f "$RV_DIR/recibida"; REVISION_CMD="bash $RV_DOBLE" rv_corre
  rv_espera "2-octies: con el comando, la puerta dice cuantos cambian (2 de 4)" "2 fichero(s) cambian" ""
  if [ "$(tr '\n' ' ' < "$RV_DIR/recibida" 2>/dev/null)" = "b.html nueva.html " ]; then ok=$((ok+1)); printf '  PASA  %s\n' "2-octies: al comando le llega lo que cambia y lo nuevo, nada mas"
  else ko=$((ko+1)); printf '  MAL   %s · recibio: %s\n' "2-octies: al comando le llega lo que cambia y lo nuevo, nada mas" "$(tr '\n' ' ' < "$RV_DIR/recibida" 2>/dev/null)"; fi
  rv_espera "2-octies: un PASA se ensena y no avisa" "REVISOR: PASA" "sin un veredicto que los cubra"
  RV_DICE="REVISOR: FALTA · 1 de 2 sin veredicto: b.html" REVISION_CMD="bash $RV_DOBLE" rv_corre
  rv_espera "2-octies: un FALTA en ensayo se dice, con lo que lo arregla, y sigue" "con --subir, la puerta pararia aqui" "NO SUBO"
  [ "$RV_RC" = 0 ] && { ok=$((ok+1)); printf '  PASA  %s\n' "2-octies: el ensayo con FALTA sale con 0"; } || { ko=$((ko+1)); printf '  MAL   %s · rc=%s\n' "2-octies: el ensayo con FALTA sale con 0" "$RV_RC"; }
  # 21-nov-2026 · BLOQUEA. En ROJO contra la puerta del 14-nov (solo avisaba y seguia con 0).
  RV_SUBIR=1 RV_DICE="REVISOR: PASA · todo
POD MANAGER: FALTA · 1 de 2 sin veredicto: b.html" REVISION_CMD="bash $RV_DOBLE" rv_corre
  rv_espera "2-octies: con --subir, un FALTA (aunque sea solo del Pod Manager) para antes de subir" "NO SUBO: hay ficheros sin su veredicto" ""
  [ "$RV_RC" = 1 ] && { ok=$((ok+1)); printf '  PASA  %s\n' "2-octies: con --subir y FALTA, sale con 1"; } || { ko=$((ko+1)); printf '  MAL   %s · rc=%s\n' "2-octies: con --subir y FALTA, sale con 1" "$RV_RC"; }
  RV_SUBIR=1 RV_DICE="REVISOR: PASA · todo
POD MANAGER: PASA · todo" REVISION_CMD="bash $RV_DOBLE" rv_corre
  rv_espera "2-octies: con --subir y los dos PASA, sigue" "POD MANAGER: PASA" "NO SUBO"
  [ "$RV_RC" = 0 ] && { ok=$((ok+1)); printf '  PASA  %s\n' "2-octies: con --subir y los dos PASA, sale con 0"; } || { ko=$((ko+1)); printf '  MAL   %s · rc=%s\n' "2-octies: con --subir y los dos PASA, sale con 0" "$RV_RC"; }
  RV_SUBIR=1 RV_DICE="REVISOR: NO MEDIDO (no hay sites/x.test/inbox)
POD MANAGER: NO MEDIDO (no hay sites/x.test/inbox)" REVISION_CMD="bash $RV_DOBLE" rv_corre
  rv_espera "2-octies: con --subir, un NO MEDIDO se dice y no para" "REVISOR: NO MEDIDO" "NO SUBO"
  [ "$RV_RC" = 0 ] && { ok=$((ok+1)); printf '  PASA  %s\n' "2-octies: con --subir y NO MEDIDO, sale con 0"; } || { ko=$((ko+1)); printf '  MAL   %s · rc=%s\n' "2-octies: con --subir y NO MEDIDO, sale con 0" "$RV_RC"; }
  mkdir -p "$RV_DIR/config"; printf 'REVISION_CMD=bash %s\r\n' "$RV_DOBLE" > "$RV_DIR/config/revision.local.conf"
  RV_DICE="" REVISION_CMD="" rv_corre
  rv_espera "2-octies: sin REVISION_CMD en el entorno lo lee de config/revision.local.conf (con CRLF)" "REVISOR: PASA" "sin REVISION_CMD"
  RV_REDIR=1 REVISION_CMD="bash $RV_DOBLE" rv_corre
  rv_espera "2-octies: un arbol de redirecciones no aplica" "NO APLICA" "fichero(s) cambian"
  # 26-dic-2026 · Los receptores. Una subida que solo cambiaba el .htaccess (en _deploy/, fuera del arbol) decia
  #   «0 fichero(s) cambian» y no pedia revisor. En ROJO contra la puerta del 25-dic: sin receptores_huellas, 0 cambian.
  mkdir -p "$RV_DIR/_deploy"
  printf '%s\n' 'PHP_EN_PRODUCCION="_deploy/.htaccess:.htaccess _deploy/contacto.php:contacto.php"' > "$RV_DIR/_deploy/deploy.conf"
  printf 'RewriteEngine On\nHeader set X-Prueba "1"\n' > "$RV_DIR/_deploy/.htaccess"
  printf '<?php echo 1;\n' > "$RV_DIR/_deploy/contacto.php"
  RV_H="$(md5sum < "$RV_DIR/_deploy/.htaccess" | cut -c1-8)"; RV_P="$(md5sum < "$RV_DIR/_deploy/contacto.php" | cut -c1-8)"
  RV_IGUAL="$(printf '%s\n' '# huellas-v2 (html sin sellos ?v=)' 'aaaa1111 10 index.html' 'bbbb9999 20 b.html' 'cccc3333 30 s.css' 'dddd4444 40 nueva.html')"
  printf '%s\n' "$RV_IGUAL" "eeee0000 30 _deploy/.htaccess" "$RV_P 14 _deploy/contacto.php" > "$RV_DIR/ant-rec"
  rm -f "$RV_DIR/recibida"; RV_ANT="$RV_DIR/ant-rec" REVISION_CMD="bash $RV_DOBLE" rv_corre
  rv_espera "2-octies: solo cambia el .htaccess (receptor) y la puerta lo cuenta" "1 fichero(s) cambian" ""
  if [ "$(tr '\n' ' ' < "$RV_DIR/recibida" 2>/dev/null)" = "_deploy/.htaccess " ]; then ok=$((ok+1)); printf '  PASA  %s\n' "2-octies: al comando le llega el .htaccess, y no el receptor que no cambia"
  else ko=$((ko+1)); printf '  MAL   %s · recibio: %s\n' "2-octies: al comando le llega el .htaccess, y no el receptor que no cambia" "$(tr '\n' ' ' < "$RV_DIR/recibida" 2>/dev/null)"; fi
  printf '%s\n' "$RV_IGUAL" "$RV_H 30 _deploy/.htaccess" "$RV_P 14 _deploy/contacto.php" > "$RV_DIR/ant-rec"
  RV_ANT="$RV_DIR/ant-rec" REVISION_CMD="bash $RV_DOBLE" rv_corre
  rv_espera "2-octies: receptores iguales que en la subida anterior, 0 cambian" "0 fichero(s) cambian" "se miden desde la proxima"
  printf '%s\n' "$RV_IGUAL" > "$RV_DIR/ant-rec"
  RV_ANT="$RV_DIR/ant-rec" REVISION_CMD="bash $RV_DOBLE" rv_corre
  rv_espera "2-octies: huellas de antes sin receptores: no se cuentan como nuevos, y se dice" "se miden desde la proxima" "[1-9] fichero(s) cambian"
  if grep -q '{ echo "$HUELLAS_VERSION"; echo "# subida $(date +%Y-%m-%dT%H:%M:%S)"; arbol_huellas; receptores_huellas; }' "$PUERTA"; then ok=$((ok+1)); printf '  PASA  %s\n' "2-octies: las huellas que guarda la subida llevan los receptores"
  else ko=$((ko+1)); printf '  MAL   %s\n' "2-octies: las huellas que guarda la subida llevan los receptores"; fi
  RV_EXITS="$(grep -vE '^[[:space:]]*#' "$RV_BLOQUE" | grep -cE '(^|[^_a-z])exit([^_a-z]|$)')"
  if [ "$RV_EXITS" = 1 ]; then ok=$((ok+1)); printf '  PASA  %s\n' "2-octies: el bloque lleva un solo exit (el del FALTA con --subir)"
  else ko=$((ko+1)); printf '  MAL   %s · %s\n' "2-octies: el bloque lleva un solo exit (el del FALTA con --subir)" "$RV_EXITS"; fi
  rm -rf "$RV_BLOQUE" "$RV_FUNC" "$RV_DIR"
fi

# =============================================================================
#  EL ENSAYO ENTERO, SU RESUMEN Y EL APROBADO (13-dic-2026). Una subida del 7-dic:
#  L1 · se dijo «solo frena el reproductor» con pasos NO MEDIDO, y salieron tres
#       paginas mas: con un NO MEDIDO o cortado, el resumen dice que la lista no esta cerrada.
#  L2 · --subir paro tres veces, ~50 min cada una: exige un ensayo entero del mismo arbol.
#  L3 · una web que lo declara no sube sin el aprobado (palabras literales y commit).
#  Los bytes de la puerta entre sus marcas; git de verdad en un repo de prueba.
# =============================================================================
EA_BLOQUE="$(mktemp -t ensayo-XXXXXXXX)"; EA_DIR="$(mktemp -d -t ensayo-dir-XXXXXXXX)"
A9=$(grep -n '^# >>> ensayo-y-aprobado' "$PUERTA" | head -1 | cut -d: -f1)
B9=$(grep -n '^# <<< ensayo-y-aprobado' "$PUERTA" | head -1 | cut -d: -f1)
if [ -z "${A9:-}" ] || [ -z "${B9:-}" ] || [ "$A9" -ge "$B9" ]; then
  ko=$((ko+1)); echo "  MAL   no encuentro el bloque ensayo-y-aprobado en $PUERTA (marcas movidas o borradas)"
else
  sed -n "${A9},${B9}p" "$PUERTA" > "$EA_BLOQUE"
  ea_si() { # nombre · fichero · lo que TIENE que salir · lo que NO puede salir (cadenas fijas)
    local bien=1
    [ -n "$3" ] && ! grep -qF -- "$3" "$2" && bien=0
    [ -n "$4" ] &&   grep -qF -- "$4" "$2" && bien=0
    if [ "$bien" = 1 ]; then ok=$((ok+1)); printf '  PASA  %s\n' "$1"
    else ko=$((ko+1)); printf '  MAL   %s\n' "$1"; sed 's/^/        /' "$2"; fi
  }
  # ── L1 · el resumen ──
  ea_resumen() { # <log> <rc> -> la salida en $TMP
    ( QA_RECIBOS_DIR="$EA_DIR/recibos"; SITIO="https://x.test"; REPO="$EA_DIR"; REF="$EA_DIR"; HORAS=12; . "$EA_BLOQUE"
      ensayo_resumen "$1" "$2"; echo "ENS:$ENS_COMPLETO:$ENS_PARAN:$ENS_NM" ) > "$TMP" 2>&1
  }
  FIN="  ENSAYO-COMPLETO · la puerta ha recorrido todos sus pasos hasta la subida"
  printf '%s\n' "  1 · el recibo" "  VEREDICTO: PASA" "  3 · subida" "$FIN" > "$EA_DIR/verde.log"
  ea_resumen "$EA_DIR/verde.log" 0
  ea_si "L1: entero, sin paradas ni NO MEDIDO: VERDE" "$TMP" "VERDE: ensayo entero" "NO ESTA CERRADA"
  # 🔴 EL CASO DEL 7-DIC: una parada medida y un paso NO MEDIDO. No es «solo queda» la parada.
  printf '%s\n' "  1 · el recibo" "  1-quater · los gates de navegador sobre el candidato" \
    "    structure-gate  /assets/v/vivo  390px  FALLA" "  (ensayo: con --subir, esto para la subida)" \
    "    measure-screens /precios/  390px  NO MEDIDO (el ancho no coincide o no cargo)" \
    "  🔴 NO MEDIDO NO ES UN APROBADO. Esta web declara URLS_NAVEGADOR" \
    "  2-bis · spec contra arbol: sin MODO_SPEC. NO MEDIDO." "  3 · subida" "$FIN" > "$EA_DIR/nm.log"
  ea_resumen "$EA_DIR/nm.log" 0
  ea_si "L1: con un NO MEDIDO, la lista NO esta cerrada" "$TMP" "ESTA LISTA NO ESTA CERRADA" "Lista cerrada"
  ea_si "L1: con un NO MEDIDO, nunca «solo queda» ni VERDE" "$TMP" "· 1-quater (1)" "VERDE"
  ea_si "L1: los NO MEDIDO, contados por paso (y la cabecera roja no cuenta)" "$TMP" "ENS:1:1:2" ""
  ea_si "L1: el paso del NO MEDIDO se nombra" "$TMP" "· 2-bis (1)" ""
  # 26-dic-2026 · el recuento de un paso no es una linea NO MEDIDO: el 2-septies con su tabla en 0 daba
  #    «NO MEDIDO: 1 linea», y con una pagina sin medir daba 2. ROJO contra la puerta de antes.
  printf '%s\n' "  1 · el recibo" "  2-septies · el marcado de cada pagina, por su tipo" \
    "  3 paginas medidas · 0 con FALLO · 0 aceptadas · 0 NO MEDIDO" "  3 · subida" "$FIN" > "$EA_DIR/pt0.log"
  ea_resumen "$EA_DIR/pt0.log" 0
  ea_si "L1: «· 0 NO MEDIDO» en un recuento no es un NO MEDIDO: VERDE" "$TMP" "ENS:1:0:0" "NO ESTA CERRADA"
  printf '%s\n' "  1 · el recibo" "  2-septies · el marcado de cada pagina, por su tipo" "  NO MEDIDO  otra/index.html: no esta en el arbol" \
    "  3 paginas medidas · 0 con FALLO · 0 aceptadas · 1 NO MEDIDO" "  3 · subida" "$FIN" > "$EA_DIR/pt1.log"
  ea_resumen "$EA_DIR/pt1.log" 0
  ea_si "L1: una pagina NO MEDIDO y su recuento cuentan 1, no 2" "$TMP" "ENS:1:0:1" ""
  # y solo el recuento del 2-septies: una linea de otro paso con «N NO MEDIDO» dentro es un NO MEDIDO de verdad
  printf '%s\n' "  1 · el recibo" "  2-octies · revision" \
    "  ENSAYO rama: AVISO · 5 dentro · 1 FUERA · 4 NO MEDIDO de los APROBADO del dia: a.md (NO MEDIDO)" "  3 · subida" "$FIN" > "$EA_DIR/oct.log"
  ea_resumen "$EA_DIR/oct.log" 0
  ea_si "L1: una linea de otro paso con «· 4 NO MEDIDO» cuenta (no es el recuento del 2-septies)" "$TMP" "ENS:1:0:1" "VERDE"
  # cortado: sin la marca del final, con rc 1, en el 1-quater
  head -4 "$EA_DIR/nm.log" > "$EA_DIR/corte.log"
  ea_resumen "$EA_DIR/corte.log" 1
  ea_si "L1: un ensayo cortado lo dice, con su paso" "$TMP" "Recorrido: CORTADO (salio con 1 en el paso 1-quater)" "Recorrido: ENTERO"
  ea_si "L1: un ensayo cortado no es una lista cerrada, aunque no lleve NO MEDIDO" "$TMP" "el ensayo no ha llegado al final" "Lista cerrada"
  # la marca sola no basta: con rc distinto de 0 no es entero
  ea_resumen "$EA_DIR/verde.log" 1
  ea_si "L1: con la marca pero rc 1, no es entero" "$TMP" "ENS:0:" "VERDE"
  printf '%s\n' "  1 · el recibo" "  2-octies · revision" "  (ensayo: con --subir, la puerta pararia aqui)" "  3 · subida" "$FIN" > "$EA_DIR/para.log"
  ea_resumen "$EA_DIR/para.log" 0
  ea_si "L1: entero y todo medido, con una parada: lista cerrada (no VERDE)" "$TMP" "Lista cerrada" "VERDE"
  # ── L2 · el ensayo entero del mismo arbol ──
  ea_l2() { # <ENS_COMPLETO> <hash antes> <hash despues> <hash de hoy> <ahora> -> $TMP · EA_RC del exige
    ( QA_RECIBOS_DIR="$EA_DIR/recibos"; SITIO="https://x.test"; REPO="$EA_DIR"; REF="$EA_DIR"; HORAS=12; . "$EA_BLOQUE"
      ENS_COMPLETO="$1"; ENS_PARAN=0; ENS_NM=0
      [ "$2" = - ] || ensayo_apunta "$2" "$3"
      ensayo_exige "$4" "$5"; r=$?; echo "EXIGE:$r · $ENS_NOTA" ) > "$TMP" 2>&1
  }
  AHORA="$(date +%s)"
  ea_l2 1 - - aaaa "$AHORA"
  ea_si "L2: sin ningun ensayo apuntado, --subir no sube" "$TMP" "EXIGE:1 · no hay ningun ensayo entero" ""
  ea_l2 0 aaaa aaaa aaaa "$AHORA"
  ea_si "L2: un ensayo cortado no se apunta" "$TMP" "no ha llegado al final" "EXIGE:0"
  ea_l2 1 aaaa bbbb bbbb "$AHORA"
  ea_si "L2: un arbol que cambia durante el ensayo no se apunta" "$TMP" "el arbol ha cambiado mientras corria" "EXIGE:0"
  ea_l2 1 aaaa aaaa aaaa "$AHORA"
  ea_si "L2: ensayo entero del mismo arbol: --subir sigue" "$TMP" "EXIGE:0 · ensayo entero de este arbol" ""
  ea_l2 1 - - cccc "$AHORA"
  ea_si "L2: el ensayo de otro arbol no vale" "$TMP" "EXIGE:1 · el ultimo ensayo entero fue de otro arbol" ""
  ea_l2 1 - - aaaa "$(( AHORA + 13 * 3600 ))"
  ea_si "L2: un ensayo de mas de --horas no vale" "$TMP" "h, mas de 12" "EXIGE:0"
  # y en la puerta: el ensayo se resume y se apunta; --subir lo exige ANTES del paso 1 (no a los 50 min)
  EA_L2="$(grep -n '0-quater · el ensayo entero de este arbol' "$PUERTA" | head -1 | cut -d: -f1)"
  EA_P1="$(grep -n 'linea; echo "  1 · el recibo"' "$PUERTA" | head -1 | cut -d: -f1)"
  if [ -n "$EA_L2" ] && [ -n "$EA_P1" ] && [ "$EA_L2" -lt "$EA_P1" ] && grep -q 'DEPLOY_ENSAYO_HIJO=1 bash "\$SELF"' "$PUERTA" \
     && grep -q '^  ensayo_resumen "\$ENS_LOG"' "$PUERTA" && grep -q '^  ensayo_apunta "\$ENS_H0"' "$PUERTA" \
     && grep -q '^echo "\$ENSAYO_FIN_MARCA"\|  echo "\$ENSAYO_FIN_MARCA"' "$PUERTA"; then
    ok=$((ok+1)); printf '  PASA  %s\n' "L2: la puerta resume y apunta el ensayo, y --subir lo exige antes del paso 1"
  else ko=$((ko+1)); printf '  MAL   %s (0-quater en %s, paso 1 en %s)\n' "L2: la puerta resume y apunta el ensayo, y --subir lo exige antes del paso 1" "$EA_L2" "$EA_P1"; fi
  # ── L3 · el aprobado ──
  EA_R="$EA_DIR/repo"; mkdir -p "$EA_R/_deploy" "$EA_R/_seo"
  ( cd "$EA_R" && git init -q && git config user.email t@t.test && git config user.name t \
    && printf '<p>uno</p>\n' > index.html && printf 'body{}\n' > estilo.css && printf 'x\n' > _seo/plan.md \
    && git add index.html estilo.css _seo/plan.md && git commit -qm uno ) >/dev/null 2>&1
  EA_C1="$(git -C "$EA_R" rev-parse HEAD)"
  ea_l3() { # <APROBADO_FICHERO> -> $TMP
    ( QA_RECIBOS_DIR="$EA_DIR/recibos"; SITIO="https://x.test"; REPO="$EA_R"; REF="$EA_DIR"; HORAS=12; APROBADO_FICHERO="$1"; . "$EA_BLOQUE"
      arbol_lista() { printf '%s\n' index.html estilo.css; }
      aprobado_juzga; r=$?; echo "APROB:$r · $APROB_NOTA" ) > "$TMP" 2>&1
  }
  AP="$EA_R/_deploy/aprobado.md"
  ea_l3 ""
  ea_si "L3: una web que no lo declara no lo necesita" "$TMP" "APROB:0" ""
  ea_l3 _deploy/aprobado.md
  ea_si "L3: sin el fichero, no" "$TMP" "APROB:1 · no existe _deploy/aprobado.md" ""
  printf 'COMMIT: %s\n' "$EA_C1" > "$AP"; ea_l3 _deploy/aprobado.md
  ea_si "L3: sin las palabras, no" "$TMP" "APROB:1 · _deploy/aprobado.md no trae las palabras" ""
  printf 'PALABRAS: si, subelo esta noche\nCOMMIT: %s\n' "$EA_C1" > "$AP"; ea_l3 _deploy/aprobado.md
  ea_si "L3: unas palabras sin «» (no literales), no" "$TMP" "no trae las palabras" "APROB:0"
  printf 'PALABRAS: «si, subelo esta noche»\n' > "$AP"; ea_l3 _deploy/aprobado.md
  ea_si "L3: sin el commit, no" "$TMP" "no cita el commit aprobado" "APROB:0"
  printf 'PALABRAS: «si, subelo esta noche»\nCOMMIT: 0123456789abcdef\n' > "$AP"; ea_l3 _deploy/aprobado.md
  ea_si "L3: un commit que no existe, no" "$TMP" "no existe en el repo" "APROB:0"
  printf 'PALABRAS: «si, subelo esta noche»\r\nCOMMIT: %s\r\n' "$EA_C1" > "$AP"; ea_l3 _deploy/aprobado.md
  ea_si "L3: palabras y commit, y el arbol es ese commit: vale (tambien con CRLF)" "$TMP" "APROB:0 · aprobado: commit ${EA_C1:0:9}" ""
  ( cd "$EA_R" && printf 'y\n' >> _seo/plan.md && git commit -qam plan ) >/dev/null 2>&1; ea_l3 _deploy/aprobado.md
  ea_si "L3: lo que cambia despues fuera del arbol (_seo/) no lo invalida" "$TMP" "APROB:0" ""
  printf '<p>dos</p>\n' > "$EA_R/index.html"; ea_l3 _deploy/aprobado.md
  ea_si "L3: un fichero del arbol sin commitear despues del aprobado, no" "$TMP" "APROB:1 · 1 fichero(s) del arbol cambian despues del commit aprobado" ""
  ( cd "$EA_R" && git commit -qam dos ) >/dev/null 2>&1; ea_l3 _deploy/aprobado.md
  ea_si "L3: un fichero del arbol commiteado despues del aprobado, no" "$TMP" "index.html" "APROB:0"
  # y en la puerta: L3 va antes del paso 1, y con --subir no arranca
  EA_L3="$(grep -n '0-quater · el aprobado' "$PUERTA" | head -1 | cut -d: -f1)"
  if [ -n "$EA_L3" ] && [ -n "$EA_P1" ] && [ "$EA_L3" -lt "$EA_P1" ] && grep -q 'NO ARRANCO: sin aprobado' "$PUERTA"; then
    ok=$((ok+1)); printf '  PASA  %s\n' "L3: la puerta juzga el aprobado antes del paso 1 y, con --subir, no arranca"
  else ko=$((ko+1)); printf '  MAL   %s\n' "L3: la puerta juzga el aprobado antes del paso 1 y, con --subir, no arranca"; fi
fi
rm -rf "$EA_BLOQUE" "$EA_DIR"

# =============================================================================
#  LA DIRECCION QUE SIRVE PRODUCCION (15-dic-2026): /terms daba 404, la pagina vive en
#  /terms.html, y la puerta comparaba la pieza con «Page not found». curl se finge con una tabla.
# =============================================================================
RS_BLOQUE="$(mktemp -t rutaserv-XXXXXXXX)"; RS_R="$(mktemp -d -t rutarepo-XXXXXXXX)"
A4=$(grep -n '^# >>> ruta-servida' "$PUERTA" | head -1 | cut -d: -f1)
B4=$(grep -n '^nav_corre()' "$PUERTA" | head -1 | cut -d: -f1)
C4=$(awk -v d="${B4:-0}" 'NR>d && /^}/ { print NR; exit }' "$PUERTA")
if [ -z "${A4:-}" ] || [ -z "${B4:-}" ] || [ -z "${C4:-}" ] || [ "$A4" -ge "$B4" ]; then
  ko=$((ko+1)); echo "  MAL   no encuentro el bloque ruta-servida en $PUERTA (marcas movidas o borradas)"
else
  sed -n "${A4},${C4}p" "$PUERTA" > "$RS_BLOQUE"
  mkdir -p "$RS_R/repo/sub" "$RS_R/o"; : > "$RS_R/repo/terms.html"; : > "$RS_R/repo/nueva.html"; : > "$RS_R/repo/contact.html"; : > "$RS_R/repo/caida.html"
  rs_red() {
    curl() { case "${!#}" in */terms|*/nueva|*/nueva.html|*/sin-fichero|*/ausente.html) printf 404 ;; */caida) printf 503 ;; */muro) printf 403 ;; *) printf 200 ;; esac; }
    arbol_lista() { ( cd "$REPO" && find . -name '*.html' | sed 's#^\./##' ); }
  }
  rs_caso() { # nombre · NAV_ENV · ruta · la URL que TIENE que medirse · 1 si lleva la nota
    local got nota
    rm -f "$RS_R"/o/*
    ( REPO="$RS_R/repo"; SITIO="https://x.test/"; NAV_ENV="$2"; NAV_PARALELO=2; NAV_CFG=""; MARCA_CFG=""; BOTONES_CFG=""
      . "$RS_BLOQUE"; rs_red
      nav_mide() { echo "URL $2" > "$1"; }
      printf '1 %s structure-gate.js 1298 720 c\n2 %s mobile-gate.js 390 844 c\n' "$3" "$3" > "$RS_R/lista"
      nav_corre "$RS_R/o" "$RS_R/lista" )
    got="$(grep -h '^URL ' "$RS_R"/o/1.out "$RS_R"/o/2.out 2>/dev/null | sort -u | tr '\n' ' ')"; nota="$(grep -hc '^NAV-NOTA: medida en ' "$RS_R"/o/2.out 2>/dev/null)"
    if [ "$got" = "URL $4 " ] && [ "${nota:-0}" = "$5" ]; then ok=$((ok+1)); printf '  PASA  %s\n' "$1"
    else ko=$((ko+1)); printf '  MAL   %s\n        sale: %s(nota %s)\n' "$1" "$got" "$nota"; fi
  }
  # 🔴 EL CASO: produccion solo tiene /terms.html. Se mide ahi, y se dice.
  rs_caso "ruta: /terms da 404 y /terms.html 200: se mide /terms.html, con su nota" "" /terms "https://x.test/terms.html" 1
  # LOS ROJOS: lo que no es ese caso no cambia de direccion
  rs_caso "ruta: el candidato no pregunta a produccion" "GATE_CANDIDATO=a " /terms "https://x.test/terms" 0
  rs_caso "ruta: una pagina nueva (404 en las dos) se queda" "" /nueva "https://x.test/nueva" 0
  rs_caso "ruta: un host con URLs limpias se queda" "" /contact "https://x.test/contact" 0
  rs_caso "ruta: un 503 no es un 404" "" /caida "https://x.test/caida" 0
  rs_caso "ruta: sin fichero en el arbol no se inventa un .html" "" /sin-fichero "https://x.test/sin-fichero" 0
  rs_caso "ruta: una carpeta (con barra) no se pregunta" "" /sub/ "https://x.test/sub/" 0
  # 29-dic-2026 · COMO LA ENLAZA LA WEB. /suave contesta 200 con una pagina de relleno y /muro 403: ninguna
  #    da 404, asi que se media ahi, donde no llega nadie. La web solo enlaza los .html. Y al reves, una web
  #    de rutas limpias se queda en la limpia, tambien si un enlace viejo lleva .html.
  mkdir -p "$RS_R/repo/guias"
  for f in suave muro limpia ambas rel comentada fuera ausente absoluta; do : > "$RS_R/repo/$f.html"; done
  cat > "$RS_R/repo/index.html" <<'HTML'
<a class="x" href="/suave.html?de=pie#a">s</a> <a href='muro.html'>m</a> <a href="/limpia">l</a> <a href="/ambas">a</a>
<a href="/ambas.html">a</a> <!-- <a href="/comentada.html">c</a> --> <a href="https://otra.test/fuera.html">f</a>
<a href="/ausente.html">n</a> <a href="https://www.x.test/absoluta.html">z</a> <a href="mailto:a@b.test">x</a>
HTML
  echo '<a href="../rel.html">r</a>' > "$RS_R/repo/guias/uno.html"
  rs_caso "enlazada: la web enlaza /suave.html y /suave da 200 (relleno): se mide /suave.html" "" /suave "https://x.test/suave.html" 1
  rs_caso "enlazada: con un 403 en la ruta corta, tambien" "" /muro "https://x.test/muro.html" 1
  rs_caso "enlazada: un enlace relativo (../rel.html) cuenta" "" /rel "https://x.test/rel.html" 1
  rs_caso "enlazada: un enlace absoluto a este host cuenta" "" /absoluta "https://x.test/absoluta.html" 1
  rs_caso "enlazada: rutas limpias, se queda en la limpia" "" /limpia "https://x.test/limpia" 0
  rs_caso "enlazada: si enlaza las dos, se queda en la limpia" "" /ambas "https://x.test/ambas" 0
  rs_caso "enlazada: un enlace comentado no cuenta" "" /comentada "https://x.test/comentada" 0
  rs_caso "enlazada: un enlace a otro host no cuenta" "" /fuera "https://x.test/fuera" 0
  rs_caso "enlazada: si el .html no da 200, no se cambia" "" /ausente "https://x.test/ausente" 0
  rs_caso "enlazada: el candidato tampoco cambia" "GATE_CANDIDATO=a " /suave "https://x.test/suave" 0
  # y los formularios, que iban por su cuenta y no preguntaban: /terms da 404
  rs_form() { # nombre · ruta · URL esperada
    local got; rm -f "$RS_R"/o/*
    ( REPO="$RS_R/repo"; SITIO="https://x.test/"; NAV_ENV=""; . "$RS_BLOQUE"; rs_red
      nav_mide() { echo "URL $2 $3 $4 $5 $6" > "$1"; }
      nav_formulario "$RS_R/o/f.out" "$2" 390 844 ) 2>/dev/null
    got="$(grep -h '^URL ' "$RS_R/o/f.out" 2>/dev/null)"
    if [ "$got" = "URL $3 forms-gate.js 390 844 {\"exigeFormulario\":true}" ]; then ok=$((ok+1)); printf '  PASA  %s\n' "$1"
    else ko=$((ko+1)); printf '  MAL   %s\n        sale: %s\n' "$1" "$got"; fi
  }
  rs_form "formulario: en una web sin rutas limpias se mide en su .html" /terms "https://x.test/terms.html"
  rs_form "formulario: en una de rutas limpias, en la limpia" /contact "https://x.test/contact"
  if grep -q 'nav_formulario "$NAV_DIR/' "$PUERTA" && ! grep -q 'nav_mide .*"${SITIO%/}$r" forms-gate' "$PUERTA"; then
    ok=$((ok+1)); echo "  PASA  formulario: el paso 6 usa nav_formulario"
  else ko=$((ko+1)); echo "  MAL   formulario: el paso 6 sigue pidiendo la ruta sin preguntar"; fi
fi
rm -rf "$RS_BLOQUE" "$RS_R"

# =============================================================================
#  2-ter: LA PAGINA PUBLICADA DE CADA FICHERO (29-dic-2026). Un host de rutas limpias contesta 301 en
#  /otra.html: la puerta probaba /otra.html/ y contaba la pagina como NUEVA, sin comparar su texto.
# =============================================================================
TB_BLOQUE="$(mktemp -t textobaja-XXXXXXXX)"; TB_D="$(mktemp -d -t textod-XXXXXXXX)"
A5=$(grep -n '^# >>> texto-baja' "$PUERTA" | head -1 | cut -d: -f1)
B5=$(grep -n '^# <<< texto-baja' "$PUERTA" | head -1 | cut -d: -f1)
if [ -z "${A5:-}" ] || [ -z "${B5:-}" ] || [ "$A5" -ge "$B5" ]; then
  ko=$((ko+1)); echo "  MAL   no encuentro el bloque texto-baja en $PUERTA (marcas movidas o borradas)"
else
  sed -n "${A5},${B5}p" "$PUERTA" > "$TB_BLOQUE"
  tb_caso() { # nombre · fichero del arbol · las rutas que dan 200, entre espacios · la que TIENE que bajarse, o NUEVA
    local got
    rm -rf "$TB_D"; mkdir -p "$TB_D"
    got="$( SITIO="https://x.test"; . "$TB_BLOQUE"
      curl() { local a u="${!#}" o=""; while [ $# -gt 1 ]; do [ "$1" = -o ] && o="$2"; shift; done
               a="${u#https://x.test}"; mkdir -p "$(dirname "$o")"; echo "$a" > "$o"
               case "$TB_200" in *" $a "*) printf 200 ;; *) printf 301 ;; esac; }
      TB_200=" $3 "; if texto_baja "$2" "$TB_D"; then cat "$TB_D/$2"; else echo NUEVA; fi )"
    if [ "$got" = "$4" ] && [ -z "$(find "$TB_D" -name '*.tmp')" ]; then ok=$((ok+1)); printf '  PASA  %s\n' "$1"
    else ko=$((ko+1)); printf '  MAL   %s\n        sale: %s\n' "$1" "$got"; fi
  }
  tb_caso "2-ter: rutas limpias (/otra.html da 301): se baja /otra" otra.html "/otra" "/otra"
  tb_caso "2-ter: sin rutas limpias: se baja /otra.html" otra.html "/otra.html" "/otra.html"
  tb_caso "2-ter: una carpeta con barra" sub/index.html "/sub/" "/sub/"
  tb_caso "2-ter: una carpeta sin barra" sub/index.html "/sub" "/sub"
  tb_caso "2-ter: la portada" index.html "/" "/"
  tb_caso "2-ter: una pagina que no esta publicada sigue siendo NUEVA" nueva.html "/otra" "NUEVA"
fi
rm -rf "$TB_BLOQUE" "$TB_D"

# =============================================================================
#  --retirar, LA PUERTA ENTERA CONTRA UN DOCROOT DE VERDAD (29-dic-2026)
#  Un fichero retirado que tiene una redireccion 301 encima. El servidor de prueba da los 301 de
#  _redir.txt antes de mirar el disco, como Caddy o un .htaccess, y el subidor de prueba mueve
#  ficheros y dice que hay en el disco. Cada caso mira el DISCO, no solo lo que dice la puerta.
# =============================================================================
RT_REPO="$(mktemp -d -t retrepo-XXXXXXXX)"; RT_COPIAS="$(mktemp -d -t retcopias-XXXXXXXX)"; RT_REC="$(mktemp -d -t retrec-XXXXXXXX)"
mkdir -p "$RT_REPO/_deploy"; echo '<h1>hoy</h1>' > "$RT_REPO/index.html"
cat > "$RT_REPO/_deploy/subidor.sh" <<'SUBIDOR'
#!/usr/bin/env bash
# de prueba: --retirar LISTA (con --ensayo delante, en seco) y --comprobar-retirado LISTA
set -u; seco=0; [ "${1:-}" = --ensayo ] && { seco=1; shift; }
case "${1:-}" in
  --comprobar-retirado) [ "${RT_CIEGO:-0}" = 1 ] && exit 1
    # RT_MIENTE: antes dice PRESENTE; tras --retirar, AUSENTE, sin haberlo movido
    if [ "${RT_MIENTE:-0}" = 1 ]; then [ -e "$RT_COPIAS/hecho" ] && d=AUSENTE || d=PRESENTE; sed "s/^/$d /" "$2"; exit 0; fi
    while IFS= read -r f; do if [ -e "$RT_DOC/$f" ] && [ "${RT_CALLA:-0}" != 1 ]; then echo "PRESENTE $f"; elif [ ! -e "$RT_DOC/$f" ]; then echo "AUSENTE $f"; fi; done < "$2" ;;
  --retirar) [ "${RT_MIENTE:-0}" = 1 ] && { : > "$RT_COPIAS/hecho"; exit 0; }
    while IFS= read -r f; do echo "mover $f"; [ "$seco" = 1 ] || [ "${RT_NO_MUEVE:-0}" = 1 ] || { mkdir -p "$RT_COPIAS/$(dirname "$f")"; mv "$RT_DOC/$f" "$RT_COPIAS/$f"; }; done < "$2" ;;
  *) echo "SUBIRIA EL ARBOL"; : > "$RT_COPIAS/HA-SUBIDO" ;;
esac
SUBIDOR
export RT_DOC="$DIR" RT_COPIAS
rt_pon() { # <lineas extra de deploy.conf> · deja el docroot y la lista como al empezar
  rm -rf "$DIR/vieja" "$DIR/suelta.html" "$DIR/nueva" "$RT_COPIAS"/*; mkdir -p "$DIR/vieja" "$DIR/nueva"
  echo '<h1>vieja</h1>' > "$DIR/vieja/index.html"; echo '<h1>suelta</h1>' > "$DIR/suelta.html"; echo '<h1>nueva</h1>' > "$DIR/nueva/index.html"
  printf 'vieja/ 301 /nueva/\nvieja/index.html 301 /nueva/\n' > "$DIR/_redir.txt"
  echo 'vieja/index.html' > "$RT_REPO/_deploy/.retirar.txt"
  printf 'SITIO=%s\nSUBIDA=_deploy/subidor.sh\nSUBIDA_ENSAYO=1\n%s\n' "$SITIO" "$1" > "$RT_REPO/_deploy/deploy.conf"
}
rt_caso() { # nombre · --subir o nada · rc · lo que TIENE que salir · lo que NO puede salir · 1 si el fichero sigue en el docroot
  local rc bien=1 esta=0
  # un padre vivo y recibos propios: la puerta no toca el historial de nadie
  QA_RECIBOS_DIR="$RT_REC" bash "$PUERTA" "$RT_REPO" --retirar $2 > "$TMP" 2>&1; rc=$?
  [ -e "$DIR/vieja/index.html" ] && esta=1
  [ "$rc" = "$3" ] || bien=0
  [ "$esta" = "$6" ] || bien=0
  [ -e "$RT_COPIAS/HA-SUBIDO" ] && bien=0
  [ -n "$4" ] && ! grep -qF -- "$4" "$TMP" && bien=0
  [ -n "$5" ] &&   grep -qF -- "$5" "$TMP" && bien=0
  if [ "$bien" = 1 ]; then ok=$((ok+1)); printf '  PASA  %s\n' "$1"
  else ko=$((ko+1)); printf '  MAL   %s (rc %s, en el disco %s)\n' "$1" "$rc" "$esta"; tail -12 "$TMP" | sed 's/^/        /'; fi
}
RT_DEC='REDIRIGIDOS="vieja/index.html=/nueva/"'
# 🔴 EL CASO: con el 301 declarado se quita, y se sabe que se ha quitado
rt_pon "$RT_DEC"; rt_caso "301 declarado: en seco lo dice y no lo toca" "" 0 "se retira" "RECHAZADA" 1
rt_pon "$RT_DEC"; rt_caso "301 declarado: se retira, y el disco lo confirma" --subir 0 "RESULTADO OK: 1 retirado" "SIGUE" 0
rt_pon 'REDIRECTED="vieja/index.html=/nueva/"'; rt_caso "301 declarado con la clave en ingles" --subir 0 "RESULTADO OK: 1 retirado" "" 0
rt_pon "$RT_DEC"; rm "$DIR/vieja/index.html"; rt_caso "301 declarado y ya fuera del disco: nada que hacer" --subir 0 "ya no esta en el disco" "RESULTADO" 0
rt_pon "$RT_DEC"; echo 'vieja/ 301 /nueva/' > "$DIR/_redir.txt"; : > "$RT_COPIAS/hecho"; RT_MIENTE=1 rt_caso "dice AUSENTE desde el principio y se sigue sirviendo: no se da por hecho" --subir 1 "dice AUSENTE y el sitio contesta 200" "nada que hacer" 1
# LOS ROJOS: nada de esto puede salir como retirado
rt_pon ""; rt_caso "301 SIN declarar: sigue pidiendo un 4xx" --subir 1 "SIGUE en el origen" "RESULTADO OK" 0
rt_pon 'REDIRIGIDOS="vieja/index.html=/otra/"'; rt_caso "declarado a otro destino que el que da el sitio: no se toca" --subir 1 "RECHAZADA (el 301 declarado" "RESULTADO OK" 1
rt_pon "$RT_DEC"; printf 'vieja/ 302 /nueva/\nvieja/index.html 302 /nueva/\n' > "$DIR/_redir.txt"; rt_caso "un 302 no vale: no se toca" --subir 1 "302" "RESULTADO OK" 1
rt_pon "$RT_DEC"; rm "$DIR/_redir.txt"; rt_caso "declarado, pero el sitio sirve el fichero (200): no se toca" --subir 1 "contesta 200" "RESULTADO OK" 1
rt_pon "$RT_DEC"; echo 'vieja/ 301 /nueva/' > "$DIR/_redir.txt"; rt_caso "la carpeta redirige y /vieja/index.html se sirve a mano: se retira, y despues da 404" --subir 0 "RESULTADO OK: 1 retirado" "SIGUE" 0
rt_pon "$RT_DEC"; echo 'vieja/ 301 /nueva/' > "$DIR/_redir.txt"; RT_MIENTE=1 rt_caso "🔴 el subidor dice AUSENTE y /vieja/index.html se sigue sirviendo" --subir 1 "contesta 200" "RESULTADO OK" 1
rt_pon 'REDIRIGIDOS="vieja/index.html=/vieja/"'; rt_caso "un destino que es la misma direccion: no se toca" --subir 1 "la misma direccion" "RESULTADO OK" 1
rt_pon "$RT_DEC"; RT_NO_MUEVE=1 rt_caso "🔴 el subidor dice que si y NO lo quita: el 301 no lo tapa" --subir 1 "en el disco: PRESENTE" "RESULTADO OK" 1
rt_pon "$RT_DEC"; RT_CIEGO=1 rt_caso "el subidor no puede mirar el disco: NO MEDIDO y no se toca" --subir 1 "NO MEDIDO, no se toca" "RESULTADO OK" 1
rt_pon "$RT_DEC"; RT_CALLA=1 rt_caso "el subidor no dice nada de esa ruta: NO MEDIDO y no se toca" --subir 1 "NO MEDIDO, no se toca" "RESULTADO OK" 1
rt_pon "$RT_DEC"; sed -i 's/--comprobar-retirado/--otra-cosa/' "$RT_REPO/_deploy/subidor.sh"
rt_caso "el subidor no sabe --comprobar-retirado: no se le llama y no se toca" --subir 1 "NO MEDIDO, no se toca" "RESULTADO OK" 1
sed -i 's/--otra-cosa/--comprobar-retirado/' "$RT_REPO/_deploy/subidor.sh"
# y lo que no lleva redireccion sigue igual, con la clave puesta o sin ella
rt_pon "$RT_DEC"; echo 'suelta.html' > "$RT_REPO/_deploy/.retirar.txt"; rt_caso "sin redireccion: se retira y da 4xx, como siempre" --subir 0 "ya no se sirve" "SIGUE" 1
# 4-bis: el mismo fichero, tras una subida que lo retira del arbol
RT_FUN="$(mktemp -t redirdecl-XXXXXXXX)"
A6=$(grep -n '^# >>> redireccion-declarada' "$PUERTA" | head -1 | cut -d: -f1)
B6=$(grep -n '^# <<< redireccion-declarada' "$PUERTA" | head -1 | cut -d: -f1)
if [ -z "${A6:-}" ] || [ -z "${B6:-}" ] || [ "$A6" -ge "$B6" ]; then
  ko=$((ko+1)); echo "  MAL   no encuentro el bloque redireccion-declarada en $PUERTA (marcas movidas o borradas)"
else
  sed -n "${A6},${B6}p" "$PUERTA" > "$RT_FUN"
  rt_4bis() { # nombre · REDIRIGIDOS · si · no · lo que queda en .retirar.txt
    local bien=1 apunta
    rm -f "$RT_REPO/_deploy/.retirar.txt"; echo "vieja/index.html" > "$RET"
    ( REPO="$RT_REPO"; SUBIDA=_deploy/subidor.sh; SUBIDA_ENSAYO=1; REDIRIGIDOS="$2"; LISTA_ANT="$ANT"; RETIRADAS="$RET"; . "$RT_FUN"; . "$BLOQUE" ) > "$TMP" 2>&1
    apunta="$(cat "$RT_REPO/_deploy/.retirar.txt" 2>/dev/null)"
    grep -qF -- "$3" "$TMP" || bien=0
    grep -qF -- "$4" "$TMP" && bien=0
    [ "$apunta" = "$5" ] || bien=0
    if [ "$bien" = 1 ]; then ok=$((ok+1)); printf '  PASA  %s\n' "$1"
    else ko=$((ko+1)); printf '  MAL   %s (apuntado: «%s»)\n' "$1" "$apunta"; sed 's/^/        /' "$TMP"; fi
  }
  rt_pon ""; rt_4bis "4-bis: con su 301 declarado y en el disco, se apunta y no se dice que se sirve" "vieja/index.html=/nueva/" "1 tapado(s) por su 301" "SIGUEN SERVIDOS" "vieja/index.html"
  rt_pon ""; echo 'vieja/ 301 /nueva/' > "$DIR/_redir.txt"; rt_4bis "4-bis: la carpeta redirige pero /vieja/index.html se sirve: en rojo" "vieja/index.html=/nueva/" "SIGUEN SERVIDOS" "tapado(s)" "vieja/index.html"
  rt_pon ""; rt_4bis "4-bis: ni se dice que el destino cuadra" "vieja/index.html=/nueva/" "redirige a" "El destino cuadra" "vieja/index.html"
  rt_pon ""; rm "$DIR/vieja/index.html"; rt_4bis "4-bis: declarado y fuera del disco, cuadra y no se apunta" "vieja/index.html=/nueva/" "El destino cuadra" "SIGUEN SERVIDOS" ""
  rt_pon ""; rt_4bis "4-bis: sin declarar, en rojo como siempre" "" "SIGUEN SERVIDOS" "tapado(s)" "vieja/index.html"
  rt_pon ""; rt_4bis "4-bis: declarado a otro destino, en rojo" "vieja/index.html=/otra/" "SIGUEN SERVIDOS" "tapado(s)" "vieja/index.html"
fi
rm -rf "$RT_REPO" "$RT_COPIAS" "$RT_REC" "$RT_FUN" "$DIR/_redir.txt" "$DIR/vieja" "$DIR/nueva" "$DIR/suelta.html"

rm -f "$TMP" "$VACIO" "$ANT" "$RET"
echo
printf '  %d bien · %d mal\n' "$ok" "$ko"
# 26-sep-2026 · run-all.sh no sabia leer «bien · mal» y contaba este banco como
# PASA con CERO casos («no he sabido leer su recuento»). En DOS lineas y con el
# formato que lee: en una sola, `[0-9]+ +MAL` casaria con el recuento de verdes.
printf '  OK %d\n' "$ok"
printf '  MAL %d\n' "$ko"
[ "$ko" = 0 ]
