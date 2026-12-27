#!/usr/bin/env bash
# =============================================================================
#  tests-door.sh · G11 (lo servido) y deploy.sh (la puerta)
# =============================================================================
#    & "C:\Program Files\Git\bin\bash.exe" "/path/to/web-quality-system/gates/receipt-tests/tests-door.sh"
#
#  🔴 NO TOCA NINGUNA WEB VIVA. Levanta un servidor de pruebas en 127.0.0.1 y
#     mide contra el. Asi se puede probar el caso que importa —«produccion
#     sirve una cosa distinta de la que se midio»— fabricandolo a mano, en vez
#     de esperar a que vuelva a pasar en una web con leads reales.
# =============================================================================
set -u
cd "$(dirname "${BASH_SOURCE[0]}")" || exit 1
REF="$(cd .. && pwd)"
T="${TEMP:-/tmp}/puerta-pruebas-$$"
# Puerto distinto en cada corrida: un puerto fijo ya estaba ocupado por el
# servidor local de otra sesion, y las pruebas midieron esa web durante media
# hora sin dar un solo error. Ver el comentario de test-server.pl.
PUERTO=$(( 8400 + ($$ % 900) ))
# las pruebas NO escriben en el historial de verdad
export QA_RECIBOS_DIR="$T/historial-de-pruebas"
# ni el host de medida de la maquina que corre el banco (21-sep-2026): sin esto,
# con un config/nav-host.local.conf real, el paso 6 conectaria al servidor de verdad
unset NAV_HOST
export NAV_HOST_CONF="$T/no-hay-nav-host.conf"
OK=0; MAL=0

r() { local nombre="$1" esp="$2"; shift 2
  local out rc a sin=() hay=0
  # L2 (13-dic-2026): --subir exige un ensayo entero del mismo arbol. Como haria quien sube, el
  # banco ensaya antes con la misma orden sin --subir; si el ensayo no llega al final, --subir
  # para en 0-quater y lo que el caso espera decir no sale (y el caso falla, que es lo que toca).
  # Lo que prueba L2 en si (sin ensayo, otro arbol, caducado) esta en deploy-tests/tests.sh.
  for a in "$@"; do case "$a" in --subir|--upload) hay=1 ;; *) sin+=("$a") ;; esac; done
  [ "$hay" = 1 ] && [ "${SIN_ENSAYO_PREVIO:-0}" != 1 ] && "${sin[@]}" >/dev/null 2>&1
  out="$("$@" 2>&1)"; rc=$?
  if [ "$rc" = "$esp" ]; then OK=$((OK+1)); printf '  PASA  %-52s (exit %s)\n' "$nombre" "$rc"
  else MAL=$((MAL+1)); printf '  FALLA %-52s (exit %s, esperaba %s)\n' "$nombre" "$rc" "$esp"
       printf '%s\n' "$out" | sed 's/^/          /'; fi
  ULTIMA="$out"; }
contiene() { if printf '%s' "$ULTIMA" | grep -qF -- "$2"; then OK=$((OK+1)); printf '  PASA  %-52s\n' "$1"
  else MAL=$((MAL+1)); printf '  FALLA %-52s (no dice: %s)\n' "$1" "$2"
       printf '%s\n' "$ULTIMA" | sed 's/^/          /'; fi; }
# El espejo (28-sep-2026): lo que la salida NO puede decir. Si lo dice, ensena la
# linea que lo dice, que es lo que hay que leer para saber por que cayo.
no_contiene() { if printf '%s' "$ULTIMA" | grep -qF -- "$2"; then MAL=$((MAL+1)); printf '  FALLA %-52s (y lo dice: %s)\n' "$1" "$2"
       printf '%s\n' "$ULTIMA" | grep -F -- "$2" | sed 's/^/          /'
  else OK=$((OK+1)); printf '  PASA  %-52s\n' "$1"; fi; }

rm -rf "$T"; mkdir -p "$T/repo/_deploy" "$T/repo/sub" "$T/servido"
printf 'portada v1\n'   > "$T/repo/index.html"
printf 'a{color:red}\n' > "$T/repo/styles.css"
printf 'hija\n'         > "$T/repo/sub/index.html"
printf 'notas\n'        > "$T/repo/CLAUDE.md"
cp -r "$T/repo/index.html" "$T/repo/styles.css" "$T/servido/"
mkdir -p "$T/servido/sub"; cp "$T/repo/sub/index.html" "$T/servido/sub/"

# ⚠️ Heredoc SIN comillas a proposito: el puerto cambia en cada corrida y las
#    URLs del `alcance` tienen que ser las de ESTE servidor, o no casan con los
#    ficheros del arbol y el mapeo no prueba nada. Dentro no hay ningun otro
#    `$` ni backtick, que es lo que haria peligrosa la expansion.
cat > "$T/qa-verde.json" <<JSON
{"sitio":"http://127.0.0.1:${PUERTO}","veredicto":"PASA",
 "resumen":{"fallo":0,"aviso":0,"no_verificado":0,"pasa":50},
 "instrumento":{"perl":"5.042002","dom":"qa.json"},
 "alcance":{"sitio_urls":2,"lista_urls":2,"documentos":2,"por_lente":{
  "SEO":{"miradas":2,"urls":["http://127.0.0.1:${PUERTO}","http://127.0.0.1:${PUERTO}/sub"],"nota":""},
  "RENDIMIENTO":{"miradas":1,"urls":["http://127.0.0.1:${PUERTO}"],"nota":"muestra"},
  "ACCESIBILIDAD":{"miradas":2,"urls":["http://127.0.0.1:${PUERTO}","http://127.0.0.1:${PUERTO}/sub"],"nota":""},
  "MEDICION":{"miradas":2,"urls":["http://127.0.0.1:${PUERTO}","http://127.0.0.1:${PUERTO}/sub"],"nota":""},
  "ESTRUCTURA":{"miradas":2,"urls":["http://127.0.0.1:${PUERTO}","http://127.0.0.1:${PUERTO}/sub"],"nota":""}}},
 "comprobaciones":[
  {"lente":"SEO","id":"SEO-01","estado":"PASA","titulo":"t"},
  {"lente":"RENDIMIENTO","id":"REN-01","estado":"PASA","titulo":"t"},
  {"lente":"ACCESIBILIDAD","id":"A11-01","estado":"PASA","titulo":"t"},
  {"lente":"MEDICION","id":"MED-01","estado":"PASA","titulo":"t"},
  {"lente":"ESTRUCTURA","id":"EST-01","estado":"PASA","titulo":"t"}]}
JSON
cat > "$T/qa-rojo.json" <<'JSON'
{"sitio":"http://127.0.0.1:0","veredicto":"FALLA",
 "resumen":{"fallo":1,"aviso":0,"no_verificado":0,"pasa":40},
 "instrumento":{"perl":"5.042002","dom":"qa.json"},
 "comprobaciones":[
  {"lente":"SEO","id":"SEO-01","estado":"PASA","titulo":"t"},
  {"lente":"RENDIMIENTO","id":"REN-01","estado":"PASA","titulo":"t"},
  {"lente":"ACCESIBILIDAD","id":"A11-04","estado":"FALLO","titulo":"contraste"},
  {"lente":"MEDICION","id":"MED-01","estado":"PASA","titulo":"t"},
  {"lente":"ESTRUCTURA","id":"EST-01","estado":"PASA","titulo":"t"}]}
JSON
cat > "$T/qa-nv.json" <<JSON
{"sitio":"http://127.0.0.1:${PUERTO}","veredicto":"PASA",
 "resumen":{"fallo":0,"aviso":0,"no_verificado":2,"pasa":40},
 "instrumento":{"perl":"5.042002","dom":null},
 "alcance":{"sitio_urls":2,"lista_urls":2,"documentos":2,"por_lente":{
  "SEO":{"miradas":2,"urls":["http://127.0.0.1:${PUERTO}","http://127.0.0.1:${PUERTO}/sub"],"nota":""},
  "RENDIMIENTO":{"miradas":1,"urls":["http://127.0.0.1:${PUERTO}"],"nota":"muestra"},
  "ACCESIBILIDAD":{"miradas":2,"urls":["http://127.0.0.1:${PUERTO}","http://127.0.0.1:${PUERTO}/sub"],"nota":""},
  "MEDICION":{"miradas":2,"urls":["http://127.0.0.1:${PUERTO}","http://127.0.0.1:${PUERTO}/sub"],"nota":""},
  "ESTRUCTURA":{"miradas":2,"urls":["http://127.0.0.1:${PUERTO}","http://127.0.0.1:${PUERTO}/sub"],"nota":""}}},
 "comprobaciones":[
  {"lente":"SEO","id":"SEO-01","estado":"PASA","titulo":"t"},
  {"lente":"RENDIMIENTO","id":"REN-01","estado":"PASA","titulo":"t"},
  {"lente":"ACCESIBILIDAD","id":"A11-01","estado":"PASA","titulo":"t"},
  {"lente":"MEDICION","id":"MED-01","estado":"PASA","titulo":"t"},
  {"lente":"ESTRUCTURA","id":"EST-01","estado":"PASA","titulo":"secciones"},
  {"lente":"ESTRUCTURA","id":"EST-06","estado":"NV","titulo":"densidad"},
  {"lente":"ESTRUCTURA","id":"EST-08","estado":"NV","titulo":"grafo"}]}
JSON
# 🔴 EST-01 en PASA se anadio el 13-ago-2026, y no es decoracion. Antes este
#    fixture dejaba la lente ESTRUCTURA con SUS DOS comprobaciones en NV, y con
#    la regla nueva de §18 -«una lente que corrio y no midio nada no es PASA»-
#    el recibo pasa a sellarla NO VERIFICADA y la puerta lo rechaza en el paso 1.
#    Con eso, los bloques 8 y 8-bis dejaban de probar lo suyo: se paraban antes
#    de llegar al `--aun-asi`. El escenario que quieren medir es el REAL -unas
#    cuantas comprobaciones sin mirar dentro de una lente que si midio-, no una
#    lente entera a oscuras, que ya se prueba en tests-coverage.sh.
#    Lo cazo `run-all.sh` en la corrida siguiente al cambio: 7 FALLA.

# ── arrancar el servidor de pruebas y COMPROBAR QUE ES EL MIO ────────────────
#  🔴 No basta con que conteste algo. Un 200 solo dice que ALGUIEN contesta en
#     ese puerto. Se pide un fichero centinela con un valor unico de esta
#     corrida y se comprueba que vuelve ESE valor: si vuelve otra cosa, hay otro
#     servidor delante y todo lo que midieramos despues seria de otra web.
CENTINELA="centinela-$$-$(date +%s)"
printf '%s\n' "$CENTINELA" > "$T/servido/_centinela.txt"
perl "$REF/receipt-tests/test-server.pl" "$T/servido" "$PUERTO" >"$T/srv.log" 2>&1 &
SRV=$!
trap 'kill $SRV 2>/dev/null; rm -rf "$T"' EXIT
sleep 1
RESP="$(curl -sS --max-time 5 "http://127.0.0.1:$PUERTO/_centinela.txt" 2>/dev/null)"
if [ "$RESP" != "$CENTINELA" ]; then
  echo "  NO ARRANCO MI SERVIDOR DE PRUEBAS en el puerto $PUERTO."
  echo "  Pedi el centinela y me contestaron: '${RESP:0:60}'"
  echo "  Log del servidor: $(cat "$T/srv.log" 2>/dev/null)"
  echo "  🔴 Sin esto las pruebas medirian otra web y algunas PASARIAN igual."
  exit 2
fi
echo "  (servidor de pruebas propio verificado en 127.0.0.1:$PUERTO)"
rm -f "$T/servido/_centinela.txt"

echo "==============================================================================="
echo "  G11 Y LA PUERTA · pruebas (contra 127.0.0.1, ninguna web viva)"
echo "==============================================================================="

echo
echo "-- 1 · POSITIVO: lo servido ES lo del recibo ----------------------------------"
perl "$REF/receipt.pl" --escribir --repo "$T/repo" --json "$T/qa-verde.json" \
     --sitio "http://127.0.0.1:$PUERTO" >/dev/null
r "G11 pasa"                                0 perl "$REF/receipt.pl" --servido --repo "$T/repo"
contiene "cuenta los identicos"               "identicos 3"
contiene "0 distintos"                        "distintos 0"

echo
echo "-- 2 · NEGATIVO: produccion sirve OTRA COSA (el caso de site-d) -------------"
# Exactamente el fallo del 10-ago: el arreglo esta en el repo, produccion sirve
# el CSS viejo, y todos los demas gates en verde.
printf 'a{color:blue}\n' > "$T/repo/styles.css"
perl "$REF/receipt.pl" --escribir --repo "$T/repo" --json "$T/qa-verde.json" \
     --sitio "http://127.0.0.1:$PUERTO" >/dev/null
r "G11 lo caza"                             1 perl "$REF/receipt.pl" --servido --repo "$T/repo"
contiene "nombra el fichero"                  "styles.css"
contiene "dice que el md5 no cuadra"          "md5 distinto"
contiene "lo dice claro"                      "PRODUCCION NO SIRVE LO QUE SE MIDIO"

echo
echo "-- 3 · tras «desplegar», G11 vuelve a verde -----------------------------------"
cp "$T/repo/styles.css" "$T/servido/styles.css"
r "ahora si"                                0 perl "$REF/receipt.pl" --servido --repo "$T/repo"

echo
echo "-- 4 · NEGATIVO: un fichero del arbol que no esta subido ----------------------"
printf 'nueva pagina\n' > "$T/repo/nueva.html"
perl "$REF/receipt.pl" --escribir --repo "$T/repo" --json "$T/qa-verde.json" \
     --sitio "http://127.0.0.1:$PUERTO" >/dev/null
r "no lo da por bueno"                      0 perl "$REF/receipt.pl" --servido --repo "$T/repo"
contiene "lo marca como no hallado"           "NO HALLADO nueva.html"
contiene "y avisa de que eso no es aprobar"   "NO he encontrado, y eso NO es un aprobado"
rm "$T/repo/nueva.html"

echo
echo "-- 5 · LA PUERTA: sin deploy.conf --------------------------------------------"
perl "$REF/receipt.pl" --escribir --repo "$T/repo" --json "$T/qa-verde.json" \
     --sitio "http://127.0.0.1:$PUERTO" >/dev/null
r "se niega y explica que falta"            2 bash "$REF/deploy.sh" "$T/repo"
contiene "nombra el fichero que falta"        "deploy.conf"

# 🔴 `SIN_NAVEGADOR=1` en el fixture, y NO es para que el banco corra mas
#    rapido: el paso 6 mide con Chrome DESDE EL SERVIDOR, y
#    `http://127.0.0.1:$PUERTO` visto desde el servidor es el localhost DEL
#    SERVIDOR -- otra maquina. Medir ahi no daria un numero peor: daria el
#    numero de otra cosa, o 60 s de espera por llamada. Un hueco declarado sigue
#    siendo un hueco, y sus dos ramas tienen sus casos en el bloque 12.
cat > "$T/repo/_deploy/deploy.conf" <<CONF
SITIO=http://127.0.0.1:$PUERTO
SUBIDA=_deploy/subir.sh
SIN_NAVEGADOR=1
CONF
cat > "$T/repo/_deploy/subir.sh" <<'SH'
#!/usr/bin/env bash
# "subida" de mentira: copia el arbol a la carpeta que sirve el servidor
cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 1
cp -r index.html styles.css sub "$SERVIDO/" 2>/dev/null
echo "  (subida de pruebas hecha)"
SH

echo
echo "-- 6 · LA PUERTA: recibo en rojo ---------------------------------------------"
perl "$REF/receipt.pl" --escribir --repo "$T/repo" --json "$T/qa-rojo.json" \
     --sitio "http://127.0.0.1:$PUERTO" >/dev/null
r "no llega ni a ensenar el comando"        1 bash "$REF/deploy.sh" "$T/repo" --subir
#  Desde L2 (13-dic-2026), en rojo el ensayo no llega al final y no se apunta: --subir para
#  en 0-quater y manda a ensayar, y la regla y el arreglo los dice ese ensayo.
contiene "para antes de medir: sin ensayo"    "NO SUBO: no hay ningun ensayo entero"
no_contiene "y no sube nada"                  "subida de pruebas hecha"
r "el ensayo en rojo lo dice"               1 bash "$REF/deploy.sh" "$T/repo"
contiene "cita la regla"                      "EN ROJO NO SE DESPLIEGA"
contiene "dice como arreglarlo"               "qa-master.pl"

echo
echo "-- 7 · LA PUERTA: verde, sin --subir = ensayo ---------------------------------"
perl "$REF/receipt.pl" --escribir --repo "$T/repo" --json "$T/qa-verde.json" \
     --sitio "http://127.0.0.1:$PUERTO" >/dev/null
r "ensaya y no sube"                        0 bash "$REF/deploy.sh" "$T/repo"
contiene "avisa de que no sube"               "NO se sube nada"
contiene "ensena el comando exacto"           "subir.sh"
# Trampa de despliegue A1 (27-oct-2026): un recibo sin MEDIDO-CONTRA es de PRODUCCION, y la puerta lo tiene
# que decir en voz alta, en verde tambien. El aviso existia y ningun caso lo miraba: se podia perder sin que
# saliera nada en rojo. Y el espejo: con un recibo de CANDIDATO no lo dice.
contiene "dice que el recibo mide PRODUCCION" "medido contra: PRODUCCION"
contiene "y que el veredicto no es del arbol" "WEB YA SUBIDA"
sed 's/^{"sitio"/{"medido_contra":"CANDIDATO","sitio"/' "$T/qa-verde.json" > "$T/qa-verde-candidato.json"
perl "$REF/receipt.pl" --escribir --repo "$T/repo" --json "$T/qa-verde-candidato.json" \
     --sitio "http://127.0.0.1:$PUERTO" >/dev/null
r "con recibo de CANDIDATO ensaya igual"    0 bash "$REF/deploy.sh" "$T/repo"
contiene "dice que mide el candidato"         "medido contra: CANDIDATO"
no_contiene "y no avisa de produccion"        "WEB YA SUBIDA"
perl "$REF/receipt.pl" --escribir --repo "$T/repo" --json "$T/qa-verde.json" \
     --sitio "http://127.0.0.1:$PUERTO" >/dev/null

echo
echo "-- 7-bis · LA PLANTILLA EN INGLES: SITE y UPLOAD (26-sep-2026) --------------"
#  config/deploy.conf.example escribe SITE y UPLOAD, y la puerta solo leia SITIO
#  y SUBIDA: siguiendo la plantilla al pie de la letra salia «no define SITIO».
cp "$T/repo/_deploy/deploy.conf" "$T/deploy.conf.es"
cat > "$T/repo/_deploy/deploy.conf" <<CONF
SITE=http://127.0.0.1:$PUERTO
UPLOAD=_deploy/subir.sh
SIN_NAVEGADOR=1
CONF
r "con SITE y UPLOAD ensaya igual"          0 bash "$REF/deploy.sh" "$T/repo"
contiene "y ensena el comando de UPLOAD"      "subir.sh"
cp "$T/deploy.conf.es" "$T/repo/_deploy/deploy.conf"

echo
echo "-- 8 · LA PUERTA: verde con cosas SIN MIRAR, sin --aun-asi --------------------"
perl "$REF/receipt.pl" --escribir --repo "$T/repo" --json "$T/qa-nv.json" \
     --sitio "http://127.0.0.1:$PUERTO" >/dev/null
r "se para y pide que conste el motivo"     1 bash "$REF/deploy.sh" "$T/repo" --subir
contiene "lo dice"                            "NO VERIFICADO NO ES UN APROBADO"
contiene "nombra lo que no se miro"           "EST-06"

echo
echo "-- 8-bis · EL --aun-asi SE ESCRIBE (13-ago-2026) ------------------------------"
# 🔴 EL DEFECTO: la puerta prometia -y sigue prometiendo cuatro lineas mas
#    arriba- que el motivo «queda en el historial con tu motivo al lado», y lo
#    unico que hacia era un `echo`. MEDIDO en el historial real: 621 acciones,
#    467 QA + 153 SERVIDO, CERO NOTA. Tres despliegues firmados el mismo dia se
#    perdieron enteros.
#    Lo que se prueba aqui es que la linea EXISTE y que lleva la lista de huecos,
#    no solo el motivo: sin la lista no se puede ver CUAL se repite, que es lo
#    unico para lo que sirve el registro.
HIST="$QA_RECIBOS_DIR/history.tsv"
# ⚠️ `grep -c` imprime 0 Y sale 1 cuando no casa, asi que `grep -c ... || echo 0`
#    escupe DOS lineas ("0\n0") y `[ -gt ]` revienta con «integer expected».
#    Me paso en la primera version de esta misma prueba. Un contador siempre
#    devuelve UN numero, y para eso esta esta funcion.
nnota() { [ -f "$HIST" ] || { printf '0'; return; }; grep -c 'NOTA' "$HIST" 2>/dev/null | head -1 | tr -dc '0-9'; }
ANTES=$(nnota); ANTES="${ANTES:-0}"
export SERVIDO="$T/servido"
cp "$T/repo/index.html" "$T/servido/index.html" 2>/dev/null
r "sube firmando el hueco"                  0 bash "$REF/deploy.sh" "$T/repo" --subir \
    --aun-asi "no hay navegador en esta maquina"
contiene "dice que lo ha anotado"             "anotado en el historial"
DESPUES="$(nnota)"; DESPUES="${DESPUES:-0}"
if [ "$DESPUES" -gt "$ANTES" ]; then OK=$((OK+1)); printf '  PASA  %-52s\n' "la linea NOTA esta en el historial"
else MAL=$((MAL+1)); printf '  FALLA %-52s (NOTA: %s -> %s)\n' "la linea NOTA esta en el historial" "$ANTES" "$DESPUES"; fi
if grep -q 'AUN-ASI \[' "$HIST" 2>/dev/null && grep -q 'no hay navegador en esta maquina' "$HIST" 2>/dev/null; then
  OK=$((OK+1)); printf '  PASA  %-52s\n' "lleva la lista de huecos Y el motivo"
else MAL=$((MAL+1)); printf '  FALLA %-52s\n' "lleva la lista de huecos Y el motivo"
     grep 'NOTA' "$HIST" 2>/dev/null | tail -2 | sed 's/^/          /'; fi
# NEGATIVO: en ENSAYO no se anota. Si se anotara, el historial contaria firmas
# que nadie llego a hacer, y el numero dejaria de significar nada.
ANTES2="$(nnota)"; ANTES2="${ANTES2:-0}"
r "en ensayo no sube y no anota"            0 bash "$REF/deploy.sh" "$T/repo" \
    --aun-asi "esto es solo un ensayo"
DESPUES2="$(nnota)"; DESPUES2="${DESPUES2:-0}"
if [ "$DESPUES2" = "$ANTES2" ]; then OK=$((OK+1)); printf '  PASA  %-52s\n' "el ensayo NO ensucia el historial"
else MAL=$((MAL+1)); printf '  FALLA %-52s (%s -> %s)\n' "el ensayo NO ensucia el historial" "$ANTES2" "$DESPUES2"; fi

echo
echo "-- 9 · POSITIVO COMPLETO: gate -> subida -> G11 -------------------------------"
printf 'portada v2 desplegada\n' > "$T/repo/index.html"
perl "$REF/receipt.pl" --escribir --repo "$T/repo" --json "$T/qa-verde.json" \
     --sitio "http://127.0.0.1:$PUERTO" >/dev/null
export SERVIDO="$T/servido"
r "sube y verifica lo servido"              0 bash "$REF/deploy.sh" "$T/repo" --subir
contiene "hizo la subida"                     "subida de pruebas hecha"
contiene "corrio G11"                         "G11"
# 🔴 5-nov-2026 · Hasta hoy este caso pedia «desplegado y verificado», y la puerta lo
#    decia con el enlazado de lo servido en rojo y el navegador sin correr (este
#    repo declara SIN_NAVEGADOR=1): el banco afirmaba la misma frase que habia que
#    quitar (P-20261105-4). El veredicto de la subida es el CIERRE, y aqui es FALLA.
contiene "cierra con su veredicto"            "CIERRE · FALLA · subido, pero en rojo: el enlazado"
contiene "y nombra lo que no midio"           "sin medir: navegador sobre lo servido (SIN_NAVEGADOR=1)"
no_contiene "y no dice «verificado»"          "verificado"
# 🔴 13-ago-2026 · LA PUERTA CORRE EL GATE DE ENLAZADO, y no como consejo.
#    Antes de hoy invocaba UN gate de los seis (receipt.pl); los otros se
#    imprimian como texto y dependian de que alguien se acordara de correrlos.
#    Se comprueba que el paso 5 EXISTE, que produce un veredicto, y -lo que de
#    verdad importa- que ese veredicto queda ANOTADO: si solo se imprimiera,
#    manana nadie podria contar cuantas veces se desplego con el grafo roto.
contiene "corre el gate de enlazado"          "5 · el enlazado"
contiene "y da un veredicto"                  "VEREDICTO"
if grep -q 'ENLAZADO ' "$HIST" 2>/dev/null; then
  OK=$((OK+1)); printf '  PASA  %-52s\n' "el veredicto del enlazado queda anotado"
else MAL=$((MAL+1)); printf '  FALLA %-52s\n' "el veredicto del enlazado queda anotado"
     tail -3 "$HIST" 2>/dev/null | sed 's/^/          /'; fi

# 🔴 14-ago-2026 · Y EL SEGUNDO GATE CABLEADO: la spec contra el arbol (2-bis).
#    El repo de pruebas NO declara MODO_SPEC, asi que lo que se comprueba aqui
#    es el caso mas importante de los dos: **que el hueco se DIGA**. Un gate que
#    no se puede correr y no lo cuenta se lee como un gate que paso -- y eso es
#    exactamente la enfermedad que esta puerta existe para curar.
contiene "corre el paso de la spec"           "2-bis"
contiene "y dice por que no la ha medido"     "no declara MODO_SPEC"
if grep -q 'SPEC ' "$HIST" 2>/dev/null; then
  OK=$((OK+1)); printf '  PASA  %-52s\n' "el hueco de la spec queda anotado"
else MAL=$((MAL+1)); printf '  FALLA %-52s\n' "el hueco de la spec queda anotado"
     tail -3 "$HIST" 2>/dev/null | sed 's/^/          /'; fi

# Con el modo declarado y una spec de verdad, el paso corre y da veredicto.
# ⚠️ Estas dos comprobaciones son sobre la SALIDA y no sobre el historial, y la
#    razon es un fallo que este mismo banco cazo el dia que se escribio el paso:
#    anotaba tambien en los ENSAYOS. El historial es el registro de lo que se ha
#    PUBLICADO; el ensayo enseña y no escribe. Lo anotado se comprueba arriba,
#    en la corrida con --subir.
echo "MODO_SPEC=greenfield" >> "$T/repo/_deploy/deploy.conf"
mkdir -p "$T/repo/_spec"
printf '{"sitio":"http://127.0.0.1","nombre":"Pruebas"}\n' > "$T/repo/_spec/site.json"
ANTES3="$(nnota)"; ANTES3="${ANTES3:-0}"
r "corre la spec con el modo declarado"     0 bash "$REF/deploy.sh" "$T/repo"
contiene "dice el modo que usa"               "modo greenfield"
contiene "y da un veredicto de la spec"       "VEREDICTO"
DESPUES3="$(nnota)"; DESPUES3="${DESPUES3:-0}"
if [ "$DESPUES3" = "$ANTES3" ]; then
  OK=$((OK+1)); printf '  PASA  %-52s\n' "el ensayo de la spec tampoco ensucia el historial"
else MAL=$((MAL+1)); printf '  FALLA %-52s (%s -> %s)\n' "el ensayo de la spec tampoco ensucia el historial" "$ANTES3" "$DESPUES3"; fi

# 🔴 28-sep-2026 · «NO CUADRAN» Y «NO HE PODIDO COMPARAR» SALIAN CON LA MISMA FRASE.
#    La spec minima de arriba no cuadra: audit-vs-spec sale con 1, y la puerta
#    tiene que seguir diciendolo. Sin `_spec/` sale con 2, y la puerta decia
#    igual «NO cuadran», sin una linea de detalle: su filtro se comia el motivo.
#    Medido ese dia desplegando un sitio real sin spec. Y el sitio que no tiene
#    spec a proposito lo declara (MODO_SPEC=ninguna) en vez de mandar a comparar.
contiene    "una spec que no cuadra sigue diciendolo"    "NO cuadran"
no_contiene "y no la confunde con un NO MEDIDO"          "spec contra arbol: NO MEDIDO"
cp "$T/repo/_deploy/deploy.conf" "$T/deploy.conf.antes-spec"
mv "$T/repo/_spec" "$T/_spec.aparte"
r "sin _spec: el ensayo sigue, no bloquea"           0 bash "$REF/deploy.sh" "$T/repo"
contiene    "sin _spec dice NO MEDIDO"                   "spec contra arbol: NO MEDIDO"
contiene    "y ensena el motivo de audit-vs-spec"        "No hay "
contiene    "y como declararlo si es a proposito"        "MODO_SPEC=ninguna"
no_contiene "y no lo cuenta como un descuadre"           "NO cuadran"
echo "MODO_SPEC=ninguna" >> "$T/repo/_deploy/deploy.conf"
r "declarado sin spec: el ensayo sigue"              0 bash "$REF/deploy.sh" "$T/repo"
contiene    "lo dice como decidido"                      "NO MEDIDO, y a proposito"
no_contiene "no la manda a comparar"                     "(modo ninguna)"
no_contiene "y no lo llama descuadre"                    "NO cuadran"
# Con --subir, el hueco decidido queda anotado con su nombre, no como un exit 2.
perl "$REF/receipt.pl" --escribir --repo "$T/repo" --json "$T/qa-verde.json" \
     --sitio "http://127.0.0.1:$PUERTO" >/dev/null
r "declarado sin spec: sube"                         0 bash "$REF/deploy.sh" "$T/repo" --subir
if grep -q 'el repo declara que no tiene spec' "$HIST" 2>/dev/null; then
  OK=$((OK+1)); printf '  PASA  %-52s\n' "el hueco decidido queda anotado"
else MAL=$((MAL+1)); printf '  FALLA %-52s\n' "el hueco decidido queda anotado"
     grep 'SPEC' "$HIST" 2>/dev/null | tail -3 | sed 's/^/          /'; fi
cp "$T/deploy.conf.antes-spec" "$T/repo/_deploy/deploy.conf"
mv "$T/_spec.aparte" "$T/repo/_spec"

echo
echo "-- 9-ter · G1: lo que se sube esta commiteado (27-oct-2026) -------------------"
#  Una tienda, 8-sep: un configurator.js con 4 lineas sin commitear se sirvio, el
#  formulario dejo de dar leads y no habia con que comparar. El repo de pruebas pasa
#  a ser git SOLO en este bloque (los demas no lo son, y salen «G1 NO MEDIDO»).
gt() { git -C "$T/repo" -c user.name=banco -c user.email=banco@local "$@"; }
gt init -q && gt add . && gt commit -qm base
export SERVIDO="$T/servido"
perl "$REF/receipt.pl" --escribir --repo "$T/repo" --json "$T/qa-verde.json" --sitio "http://127.0.0.1:$PUERTO" >/dev/null
r "todo commiteado: sube"                            0 bash "$REF/deploy.sh" "$T/repo" --subir
no_contiene "y no habla de G1"                           "SIN COMMITEAR"
printf 'notas sin commitear\n' >> "$T/repo/CLAUDE.md"
perl "$REF/receipt.pl" --escribir --repo "$T/repo" --json "$T/qa-verde.json" --sitio "http://127.0.0.1:$PUERTO" >/dev/null
r "un CLAUDE.md sin commitear no se sube: no para"   0 bash "$REF/deploy.sh" "$T/repo" --subir
no_contiene "y no lo cuenta"                             "SIN COMMITEAR"
printf 'portada v3 sin commitear\n' > "$T/repo/index.html"
perl "$REF/receipt.pl" --escribir --repo "$T/repo" --json "$T/qa-verde.json" --sitio "http://127.0.0.1:$PUERTO" >/dev/null
r "un fichero del arbol sin commitear: NO sube"      1 bash "$REF/deploy.sh" "$T/repo" --subir
contiene "lo dice"                                       "SIN COMMITEAR"
contiene "y nombra el fichero"                           "index.html"
contiene "y como subir igual"                            "--sin-commit"
r "en ensayo avisa y no para"                        0 bash "$REF/deploy.sh" "$T/repo"
contiene "avisa"                                         "SIN COMMITEAR"
printf 'nuevo\n' > "$T/repo/sub/nueva.html"
perl "$REF/receipt.pl" --escribir --repo "$T/repo" --json "$T/qa-verde.json" --sitio "http://127.0.0.1:$PUERTO" >/dev/null
r "un fichero nuevo sin añadir: tambien para"        1 bash "$REF/deploy.sh" "$T/repo" --subir
contiene "y lo nombra"                                   "sub/nueva.html"
r "con --sin-commit sube y lo anota"                 0 bash "$REF/deploy.sh" "$T/repo" --subir --sin-commit "arreglo de urgencia del formulario"
if grep -q 'SIN-COMMIT \[' "$HIST" 2>/dev/null && grep -q 'arreglo de urgencia del formulario' "$HIST" 2>/dev/null; then
  OK=$((OK+1)); printf '  PASA  %-52s\n' "la lista y el motivo, en el historial"
else MAL=$((MAL+1)); printf '  FALLA %-52s\n' "la lista y el motivo, en el historial"; fi
rm -f "$T/repo/sub/nueva.html"; printf 'portada v2 desplegada\n' > "$T/repo/index.html"; printf 'notas\n' > "$T/repo/CLAUDE.md"
rm -rf "$T/repo/.git"

echo
echo "-- 10 · NEGATIVO: la subida no sube lo que dice (SUBIDA parcial) --------------"
# El caso de site-d/_deploy/subir-css.sh usado como SUBIDA: sube el CSS y
# nada mas. El gate de despues tiene que verlo.
cat > "$T/repo/_deploy/subir.sh" <<'SH'
#!/usr/bin/env bash
cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 1
cp styles.css "$SERVIDO/"
echo "  (solo he subido el CSS)"
SH
printf 'portada v3 que no se sube\n' > "$T/repo/index.html"
perl "$REF/receipt.pl" --escribir --repo "$T/repo" --json "$T/qa-verde.json" \
     --sitio "http://127.0.0.1:$PUERTO" >/dev/null
r "G11 caza la subida parcial"              1 bash "$REF/deploy.sh" "$T/repo" --subir
contiene "lo dice sin rodeos"                 "PRODUCCION NO SIRVE ESO"

echo
echo "-- 12 · PASO 6: lo que solo se ve con un navegador ----------------------------"
# 🔴 POR QUE HAY CASOS DE ALGO QUE NO BLOQUEA. Este paso mide la maqueta, la
#    densidad y el formulario de lo servido, y hasta hoy los tres gates estaban
#    en `deploy.sh` SOLO DENTRO DE UN COMENTARIO: `grep` los encontraba y no
#    los ejecutaba nadie. Lo que hay que fijar aqui no es el veredicto -eso
#    depende de la web- sino que **el paso no se salte en silencio**: sus dos
#    ramas de «no he medido» tienen que decirlo y quedar anotadas.
# Se repara el subir.sh, que el bloque 10 dejo subiendo solo el CSS.
cat > "$T/repo/_deploy/subir.sh" <<'SH'
#!/usr/bin/env bash
cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 1
cp -r index.html styles.css sub "$SERVIDO/" 2>/dev/null
echo "  (subida de pruebas hecha)"
SH
perl "$REF/receipt.pl" --escribir --repo "$T/repo" --json "$T/qa-verde.json" \
     --sitio "http://127.0.0.1:$PUERTO" >/dev/null
r "declarado SIN_NAVEGADOR, sube igual"     0 bash "$REF/deploy.sh" "$T/repo" --subir
contiene "y dice que no lo ha medido"         "SIN_NAVEGADOR=1"
# ⚠️ Se comprueba en el HISTORIAL, no en `.qa-recibo`: `--anotar` escribe alli.
#    Mi primera version miraba el recibo, salio FALLA, y el fallo era del caso
#    -no del paso-. Es la misma trampa de mirar el fichero equivocado y leer el
#    cero como una ausencia.
grep -q "NAVEGADOR no medido: SIN_NAVEGADOR=1" "$QA_RECIBOS_DIR/history.tsv" \
  && { OK=$((OK+1)); echo "  PASA  el hueco declarado queda ANOTADO en el historial"; } \
  || { MAL=$((MAL+1)); echo "  FALLA el hueco declarado NO se anota"; }

# La otra rama: el repo NO lo declara y el host no existe. Tiene que decirlo y
# anotarlo, no callar y aparentar que se midio. NAV_HOST inventado a proposito
# para no depender de la red del que corra el banco.
perl -i -pe 's/^SIN_NAVEGADOR=1\n$//' "$T/repo/_deploy/deploy.conf"
perl "$REF/receipt.pl" --escribir --repo "$T/repo" --json "$T/qa-verde.json" \
     --sitio "http://127.0.0.1:$PUERTO" >/dev/null
r "sin host de medida, sube y lo dice"      0 env NAV_HOST=no-existe-este-host.invalid \
                                              bash "$REF/deploy.sh" "$T/repo" --subir
contiene "nombra el host al que no llega"     "no-existe-este-host.invalid"
grep -q "NAVEGADOR no medido: sin no-existe-este-host.invalid" "$QA_RECIBOS_DIR/history.tsv" \
  && { OK=$((OK+1)); echo "  PASA  la falta de host queda ANOTADA en el historial"; } \
  || { MAL=$((MAL+1)); echo "  FALLA la falta de host NO se anota"; }

# 🔴 21-sep-2026 · EL CASO QUE FALTABA: la web NO declara NAV_HOST y la maquina
#    tampoco. El caso de arriba trae un host inventado, asi que nunca ejercio el
#    valor por defecto, que era el marcador `example-host`: 77 despliegues reales
#    se quedaron sin medir con este banco en verde. Con el marcador, esto sale
#    «no llego a example-host», que se lee como un fallo de red; tiene que salir
#    como lo que es, configuracion que falta, y SIN intentar conectar a nada.
perl "$REF/receipt.pl" --escribir --repo "$T/repo" --json "$T/qa-verde.json" \
     --sitio "http://127.0.0.1:$PUERTO" >/dev/null
r "sin NAV_HOST en ningun sitio, sube"      0 bash "$REF/deploy.sh" "$T/repo" --subir
contiene "y dice que falta configurarlo"      "NAV_HOST sin configurar"
if printf '%s' "$ULTIMA" | grep -q "example-host"; then
  MAL=$((MAL+1)); echo "  FALLA intenta un host marcador en vez de decir que falta"
else OK=$((OK+1)); echo "  PASA  no intenta ningun host marcador"; fi
grep -q "NAVEGADOR no medido: NAV_HOST sin configurar" "$QA_RECIBOS_DIR/history.tsv" \
  && { OK=$((OK+1)); echo "  PASA  la falta de configuracion queda ANOTADA"; } \
  || { MAL=$((MAL+1)); echo "  FALLA la falta de configuracion NO se anota"; }

# Y el otro signo: el host sale del fichero LOCAL de la maquina cuando la web no
# lo declara. Host inventado a proposito: basta con ver que lo intenta.
printf 'NAV_HOST="no-existe-host-local.invalid"\n' > "$T/nav-host-local.conf"
perl "$REF/receipt.pl" --escribir --repo "$T/repo" --json "$T/qa-verde.json" \
     --sitio "http://127.0.0.1:$PUERTO" >/dev/null
r "host del fichero local de la maquina"    0 env NAV_HOST_CONF="$T/nav-host-local.conf" \
                                              bash "$REF/deploy.sh" "$T/repo" --subir
contiene "usa el host del fichero local"      "no-existe-host-local.invalid"

# Y la plantilla publica: config/deploy.conf.example documenta BROWSER_HOST, y la
# puerta solo leia NAV_HOST. Quien la siguiera se quedaba sin medir, sin aviso.
printf 'BROWSER_HOST=no-existe-alias.invalid\n' >> "$T/repo/_deploy/deploy.conf"
perl "$REF/receipt.pl" --escribir --repo "$T/repo" --json "$T/qa-verde.json" \
     --sitio "http://127.0.0.1:$PUERTO" >/dev/null
r "la clave de la plantilla (BROWSER_HOST)"  0 bash "$REF/deploy.sh" "$T/repo" --subir
contiene "usa el host que declara la plantilla" "no-existe-alias.invalid"
perl -i -ne 'print unless /^BROWSER_HOST=/' "$T/repo/_deploy/deploy.conf"

# 🔴 21-sep-2026 · EL FICHERO LOCAL GUARDADO CON FINALES DE WINDOWS. Es un fichero
#    que se escribe A MANO en esta maquina, y el Bloc de notas lo guarda con CRLF.
#    La lectura de antes se quedaba el retorno de carro pegado al host: `ssh`
#    recibia «alias\r», no llegaba, y el paso decia «no llego a alias» con el \r
#    invisible -- o sea, un fallo de red donde hay un fichero mal leido, que es
#    justo la confusion que el arreglo de arriba venia a quitar. Se comprueba el
#    TEXTO pegado al punto: con el \r en medio, «.invalid. NO MEDIDO» no casa.
#    ⚠️ MEDIDO, Y SOLO DISCRIMINA EN LINUX: el `sed` de Git Bash ya se come el \r
#       (sobre `NAV_HOST=host-a\r\n` devuelve `host-a`), y el GNU sed de Linux lo
#       deja pegado (`host-a\r`). En Windows este caso sale verde con y sin el
#       arreglo; lo que prueba alli es solo que el arreglo no rompe nada. Se
#       queda porque el repo es publico y quien lo clone lo corre en Linux.
printf 'NAV_HOST=no-existe-crlf.invalid\r\n' > "$T/nav-host-crlf.conf"
perl "$REF/receipt.pl" --escribir --repo "$T/repo" --json "$T/qa-verde.json" \
     --sitio "http://127.0.0.1:$PUERTO" >/dev/null
r "fichero local con finales CRLF"          0 env NAV_HOST_CONF="$T/nav-host-crlf.conf" \
                                              bash "$REF/deploy.sh" "$T/repo" --subir
contiene "lee el host sin el retorno de carro"  "no llego a no-existe-crlf.invalid. NO MEDIDO"

echo
echo "-- 12-bis · EL MISMO MARCADOR EN LOS BANCOS QUE MIDEN EN EL SERVIDOR ----------"
# 🔴 21-sep-2026 · EL ARREGLO DE LA PUERTA NO SALIA DE LA PUERTA. Tres bancos de
#    `run-all.sh` -- densidad, movil y la plantilla del formulario -- llevaban el
#    mismo `${...:-example-host}` escrito a mano. MEDIDO ese dia: los tres salian
#    NO MEDIDO (exit 3) en cada bateria, asi que el «812 verde, 0 rojo» del 16-sep
#    no incluia ni una medida en el servidor. Y detras del NO MEDIDO habia un rojo
#    de verdad escondido: el de densidad buscaba los moldes en una carpeta que ya
#    no existe desde que las rutas pasaron a ingles.
#    Ahora los cuatro leen el host del MISMO sitio (`nav-host.sh`). Se exige que,
#    sin host configurado, cada banco lo diga CON ESE NOMBRE y no nombre ningun
#    marcador. Ninguno llega a conectar: sin host, salen antes del primer `ssh`.
for banco in form-handler-tests/tests.sh measure-screens-tests/tests.sh mobile-gate-tests/battery.sh; do
  r "sin host: $banco"                      3 env -u GATE_MOVIL_HOST bash "$REF/$banco"
  contiene "  dice que falta el host"           "NAV_HOST sin configurar"
  if printf '%s' "$ULTIMA" | grep -q "example-host"; then
    MAL=$((MAL+1)); echo "  FALLA   y nombra un host marcador"
  else OK=$((OK+1)); echo "  PASA    y no nombra ningun host marcador"; fi
done
# Y el invariante, para el que venga detras: ningun script de gates/ puede volver
# a traer un host por defecto inventado. Se miran las lineas de CODIGO (lo que va
# antes de un `#`): los comentarios que cuentan la historia lo nombran a proposito.
MARCADOS="$(grep -rnE --include='*.sh' --include='*.pl' --include='*.js' \
            '^[^#]*:-example-host' "$REF" 2>/dev/null | grep -v '/work/\|/out/')"
if [ -z "$MARCADOS" ]; then OK=$((OK+1)); echo "  PASA  ningun script trae un host marcador por defecto"
else MAL=$((MAL+1)); echo "  FALLA quedan hosts marcadores por defecto:"
     printf '%s\n' "$MARCADOS" | sed 's/^/          /'; fi

echo
echo "-- 13 · PASO 2-ter: no perder texto del cliente -------------------------------"
# 🔴 EL DEFECTO QUE LO TRAJO: remaquetando site-c.example, **10 paginas
#    perdian hasta 207 palabras del cliente**. Ningun gate lo veia: la pagina
#    seguia siendo HTML valido, seccionada y verde. `same-text.pl` lo cazo, y
#    llevaba desde el 14-ago sin que lo corriera nadie.
#    VA ANTES DE SUBIR porque es el unico momento con LAS DOS versiones
#    delante: despues, la de antes ya no esta y la pregunta no se puede hacer.
cat > "$T/repo/index.html" <<'H'
<!doctype html><html lang="es"><head><meta charset="utf-8"><title>Portada</title></head>
<body><main><h1>Consulta de hipnosis</h1>
<p>Trabajo con personas que quieren recuperar una relacion y no saben por donde empezar.</p>
<p>La primera sesion dura noventa minutos y sirve para ver si puedo ayudarte.</p>
</main></body></html>
H
cat > "$T/repo/_deploy/subir.sh" <<'SH'
#!/usr/bin/env bash
cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 1
cp -r index.html styles.css sub "$SERVIDO/" 2>/dev/null
echo "  (subida de pruebas hecha)"
SH
perl "$REF/receipt.pl" --escribir --repo "$T/repo" --json "$T/qa-verde.json" \
     --sitio "http://127.0.0.1:$PUERTO" >/dev/null
r "primera subida, deja la version de referencia" 0 bash "$REF/deploy.sh" "$T/repo" --subir

# La REMAQUETACION que se come un parrafo: misma pagina, otra maqueta, y el
# segundo parrafo desaparecido. Es la forma exacta del defecto real.
cat > "$T/repo/index.html" <<'H'
<!doctype html><html lang="es"><head><meta charset="utf-8"><title>Portada</title></head>
<body><main><section><h1>Consulta de hipnosis</h1>
<p>Trabajo con personas que quieren recuperar una relacion y no saben por donde empezar.</p>
</section></main></body></html>
H
perl "$REF/receipt.pl" --escribir --repo "$T/repo" --json "$T/qa-verde.json" \
     --sitio "http://127.0.0.1:$PUERTO" >/dev/null
# 🔴 27-dic-2026 · el ensayo tambien compara: se lo saltaba callado y el resumen
#    decia «lista cerrada» con --subir parando aqui despues, dos veces en una noche.
#    No para, no anota, y lo cuenta entre lo que pararia.
ENS_T0="$(grep -c 'TEXTO' "$QA_RECIBOS_DIR/history.tsv" 2>/dev/null | head -1 | tr -dc '0-9')"
r "en ensayo lo mide y no para"                0 bash "$REF/deploy.sh" "$T/repo"
no_contiene "ni dice que no sube"               "NO SUBO"
contiene "el ensayo dice cuantas faltan"       "FALTAN"
contiene "y en que pagina"                     "Pierden: index.html -"
contiene "y que con --subir pararia"           "(ensayo: con --subir esto para la subida, salvo con --pierde-texto"
contiene "y el resumen lo cuenta en su paso"   "2-ter (1)"
r "en ensayo, declarado, no pararia"           0 bash "$REF/deploy.sh" "$T/repo" --pierde-texto "a proposito"
contiene "y lo dice"                           "ensayo: declarado, no pararia"
no_contiene "sin contarlo como parada"          "2-ter (1)"
ENS_T1="$(grep -c 'TEXTO' "$QA_RECIBOS_DIR/history.tsv" 2>/dev/null | head -1 | tr -dc '0-9')"
if [ "${ENS_T1:-0}" = "${ENS_T0:-0}" ]; then
  OK=$((OK+1)); printf '  PASA  %-52s\n' "y el ensayo no anota nada"
else MAL=$((MAL+1)); printf '  FALLA %-52s (%s -> %s)\n' "y el ensayo no anota nada" "$ENS_T0" "$ENS_T1"; fi
# 🔴 28-sep-2026 · Y DESDE ESE DIA LA PERDIDA PARA LA SUBIDA. Hasta entonces
#    este caso esperaba exit 0: fijaba como contrato que la puerta subiera
#    igual. Ese dia una subida desde una rama anterior a lo que otra sesion
#    acababa de subir le devolvio cuatro paginas, su sitemap y su llms.txt a
#    la version de antes; este paso lo vio y no paro nada. Ahora sin declarar
#    sale 1 ANTES de subir: lo servido no cambia y el historial no anota nada,
#    porque no se ha publicado nada.
TEXTO_ANTES="$(grep -c 'TEXTO ' "$QA_RECIBOS_DIR/history.tsv" 2>/dev/null | head -1 | tr -dc '0-9')"
r "caza que la remaqueta se come un parrafo"  1 bash "$REF/deploy.sh" "$T/repo" --subir
contiene "dice cuantas palabras faltan"        "FALTAN"
contiene "y las nombra"                        "noventa"
contiene "y PARA: no sube"                     "NO SUBO"
contiene "dice como declararlo"                "--pierde-texto"
contiene "y la otra causa: otra sesion"        "otra sesion que subio DESPUES"
if grep -q 'noventa' "$T/servido/index.html" 2>/dev/null; then
  OK=$((OK+1)); printf '  PASA  %-52s\n' "lo servido NO ha cambiado"
else MAL=$((MAL+1)); printf '  FALLA %-52s\n' "lo servido NO ha cambiado"; fi
TEXTO_DESPUES="$(grep -c 'TEXTO ' "$QA_RECIBOS_DIR/history.tsv" 2>/dev/null | head -1 | tr -dc '0-9')"
if [ "${TEXTO_DESPUES:-0}" = "${TEXTO_ANTES:-0}" ]; then
  OK=$((OK+1)); printf '  PASA  %-52s\n' "sin subir, el historial no anota nada"
else MAL=$((MAL+1)); printf '  FALLA %-52s (TEXTO: %s -> %s)\n' "sin subir, el historial no anota nada" "$TEXTO_ANTES" "$TEXTO_DESPUES"; fi
# 🔴 EL CONTROL DE QUE NO COMPARA DE MENOS, y no es teorico: en el primer
#    despliegue real (17-ago) este paso comparo **1 pagina de 19** en site-a
#    -sus URLs van SIN barra final- y reporto «0 con perdida». Un check que no
#    encuentra las paginas cuenta las que faltan como NUEVAS y su silencio se
#    lee como un aprobado. El arreglo prueba las dos formas de URL; esta linea
#    vigila el sintoma, que es el numero.
contiene "y compara TODAS las paginas, no una"  "2 paginas comparadas"
# Quitar texto A PROPOSITO sigue siendo legitimo (el motivo de no bloquear del
# 17-ago, que sigue en pie en esa parte): se declara, sube, y queda ESCRITO.
r "declarada, sube"                            0 bash "$REF/deploy.sh" "$T/repo" --subir \
    --pierde-texto "quito el segundo parrafo a proposito"
contiene "dice que sube por la declaracion"    "se sube igualmente, declarado"
if grep -q 'noventa' "$T/servido/index.html" 2>/dev/null; then
  MAL=$((MAL+1)); printf '  FALLA %-52s\n' "lo servido ya no lleva el parrafo"
else OK=$((OK+1)); printf '  PASA  %-52s\n' "lo servido ya no lleva el parrafo"; fi
# ⚠️ Se busca solo «1 con perdida», no la linea entera: el numero de paginas
#    comparadas depende del fixture (aqui son 2, con `sub/index.html`), y el
#    `·` lo normaliza `solo_ascii` a `--` al escribir el historial. Mi primera
#    version fijaba las dos cosas y salio FALLA teniendo el paso razon.
grep -q "TEXTO .* 1 con perdida" "$QA_RECIBOS_DIR/history.tsv" \
  && { OK=$((OK+1)); echo "  PASA  la perdida queda ANOTADA en el historial"; } \
  || { MAL=$((MAL+1)); echo "  FALLA la perdida NO se anota"
       grep TEXTO "$QA_RECIBOS_DIR/history.tsv" | tail -2 | sed 's/^/          /'; }
if grep -q 'PIERDE-TEXTO \[index.html -[0-9]' "$QA_RECIBOS_DIR/history.tsv" 2>/dev/null \
   && grep -q 'quito el segundo parrafo a proposito' "$QA_RECIBOS_DIR/history.tsv" 2>/dev/null; then
  OK=$((OK+1)); printf '  PASA  %-52s\n' "la declaracion lleva pagina, cuantas y motivo"
else MAL=$((MAL+1)); printf '  FALLA %-52s\n' "la declaracion lleva pagina, cuantas y motivo"
     grep 'NOTA' "$QA_RECIBOS_DIR/history.tsv" 2>/dev/null | tail -2 | sed 's/^/          /'; fi
# Sin perdida no cambia nada: sube y no pide ninguna declaracion.
r "sin perdida, sube como siempre"             0 bash "$REF/deploy.sh" "$T/repo" --subir
contiene "y lo dice"                           "conservan todas"
no_contiene "sin pedir nada"                    "NO SUBO"
# El alias en ingles, como el resto de banderas de la puerta.
r "--loses-text se acepta"                     0 bash "$REF/deploy.sh" "$T/repo" --loses-text "x"

echo
echo "-- 2-bis-a · un _huecos.tsv MAL FORMADO para la subida ------------------------"
# 🔴 27-oct-2026. La puerta imprimia «El fichero de huecos esta mal formado. Se
#    arregla antes de subir» y SUBIA. Paso en un sitio real: un estado escrito a
#    mano («cerrado 2026-10-22») fuera del vocabulario de holes.pl. Un hueco abierto
#    sigue sin bloquear (no es un defecto del arbol); el fichero roto, si.
printf 'id\tquien\tque\tmedido\tbloquea\tdesde\testado\nHUECO-01\tcliente\tel NIF\tpedido el 1-oct sin respuesta\tlegal\t2026-10-01\tcerrado 2026-10-22\n' > "$T/repo/_huecos.tsv"
printf 'portada con huecos rotos\n' > "$T/repo/index.html"
perl "$REF/receipt.pl" --escribir --repo "$T/repo" --json "$T/qa-verde.json" \
     --sitio "http://127.0.0.1:$PUERTO" >/dev/null
r "en ensayo lo dice y no para"                0 bash "$REF/deploy.sh" "$T/repo"
contiene "y avisa de que con --subir pararia"   "con --subir NO se subiria"
r "con --subir, huecos mal formados NO suben"  1 bash "$REF/deploy.sh" "$T/repo" --subir
contiene "lo dice"                             "NO SUBO: el fichero de huecos"
if grep -q 'portada con huecos rotos' "$T/servido/index.html"; then
  MAL=$((MAL+1)); printf '  FALLA %-52s\n' "y no ha subido nada"
else OK=$((OK+1)); printf '  PASA  %-52s\n' "y no ha subido nada"; fi
# Arreglado el estado, sube como siempre: el muro es el fichero roto, no los huecos.
printf 'id\tquien\tque\tmedido\tbloquea\tdesde\testado\nHUECO-01\tcliente\tel NIF\tpedido el 1-oct sin respuesta\tlegal\t2026-10-01\tcerrado\n' > "$T/repo/_huecos.tsv"
perl "$REF/receipt.pl" --escribir --repo "$T/repo" --json "$T/qa-verde.json" \
     --sitio "http://127.0.0.1:$PUERTO" >/dev/null
r "bien formado, sube"                         0 bash "$REF/deploy.sh" "$T/repo" --subir --pierde-texto "fixture"
no_contiene "sin el aviso del fichero roto"    "mal formado"
rm -f "$T/repo/_huecos.tsv"

echo
echo "-- 1-ter-b · EL PAQUETE ES LO QUE SELLO EL RECIBO (6-nov-2026) ----------------"
#  Una web, 20-oct: el tar de su subidor llevaba 121 ficheros y el recibo sellaba 120;
#  el de mas, una lista interna en una carpeta `_tareas/` nueva que ningun --exclude
#  cubria. G11 no lo ve: compara lo sellado con lo servido. El subidor de aqui empaqueta
#  como los de verdad (`tar c…f <destino> $EXCLUIR .` desde la raiz).
export SERVIDO="$T/servido"
cp "$T/repo/_deploy/deploy.conf" "$T/conf-antes"; cp "$T/repo/_deploy/subir.sh" "$T/subir-antes"
cat > "$T/repo/_deploy/subir.sh" <<'SH'
#!/usr/bin/env bash
# subida de pruebas como las de verdad: el tar del arbol con $EXCLUIR, extraido donde sirve el servidor
cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 1
. _deploy/deploy.conf
TMP="$(mktemp)"
tar cf "$TMP" $EXCLUIR .
tar xf "$TMP" -C "$SERVIDO"
rm -f "$TMP"
echo "  (subida de pruebas hecha)"
SH
#  Con el `_spec/` que dejo el bloque 9: en la primera version del bloque faltaba aqui,
#  y el paso lo cazo (6 FALLA del banco, todos por `_spec/site.json`). Es la forma del
#  defecto real: una carpeta interna que el EXCLUIR de la web no nombra.
printf 'EXCLUIR="--exclude=_deploy --exclude=_spec --exclude=*.md --exclude=.qa-recibo --exclude=.qa-arbol"\n' >> "$T/repo/_deploy/deploy.conf"
perl "$REF/receipt.pl" --escribir --repo "$T/repo" --json "$T/qa-verde.json" --sitio "http://127.0.0.1:$PUERTO" >/dev/null
r "el paquete es lo sellado: sube"                 0 bash "$REF/deploy.sh" "$T/repo" --subir
contiene "y lo dice"                                   "el paquete es lo sellado:"
contiene "con su cuenta"                               "todos en el recibo"
mkdir -p "$T/repo/_tareas"; printf 'ruta\tdestino\n' > "$T/repo/_tareas/redirecciones.tsv"
perl "$REF/receipt.pl" --escribir --repo "$T/repo" --json "$T/qa-verde.json" --sitio "http://127.0.0.1:$PUERTO" >/dev/null
r "una carpeta _algo/ nueva sin --exclude: NO sube" 1 bash "$REF/deploy.sh" "$T/repo" --subir
contiene "lo dice"                                     "EL PAQUETE LLEVA 1 FICHERO(S) QUE EL RECIBO NO SELLA"
contiene "y lo nombra"                                 "_tareas/redirecciones.tsv"
contiene "y dice como se arregla"                      "su --exclude en EXCLUIR"
if [ -e "$T/servido/_tareas/redirecciones.tsv" ]; then
  MAL=$((MAL+1)); printf '  FALLA %-52s\n' "y no ha subido nada"
else OK=$((OK+1)); printf '  PASA  %-52s\n' "y no ha subido nada"; fi
r "en ensayo lo dice y no para"                    0 bash "$REF/deploy.sh" "$T/repo"
contiene "y avisa de que con --subir pararia"          "con --subir, esto para la subida"
sed -i 's/^EXCLUIR="/EXCLUIR="--exclude=_tareas /' "$T/repo/_deploy/deploy.conf"
perl "$REF/receipt.pl" --escribir --repo "$T/repo" --json "$T/qa-verde.json" --sitio "http://127.0.0.1:$PUERTO" >/dev/null
r "con su --exclude, sube"                         0 bash "$REF/deploy.sh" "$T/repo" --subir
no_contiene "y ya no lo cuenta"                        "QUE EL RECIBO NO SELLA"
no_contiene "y sin TRAS_SUBIR no hay paso 6-ter"       "6-ter · lo que"
#  El caso que ya costo una vez: un CLAUDE.md servido en una tienda, con la arquitectura
#  y un cupon vivo dentro. El recibo no sella los .md; si el EXCLUIR no los saca, suben.
sed -i 's/ --exclude=\*\.md//' "$T/repo/_deploy/deploy.conf"
perl "$REF/receipt.pl" --escribir --repo "$T/repo" --json "$T/qa-verde.json" --sitio "http://127.0.0.1:$PUERTO" >/dev/null
r "un CLAUDE.md que EXCLUIR no saca: NO sube"      1 bash "$REF/deploy.sh" "$T/repo" --subir
contiene "y lo nombra"                                 "CLAUDE.md"
if [ -e "$T/servido/CLAUDE.md" ]; then
  MAL=$((MAL+1)); printf '  FALLA %-52s\n' "y el CLAUDE.md no esta servido"
else OK=$((OK+1)); printf '  PASA  %-52s\n' "y el CLAUDE.md no esta servido"; fi
#  Lo que no se puede rehacer se dice: un subidor que no es un tar, o que vive fuera.
cp "$T/subir-antes" "$T/repo/_deploy/subir.sh"
r "un subidor que no es tar: no para"               0 bash "$REF/deploy.sh" "$T/repo"
contiene "y dice NO MEDIDO con su porque"              "1-ter-b · el paquete contra el recibo · NO MEDIDO: el subidor no empaqueta"
mkdir -p "$T/fuera"; cp "$T/repo/_deploy/subir.sh" "$T/fuera/subir.sh"
sed -i 's|^SUBIDA=.*|SUBIDA=../fuera/subir.sh|' "$T/repo/_deploy/deploy.conf"
r "un subidor fuera de _deploy/: no para"           0 bash "$REF/deploy.sh" "$T/repo"
contiene "y dice desde donde no lo sabe"               "no vive en _deploy/ de este repo"
cp "$T/conf-antes" "$T/repo/_deploy/deploy.conf"; cp "$T/subir-antes" "$T/repo/_deploy/subir.sh"; rm -rf "$T/repo/_tareas" "$T/fuera"

echo
echo "-- 6-ter · LO QUE LA WEB PIDE MEDIR TRAS SUBIR (TRAS_SUBIR, 6-nov-2026) --------"
#  La orden de verdad busca en Search Console las URLs con impresiones que se quedan
#  sin 301; aqui, tres guiones que contestan como ella: PASA, AVISO y NO MEDIDO.
#  Lo que se mira: que corre DESPUES de subir, que no para nada, que lo que no pasa
#  sale con sus lineas y en el cierre, y que queda en el historial.
cp "$T/repo/_deploy/deploy.conf" "$T/conf-antes"
#  La ruta, en forma de bash: en Windows $TEMP trae barras invertidas, y la orden
#  pasa por bash -c, que se las come (ver el ultimo caso).
TP="$(cd "$T" && pwd)"
printf '%s\n' 'echo "http://127.0.0.1/ · 3 URLs con impresiones · 1 fuera de los sitemaps"' \
  'echo "  PASA  http://127.0.0.1/viejo  (12 impr.) · 301 en un salto"' 'exit 0' > "$T/tras-pasa.sh"
printf '%s\n' 'echo "http://127.0.0.1/ · 3 URLs con impresiones · 2 fuera de los sitemaps"' \
  'echo "  FALLA  http://127.0.0.1/servicios  (40 impr., 2 clics) · responde 404"' \
  'echo "  PASA  http://127.0.0.1/viejo  (12 impr.) · 301 en un salto"' 'exit 1' > "$T/tras-aviso.sh"
printf '%s\n' 'echo "NO MEDIDO: no hay acceso a Search Console"' 'exit 2' > "$T/tras-nm.sh"
printf 'AFTER_UPLOAD="bash %s/tras-pasa.sh"\n' "$TP" >> "$T/repo/_deploy/deploy.conf"
r "con AFTER_UPLOAD que pasa: sube"                  0 bash "$REF/deploy.sh" "$T/repo" --subir --pierde-texto "fixture"
contiene "y la corre tras subir"                       "6-ter · lo que"
contiene "y dice PASA con su cabecera"                 "PASA · http://127.0.0.1/ · 3 URLs con impresiones"
no_contiene "y el cierre no lo nombra"                 "tras subir,"
cp "$T/conf-antes" "$T/repo/_deploy/deploy.conf"
printf 'TRAS_SUBIR="bash %s/tras-aviso.sh"\n' "$TP" >> "$T/repo/_deploy/deploy.conf"
r "con TRAS_SUBIR que avisa: sube igual, no para"    0 bash "$REF/deploy.sh" "$T/repo" --subir --pierde-texto "fixture"
contiene "y dice AVISO"                                "AVISO · http://127.0.0.1/ · 3 URLs con impresiones"
contiene "y ensena la linea que falla"                 "FALLA  http://127.0.0.1/servicios"
no_contiene "y no ensena las que pasan"                "PASA  http://127.0.0.1/viejo"
contiene "y lo lleva al cierre"                        "tras subir, bash"
if grep -qE 'TRAS_SUBIR AVISO: .*FALLA +http://127.0.0.1/servicios' "$QA_RECIBOS_DIR/history.tsv" 2>/dev/null; then
  OK=$((OK+1)); printf '  PASA  %-52s\n' "y queda en el historial con su linea"
else MAL=$((MAL+1)); printf '  FALLA %-52s\n' "y queda en el historial con su linea"
     grep 'TRAS_SUBIR' "$QA_RECIBOS_DIR/history.tsv" 2>/dev/null | tail -2 | sed 's/^/          /'; fi
cp "$T/conf-antes" "$T/repo/_deploy/deploy.conf"
printf 'TRAS_SUBIR="bash %s/tras-nm.sh"\n' "$TP" >> "$T/repo/_deploy/deploy.conf"
r "con TRAS_SUBIR que no mide: sube igual"           0 bash "$REF/deploy.sh" "$T/repo" --subir --pierde-texto "fixture"
contiene "y dice NO MEDIDO con su codigo"              "NO MEDIDO · la orden salio con 2"
contiene "y lo lleva al cierre"                        "sin medir (exit 2)"
no_contiene "y no culpa a las barras"                  "barras invertidas"
#  Y en ensayo no corre: mide lo servido, y en ensayo no se ha servido nada nuevo.
r "en ensayo no la corre"                            0 bash "$REF/deploy.sh" "$T/repo"
no_contiene "y no sale el 6-ter"                       "6-ter · lo que"
#  Una ruta de Windows con \ en la orden: bash -c se come las barras. Se dice por que.
cp "$T/conf-antes" "$T/repo/_deploy/deploy.conf"
printf '%s\n' 'TRAS_SUBIR="bash C:\no-existe\tras.sh"' >> "$T/repo/_deploy/deploy.conf"
r "con una ruta C:\...: sube igual"                   0 bash "$REF/deploy.sh" "$T/repo" --subir --pierde-texto "fixture"
contiene "y dice NO MEDIDO"                            "NO MEDIDO · la orden salio con 127"
contiene "y dice que son las barras"                   "barras invertidas"
cp "$T/conf-antes" "$T/repo/_deploy/deploy.conf"; rm -f "$T"/tras-*.sh

echo
echo "==============================================================================="
printf "  %d PASA · %d FALLA\n" "$OK" "$MAL"
echo "==============================================================================="
[ "$MAL" = 0 ] || exit 1
