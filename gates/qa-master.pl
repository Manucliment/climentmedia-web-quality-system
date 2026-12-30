#!/usr/bin/env perl
# =============================================================================
#  qa-master.pl  ·  EL punto de entrada del QA de una web nuestra
# =============================================================================
#  Perl 5 puro (viene con Git Bash). NO hay node ni python en esta maquina.
#  Depende de: curl (con -L y --compressed) y, opcionalmente, openssl.
#
#  POR QUE EXISTE
#  --------------
#  Teniamos gates sueltos —_audit.sh, audit-vs-source.sh, measure-screens.js,
#  structure-gate.js, linking-gate.pl, el de CPL, cruzar-medicion.sh— en una
#  TABLA. Una tabla es un catalogo, no un paso. Ya esta escrito en las reglas de
#  la casa: **una regla que nada obliga a mirar no es un sistema**. Este fichero
#  es el paso: se corre uno, y devuelve PASA o FALLA con la lista de lo que
#  falla, donde, y que hacer.
#
#  EL META-PATRON QUE LO MOTIVA (sintesis 10-ago-2026, 5 webs)
#  ----------------------------------------------------------
#  Especificacion y gate nunca estaban cableados entre si:
#    · 09 §2.11 especifica el 404 · 08-qa-final lo menciona 0 veces · site-d
#      sirve 796 bytes con 0 enlaces.
#    · web-page-standard §1 exige og:image:alt desde el 5-ago · 4 de 5 webs al 0%,
#      incluida aquella donde vive el estandar.
#    · 09 §1 exige data-sec · 0 de 121 paginas lo declaraban (agosto de 2026;
#      en noviembre ya lo emiten casi todas: ver EST-02).
#  Cada comprobacion de aqui lleva su PROCEDENCIA escrita, para que se vea de
#  que linea de que documento sale. Si el documento cambia, el gate cambia.
#
#  LAS CUATRO SENALES, Y POR QUE SON CUATRO
#  ----------------------------------------
#    FALLO         · medido, y esta mal. No se despliega.
#    AVISO         · medido, y hay que mirarlo. No bloquea por si solo.
#    NO VERIFICADO · NADIE LO HA MIRADO. No es un aprobado.
#    ACEPTADO      · medido, esta mal, y alguien FIRMO que es una decision de
#                    negocio y no un defecto nuestro. No cuenta para el
#                    veredicto; sale en el recibo con su nombre; CADUCA.
#  El tercero es el motivo de este fichero tanto como el primero: hoy se reporta
#  como verde lo que nadie ha mirado, y un informe sin la linea de lo que se ha
#  dejado fuera se lee como si lo cubriera todo.
#
#  🔴 EL CUARTO (11-ago-2026) · ACEPTADO · <repo>/_deploy/aceptado.conf
#     EL FALLO que lo trae: el gate no sabia distinguir un defecto NUESTRO de
#     una decision del CLIENTE. Trataba igual «el favicon pesa 320 KB» que «el
#     cliente no ha decidido el plazo de conservacion de los leads». Medido en
#     site-a: de sus 8 FALLOS, CERO eran defectos del arbol —3 falsos positivos
#     del gate y 5 decisiones ya tomadas—. Con eso ninguna web puede estar verde
#     mientras haya una decision pendiente, y siempre las hay: **un gate que
#     nunca se puede satisfacer es un gate que alguien apaga**.
#     NO es `--aun-asi` (eso es para lo que esta SIN MIRAR, y no toca el rojo).
#     La seccion 10-bis lleva el diseño entero y por que cada tuerca esta donde
#     esta; el resumen es que se declara en el REPO y no en la linea de ordenes,
#     que exige cinco campos, que se acepta un HALLAZGO y no un CHECK, que
#     caduca a los 90 dias, y que hay cosas que no se pueden aceptar nunca.
#
#  DEGRADA, NO SE BLOQUEA
#  ----------------------
#  Todo lo que necesita DOM (densidad, fila coja, foco real, LCP) NO se salta en
#  silencio: se emite el snippet exacto que hay que pegar (`--snippet`) y, si se
#  devuelve su JSON (`--dom fichero.json`), se evalua. Sin el, queda NO
#  VERIFICADO con la instruccion al lado. Un QA que exige un navegador que hoy no
#  compone frames no se puede correr.
#
#  🔴 LOS DOS MOMENTOS (arreglo del 11-ago-2026) · ANTES y DESPUES
#  ---------------------------------------------------------------
#  EL FALLO, encontrado en el primer uso real de la puerta: este fichero
#  escribia un recibo que SELLA EL ARBOL DEL REPO (118 ficheros, su md5) con un
#  VEREDICTO sacado de medir PRODUCCION. Son dos artefactos distintos pegados
#  con cinta, y el resultado es un bucle:
#      · site-d, 11-ago: recibo «VEREDICTO: FALLA» por los 11 defectos que el
#        despliegue pendiente viene A ARREGLAR. La puerta se niega a subir el
#        arreglo porque produccion esta mal, y produccion esta mal porque no se
#        ha subido el arreglo. El gate bloquea justo la mejora que existe para
#        permitir.
#      · Y al reves es peor: un repo con un defecto NUEVO recibe recibo VERDE si
#        produccion —que es lo que se mide— esta bien. El recibo no decia NADA
#        sobre lo que se iba a subir.
#
#  Los dos momentos, ahora separados y los dos obligatorios:
#      1 · ANTES de subir   → se mide el CANDIDATO: el arbol del repo, servido
#                             por HTTP en local (`--candidato`). Es lo unico que
#                             puede responder «¿esto que voy a subir esta bien?».
#      2 · DESPUES de subir → se mide PRODUCCION: G11, lo servido frente al
#                             recibo (`deploy.sh REPO --servido`). Es lo unico
#                             que puede responder «¿el visitante ve esto?».
#  Ninguno sustituye al otro y el recibo dice EN SU CARA cual de los dos es
#  (`MEDIDO-CONTRA: CANDIDATO | PRODUCCION`). Un recibo que no los distingue es
#  el fallo de hoy con otra ropa.
#
#  ⚠️ EL CANDIDATO SE SIRVE POR HTTP, NO POR file://
#     Estas webs enlazan en raiz-relativo (`/styles.css`). Con `file://` eso
#     resuelve a la raiz del disco y el gate mediria una pagina sin CSS, sin JS
#     y sin imagenes: verde por vacio. Se levanta un servidor estatico minimo en
#     127.0.0.1 y se mide ahi. El SITIO del recibo sigue siendo el dominio real
#     —lo compara `deploy.sh`—, y las URLs viajan por dentro en el espacio de
#     produccion: la traduccion a `localhost` ocurre SOLO en `fetch()`, que es el
#     unico punto por el que pasa la red.
#
#  ⚠️ LO QUE EL CANDIDATO NO PUEDE MEDIR SALE «NO VERIFICADO», NUNCA «PASA».
#     Compresion, cabeceras de cache, que el host devuelva 404 de verdad y G11
#     son configuracion del SERVIDOR, no del arbol. Contra el candidato saldrian
#     verdes por construccion —los contestaria mi propio servidor de pruebas— y
#     un PASA que no se ha medido es exactamente la enfermedad que este fichero
#     existe para curar. Se listan uno a uno en el informe, con su motivo, y en
#     el recibo bajo `NV-POR-CANDIDATO:`.
#
#  USO
#  ---
#    perl qa-master.pl https://dominio.tld [opciones]
#    perl qa-master.pl @urls.txt --tipo servicio
#
#    ANTES de subir:  perl qa-master.pl https://dominio.tld --repo DIR --candidato
#    DESPUES:         bash deploy.sh DIR --servido            (G11)
#
#    --tipo T           home|servicio|ciudad|ficha|hub|guia|comparativa|precios|
#                       contacto|gracias|legal|404|landing|nosotros|empleo
#                       (por defecto: el `data-tipo` de cada pagina, y si no
#                       declara ninguno, se infiere de la ruta). La lista buena
#                       es la de anatomy.tsv: esta linea es un recordatorio.
#    --solo L[,L...]    seo,rendimiento,a11y,medicion,estructura
#    --gracias /ruta    ruta de la pagina de GRACIAS. 🔴 El fallo mas caro que
#                       hemos tenido vive en la unica pagina que el gate no
#                       visitaba (G1: site-d, 3 etiquetas que no disparan).
#    --contacto /ruta   ruta de la pagina de contacto
#    --repo DIR         repo local: habilita md5 repo-vs-produccion (G11),
#                       lector de data-* (G12) y tokens de la paleta en local
#    --candidato        🔴 MIDE EL ARBOL DEL REPO, NO PRODUCCION. Levanta un
#                       servidor estatico en 127.0.0.1 sobre --repo (obligatorio)
#                       y mide ahi. El recibo lo estampa: MEDIDO-CONTRA: CANDIDATO.
#                       Es el gate de ANTES de subir. NO sustituye a G11.
#    --css URL|FICHERO  hoja de tokens explicita (por defecto se descubre)
#    --dom FICHERO      JSON devuelto por el snippet del navegador
#    --contenedor FICH  gtm.js desde un fichero en vez de descargarlo. MED-03,
#                       MED-05 y MED-07 viven dentro de "si el contenedor se ha
#                       podido descargar", asi que sin esto solo se pueden probar
#                       contra webs vivas -- que caducan y no se pueden congelar
#                       en un repo publico. Es la hermana de --dom: misma idea,
#                       otro instrumento.
#    --snippet          imprime el snippet y sale (no toca la red)
#    --json FICHERO     vuelca el resultado completo en JSON
#    --cache DIR        directorio de cache de descargas. NUNCA dentro del repo
#                       de la web: acaba commiteado y viaja con sus bytes viejos.
#                       Cada descarga deja un `.when` con su fecha.
#    --cache-horas N    (--cache-hours) cuantas horas puede tener una descarga de
#                       OTRA corrida para reutilizarla. Por defecto 0: solo vale
#                       lo bajado en esta. Lo reutilizado sale en la cabecera
#                       (CACHE) y en el JSON. Sin fecha, nunca se reutiliza.
#    --max-urls N       tope de URLs a recorrer (por defecto 25)
#    --una-sola         NO expandir por sitemap: auditar solo la URL tecleada
#                       (el comportamiento de antes del 10-ago-2026)
#    --muestra N        paginas que recorre la lente de RENDIMIENTO, que es la
#                       cara (descarga cada recurso). Por defecto 3.
#    --sin-red          solo lo que no necesita red (exige --repo)
#    -q                 solo FALLO / AVISO / NO VERIFICADO
#
#  🔴 EL ALCANCE SE DECLARA (arreglo 0.2/0.3 del 10-ago-2026)
#     Antes: se tecleaba UNA url y cuatro de las cinco lentes miraban SOLO esa,
#     sin decirlo. Consecuencias medidas:
#       · site-b: «[PASA] SEO-02 titles unicos · DATO 1 paginas» en una tienda
#         con 50 fichas que comparten title. Con la lista entera: 2 repetidos.
#       · el veredicto dependia del ORDEN de la lista: las mismas dos URLs
#         daban «A11Y-08 FALLO» o «A11Y-08 PASA» segun cual fuera la primera.
#     Ahora: con una sola URL se construye la lista desde el sitemap que este
#     fichero YA descargaba para SEO-16, cada lente agrega sobre todas las
#     paginas que mira, y el informe imprime un bloque ALCANCE con cuantas de
#     cuantas ha mirado cada una. Una lente que mira 1 de 25 lo dice.
#
#  🔴 EL ALCANCE SE EMITE, NO SOLO SE IMPRIME (arreglo P5 del 10-ago-2026)
#     Antes el bloque ALCANCE salia por pantalla y ahi moria: no se le pasaba a
#     receipt.pl, asi que TODOS los recibos decian «ALCANCE: NO DECLARADO»
#     mientras sellaban arboles enteros. Y el denominador era la LISTA, no el
#     sitio: «SEO 25 de 25 · todas» debajo de «25 del sitemap (40 disponibles)».
#     Las dos lineas no pueden ser verdad a la vez.
#
#     FORMATO EMITIDO — otro agente lo va a leer, asi que esta escrito aqui:
#
#     1) POR PANTALLA, bloque ALCANCE. Una linea por lente:
#            <LENTE>  <miradas> de <total> del sitio [· TODAS]
#                       (<miradas> de <lista> de la lista auditada)
#                       <nota: que checks son por pagina y cuales del sitio>
#        <total> es el numero de URLs del SITEMAP. Si no se ha podido saber
#        —sin red, sin sitemap—, la cabecera lo dice: «de la lista» y un aviso
#        de que NO se sabe que porcion del sitio es. «TODAS» solo aparece
#        cuando miradas >= total del SITIO.
#
#     2) A receipt.pl (contrato con receipt.pl::alcance_lineas), cinco claves:
#            alcance     => { LENTE => [ url, url, ... ], ... }   una por lente
#                                                                 CORRIDA
#            alcance_sitio      => URLs que tiene el SITIO (sitemap) | undef
#            alcance_lista      => URLs pedidas, sin deduplicar
#            alcance_documentos => documentos distintos (tras dedupe por md5)
#            alcance_dom => "fichero.json (innerWidth=NNN, innerHeight=NNN, pagina=URL)" | undef
#        De ahi salen en el recibo, y quedan bajo el SELLO:
#            ALCANCE-URLS: N                  distintas, union de las lentes
#            ALCANCE-SITIO: N | NO SE SABE    el denominador honesto
#            ALCANCE-LISTA / ALCANCE-DOCUMENTOS
#            ALCANCE-FICHEROS-SELLADOS: M     el arbol que firma el recibo
#            ALCANCE-PAGINAS-SELLADAS: P      las paginas HTML de ese arbol
#            ALCANCE-PAGINAS-MEDIDAS: Q       cuantas de esas P se han mirado
#            ALCANCE-<LENTE>: N de M del sitio - URLS 1-25 | NO CORRIDA
#            ALCANCE-URL-001..NNN: la lista completa, una por linea
#        La distancia entre ALCANCE-PAGINAS-MEDIDAS y ALCANCE-PAGINAS-SELLADAS
#        es la parte del arbol que va FIRMADA pero NO MEDIDA. `receipt.pl
#        --verificar` la imprime en voz alta, con nombres de fichero.
#
#     3) En el --json, bajo la clave `alcance`:
#            { sitio_urls, lista_urls, documentos,
#              por_lente => { LENTE => { miradas, urls[], nota } } }
#
#     🔴 Y EL ALCANCE DECIDE (11-ago-2026): un recibo sin alcance declarado, o
#        con un alcance irrisorio frente a las paginas que sella, NO vale como
#        verde para desplegar. El criterio y su justificacion viven en UN sitio,
#        receipt.pl seccion 3-ter. Resumen: 1 de cada 3 paginas selladas, o 25
#        paginas —lo que da una corrida completa por defecto—, asi que ninguna
#        corrida normal puede fallarlo; solo la que mide menos a proposito.
#
#  🔴 UN DOCUMENTO NO SON N PAGINAS (arreglo P2 del 10-ago-2026)
#     La lista deduplicaba por CADENA DE URL. shop.site-b.example declara 67 URLs
#     y sirve ONCE documentos: `loja.html?cat=*` es un solo fichero (md5
#     e55587a629cc) y `produto.html?sku=*` otro (39f60689ed61). Con eso, SEO-02
#     contaba un fichero cuatro veces, SEO-04 castigaba una canonicalizacion
#     bien hecha, y EST-01 y SEO-06 llevaban el denominador inflado. Ahora se
#     deduplica por md5 del HTML SERVIDO. Lo que NO se pierde: que 50 URLs
#     sirvan el mismo title a un rastreador sin JS sigue siendo un defecto, lo
#     dice SEO-14, y lo dice UNA vez.
#
#  SALIDA / EXIT
#  -------------
#    VEREDICTO: PASA | FALLA        exit 0 si PASA, 1 si FALLA, 2 si no se pudo
#                                   correr (que NO es lo mismo que PASA), y
#                                   3 si alguna LENTE corrio y no midio nada
#                                   (que tampoco es lo mismo que PASA: es la
#                                   regla 10 de 00-formula.md · 07-trampas §18).
#
#  🔴 REGLA DE PUBLICACION (G14 · SKILL.md + 06-publicar.md)
#     En rojo NO se despliega. El gate de densidad existe desde el 7-ago y tres
#     dias despues 12 de 15 paginas seguian en rojo: sin esta regla, los gates
#     son informes.
# =============================================================================

use strict;
use warnings;
use utf8;                 # ⚠️ sin esto los literales salen doble-codificados
use POSIX qw(strftime floor);
use File::Path qw(make_path);
use File::Temp qw(tempdir);
use File::Spec;           # devnull: `codigo_sin_seguir` tira la respuesta
use Digest::MD5 qw(md5_hex);
use JSON::PP;
use Encode ();            # REN-04: recorrer el texto por CARACTER, no por byte

binmode(STDOUT, ':encoding(UTF-8)');
binmode(STDERR, ':encoding(UTF-8)');

# ── Constantes de instrumento ────────────────────────────────────────────────
my $UA = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
       . '(KHTML, like Gecko) Chrome/128.0.0.0 Safari/537.36';
# 15-nov-2026 · LO QUE PIDE CHROME PARA UNA IMAGEN. El CDN de una tienda negocia el formato por Accept: sin el, da PNG o JPEG
#    (un logo, 13.119 B); con el del navegador, AVIF (5.208 B). REN-02 y el peso de la pagina pedian sin Accept y juzgaban
#    un fichero que el navegador no baja. Se manda en las imagenes (tipo img e icon); el resto sigue con el de curl.
my $ACCEPT_IMG = 'image/avif,image/webp,image/apng,image/svg+xml,image/*,*/*;q=0.8';
# ⚠️ Sin -L se mide el cuerpo de un 301, no la pagina. Sin UA de navegador,
#    shop.site-b.example devuelve 403 (y sus .js piden Referer).

# =============================================================================
#  0 · ARGUMENTOS
# =============================================================================
my %opt = (
    tipo      => '',
    solo      => '',
    gracias   => '',
    contacto  => '',
    repo      => '',
    css       => '',
    dom       => '',
    contenedor => '',      # gtm.js desde un fichero, para poder probar MED-03/05/07 sin red
    json      => '',
    cache     => '',
    # 🔴 7-oct-2026 · cuantas horas puede tener una descarga de OTRA corrida para
    #    reutilizarla. 0 = solo vale lo bajado en esta. Ver «LA CACHE NO MIDE EL
    #    PASADO», junto a $CACHE.
    'cache-horas' => 0,
    'max-urls'=> 25,
    muestra   => 3,         # paginas que recorre la lente cara (RENDIMIENTO)
    snippet   => 0,
    'sin-red' => 0,
    'una-sola'=> 0,         # no expandir por sitemap
    candidato => 0,         # medir el ARBOL DEL REPO, no produccion
    q         => 0,
    recibo    => '',        # ruta del recibo; por defecto <repo>/.qa-recibo
    'sin-recibo' => 0,      # no escribirlo (para pruebas; NO para desplegar)
    horas     => 12,        # ventana de frescura que se estampa en el recibo
    # 🔴 Ver la evidencia ENTERA de cada hallazgo, no la muestra que se imprime.
    #    Existe por el estado ACEPTADO: la huella cubre el conjunto completo, y
    #    quien va a FIRMAR que un hallazgo se acepta tiene derecho a leer lo que
    #    esta silenciando antes de firmarlo. Sin esto, la huella seria un hash
    #    que nadie puede auditar, y un silenciador que nadie audita es el `# noqa`
    #    global del que este mecanismo existe para huir.
    evidencia => 0,
);
my @targets;
{
    my @a = @ARGV;

    # -- English aliases -------------------------------------------------
    # The option KEY is the captured name ($opt{$1}), so the internal keys
    # cannot be renamed without touching every lookup in this file. Aliases
    # are additive instead: they cannot break an existing invocation, and
    # they are the pattern this program already uses for lens names
    # (`--solo perf` and `--solo struct` have always worked).
    # Documented in gates/README.md. Both spellings are supported.
    my %ALIAS = (
        '--type'       => '--tipo',      '--only'      => '--solo',
        '--thanks'     => '--gracias',   '--contact'   => '--contacto',
        '--sample'     => '--muestra',   '--receipt'   => '--recibo',
        '--hours'      => '--horas',     '--candidate' => '--candidato',
        '--no-network' => '--sin-red',   '--no-receipt'=> '--sin-recibo',
        '--single'     => '--una-sola',  '--evidence'  => '--evidencia',
        '--container'  => '--contenedor', '--cache-hours' => '--cache-horas',
    );
    @a = map { $ALIAS{$_} // $_ } @a;

    while (@a) {
        my $x = shift @a;
        if ($x =~ /^--(tipo|solo|gracias|contacto|repo|css|dom|contenedor|json|cache|cache-horas|max-urls|muestra|recibo|horas)$/) {
            $opt{$1} = shift(@a) // '';
        } elsif ($x =~ /^--(snippet|sin-red|sin-recibo|una-sola|candidato|evidencia)$/) {
            $opt{$1} = 1;
        } elsif ($x eq '-q') {
            $opt{q} = 1;
        } elsif ($x eq '--aceptados' || $x eq '--accepted') {
            # 19-nov-2026 · LAS ACEPTACIONES DE UN REPO, CON LAS MISMAS CINCO CERRADURAS, PARA OTRO PASO.
            #    La puerta (2-septies) juzga el marcado con page-type-gate.pl, que no es este programa, y
            #    tiene que aceptar un FALLO firmado igual que aqui: un lector, no dos (dos copias de una
            #    regla divergen). Solo lectura; sin red y sin recibo. Una linea por entrada, con tabuladores:
            #      VALE      CHECK  HALLAZGO  HASTA  ACEPTA  MOTIVO
            #      CADUCADA  CHECK  HALLAZGO  HASTA
            #      NO VALE   LINEA  POR QUE
            my $r = shift(@a) // '';
            die "uso: perl qa-master.pl --aceptados <repo>\n" if $r eq '' || !-d $r;
            my ($buenas, $malas) = lee_aceptados($r);
            binmode STDOUT, ':encoding(UTF-8)';
            for my $e (@$buenas) {
                my @c = map { my $v = $_ // ''; $v =~ s/[\t\r\n]+/ /g; $v } ($e->{CHECK}, _norm_ev($e->{HALLAZGO}), $e->{_hasta_iso}, $e->{ACEPTA}, $e->{MOTIVO});
                print join("\t", (time > $e->{_fin} ? 'CADUCADA' : 'VALE'), (time > $e->{_fin} ? @c[0..2] : @c)), "\n";
            }
            print join("\t", 'NO VALE', $_->{_linea} // '?', $_->{_mal}), "\n" for @$malas;
            exit 0;
        } elsif ($x =~ /^-h|^--help$/) {
            exec($^X, '-e', 'open my $f,"<",$ARGV[0]; while(<$f>){ last unless /^#/; print substr($_,2) }', $0);
        } elsif ($x =~ /^-/) {
            die "opcion desconocida: $x\n";
        } else {
            push @targets, $x;
        }
    }
}

# 🔴 5-nov-2026 · D-057 · COMO VOLVER A MEDIR ESTO EN PRODUCCION, CON LA MISMA REGLA.
#    La puerta deja pasar un FALLO (o un sin mirar) del candidato si produccion lo
#    tiene igual, y para saberlo vuelve a correr este programa sobre la web publicada
#    con lo que decide QUE se mide y COMO: la URL, el tipo, las lentes, el tope de
#    paginas, la muestra, gracias y contacto. Va al recibo, bajo el SELLO, y fuera
#    se queda lo que no es regla: --candidato (es lo que cambia), --repo (lo pone la
#    puerta), --recibo y --json (son salidas), --cache (produccion se pide fresca: «la
#    cache no mide el pasado»), --dom (es la foto de OTRA pagina: con la del
#    candidato, produccion «coincidiria» siempre) y --contenedor (en produccion
#    cuenta el contenedor publicado, no un fichero). Una ruta local se escribe entera.
my @QA_REPETIR;
{
    my $abs = sub { my $p = shift; return $p if $p =~ m{^(?:[a-z]+:|/|[A-Za-z]:[\\/])}i || !-e $p;
                    require Cwd; my $a = Cwd::abs_path($p); return defined $a ? $a : $p };
    push @QA_REPETIR, map { /^@(.+)$/ ? '@' . $abs->($1) : $_ } @targets;
    for my $k (qw(tipo solo gracias contacto max-urls muestra)) {
        push @QA_REPETIR, "--$k", $opt{$k} if defined $opt{$k} && $opt{$k} ne '';
    }
    push @QA_REPETIR, '--css', $abs->($opt{css}) if $opt{css} ne '';
    push @QA_REPETIR, '--una-sola' if $opt{'una-sola'};
}

# --snippet no toca la red: se puede pedir siempre.
if ($opt{snippet}) { print snippet_js(); exit 0; }

@targets or die "uso: perl qa-master.pl https://dominio.tld [opciones]  (--help)\n";

# @fichero = lista de URLs
my @URLS;
my $DE_FICHERO = 0;        # la lista la ha dado el usuario, no la he inferido yo
for my $t (@targets) {
    if ($t =~ /^\@(.+)$/) {
        $DE_FICHERO = 1;
        open my $fh, '<', $1 or die "no puedo leer $1: $!\n";
        while (<$fh>) { chomp; s/\s+$//; push @URLS, $_ if /^https?:/ }
        close $fh;
    } else {
        push @URLS, $t;
    }
}
@URLS = @URLS[0 .. ($opt{'max-urls'}-1)] if @URLS > $opt{'max-urls'};
$_ =~ s{/$}{} for @URLS;   # normaliza; la raiz queda como https://host

# Lo que se PIDIO, antes de expandir. SEO-16 pregunta «¿la pagina que me has
# dado esta en el sitemap?»: si se comparara contra la lista expandida —que
# SALE del sitemap— la respuesta seria «si» siempre, y el check dejaria de
# medir nada.
my @URLS_PEDIDAS = @URLS;
my %URL_PEDIDA   = map { $_ => 1 } @URLS_PEDIDAS;   # a estas, y solo a estas, se les aplica --tipo
my $EXPANDIDO    = '';     # texto que explica de donde salio la lista

my %LENTE_ON = map { $_ => 1 } qw(seo rendimiento a11y medicion estructura);
if ($opt{solo} ne '') {
    %LENTE_ON = ();
    # 🔴 26-sep-2026 · `--only measurement` NO CORRIA NINGUNA LENTE, Y CALLABA.
    #    «measurement» empieza por «mea», no por «med»: no casaba con ninguna
    #    lente, se guardaba tal cual, y ninguna lente se llama asi. Es la orden de
    #    paths/3-add-page.md para la pagina legal. Ahora `mea` es medicion, y una
    #    lente que no existe sale con 2 en vez de medir nada en silencio.
    my %LENTE_EXISTE = map { $_ => 1 } qw(seo rendimiento a11y medicion estructura);
    for my $pedida (split /\s*,\s*/, lc $opt{solo}) {
        my $l = $pedida;
        $l = 'a11y'        if $l =~ /^(accesib|a11y)/;
        $l = 'rendimiento' if $l =~ /^(rend|perf)/;
        $l = 'medicion'    if $l =~ /^(med|mea|legal)/;
        $l = 'estructura'  if $l =~ /^(est|struct)/;
        $l = 'seo'         if $l =~ /^seo/;
        $LENTE_EXISTE{$l} or do {
            print STDERR "  Lente desconocida: '$pedida'. Hay: seo, rendimiento (perf),"
                       . " a11y, medicion (measurement, legal), estructura (structure).\n";
            exit 2 };
        $LENTE_ON{$l} = 1;
    }
}

my $BASE = $URLS[0];
my ($SCHEME, $HOST) = $BASE =~ m{^(https?)://([^/]+)} ? ($1,$2) : ('https', $BASE);
my $ROOT = "$SCHEME://$HOST";

# =============================================================================
#  0-bis · EL CANDIDATO  ·  medir el arbol que se va a subir, no el que ya esta
# =============================================================================
#  Ver «LOS DOS MOMENTOS» en la cabecera. Aqui solo se monta la maquinaria:
#    · se comprueba que la peticion tiene sentido (sin --repo no hay candidato
#      que medir, y --sin-red mediria la nada);
#    · se levanta un servidor estatico en 127.0.0.1 sobre el repo;
#    · se dejan puestas las dos traducciones de URL que usa `fetch`.
#
#  🔴 Exit 2, no 1, si algo de esto falla. «No se pudo correr» NO es «FALLA» ni
#     mucho menos «PASA»: son las tres senales de siempre y confundirlas aqui
#     seria fabricar un rojo o un verde que nadie ha medido.
my $CAND_ON   = $opt{candidato} ? 1 : 0;
my $CAND_PORT = 0;
my $CAND_PID  = 0;
my ($CAND_DENTRO, $CAND_FUERA) = (0, 0);   # peticiones al arbol / a fuera
my @NV_CAND;                 # ids que quedan SIN VERIFICAR *por* medir el candidato

if ($CAND_ON) {
    if ($opt{repo} eq '' || !-d $opt{repo}) {
        print STDERR "--candidato necesita --repo DIR (el arbol que se va a subir).\n";
        print STDERR "Sin repo no hay candidato: lo unico que quedaria por medir es produccion,\n";
        print STDERR "que es justo lo que este modo viene a NO hacer.\n";
        exit 2;
    }
    if ($opt{'sin-red'}) {
        print STDERR "--candidato y --sin-red se excluyen: el candidato SE SIRVE POR HTTP.\n";
        exit 2;
    }
}

# ⚠️ En modo candidato NO se reutiliza el --cache. La cache esta indexada por
#    URL, y la MISMA URL sirve bytes distintos en produccion y en el candidato
#    —y bytes distintos en cada version del arbol—. Reutilizarla es la receta
#    exacta de un verde heredado de otra medicion: el fallo mas caro de esta
#    familia (mismo identificador, contenido de otra cosa) ya nos costo una vez.
my $CACHE = ($CAND_ON ? tempdir(CLEANUP => 1) : ($opt{cache} || tempdir(CLEANUP => 1)));
make_path($CACHE) unless -d $CACHE;
my $CACHE_NOTA = ($CAND_ON && $opt{cache} ne '')
    ? 'cache ignorada a proposito en modo candidato (la misma URL sirve otros bytes)' : '';

# 🔴 7-oct-2026 · LA CACHE NO MIDE EL PASADO.
#    `fetch` reutilizaba CUALQUIER descarga propia que encontrara en --cache, sin
#    mirar de cuando era. Una web de cliente llevaba su cache DENTRO del repo, y
#    commiteada: siete semanas. Medida «de produccion» con ella, dio cuatro FALLOS
#    a la vez -«28 de 28 ficheros distintos» entre ellos- sobre un sitio que
#    servia byte a byte lo del repo. Era la web de siete semanas antes, impresa
#    como la de hoy y sin una sola senal.
#    LA REGLA: se reutiliza lo bajado EN ESTA CORRIDA. Lo de otra corrida, solo
#    si dice cuando se bajo y si es mas joven que --cache-horas N (0 por
#    defecto); y entonces se DECLARA en la cabecera y en el JSON. Sin fecha,
#    nunca: es la forma exacta de una cache commiteada o de una de antes de hoy.
#    ⚠️ La fecha va DENTRO de un `.when` que escribe este programa al bajar. La
#       del fichero no vale: lo que sale de git, de un `cp` o de un `tar` lleva
#       la de HOY, y una cache de hace siete semanas pareceria recien bajada.
#       (crawl-links.pl caduca por la fecha del fichero desde el 18-ago: para
#       una cache commiteada esa defensa no salta.)
#    ⚠️ Y por que 0 y no las 12 h del recibo: el flujo normal de mejorar una web
#       es medir antes, subir y medir despues, a menudo en la misma hora. Con la
#       misma --cache y 12 h, el «despues» seria el «antes» -y qa-diff diria
#       «NADA HA CAMBIADO» sobre un despliegue que si cambio cosas-.
if ($opt{'cache-horas'} !~ /^\d+(?:[.,]\d+)?$/) {
    print STDERR "--cache-horas tiene que ser un numero de horas (0 = solo vale lo bajado en esta corrida); llego '$opt{'cache-horas'}'\n";
    exit 2;
}
(my $cache_horas_num = $opt{'cache-horas'}) =~ tr/,/./;
my $INICIO_CORRIDA = time();
my $CACHE_MAX_SEG  = $cache_horas_num * 3600;
my %CACHE_USO = (pedidas => 0, reutilizadas => 0, mas_vieja => 0, viejas => 0, sin_fecha => 0);
# _cache_reutilizable: 1 si la descarga de ese `.when` se puede usar como medida
# de esta corrida; 0 = MISS, vuelve a bajarla. Solo se llama con un `.meta` que
# ya es nuestro (`_meta_qam`), asi que lo que cuenta son descargas de verdad.
sub _cache_reutilizable {
    my ($whenf) = @_;
    my $cuando;
    if (open my $w, '<', $whenf) { my $l = <$w> // ''; close $w; ($cuando) = $l =~ /^(\d{9,})\s*$/ }
    unless (defined $cuando) { $CACHE_USO{sin_fecha}++; return 0 }
    return 1 if $cuando >= $INICIO_CORRIDA;           # bajada en ESTA corrida
    my $edad = time() - $cuando;
    if ($edad > $CACHE_MAX_SEG) { $CACHE_USO{viejas}++; return 0 }
    $CACHE_USO{reutilizadas}++;
    $CACHE_USO{mas_vieja} = $edad if $edad > $CACHE_USO{mas_vieja};
    return 1;
}
sub _edad_legible {
    my ($s) = @_;
    return sprintf('%d min', int($s / 60 + 0.5)) if $s < 5400;
    return sprintf('%.1f h', $s / 3600)          if $s < 172800;
    return sprintf('%.0f dias', $s / 86400);
}

# =============================================================================
#  1 · INFRAESTRUCTURA: red, cache, resultados
# =============================================================================
my @R;              # resultados
my %SEEN;           # de-duplicado por id
my $NET_OK = 1;     # si la primera descarga falla, todo lo de red es NO VERIFICADO

# ── 🔴 EL TECHO DE --max-urls ERA SILENCIOSO (11-ago-2026) ───────────────────
#  MEDIDO en site-d.example: el sitemap declara 40 URLs, el tope por
#  defecto mide 25, y el check imprimia
#        [FALLO] A11Y-08 · DATO 25 de 25 paginas con saltos
#  «25 de 25» se lee como «todas». Las 15 que faltan no salian por ningun lado
#  en la linea del check, y una aceptacion firmada sobre ese hallazgo se leia
#  como una decision sobre el sitio entero cuando cubria el 62% de el.
#
#  RENDIMIENTO ya lo hacia bien (su $REN_PARCIAL) porque su recorte es evidente
#  —mira 3 paginas a proposito—. El del techo no se ve, y por eso callaba.
#
#  DOS MITADES, Y HACEN FALTA LAS DOS:
#    · el bloque ALCANCE dice PARCIAL por lente, con el denominador del SITIO;
#    · cada check recortado lleva `ev_parcial`, que cambia su huella de EV= a
#      EVP=. Eso es lo que impide que una aceptacion tomada sobre 25 de 40 se
#      presente como si cubriera 40. Si luego se mide entero, la huella cambia
#      —es OTRA garantia— y hay que volver a decidirla con el dato bueno.
#
#  Se declaran aqui arriba, antes de `add`, porque `add` los lee: un `my` mas
#  abajo seria otra variable y perl no avisaria de nada util.
my $LISTA_PARCIAL = '';   # se rellena tras construir @PAGES, si el techo recorto
my $TECHO_RECORTO = 0;    # 1 = fue --max-urls quien corto, no otra cosa

#  🔴 QUE CHECKS QUEDAN RECORTADOS: los que AGREGAN SOBRE LA LISTA DE PAGINAS.
#  Los que miden EL SITIO —un sitemap, un robots.txt, un contenedor de GTM, el
#  grafo de enlaces— no se miden por pagina, y marcarlos PARCIAL no seria solo
#  ruido: seria ruido EN LA HUELLA, invalidando aceptaciones que si cubren
#  exactamente lo que dicen cubrir.
#  La lista sale de las notas de `alcance()` de cada lente, comprobadas una a
#  una contra el codigo que las emite. Si se añade un check por pagina y no se
#  apunta aqui, su hallazgo saldra sin declarar el recorte: al tocar `alcance()`
#  hay que mirar esta lista.
my %POR_PAGINA = map { $_ => 1 } (
    # SEO-01..14, 18, 19 y 22 sobre todas las de la lista · 15/16/17/20/21 son del sitio
    (map { sprintf('SEO-%02d', $_) } 1 .. 14), qw(SEO-18 SEO-19 SEO-22),
    # A11Y-01/02/05/06/07/08 sobre todas las leidas; 03/04 son la PALETA, que
    # sale de la union de las hojas DE ESAS PAGINAS: una hoja que solo usa la
    # pagina 30 no entra en la union, asi que tambien la recorta el techo.
    qw(A11Y-01 A11Y-02 A11Y-03 A11Y-04 A11Y-05 A11Y-06 A11Y-07 A11Y-08),
    # MED-02 y MED-06 sobre todas · el resto es del sitio o de la pagina del formulario
    qw(MED-02 MED-06),
    # EST-01 y EST-02 sobre todas, cada una con SU tipo
    qw(EST-01 EST-02),
);

sub add {
    my (%f) = @_;
    # El recorte se aplica en el UNICO punto por el que pasan todos los checks.
    # Nunca pisa un `ev_parcial` ya puesto: RENDIMIENTO trae el suyo, que es mas
    # especifico (dice la muestra) y ya incluye el denominador del sitio.
    $f{ev_parcial} = $LISTA_PARCIAL
        if $LISTA_PARCIAL ne ''
        && !( defined $f{ev_parcial} && $f{ev_parcial} ne '' )
        && $POR_PAGINA{ $f{id} // '' };
    push @R, {
        estado => $f{estado},   # PASA | FALLO | AVISO | NV
        lente  => $f{lente},
        id     => $f{id},
        titulo => $f{titulo},
        donde  => $f{donde}  // '',
        umbral => $f{umbral} // '',
        proc   => $f{proc}   // '',
        hacer  => $f{hacer}  // '',
        dato   => $f{dato}   // '',
        # ── 🔴 LA EVIDENCIA COMPLETA, SEPARADA DE LO QUE SE IMPRIME ──────────
        #  `donde` es para LEER: va truncado a tres o cuatro lineas porque un
        #  informe con 25 rutas seguidas no lo lee nadie. `ev` es para HUELLAR:
        #  es el conjunto ENTERO del hallazgo. Los dos salen del mismo sitio y
        #  no pueden discrepar, pero solo `ev` decide si una aceptacion casa.
        #  Un check que no pase `ev` conserva el comportamiento de siempre
        #  (huella sobre DATO+DONDE), que es correcto cuando su DONDE ya es la
        #  evidencia entera —la mayoria— y NO lo es cuando trunca. Por eso el
        #  arreglo es pasar `ev` en los que truncan, uno por uno.
        ev     => (ref $f{ev} eq 'ARRAY' ? [ @{$f{ev}} ] : undef),
        # Motivo por el que la evidencia NO puede ser completa (muestra, red
        # caida...). Vacio = el conjunto de `ev` es todo lo que hay.
        ev_parcial => ($f{ev_parcial} // ''),
        # QUE es el hallazgo, sin lo que se mueve al medir (6-nov-2026): si viene, es la
        # huella. Ver `huella_hallazgo`.
        clave  => ($f{clave} // ''),
    };
}
sub fallo { add(estado=>'FALLO', @_) }
sub aviso { add(estado=>'AVISO', @_) }
sub pasa  { add(estado=>'PASA',  @_) }
sub nv    { add(estado=>'NV',    @_) }

# 🔴 NO VERIFICADO *POR MEDIR EL CANDIDATO*. No es lo mismo que un hueco: es una
#    pregunta que solo produccion puede contestar, y que se contesta DESPUES,
#    con G11. Se marcan aparte para que `deploy.sh` no exija `--aun-asi` por
#    ellas —si lo exigiera en cada despliegue, `--aun-asi` dejaria de significar
#    nada en una semana, que es como muere un gate— y para poder enumerarlas.
sub nv_cand {
    my (%f) = @_;
    push @NV_CAND, { id => $f{id}, titulo => $f{titulo}, motivo => ($f{motivo} // '') };
    delete $f{motivo};
    nv(%f);
}

# _meta_qam: lee un `.meta` de la cache SOLO si lo escribio este programa.
#   Devuelve la linea, o undef —que aqui significa MISS, «vuelve a descargar»—.
#   La forma que escribe `fetch` es `%{http_code}\t...` con 5 campos; la de
#   `crawl-links.pl`, `%{http_code}|...` con 4. Comparten clave y directorio,
#   asi que la unica defensa es no fiarse del contenido: se exige codigo de 3
#   digitos Y tabulador. Un `000\t...` de curl fallido SI es nuestro y pasa.
#   ⚠️ Que no valide el numero de campos es a proposito: un meta corto pero
#      nuestro se degrada solo (undef en las colas), mientras que uno ajeno
#      MIENTE en todas las columnas a la vez.
sub _meta_qam {
    my ($f) = @_;
    return undef unless -s $f;
    open my $mf, '<', $f or return undef;
    my $x = <$mf> // ''; close $mf;
    return ($x =~ /^\d{3}\t/) ? $x : undef;
}

# codigo_sin_seguir: el codigo de la PRIMERA respuesta, sin seguir la cadena.
# `fetch` va con -L a proposito (mide la pagina que el visitante acaba viendo),
# pero hay preguntas donde eso miente: «¿esta expuesta esta ruta?» se contesta
# con lo que devuelve ELLA, no con lo que devuelva su destino. Un sitio que
# manda los 404 a la home hace que TODA ruta inexistente parezca un 200.
# Devuelve undef si no se pudo medir (que no es lo mismo que «no expuesta»).
sub codigo_sin_seguir {
    my ($url) = @_;
    return undef if $opt{'sin-red'};
    my $furl = url_a_local($url);
    my @cmd = ('curl', '-sS', '-o', File::Spec->devnull, '-w', '%{http_code}',
               '--max-time', '20', '-A', $UA, $furl);
    my $out = '';
    if (open my $ph, '-|', @cmd) { local $/; $out = <$ph> // ''; close $ph }
    $out =~ s/\s+//g;
    return ($out =~ /^\d{3}$/) ? $out + 0 : undef;
}

# fetch: devuelve hashref {code,body,hdr,wire,ctype,url,enc,cc,err}
my %FETCHED;
sub fetch {
    my ($url, %o) = @_;
    # 15-nov-2026 · `accept => …` (las imagenes, ver $ACCEPT_IMG): la misma URL con otro Accept es otra respuesta, asi que
    #    va aparte en la memoria y en la cache de disco.
    my $acc = $o{accept};
    my $fk = defined $acc ? "$url\0ACCEPT\0$acc" : $url;
    return $FETCHED{$fk} if exists $FETCHED{$fk};
    if ($opt{'sin-red'}) { return $FETCHED{$fk} = { code=>0, body=>'', hdr=>'', wire=>0, err=>'--sin-red' } }
    # 🔴 LA FRONTERA. En modo candidato la MISMA URL de produccion se pide al
    #    servidor local; hacia dentro del programa no cambia nada. La clave de
    #    cache lleva el modo: la misma URL sirve otros bytes en cada uno, y una
    #    respuesta de produccion devuelta como si fuera del candidato seria el
    #    peor de los fallos —no da error, devuelve datos plausibles de otra cosa—.
    my $furl = url_a_local($url);
    # 🔴 SE CUENTA QUE VA A DONDE. En modo candidato, una URL que NO case con
    #    $HOST exacto —una variante `www.`, otro subdominio, un tercero— sale a
    #    internet de verdad, y eso es correcto para GTM pero NO para una pagina
    #    del sitio. Sin este contador la mezcla seria invisible: parte del
    #    informe hablaria del arbol y parte de produccion, sin decirlo. Con el,
    #    se imprime al lado del MEDIDO y se ve de un vistazo.
    if ($CAND_ON) { $furl eq $url ? $CAND_FUERA++ : $CAND_DENTRO++ }
    # ⚠️ COLISION DE CACHE CON `crawl-links.pl` — CERRADA el 11-ago-2026.
    #    Los dos cachean con la MISMA clave —md5(url)— en el MISMO directorio, y
    #    el propio EST-08 sugeria /tmp/cache para ambos. Pero el `.meta` de crawl
    #    va separado por | con 4 campos y este parte por \t y espera 5.
    #    (Los documentos ya dicen /tmp/cache-enlaces, pero eso es AHORRO, no la
    #    garantia: la garantia es que aqui se valida lo que se lee.)
    #    → El arreglo es VALIDAR AL LEER (`_meta_qam`), no cambiar la clave: un
    #      `.meta` que no tenga NUESTRA forma no es un HIT, es un MISS.
    #
    #    🔴 Intento fallido, no repetirlo: anadir un prefijo "QAM\0" a la clave.
    #    Namespacea de verdad, pero INVALIDA las caches pre-pobladas de los
    #    fixtures y tumbo la bateria de 180 a 170. Revertido.
    #
    #    ⚠️ EL DANO REAL NO ERA EL QUE ESTABA ESCRITO AQUI. Decia «se lee la linea
    #    entera como $code, no es un numero» — medido: SI numifia. Perl saca 200
    #    de "200|https://…|0|text/html", asi que la pagina pasaba todos los
    #    `code == 200` sin enterarse. Lo que se perdia era el RESTO: wire, ctype
    #    y eff salian undef, y el `.hdr` NI EXISTE porque crawl no lo escribe.
    #
    #    MEDIDO EL 11-ago-2026 sobre site-a.example, mismo binario, misma web,
    #    lo unico que cambia es la cache (`--solo rendimiento`, sitio entero):
    #        cache limpia       REN-08 PASA  · html=br js=br css=br ... js=zstd
    #        cache de crawl     REN-08 FALLO · «texto servido SIN comprimir»
    #    O sea: un FALSO ROJO que bloquea un despliegue legitimo, no un falso
    #    verde. Sin `.hdr` no hay `content-encoding` que leer y el check concluye
    #    que la web no comprime — sobre una web que sirve brotli. En otros checks
    #    el signo se invierte (con wire=0, todo lo que filtra por `wire > 0` se
    #    salta en silencio). Lo comun no es el color: es que el numero sale de
    #    una pagina que este programa nunca descargo.
    #
    #    ⚠️ Y POR QUE NO SE VIO ANTES: la RAIZ no colisiona. crawl cachea la home
    #    con barra —`https://host/`— y aqui `@URLS` se normaliza sin ella, asi
    #    que son dos claves. Chocan las SUBPAGINAS, que ambos escriben igual.
    #    Con `--una-sola` las dos corridas salen identicas y parece que no pasa
    #    nada: la diferencia solo aparece midiendo el sitio entero.
    my $key  = md5_hex(($CAND_ON ? "CANDIDATO\0" : '') . $fk);
    my $bodyf = "$CACHE/$key.body";
    my $hdrf  = "$CACHE/$key.hdr";
    my $metaf = "$CACHE/$key.meta";
    my $whenf = "$CACHE/$key.when";
    # Nuestra Y de esta corrida (o pedida con --cache-horas): ver «LA CACHE NO
    # MIDE EL PASADO», junto a $CACHE.
    unless (defined(_meta_qam($metaf)) && _cache_reutilizable($whenf)) {
        my @cmd = ('curl', '-sSL', '--compressed', '--max-time', '30',
                   '-A', $UA, (defined $acc ? ('-H', "Accept: $acc") : ()),
                   '-e', ($CAND_ON ? "http://127.0.0.1:$CAND_PORT/" : "$ROOT/"),
                   '-o', $bodyf, '-D', $hdrf,
                   '-w', '%{http_code}\t%{size_download}\t%{content_type}\t%{url_effective}\t%{time_total}',
                   $furl);
        my $out = '';
        if (open my $ph, '-|', @cmd) { local $/; $out = <$ph> // ''; close $ph }
        if (open my $mf, '>', $metaf) { print $mf $out; close $mf }
        if (open my $wf, '>', $whenf) { print $wf time(), "\n"; close $wf }
        $CACHE_USO{pedidas}++;
    }
    # Se valida OTRA VEZ despues de descargar. Si sigue sin ser nuestro formato,
    # o curl no llego a escribir o el fichero es de otro programa y no se pudo
    # sobrescribir: se devuelve un error con nombre, no se parsea la basura.
    # El hashref va COMPLETO —antes eran dos claves— porque aguas abajo hay
    # `$r->{body} =~ /</` sin `defined`, y un undef ahi es un aviso y una rama
    # que nadie eligio.
    my $meta = _meta_qam($metaf);
    unless (defined $meta) {
        return { code=>0, body=>'', hdr=>'', wire=>0, ctype=>'', url=>$url,
                 enc=>'', cc=>'', clen=>undef, time=>0,
                 err=>'meta de cache ausente o escrito por otro programa' };
    }
    my ($code,$wire,$ctype,$eff,$time) = split /\t/, $meta;
    my $body = ''; if (open my $bf, '<:raw', $bodyf) { local $/; $body = <$bf> // ''; close $bf }
    my $hdr  = ''; if (open my $hf, '<:raw', $hdrf)  { local $/; $hdr  = <$hf> // ''; close $hf }
    my ($enc) = $hdr =~ /^content-encoding:\s*(\S+)/mi;
    my ($cc)  = $hdr =~ /^cache-control:\s*([^\r\n]+)/mi;
    my ($clen)= $hdr =~ /^content-length:\s*(\d+)/mi;
    return $FETCHED{$fk} = {
        code=>($code//0)+0, body=>$body, hdr=>$hdr, wire=>($wire//0)+0,
        # la URL efectiva vuelve al espacio de PRODUCCION: `base_ef` resuelve
        # los href relativos contra ella y el resto del programa la compara con
        # canonical, sitemap y is_internal, que hablan del dominio real.
        ctype=>($ctype//''), url=>url_a_real($eff//$url), enc=>($enc//''), cc=>($cc//''),
        clen=>$clen, time=>($time//0), err=>'',
    };
}
# opciones_de(url): (codigo, metodos que dice admitir) de un OPTIONS. No envia nada. Sin cache: solo se pide tras un 404.
sub opciones_de {
    my ($url) = @_;
    return (0, '') if $opt{'sin-red'};
    my $out = '';
    if (open my $ph, '-|', 'curl', '-sS', '--max-time', '20', '-A', $UA, '-X', 'OPTIONS', '-H', "Origin: $ROOT",
                           '-H', 'Access-Control-Request-Method: POST', '-D', '-', '-o', '/dev/null', url_a_local($url)) {
        local $/; $out = <$ph> // ''; close $ph;
    }
    my ($c) = $out =~ m{^HTTP/\S+\s+(\d{3})}m;
    my %m; $m{uc $_}++ for map { split /[\s,]+/ } $out =~ /^(?:allow|access-control-allow-methods):\s*([^\r\n]+)/gmi;
    return ($c // 0, join(' ', sort grep { /^[A-Z]+$/ } keys %m));
}
sub head_only {
    my ($url) = @_;
    my $r = fetch($url);
    return $r;
}

# =============================================================================
#  1-bis · EL SERVIDOR DEL CANDIDATO
# =============================================================================
#  Un servidor estatico minimo, en Perl 5 pelado (IO::Socket::INET e
#  IO::Compress::Gzip vienen con el nucleo; en esta maquina no hay python y el
#  node no pinta nada aqui). Sirve UN arbol de ficheros en 127.0.0.1 y se muere
#  con el proceso que lo levanto.
#
#  POR QUE UN SERVIDOR Y NO LEER EL DISCO
#  --------------------------------------
#  Porque lo que se quiere medir es LA PAGINA, no el fichero: los enlaces
#  raiz-relativos (`/styles.css`), la resolucion de `dir/` -> `dir/index.html`,
#  el 404, el peso EN EL CABLE. Todo eso son propiedades de servir por HTTP.
#  `file://` no las tiene y ademas resuelve `/styles.css` a la raiz del disco.
#
#  LAS TRES DECISIONES QUE NO SON OBVIAS
#  -------------------------------------
#  1 · COMPRIME (gzip) cuando el cliente lo pide y el tipo es texto. Sin esto,
#      `curl --compressed` mide el HTML sin comprimir y REN-01 sale ~3,4x mas
#      gordo: site-d son 10.531 B en disco y 3.133 B en el cable. Un peso
#      inflado inventa FALLOs de peso que produccion no tiene.
#      ⚠️ NO ES EL MISMO CODEC QUE PRODUCCION, Y LA DIFERENCIA NO TIENE SIGNO
#         FIJO. Medido el 11-ago-2026 comprimiendo LOS MISMOS BYTES servidos:
#             site-d.example  br    styles.css  5.973 B · gzip6 6.296 (+323)
#             site-d.example  br    index.html  3.133 B · gzip6 3.463 (+330)
#             site-a.example     br    home        5.924 B · gzip6 6.378 (+454)
#             climentmedia.com     zstd  audit.css   3.912 B · gzip6 3.534 (-378)
#         O sea: contra brotli el candidato lee ALTO, y contra el zstd que
#         negocia Caddy lee BAJO. Escribi «gzip siempre pesa mas» antes de
#         medirlo y era falso en una de las cinco webs. Lo que SI se puede
#         afirmar es la magnitud: unos cientos de bytes por fichero de texto,
#         tres ordenes de magnitud por debajo de los umbrales de REN-01 (AVISO
#         500 KB · FALLO 1.600 KB), asi que no mueve ningun veredicto. Lo que
#         NO se puede hacer es comparar el DATO de un candidato con el de una
#         corrida de produccion como si fueran el mismo instrumento.
#      ⚠️ Y por eso mismo REN-08 (¿comprime el servidor?) NO se mide aqui: lo
#         contestaria este fichero sobre si mismo.
#  2 · REDIRIGE `/ruta` -> `/ruta/` cuando existe `ruta/index.html`, que es lo
#      que hace cualquier host estatico bien configurado (Caddy, nginx, Apache).
#      Sin ese 301, `href="hoja.css"` dentro de una pagina servida por
#      `dir/index.html` resuelve a `/hoja.css` —404— y REN-13 acusa en falso. Ya
#      paso en climentmedia y esta escrito en la cabecera de `base_ef`.
#      ⚠️ Divergencia conocida: site-d sirve SIN barra final (301 al reves).
#         Solo cambia la cadena de la URL efectiva; SEO-04 compara ya sin barra
#         final, y sus enlaces son raiz-relativos, asi que no mueve ningun umbral.
#  3 · El 404 sirve `404.html` del arbol CON estado 404. Es la unica forma de que
#      EST-03 pueda leer el 404 del candidato. Que el HOST este configurado para
#      hacerlo es otra pregunta, y esa se queda en NO VERIFICADO.
my %CTYPE = (
    html=>'text/html; charset=utf-8', htm=>'text/html; charset=utf-8',
    css=>'text/css; charset=utf-8',   js=>'text/javascript; charset=utf-8',
    mjs=>'text/javascript; charset=utf-8', json=>'application/json; charset=utf-8',
    xml=>'application/xml; charset=utf-8', txt=>'text/plain; charset=utf-8',
    svg=>'image/svg+xml', png=>'image/png', jpg=>'image/jpeg', jpeg=>'image/jpeg',
    gif=>'image/gif', webp=>'image/webp', avif=>'image/avif', ico=>'image/x-icon',
    woff=>'font/woff', woff2=>'font/woff2', ttf=>'font/ttf', otf=>'font/otf',
    mp4=>'video/mp4', webm=>'video/webm', pdf=>'application/pdf',
    map=>'application/json; charset=utf-8', webmanifest=>'application/manifest+json',
);
sub _cand_comprimible { my $c = shift // ''; return $c =~ m{^(text/|application/(json|xml|manifest)|image/svg)} ? 1 : 0 }

sub _cand_responde {
    my ($cli, $code, $texto, $ctype, $cuerpo, $gz, $extra) = @_;
    $cuerpo = '' unless defined $cuerpo;
    my @h = ("HTTP/1.1 $code $texto",
             "Content-Type: $ctype",
             "Content-Length: " . length($cuerpo),
             "Connection: close",
             "Server: qa-maestro-candidato");
    push @h, @$extra if $extra;
    push @h, "Content-Encoding: gzip", "Vary: Accept-Encoding" if $gz;
    print $cli join("\r\n", @h), "\r\n\r\n", $cuerpo;
}

sub _cand_fichero {
    my ($dir, $ruta) = @_;
    # ?query y #fragmento no llegan al disco: `loja.html?cat=x` es loja.html
    $ruta =~ s/#.*$//;
    $ruta =~ s/\?.*$//;
    $ruta =~ s/%([0-9A-Fa-f]{2})/chr(hex($1))/ge;
    return (undef, undef) if $ruta =~ m{(^|/)\.\.(/|$)};      # nada de salir del arbol
    $ruta = "/$ruta" unless $ruta =~ m{^/};
    return ("$dir/index.html", undef) if $ruta eq '/';
    my $limpia = $ruta; $limpia =~ s{/+$}{};
    return ("$dir$limpia",            undef) if -f "$dir$limpia";
    return ("$dir$limpia.html",       undef) if -f "$dir$limpia.html";
    if (-f "$dir$limpia/index.html") {
        # el 301 de la barra final: ver la decision 2 de arriba
        return ("$dir$limpia/index.html", ($ruta =~ m{/$} ? undef : "$limpia/"));
    }
    return (undef, undef);
}

sub _cand_atiende {
    my ($cli, $dir) = @_;
    my $petic = <$cli>;
    return unless defined $petic;
    my %hdr;
    while (defined(my $l = <$cli>)) { $l =~ s/\r?\n\z//; last if $l eq ''; $hdr{lc $1} = $2 if $l =~ /^([^:]+):\s*(.*)$/ }
    my ($met, $ruta) = $petic =~ /^(\w+)\s+(\S+)/ ? ($1, $2) : ('GET', '/');
    my ($f, $redir) = _cand_fichero($dir, $ruta);

    if (defined $redir) {
        _cand_responde($cli, 301, 'Moved Permanently', 'text/html; charset=utf-8',
                       '', 0, [ "Location: $redir" ]);
        return;
    }
    my $code = 200; my $texto = 'OK';
    if (!defined $f || !-f $f) {
        $code = 404; $texto = 'Not Found';
        $f = "$dir/404.html";
        # Sin 404.html en el arbol se sirve un cuerpo vacio con estado 404: es
        # la verdad (el arbol no trae pagina de 404) y EST-03 lo dira.
        unless (-f $f) { _cand_responde($cli, 404, 'Not Found', 'text/html; charset=utf-8', '', 0); return }
    }
    my ($ext) = lc($f) =~ /\.([a-z0-9]+)$/ ? ($1) : ('');
    my $ctype = $CTYPE{$ext} // 'application/octet-stream';
    my $cuerpo = '';
    if (open my $fh, '<:raw', $f) { local $/; $cuerpo = <$fh> // ''; close $fh }
    my $gz = 0;
    if (_cand_comprimible($ctype) && ($hdr{'accept-encoding'} // '') =~ /gzip/i && length($cuerpo)) {
        my $z = '';
        if (eval { require IO::Compress::Gzip; IO::Compress::Gzip::gzip(\$cuerpo, \$z, Level => 6); 1 } && length($z)) {
            $cuerpo = $z; $gz = 1;
        }
    }
    $cuerpo = '' if uc($met) eq 'HEAD';
    _cand_responde($cli, $code, $texto, $ctype, $cuerpo, $gz);
}

sub _cand_bucle {
    my ($sock, $dir) = @_;
    require IO::Select;
    my $sel = IO::Select->new($sock);
    my $ultimo = time;
    while (1) {
        my @listo = $sel->can_read(5);
        # ⚠️ Guardia contra el hijo zombi: si el padre muere sin matarme (kill -9,
        #    consola cerrada), un servidor colgado del puerto sobrevive a la
        #    sesion y el siguiente candidato mediria ESTE arbol. 5 minutos sin una
        #    sola peticion = nadie me esta usando.
        if (!@listo) { last if time - $ultimo > 300; next }
        my $cli = $sock->accept or next;
        $ultimo = time;
        $cli->autoflush(1);
        eval { _cand_atiende($cli, $dir); 1 };
        close $cli;
    }
}

#  Devuelve (pid, puerto). Muere con exit 2 si no puede: «no se pudo correr».
sub arranca_candidato {
    my ($dir) = @_;
    require IO::Socket::INET;
    my $sock = IO::Socket::INET->new(Listen => 32, LocalAddr => '127.0.0.1',
                                     LocalPort => 0, Proto => 'tcp', ReuseAddr => 1);
    unless ($sock) {
        print STDERR "no puedo abrir un socket en 127.0.0.1: $!\n";
        print STDERR "sin servidor local no hay candidato que medir. NO es un PASA.\n";
        exit 2;
    }
    my $puerto = $sock->sockport;
    my $pid = fork();
    unless (defined $pid) {
        print STDERR "no puedo lanzar el servidor del candidato (fork): $!\n";
        exit 2;
    }
    if ($pid == 0) {
        # ⚠️ HIJO. Sale con POSIX::_exit para NO correr los END del padre: el
        #    tempdir de la cache se borra en un END, y un hijo que saliera
        #    «bien» le borraria la cache al padre a media medicion.
        eval { _cand_bucle($sock, $dir); 1 };
        POSIX::_exit(0);
    }
    # El padre comprueba que de verdad responde antes de dar por buena una sola
    # medida. Un servidor que no arranco y un arbol vacio se ven igual: 404 en
    # todo. Se distingue AQUI, no en el informe.
    my $vivo = 0;
    for my $intento (1 .. 40) {
        my $out = `curl -s -o /dev/null -w "%{http_code}" --max-time 3 "http://127.0.0.1:$puerto/" 2>/dev/null`;
        if (defined $out && $out =~ /^[1-5]\d\d$/) { $vivo = 1; last }
        select(undef, undef, undef, 0.10);
    }
    unless ($vivo) {
        kill 'TERM', $pid;
        print STDERR "el servidor del candidato no responde en 127.0.0.1:$puerto\n";
        exit 2;
    }
    return ($pid, $puerto);
}

#  🔴 LAS DOS TRADUCCIONES. Por dentro TODO el programa habla en URLs de
#     PRODUCCION —canonical, sitemap, is_internal, el SITIO del recibo—; la
#     unica frontera con la red es `fetch`, y es ahi donde se traduce. Meter
#     localhost en el resto del programa habria significado tocar cada check.
sub url_a_local {
    my ($u) = @_;
    return $u unless defined $u && $CAND_ON && $CAND_PORT;
    return $u unless $u =~ m{^https?://\Q$HOST\E(/[^\s]*)?$}i;
    my $resto = defined $1 && $1 ne '' ? $1 : '/';
    return "http://127.0.0.1:$CAND_PORT$resto";
}
sub url_a_real {
    my ($u) = @_;
    return $u unless defined $u && $CAND_ON && $CAND_PORT;
    return $u unless $u =~ m{^http://127\.0\.0\.1:$CAND_PORT(/[^\s]*)?$};
    my $resto = defined $1 && $1 ne '' ? $1 : '/';
    return "$ROOT$resto";
}

if ($CAND_ON) {
    ($CAND_PID, $CAND_PORT) = arranca_candidato($opt{repo});
}
END { kill 'TERM', $CAND_PID if $CAND_PID }

# ── Helpers de HTML ──────────────────────────────────────────────────────────
# ⚠️ Un `sed` por lineas NO quita los <script>: el Consent Mode se cuela como
#    "texto del sitio". Se quita en multilinea, y con regex NO codicioso.
# 🔴 17-ago-2026 · QUITAR LOS COMENTARIOS ANTES DE MEDIR. Tres checks se
#    aprobaban o se suspendian solos por lo que decia un comentario:
#      A11Y-07  contaba el `<main>` de un comentario -> falso positivo
#      MED-02   leia «consent default» de un comentario -> **falso NEGATIVO**:
#               aprobaba una pagina que carga GTM sin consentimiento
#      SEO-09b · A11Y-05 · A11Y-08 · REN-13  idem, medido con un fixture cuyos
#               comentarios nombran el vocabulario de cada check
#    Y el detonante es perverso: **cuanto mejor documentas una plantilla, mas
#    facil es que enganes al gate**. Un comentario que explica por que el orden
#    del consent importa aprobaba el check para siempre.
#    Por eso se quita en el PUNTO DONDE CADA LENTE COGE EL CUERPO, no check a
#    check: la lista de checks crece y la de puntos de entrada no.
sub sin_com { my $x = shift; return '' unless defined $x; $x =~ s/<!--.*?-->//gs; return $x }
sub strip_code { my $h = shift // ''; $h =~ s{<script\b.*?</script>}{}gsi; $h =~ s{<style\b.*?</style>}{}gsi; return $h }
sub tag_text   { my $h = shift // ''; $h = strip_code($h); $h =~ s{<[^>]*>}{ }gs; $h =~ s/\s+/ /g; return $h }
sub attr {
    my ($tag, $name) = @_;
    return $1 if $tag =~ /\b\Q$name\E\s*=\s*"([^"]*)"/i;
    return $1 if $tag =~ /\b\Q$name\E\s*=\s*'([^']*)'/i;
    return $1 if $tag =~ /\b\Q$name\E\s*=\s*([^\s>]+)/i;
    return undef;
}
# ── largo_visible · lo que MIDE un buscador, no lo que hay en el fichero ──────
#  🔴 20-ago-2026. SEO-01 acusaba a la portada de climentmedia de 67 caracteres
#  cuando en pantalla son 63: el title lleva `&amp;` y `length` cuenta CINCO
#  caracteres donde el usuario ve UNO. El aviso era del instrumento, no de la
#  web, y llevaba ahi desde el primer dia -- se veia solo cuando el title cae
#  justo en la frontera, que es exactamente cuando el aviso importa.
#  Mismo fallo en la meta description (50-165), y ahi hay MAS entidades porque
#  son frases mas largas: un &mdash; o un &eacute; y la cuenta se va.
#  Se decodifican solo las que aparecen de verdad en estas webs; una tabla
#  completa de entidades seria mas codigo del que hace falta y mas que probar.
sub largo_visible {
    my $s = shift; return 0 unless defined $s;
    # 20-ago-2026 · SEGUNDA PASADA, Y ES EL MISMO FALLO UN PISO MAS ABAJO:
    # arreglado ya que las entidades no cuenten CINCO donde se ve UNA, esto
    # seguia contando BYTES. Sin decodificar, una e acentuada son 2 y un guion
    # largo son 3, asi que el umbral castiga exactamente al frances y al
    # castellano -- las cinco webs.
    # Medido el 20-ago: el title de site-a.example/le-centre salia 70 y en
    # pantalla son 64; su meta description, 175 contra 167. Los dos avisos,
    # INVENTADOS. Y los dos caian justo en la frontera del umbral, que es
    # exactamente cuando el aviso importa: nunca se dispara donde da igual.
    # La leccion ya estaba escrita en el use Encode de la cabecera -- recorrer
    # el texto por CARACTER, no por byte -- aplicada en REN-04 y no aqui.
    $s = (eval { Encode::decode("UTF-8", $s, Encode::FB_CROAK()) } // $s)
        unless Encode::is_utf8($s);
    $s =~ s/&(#\d+|#x[0-9a-fA-F]+|[a-zA-Z][a-zA-Z0-9]{1,7});/X/g;
    return length($s);
}

sub meta_of {
    my ($h, $key) = @_;
    for my $t ($h =~ /(<meta\b[^>]*>)/gi) {
        my $p = attr($t,'property') // ''; my $n = attr($t,'name') // '';
        return attr($t,'content') if lc($p) eq lc($key) || lc($n) eq lc($key);
    }
    return undef;
}
# ── candidato_srcset · la imagen que BAJA el navegador, no el src ─────────────
#  🔴 14-nov-2026 · REN-02 juzgaba el `src`, y con un `srcset` de descriptores w el navegador no pide el `src`: elige
#  por `sizes`. Horizon (Shopify) pone en el `src` el candidato mayor (`?width=3840`, 683 KB) y REN-02 daba FALLO por
#  una foto que no baja nadie: a 1298 se bajan 352 px (39 KB), medido por la red en el Chrome del servidor
#  (su repo, _medicion/ren02-20261113/imagenes-bajadas.txt). Se elige como el navegador a 1298 px y 1x, el ancho
#  de escritorio de la puerta: el menor candidato >= el hueco de `sizes`, o el mayor si ninguno llega. A 1x porque
#  el B/px se mide sobre los pixeles CSS del marcado: el candidato de un movil a 3x trae 9 veces los pixeles A
#  PROPOSITO, y juzgarlo por B/px seria acusar la nitidez. Sin `sizes` el hueco es 100vw (lo que hace el
#  navegador); con un `sizes` que no se entiende (o `auto`), el `width` del marcado, y si falta, 100vw.
#  Devuelve la URL (sin resolver) o undef si no hay srcset de descriptores w.
sub hueco_sizes {
    my ($sizes, $vw, $wattr) = @_;
    my $px = sub {
        my $e = shift; $e =~ s/^\s+|\s+$//g;
        return undef if $e eq '' || $e =~ /^auto\b/i;
        $e =~ s/^calc\((.*)\)$/$1/i;
        $e =~ s/(\d*\.?\d+)\s*vw/($1*$vw\/100)/gi;
        $e =~ s/(\d*\.?\d+)\s*r?em/($1*16)/gi;
        $e =~ s/(\d*\.?\d+)\s*px/($1)/gi;
        $e =~ s/\bcalc\(/(/gi;
        return undef unless $e =~ m{^[\d\s.+\-*/()]+$};
        my $v = eval $e; return (defined $v && $v > 0) ? $v : undef;
    };
    my $fallback = ($wattr && $wattr =~ /^\d+$/) ? $wattr : $vw;
    return $vw unless defined $sizes && $sizes =~ /\S/;
    # 🔴 14-nov-2026 · era `my (@ent, $buf, $prof) = ((), '', 0)`: el array se lo traga todo, @ent nacia con ('', 0) y
    #    la primera entrada vacia mandaba SIEMPRE al `width` del marcado. El lector de sizes no leyo nunca nada; el caso
    #    ren02-srcset pasaba porque su width=20 daba el mismo candidato. ren02-sizes-ancho lo distingue.
    my @ent; my $buf = ''; my $prof = 0;
    for my $c (split //, $sizes) {
        $prof++ if $c eq '('; $prof-- if $c eq ')';
        if ($c eq ',' && $prof == 0) { push @ent, $buf; $buf = ''; next }
        $buf .= $c;
    }
    push @ent, $buf;
    # 🔴 14-nov-2026 · `sizes="auto, (min-width: 750px) 25.0vw, 100vw"` (Horizon, con loading=lazy): el `auto` de
    #    delante tiraba la lista entera al `width` del marcado (3840) y REN-02 daba FALLO por una foto que nadie baja.
    #    El navegador que entiende `auto` usa el ancho pintado; el que no, el resto de la lista, que es la pista del
    #    autor. Sin pintar no hay ancho, asi que se salta el `auto` y vale el resto (medido en esa tienda: baja el
    #    candidato que da el resto). Un `auto` solo sigue yendo al `width` del marcado.
    @ent = grep { !/^\s*auto\s*$/i } @ent;
    return $fallback unless @ent;
    for my $en (@ent) {
        $en =~ s/^\s+|\s+$//g;
        if ($en =~ /^\((.*?)\)\s*(?:and\s*\((.*?)\)\s*)?(.+)$/i && $en !~ /^\(?calc/i) {
            my ($c1, $c2, $len) = ($1, $2, $3);
            my $ok = 1;
            for my $c (grep { defined } $c1, $c2) {
                if    ($c =~ /^\s*min-width\s*:\s*(\d+)px\s*$/i)  { $ok = 0 unless $vw >= $1 }
                elsif ($c =~ /^\s*max-width\s*:\s*(\d+)px\s*$/i)  { $ok = 0 unless $vw <= $1 }
                elsif ($c =~ /^\s*width\s*>=?\s*(\d+)px\s*$/i)    { $ok = 0 unless $vw >= $1 }
                elsif ($c =~ /^\s*width\s*<=?\s*(\d+)px\s*$/i)    { $ok = 0 unless $vw <= $1 }
                else  { return $fallback }                          # una condicion que no se entiende
            }
            next unless $ok;
            my $v = $px->($len); return defined $v ? $v : $fallback;
        }
        my $v = $px->($en); return defined $v ? $v : $fallback;
    }
    return $vw;
}
sub candidato_srcset {
    my ($t, $vw) = @_;
    my $ss = attr($t, 'srcset') // attr($t, 'data-srcset');
    return undef unless defined $ss && $ss =~ /\S/;
    my @c;
    # Cada candidato es «URL descriptor»: la URL no lleva espacios, asi que se lee por pares, sin partir por comas
    # (una URL puede llevar comas dentro).
    while ($ss =~ /\G\s*,?\s*(\S+?)\s+(\d+)w\s*(?=,|$)/gc) { push @c, [$1, $2] }
    return undef unless @c;
    my $hueco = hueco_sizes(attr($t, 'sizes'), $vw, attr($t, 'width'));
    @c = sort { $a->[1] <=> $b->[1] } @c;
    for my $c (@c) { return $c->[0] if $c->[1] >= $hueco }
    return $c[-1][0];
}
sub abs_url {
    my ($href, $base) = @_;
    return undef unless defined $href && $href ne '';
    # 🔴 14-nov-2026 · en un atributo HTML el `&` va escrito `&amp;`, y el navegador lo descodifica antes de pedir. El gate
    #    pedia la URL tal cual: Shopify recibia `…?v=1&amp;width=352`, no conocia el parametro `amp;width` y devolvia la
    #    foto original (683 KB) en vez de la de 352 px (39 KB). REN-02 nombraba el candidato bueno con el peso del malo.
    #    ren02-srcset-amp lo distingue.
    $href =~ s/&(?:amp|#0*38|#x0*26);/&/gi;
    return undef if $href =~ /^(mailto:|tel:|javascript:|#|data:)/i;
    return $href if $href =~ m{^https?://};
    return "$SCHEME:$href" if $href =~ m{^//};
    return "$ROOT$href" if $href =~ m{^/};
    my $b = $base; $b =~ s{[^/]*$}{};
    $b = "$base/" if $base !~ m{/[^/]*$} || $base =~ m{^https?://[^/]+$};
    return $b . $href;
}
sub is_internal { my $u = shift // ''; return $u =~ m{^https?://\Q$HOST\E(/|$)} ? 1 : 0 }

# 🔴 La base para resolver un href RELATIVO es la URL EFECTIVA, no la tecleada.
#    La lista de paginas se normaliza quitando la barra final (linea ~156), asi
#    que `https://climentmedia.com/ad-account-audit/` viaja como `.../audit`; y
#    `href="ad-account-audit.css"` resuelto contra eso da `/ad-account-audit.css`
#    —404— en vez de `/ad-account-audit/ad-account-audit.css`, que existe y
#    devuelve 200. El defecto ya estaba y era SILENCIOSO (esa hoja no entraba ni
#    en el peso ni en la paleta); lo saco a la luz REN-07/REN-13 al empezar a
#    mirar el ESTADO, y de no arreglarlo el gate acusaria en falso a una web viva.
sub base_ef {
    my $u = shift;
    my $r = fetch($u);
    return ($r && $r->{code} == 200 && $r->{url}) ? $r->{url} : $u;
}
sub kb { my $b = shift // 0; return sprintf('%.0f KB', $b/1024) }

# ── A11Y-02 · el enlace de salto, en el idioma que sea (arreglo 0.5b) ────────
# 🔴 La lista de deteccion estaba en INGLES: `class="skip"` o un href a
#    #main/#content/#contenido seguido de «saltar|skip|aller|ir al». Con eso,
#    site-c —que SI lo tiene, `<a class="saltar" href="#principal">Ir
#    al contenido</a>`— salia acusada de no tenerlo. El gate castigaba el
#    castellano. Se detecta por CUALQUIERA de las tres senales: clase, destino
#    o texto.
#
# 🔴 ARREGLO P3 (10-ago-2026) · aquello quedo DEMASIADO LAXO, y un gate laxo no
#    es «mas amable»: es un falso verde esperando. La senal del DESTINO disparaba
#    con CUALQUIER `href="#main|#contenido|#inicio"` estuviera donde estuviera.
#    Medido con seis controles: 4 bien y 2 MAL —
#        <nav> ... <a href="#inicio">Inicio</a>        (item de menu)
#        <a href="#contenido">Contenido del curso</a>  (indice de un articulo)
#    contaban como enlace de salto. Una web sin salto alguno habria salido verde
#    solo por tener un menu ancla.
#
#    Un enlace de salto no se reconoce solo por a donde va: se reconoce por
#    DONDE ESTA. Es el PRIMER enlace enfocable del documento —existe para que la
#    primera pulsacion de Tab lo encuentre— y va ANTES de la navegacion, porque
#    su razon de ser es saltarsela. Verificado en las tres webs que lo tienen:
#    site-c, site-a y site-d lo sirven como enlace n.º 1 del <body> y fuera de
#    <nav>. Asi que la POSICION es condicion necesaria, y la clase, el texto y
#    el destino siguen siendo las tres senales que lo declaran.
#
#    Margen deliberado: se aceptan los TRES primeros enlaces enfocables, no solo
#    el primero, para no acusar en falso a una maqueta que anteponga un «saltar a
#    la busqueda» o un ancla de idioma. Un item de menu nunca cae ahi sin estar
#    ademas dentro de <nav>, y el indice de un articulo esta a decenas de enlaces.
sub tiene_skip_link {
    my $h = shift // '';
    my $b = strip_code($h);                  # sin <script>/<style>: no son enlaces
    my ($body) = $b =~ m{<body\b[^>]*>(.*)}si;
    $body = $b unless defined $body;         # fragmento sin <body>: se usa entero

    # Tramos ocupados por <nav>...</nav>. Un enlace de salto DENTRO de la
    # navegacion es una contradiccion: existe para saltarsela.
    my @nav;
    while ($body =~ m{<nav\b[^>]*>.*?</nav>}gsi) { push @nav, [ $-[0], $+[0] ] }

    my $n = 0;                               # enlaces ENFOCABLES vistos
    while ($body =~ m{<a\b[^>]*>.*?</a>}gsi) {
        my ($ini, $a) = ($-[0], $&);
        my ($open) = $a =~ /^(<[^>]*>)/;
        my $href = attr($open,'href');
        next unless defined $href && $href ne '';   # sin href no es enfocable
        next if (attr($open,'tabindex') // '') =~ /^\s*-/;
        $n++;
        last if $n > 3;                      # a partir del 4.º ya no es un salto
        next if grep { $ini >= $_->[0] && $ini < $_->[1] } @nav;
        next unless $href =~ /^#/;           # un salto es SIEMPRE un ancla interna
        my $cls  = lc(attr($open,'class') // '');
        my $txt  = lc(tag_text($a)); $txt =~ s/^\s+|\s+$//g;
        my $lbl  = lc(attr($open,'aria-label') // '');
        return 1 if $cls =~ /\b(skip|salt\w*|saut\w*|pular|ir-al)\b/;
        return 1 if $href =~ /^#(main|content|contenido|contenu|conteudo|principal|primary|inicio|top-content)\b/i;
        for my $t ($txt, $lbl) {
            next if $t eq '';
            return 1 if $t =~ /^(saltar|salta|skip|jump|aller|passer|pular|ir al|ir a|vai para|vá para|zum inhalt)\b/;
            return 1 if $t =~ /\b(al contenido|au contenu|to (the )?(main )?content|ao conteudo|ao conteúdo)\b/;
        }
    }
    return 0;
}

# =============================================================================
#  2 · COLOR: OKLCH / hex / rgb -> sRGB 8 bit -> contraste WCAG
# =============================================================================
#  🔴 Calibrado, no inventado. Reproduce EXACTAMENTE lo que mide el navegador
#     porque cuantiza a 8 bits ANTES de calcular la luminancia, que es lo que
#     hace getComputedStyle. Verificado contra tres numeros de nuestro propio
#     codigo:
#       oklch(0.58 0.09 210) vs blanco          -> 4,11  (medido a mano: 4,11)
#       oklch(0.58 ...) vs oklch(0.99 0.005 210)-> 4,01  (medido a mano: 4,01)
#       oklch(0.54 ...) vs el mismo fg          -> 4,79  (comentario de
#                                                  site-d/styles.css:42: 4,79)
#     Por eso este gate puede correr SIN NAVEGADOR, que es justo lo que le
#     faltaba a G2: structure-gate.js §4c devuelve #010000 para todo bajo las
#     banderas que nuestra propia guia exige.
# -----------------------------------------------------------------------------
sub _srgb_enc { my $c = shift; $c = $c <= 0.0031308 ? 12.92*$c : 1.055*($c**(1/2.4)) - 0.055;
                $c = 0 if $c < 0; $c = 1 if $c > 1; return int($c*255 + 0.5) }
sub oklch_to_rgb8 {
    my ($L,$C,$H) = @_;
    my $h = $H * 3.14159265358979 / 180;
    my ($a,$b) = ($C*cos($h), $C*sin($h));
    my $l_ = $L + 0.3963377774*$a + 0.2158037573*$b;
    my $m_ = $L - 0.1055613458*$a - 0.0638541728*$b;
    my $s_ = $L - 0.0894841775*$a - 1.2914855480*$b;
    my ($l,$m,$s) = ($l_**3, $m_**3, $s_**3);
    return ( _srgb_enc( 4.0767416621*$l - 3.3077115913*$m + 0.2309699292*$s),
             _srgb_enc(-1.2684380046*$l + 2.6097574011*$m - 0.3413193965*$s),
             _srgb_enc(-0.0041960863*$l - 0.7034186147*$m + 1.7076147010*$s) );
}
sub luminance8 {
    my @lin = map { my $c = $_/255; $c <= 0.04045 ? $c/12.92 : (($c+0.055)/1.055)**2.4 } @_;
    return 0.2126*$lin[0] + 0.7152*$lin[1] + 0.0722*$lin[2];
}
sub contrast {
    my ($a,$b) = @_;
    my ($x,$y) = (luminance8(@$a), luminance8(@$b));
    ($x,$y) = ($y,$x) if $y > $x;
    return ($x+0.05) / ($y+0.05);
}
# Resuelve un valor de color CSS a [r,g,b,alfa] 8-bit. Devuelve undef si no se
# puede (gradiente, imagen, currentColor...): «no medible» NO es «aprobado».
#
# 🔴 EL ALFA NO SE TIRA (arreglo del 10-ago-2026). La version anterior devolvia
#    solo [r,g,b] y `rgba(var(--ok-rgb), 0.16)` —el fondo translucido de una
#    pastilla— salia como el color OPACO 53,208,127, que es EXACTAMENTE el
#    color del texto que va encima. De ahi el disparate del informe:
#        .st-live : #35d07f sobre #35d07f = 1.00:1
#    Un 1,00:1 entre dos colores distintos es imposible por definicion; aqui no
#    eran distintos porque el instrumento habia perdido el alfa. Lo mismo con
#    `color: rgba(var(--white-rgb), 0.14)`, que salia blanco puro.
sub css_rgba {
    my ($v, $vars, $depth) = @_;
    $depth //= 0; return undef if $depth > 6;
    return undef unless defined $v;
    $v =~ s/^\s+|\s+$//g;
    $v =~ s/\s*!important\s*$//i;
    # var(--x, fallback)
    while ($v =~ /var\(\s*(--[\w-]+)\s*(?:,([^()]*))?\)/) {
        my ($name,$fb) = ($1,$2);
        my $rep = defined $vars->{$name} ? $vars->{$name} : (defined $fb ? $fb : '');
        return undef if $rep eq '';
        $v =~ s/var\(\s*\Q$name\E\s*(?:,[^()]*)?\)/$rep/;
        $depth++; return undef if $depth > 6;
    }
    # `background: none` es TRANSPARENTE, no «no medible». Tratarlo como no
    # medible apagaba fallos verdaderos: .cc__link de site-d declara
    # `background: none` y su 4,11:1 sobre el lienzo blanco es real.
    return [255,255,255,0] if $v =~ /^(transparent|none|initial|unset)$/i;
    return undef if $v =~ /gradient|url\(|currentColor|transparent|inherit/i;
    if ($v =~ /^oklch\(\s*([\d.]+)%?\s+([\d.]+)\s+([\d.]+)(?:\s*\/\s*([\d.]+)(%?))?/i) {
        my ($L,$C,$H,$A,$pc) = ($1,$2,$3,$4,$5);
        $L = $L/100 if $L > 1.5;   # oklch(58% ...)
        my $a = defined $A ? ($pc ? $A/100 : $A) : 1;
        return [ oklch_to_rgb8($L,$C,$H), $a ];
    }
    if ($v =~ /^#([0-9a-f]{3})([0-9a-f])?\b/i) {
        my ($x,$al) = ($1,$2); my @c = split //, $x;
        return [ (map { hex($_.$_) } @c), (defined $al ? hex($al.$al)/255 : 1) ];
    }
    if ($v =~ /^#([0-9a-f]{6})([0-9a-f]{2})?/i) {
        my ($x,$al) = ($1,$2);
        return [ (map { hex(substr($x,$_*2,2)) } 0..2), (defined $al ? hex($al)/255 : 1) ];
    }
    if ($v =~ /^rgba?\(\s*([\d.]+)[,\s]+([\d.]+)[,\s]+([\d.]+)(?:\s*[,\/]\s*([\d.]+)(%?))?/i) {
        my $a = defined $4 ? ($5 ? $4/100 : $4) : 1;
        return [ int($1), int($2), int($3), $a ];
    }
    if ($v =~ /^hsla?\(\s*([\d.]+)(?:deg)?[,\s]+([\d.]+)%[,\s]+([\d.]+)%(?:\s*[,\/]\s*([\d.]+)(%?))?/i) {
        my ($H,$S,$L) = ($1, $2/100, $3/100);
        my $a = defined $4 ? ($5 ? $4/100 : $4) : 1;
        my $c = (1 - abs(2*$L - 1)) * $S; my $hp = $H/60;
        my $x = $c * (1 - abs($hp - 2*int($hp/2) - 1));
        my @r = $hp<1?($c,$x,0):$hp<2?($x,$c,0):$hp<3?(0,$c,$x):$hp<4?(0,$x,$c):$hp<5?($x,0,$c):($c,0,$x);
        my $m = $L - $c/2;
        return [ (map { my $q=int(($_+$m)*255+0.5); $q<0?0:($q>255?255:$q) } @r), $a ];
    }
    my %named = (white=>[255,255,255,1], black=>[0,0,0,1]);
    return [ @{$named{lc $v}} ] if $named{lc $v};
    return undef;
}
# Compatibilidad: los sitios que solo quieren el color opaco (X7, comentarios).
sub css_color { my $c = css_rgba(@_); return undef unless $c; return [ @{$c}[0..2] ] }

# Compone un color con alfa SOBRE un fondo opaco. Es lo que hace el navegador,
# y es lo que convierte «#35d07f sobre #35d07f» en el par que de verdad se ve.
sub componer {
    my ($c, $bajo) = @_;
    return undef unless $c;
    my $a = defined $c->[3] ? $c->[3] : 1;
    return [ @{$c}[0..2] ] if $a >= 0.999;
    return undef unless $bajo;          # sin fondo conocido no hay composicion
    return [ map { my $q = int($c->[$_]*$a + $bajo->[$_]*(1-$a) + 0.5);
                   $q<0?0:($q>255?255:$q) } 0..2 ];
}

# ── EL FONDO REAL DE LA PAGINA (arreglo 0.1) ────────────────────────────────
# 🔴 Antes: `$vars{'--background'} // '#ffffff'`. O sea: si la hoja no llama
#    «--background» a su fondo, se asumia BLANCO. climentmedia pinta
#    rgb(7,7,8) y site-c oklch(16% ...), asi que el gate media todo el
#    texto claro de dos webs de tema oscuro contra un blanco que no existe y
#    emitia disparates del tipo «.btn-ghost #f4f4f2 sobre #ffffff = 1.10:1».
#    Doce celdas falsas, y toda web oscura futura.
#    Ahora se lee de la regla `body` (o `html`) de la hoja que este check YA
#    parsea, con la misma %vars y el mismo resolutor. Si no se puede resolver,
#    NO se asume: el check sale NO VERIFICADO.
sub fondo_de_pagina {
    my ($sincom, $vars) = @_;
    my ($valor, $color);
    while ($sincom =~ /([^{}]*)\{([^{}]*)\}/g) {
        my ($sel, $body) = ($1, $2);
        $sel =~ s/^\s+|\s+$//g;
        next unless grep { /^(body|html)$/i } split /\s*,\s*/, $sel;
        my ($bv) = $body =~ /background(?:-color)?\s*:\s*([^;]+)/;
        next unless defined $bv;
        my $c = css_rgba($bv, $vars) or next;
        next if defined $c->[3] && $c->[3] < 0.999;   # un body translucido no dice nada
        ($valor, $color) = ($bv, [ @{$c}[0..2] ]);
        last;                                          # el primero que resuelve manda
    }
    return ($color, $valor);
}

# =============================================================================
#  3 · DESCUBRIMIENTO
# =============================================================================
my %DOM;                        # JSON del navegador, si se ha dado
if ($opt{dom} ne '') {
    if (open my $fh, '<:raw', $opt{dom}) {
        local $/; my $raw = <$fh>; close $fh;
        my $j = eval { JSON::PP->new->utf8->relaxed->decode($raw) };
        if ($j) { %DOM = %$j } else { warn "aviso: no pude leer $opt{dom} como JSON: $@\n" }
    } else { warn "aviso: no pude abrir $opt{dom}\n" }
}

# 🔴 3-nov-2026 · EL TESTIGO DEL DOM: ¿lo que se midio es LA PAGINA?
#  El 28-oct el snippet midio el 403 «Checking your browser» de una CDN y el gate
#  lo juzgo como la web: 1,0 pantallas y 0 CTA -> FALLO, sin un solo error. Ahora
#  el JSON trae el codigo HTTP y el titulo, y se recalculan AQUI (no se fia del
#  `testigo` que trae el propio JSON: se mira el dato crudo). Un JSON sin testigo
#  es de un snippet anterior y no prueba nada: NO VERIFICADO, no veredicto.
#  Devuelve '' si vale, o el motivo por el que no.
sub dom_no_vale {
    return '' unless %DOM;
    return 'el JSON no trae testigo (http, titulo): es de un snippet anterior al 3-nov y no prueba que midiera la pagina'
        unless exists $DOM{testigo} && exists $DOM{titulo};
    my @m;
    my $http = $DOM{http};
    push @m, "HTTP $http" if defined $http && $http =~ /^\d+$/ && ($http < 200 || $http > 299);
    my $tit = $DOM{titulo} // '';
    push @m, "titulo de muro anti-bot: $tit"
        if $tit =~ /checking your browser|just a moment|attention required|verifying you are human|enable javascript|ddos|cloudflare/i;
    push @m, 'render vacio (sin <main>, sin secciones, menos de 400 caracteres)'
        if !$DOM{hay_main} && !($DOM{secciones} // 0) && ($DOM{texto_len} // 0) < 400;
    if (ref $DOM{testigo} eq 'HASH' && !$DOM{testigo}{valido}) {
        my $propios = join(' · ', @{ $DOM{testigo}{motivos} || [] }) || 'sin motivo';
        push @m, "el snippet se declaro no valido: $propios" unless @m;
    }
    return join(' · ', @m);
}
my $DOM_NO_VALE = dom_no_vale();

my $HOME = fetch("$ROOT/");
if (!$opt{'sin-red'} && ($HOME->{code} == 0 || $HOME->{body} eq '')) {
    $NET_OK = 0;
}

# ── 3b · LA LISTA DE PAGINAS (arreglo 0.2) ──────────────────────────────────
#  🔴 Este fichero YA descargaba el sitemap —lo usa SEO-16 desde el primer dia—
#     y aun asi auditaba solo la URL tecleada. Coste medido de la diferencia en
#     shop.site-b.example: 4 segundos.
#         una URL   -> «[PASA ] SEO-02 titles unicos · DATO 1 paginas»
#         67 en el sitemap -> «[FALLO] SEO-02 · 2 title repetidos en 25 paginas»
#     Un PASA sacado de una muestra de uno no es un PASA: es que no se ha
#     mirado. La URL tecleada se queda LA PRIMERA para que el tipo de pagina,
#     el DOM y la lente cara sigan hablando de ella.
sub urls_del_sitemap {
    my @out;
    my %visto;
    my @colas = ("$ROOT/sitemap.xml");
    my $vueltas = 0;
    while (@colas && $vueltas++ < 6) {
        my $sm = fetch(shift @colas);
        next unless $sm->{code} == 200 && $sm->{body};
        my $es_indice = $sm->{body} =~ /<sitemapindex/i ? 1 : 0;
        for my $loc ($sm->{body} =~ m{<loc>\s*([^<\s]+)\s*</loc>}gi) {
            $loc =~ s/&amp;/&/g;
            next unless $loc =~ m{^https?://\Q$HOST\E(/|$)};
            if ($es_indice) { push @colas, $loc unless $visto{$loc}++; next }
            $loc =~ s{/$}{};
            push @out, $loc unless $visto{$loc}++;
        }
    }
    return @out;
}
my $SITIO_URLS;            # cuantas URLs tiene el SITIO (sitemap), si se sabe
if (!$opt{'sin-red'} && !$opt{'una-sola'} && !$DE_FICHERO && @URLS == 1 && $NET_OK) {
    my @sm = urls_del_sitemap();
    $SITIO_URLS = scalar(@sm) if @sm;
    if (@sm) {
        my %ya = map { lc($_) => 1 } @URLS;
        push @URLS, grep { !$ya{lc $_}++ } @sm;
        my $antes = scalar @URLS;
        @URLS = @URLS[0 .. ($opt{'max-urls'}-1)] if @URLS > $opt{'max-urls'};
        $EXPANDIDO = sprintf('%d del sitemap (%d disponibles, tope --max-urls %d)',
                             scalar(@URLS), scalar(@sm), $opt{'max-urls'});
        $EXPANDIDO .= " · $antes antes del tope" if $antes > @URLS;
        $TECHO_RECORTO = 1 if $antes > @URLS;
    } else {
        $EXPANDIDO = 'sin sitemap util: solo la URL tecleada (y ESO ya es un hallazgo, ver SEO-16)';
    }
} elsif ($opt{'una-sola'}) {
    $EXPANDIDO = '--una-sola: no he expandido, aunque hubiera sitemap';
    # 🔴 ARREGLO P5 · aunque NO se expanda hay que saber de cuantas paginas se
    #    ha mirado una: «1 de 1» es verdad sobre la lista y mentira sobre el
    #    sitio. El sitemap ya se descarga para SEO-16, asi que preguntarlo aqui
    #    no cuesta una peticion nueva (fetch esta memorizado).
    if (!$opt{'sin-red'} && $NET_OK) { my @sm = urls_del_sitemap(); $SITIO_URLS = scalar(@sm) if @sm }
} elsif ($DE_FICHERO) {
    $EXPANDIDO = 'lista dada a mano';
    if (!$opt{'sin-red'} && $NET_OK) { my @sm = urls_del_sitemap(); $SITIO_URLS = scalar(@sm) if @sm }
}

# ── ALCANCE · cuantas paginas mira cada lente, y CUALES ──────────────────────
#  🔴 La mitad silenciosa de la loteria del orden: no es solo que las lentes
#     miraran una pagina, es que el informe no lo decia. «[PASA] A11Y-08» leido
#     sin saber que sale de 1 de 25 paginas se lee como «el sitio pasa».
#
#  🔴 ARREGLO P5 (10-ago-2026) · esto se imprimia y ahi moria: %ALCANCE no se
#     cableaba a receipt.pl, asi que TODOS los recibos decian «ALCANCE: NO
#     DECLARADO» mientras sellaban arboles de 192 ficheros. Ahora se guarda
#     tambien la LISTA de URLs miradas por lente, que es lo que receipt.pl
#     consume, y el denominador es el SITIO —no la lista auditada—, porque
#     «25 de 25 · todas» es falso cuando el sitio tiene 40.
my %ALCANCE;
sub alcance {
    my ($lente, $urls, $de, $nota) = @_;
    my @u = ref $urls eq 'ARRAY' ? grep { defined && $_ ne '' } @$urls : ();
    $ALCANCE{$lente} = {
        urls    => \@u,
        miradas => (ref $urls eq 'ARRAY' ? scalar(@u) : ($urls // 0)),
        de      => $de,
        nota    => ($nota // ''),
    };
}

# Paginas a analizar: las que se han pasado + gracias/contacto si se han dado
my @PAGES = @URLS;
push @PAGES, "$ROOT$opt{gracias}"  if $opt{gracias}  ne '' && !grep { $_ eq "$ROOT$opt{gracias}" } @PAGES;
push @PAGES, "$ROOT$opt{contacto}" if $opt{contacto} ne '' && !grep { $_ eq "$ROOT$opt{contacto}" } @PAGES;

# ── 🔴 AQUI SE DECLARA EL RECORTE (ver la cabecera de %POR_PAGINA) ───────────
#  Se compara contra el SITIO, no contra la lista: la lista es la que se
#  recorto, asi que usarla de denominador es la propia mentira que se arregla.
#  Si no se sabe cuantas paginas tiene el sitio (sin sitemap) NO se inventa un
#  denominador: no se declara recorte, y el bloque ALCANCE ya dice, con esas
#  palabras, que no sabe que porcion es.
if (defined $SITIO_URLS && $SITIO_URLS > scalar(@PAGES)) {
    $LISTA_PARCIAL = sprintf(
        'TECHO: se han mirado %d de las %d paginas del sitio%s. Lo que no salga aqui puede estar en las otras %d',
        scalar(@PAGES), $SITIO_URLS,
        ($TECHO_RECORTO ? " (tope --max-urls $opt{'max-urls'})" : ''),
        $SITIO_URLS - scalar(@PAGES));
}

# ── 3c · UN DOCUMENTO NO SON N PAGINAS (arreglo P2 del 10-ago-2026) ─────────
#  🔴 shop.site-b.example declara 67 URLs en su sitemap y sirve ONCE documentos:
#     los 7 `loja.html?cat=*` son el MISMO fichero (md5 e55587a629cc) y los 50
#     `produto.html?sku=*` tambien (md5 39f60689ed61). La lista deduplicaba por
#     CADENA DE URL, no por documento, y eso inflaba el gate entero:
#       · SEO-02 «2 titles repetidos en 25 paginas» — un fichero contado cuatro
#         veces no son cuatro paginas que compartan title.
#       · SEO-04 acusaba una canonicalizacion BIEN HECHA: esas variantes llevan
#         canonical a loja.html, que es exactamente lo que hay que hacer.
#       · EST-01 «17 de 25» y SEO-06 «25 de 25» con el denominador inflado.
#
#  ⚠️ ESTO NO PUEDE CONVERTIRSE EN UN FALSO NEGATIVO. Que 50 URLs sirvan el
#     MISMO <title> a un rastreador sin JS SI es un defecto real — pero es UNO,
#     no 50, y su sitio natural es SEO-14 («la pagina servida no tiene
#     contenido»), que ya lo caza y sigue disparando. Aqui solo se deja de
#     contar el mismo fichero N veces.
#
#  ⚠️ NO se deduplica lo que no se ha podido leer: una URL que no responde
#     conserva su identidad, porque «no leida» no es «igual a otra».
#
#  El representante es DETERMINISTA —la URL mas corta y, a igualdad, la primera
#  alfabeticamente— para que el resultado no dependa del orden de la lista:
#  `loja.html` gana a `loja.html?cat=redondos` la sirva quien la sirva.
my @PAGES_URLS = @PAGES;     # todas las URLs pedidas, sin deduplicar
my %DOC_DE;                  # url -> md5 del documento SERVIDO
my %URLS_DE_DOC;             # md5 -> [urls que sirven ese documento]
my $DOCS_NOTA = '';
if (!$opt{'sin-red'} && $NET_OK) {
    for my $u (@PAGES_URLS) {
        my $r = fetch($u);
        next unless $r->{code} == 200 && defined $r->{body} && $r->{body} =~ /</;
        my $m = md5_hex($r->{body});
        $DOC_DE{$u} = $m;
        push @{ $URLS_DE_DOC{$m} }, $u;
    }
    my %rep;
    for my $m (keys %URLS_DE_DOC) {
        my @u = sort { length($a) <=> length($b) or $a cmp $b } @{ $URLS_DE_DOC{$m} };
        $URLS_DE_DOC{$m} = \@u;
        $rep{$m} = $u[0];
    }
    my (@docs, %puesto);
    for my $u (@PAGES_URLS) {
        my $m = $DOC_DE{$u};
        if (!defined $m) { push @docs, $u; next }      # ilegible: no se deduplica
        next if $puesto{$m}++;
        push @docs, $rep{$m};
    }
    if (@docs < @PAGES_URLS) {
        my @multi = grep { @{$URLS_DE_DOC{$_}} > 1 } sort keys %URLS_DE_DOC;
        $DOCS_NOTA = sprintf('%d URLs sirven %d documentos distintos (%d fichero%s repetido%s con otra cadena de consulta) · el denominador son DOCUMENTOS',
                             scalar(@PAGES_URLS), scalar(@docs), scalar(@multi),
                             (@multi == 1 ? '' : 's'), (@multi == 1 ? '' : 's'));
        @PAGES = @docs;
    }
}
# Cuantas URLs sirve cada documento; 1 si no se ha podido medir.
sub urls_del_doc {
    my $u = shift;
    my $m = $DOC_DE{$u};
    return [$u] unless defined $m && $URLS_DE_DOC{$m};
    return $URLS_DE_DOC{$m};
}

# Tipo por pagina: --tipo manda; si no, se infiere de la ruta (y se DICE que se
# ha inferido, porque una inferencia no es una declaracion).
# 🔴 LO QUE LA PAGINA DECLARA MANDA SOBRE LO QUE LA RUTA SUGIERE (11-ago-2026)
#    El titulo de EST-02c ya decia «(INFERIDO de la ruta, no declarado)», o sea
#    que la distincion existia en el informe y no existia en el codigo: no habia
#    forma de declarar nada salvo `--tipo`, que aplica a TODAS las paginas de la
#    corrida y por tanto no sirve en un sitio con tipos mezclados.
#
#    EL CASO QUE LO DESTAPO: climentmedia.com/agents es un INDICE de agentes, y
#    la inferencia lo llamaba «servicio» porque su ruta no esta en la lista de
#    hubs (`servicios|services|zones|zonas|catalogo|categorias`). Resultado: se
#    le exigian oferta, calificacion, proceso y objeciones. 20 de los 37 FALLO
#    de EST-02c salian de ahi.
#
#    POR QUE NO SE ARREGLA ANADIENDO `agents` A ESA LISTA: porque la lista
#    siempre estara incompleta. La siguiente web tendra /tools/, /productos/ o
#    /soluciones/ y volveremos aqui. Una lista de nombres mide MI hipotesis
#    sobre como se llaman las cosas, no lo que la pagina es.
#
#    ⚠️ Y EL RIESGO, DICHO: si una pagina puede declarar su tipo, puede declarar
#    uno mas comodo para esquivar una anatomia exigente. Por eso NO se silencia
#    nada —un hub tiene sus propios roles OBL, solo que otros— y por eso el
#    informe dice CUANTAS lo declaran y cuantas van por inferencia: una
#    declaracion queda en el recibo, a la vista, y se puede discutir. Un valor
#    que no existe NO se acepta en silencio: se avisa y se vuelve a inferir.
#  LA TABLA DE ANATOMIAS, que es tambien EL VOCABULARIO de `data-tipo`.
#  🔴 Estaba mas abajo y la lista de tipos validos se escribio a mano aqui.
#     Se quedo corta a la primera: `ficha` estaba en la tabla y NO en la lista,
#     asi que una pagina que declaraba `data-tipo="ficha"` —las 7 fichas de
#     agente de climentmedia— se rechazaba y volvia a inferirse «servicio»,
#     que es justo lo que se venia a corregir. Una sola fuente: los tipos
#     validos SON las claves de esta tabla.
#  🔴 18-ago-2026 · LA TABLA YA NO SE ESCRIBE AQUI, Y NO SE VUELVE A ESCRIBIR.
#  Estaba escrita TRES veces —qa-master.pl, audit-vs-spec.pl y
#  structure-gate.js— y una de ellas llevaba el aviso «duplicada A PROPOSITO:
#  si 09 §2 cambia, se cambian LAS DOS». Cuando se midieron, SIETE de los doce
#  tipos discrepaban, y las dos que se prometian gemelas eran justo las que se
#  habian ido del documento: a `ficha` le faltaban tres roles, a `hub` le
#  faltaba `calificacion` —la seccion que lo distingue de un menu—, y `guia`,
#  `comparativa`, `precios`, `contacto` y `gracias` iban cada una por su lado.
#  Fuente unica: anatomy.tsv, al lado de este script. Guarda: anatomy.pl --gate.
sub anatomia_cargar {
    my $quiero = shift; $quiero = 'roles' unless defined $quiero;
    my ($midir) = $0 =~ m{^(.*)[\\/][^\\/]+$}; $midir = '.' unless defined $midir;
    my $f = "$midir/anatomy.tsv";
    open my $fh, '<', $f or die
        "no encuentro anatomy.tsv junto al script ($f).\n"
      . "  La tabla de anatomias tiene UNA fuente y es ese fichero. Sin el, este\n"
      . "  gate no puede comprobar la anatomia — y una comprobacion que no se hace\n"
      . "  no se aprueba. Antes habia una copia a mano aqui: por eso se fue del\n"
      . "  documento sin que nadie lo viera.\n";
    my %t;
    while (my $l = <$fh>) {
        chomp $l; $l =~ s/\r$//;
        next if $l =~ /^\s*#/ || $l !~ /\S/;
        my ($tipo, $roles, $cond) = split /\|/, $l;
        next unless defined $tipo && $tipo =~ /^[a-z0-9]+$/;
        my $col = $quiero eq 'cond' ? $cond : $roles;
        $t{$tipo} = [ grep { /\S/ } split ' ', (defined $col ? $col : '') ];
    }
    close $fh;
    die "anatomy.tsv sin tipos: un gate sobre una tabla vacia aprueba cualquier cosa\n"
        unless scalar(keys %t) >= 10;
    return %t;
}
my %ANATOMIA = anatomia_cargar();
my %TIPOS_OK   = map { $_ => 1 } keys %ANATOMIA;
my %TIPO_DECL;              # url -> 1 si el tipo salio del MARCADO
my @TIPO_RAROS;             # data-tipo con un valor que no esta en la lista
my @TIPO_SIN_ANAT;          # paginas con un tipo valido que no tiene anatomia medida (EST-02e)
# 🔴 6-nov-2026 · EL VOCABULARIO DE data-tipo ES page-types.tsv, NO SOLO anatomy.tsv.
#    Eran dos listas: page-types.tsv tiene 22 tipos con sus alias (plp, faq, carrito,
#    busqueda…) y page-type-gate le pide a una tienda que declare data-tipo="plp" en
#    sus colecciones; este gate solo aceptaba los 15 de anatomy.tsv, asi que esa
#    misma pagina salia con EST-02d «valor que no existe», se le inferia «servicio»
#    por la ruta y se le exigia la anatomia de un servicio: un rojo por obedecer al
#    otro gate. Ahora un tipo o alias de page-types.tsv vale; si no tiene anatomia
#    medida (09 §2: no se exige hasta medirla en cuatro paginas de otros negocios),
#    se acepta y sale EST-02e, a la vista: declarar un tipo sin anatomia no puede
#    ser una forma callada de esquivar la anatomia. Un valor que no esta en
#    ninguna de las dos sigue siendo EST-02d. Sin page-types.tsv se dice y se vuelve
#    a lo de antes (solo anatomy.tsv), que es lo conservador.
my %TIPO_SIN_ANAT;          # tipo de page-types.tsv sin fila en anatomy.tsv
my %ALIAS_PT;               # nombre (tipo o alias) de page-types.tsv -> su tipo
{
    my ($midir) = $0 =~ m{^(.*)[\\/][^\\/]+$}; $midir = '.' unless defined $midir;
    if (open my $fh, '<', "$midir/page-types.tsv") {
        while (my $l = <$fh>) {
            chomp $l; $l =~ s/\r$//;
            next if $l =~ /^\s*#/ || $l !~ /\S/;
            my ($t, $al) = split /\|/, $l;
            $t =~ s/^\s+|\s+$//g;
            next unless $t =~ /^[a-z0-9-]+$/;
            $TIPO_SIN_ANAT{$t} = 1 unless $TIPOS_OK{$t};
            $ALIAS_PT{lc $_} //= $t for ($t, split ' ', ($al // ''));
        }
        close $fh;
    } else {
        print STDERR "  ⚠ no encuentro page-types.tsv junto al script: data-tipo solo acepta los tipos de anatomy.tsv\n";
    }
}
# El nombre que vale, o undef: un tipo de anatomy.tsv o de page-types.tsv, o un alias suyo.
sub tipo_valido {
    my $t = lc(shift // ''); $t =~ s/^\s+|\s+$//g;
    $t = $ALIAS_PT{$t} // $t;
    return ($TIPOS_OK{$t} || $TIPO_SIN_ANAT{$t}) ? $t : undef;
}
my $TIPOS_LISTA = join ' ', sort(keys %TIPOS_OK, keys %TIPO_SIN_ANAT);
# 🔴 26-sep-2026 · `--tipo` SE APLICABA A TODA LA CORRIDA, Y SIN VALIDAR.
#    `qa-master.pl <url> --tipo legal` sin `--una-sola` amplia la corrida a las
#    URLs del sitemap, y el tipo se les aplicaba A TODAS: la web entera quedaba
#    exenta de EST-01 y de la anatomia, porque «legal» no exige roles. Y un tipo
#    que no esta en la tabla (`--tipo service`, el ingles de paths/3) exigia cero
#    roles: la anatomia aprobaba sin mirar. Ahora el tipo solo vale para las URLs
#    que se pidieron, los nombres ingleses son alias, y uno desconocido sale con 2.
my %ALIAS_TIPO = (producto => 'ficha', product => 'ficha', quiz => 'landing',
                  service => 'servicio', city => 'ciudad', comparison => 'comparativa',
                  guide => 'guia', contact => 'contacto', careers => 'empleo', jobs => 'empleo',
                  thanks => 'gracias', about => 'nosotros', pricing => 'precios');
if ($opt{tipo} ne '') {
    my $t = lc $opt{tipo};
    $t = tipo_valido($ALIAS_TIPO{$t} // $t) or do {
        print STDERR "  Tipo desconocido: '$opt{tipo}'. Hay: ", join(', ', split ' ', $TIPOS_LISTA), "\n";
        exit 2 };
    $opt{tipo} = $t;
}
sub tipo_sin_anatomia {
    my ($u, $t, $de) = @_;
    return unless $TIPO_SIN_ANAT{$t};
    push @TIPO_SIN_ANAT, qq{$u ($de)} unless grep { $_ =~ /^\Q$u\E / } @TIPO_SIN_ANAT;
}
sub tipo_de {
    my $u = shift;
    if ($opt{tipo} ne '' && ($URL_PEDIDA{$u} || @URLS == 1)) {
        tipo_sin_anatomia($u, $opt{tipo}, "--tipo $opt{tipo}");
        return $opt{tipo};
    }
    my $cuerpo = fetch($u)->{body} // '';
    if ($cuerpo =~ /<(?:main|body)\b[^>]*\bdata-tipo\s*=\s*["']([^"']+)["']/i) {
        my $dec = lc $1; $dec =~ s/^\s+|\s+$//g;
        if (my $t = tipo_valido($dec)) {
            $TIPO_DECL{$u} = 1;
            tipo_sin_anatomia($u, $t, $dec eq $t ? qq{data-tipo="$t"} : qq{data-tipo="$dec" = $t});
            return $t;
        }
        push @TIPO_RAROS, qq{$u (data-tipo="$dec")}
            unless grep { $_ =~ /^\Q$u\E / } @TIPO_RAROS;
    }
    my ($p) = $u =~ m{^https?://[^/]+(/.*)?$}; $p //= '/';
    return 'home'     if $p eq '/' || $p eq '';
    return 'gracias'  if $p =~ m{/(gracias|merci|thank|obrigad)};
    return 'contacto' if $p =~ m{/(contact|contacto|kontakt|contactos)};
    return 'legal'    if $p =~ m{/(legal|aviso|privacidad|privacy|cookies|politica|politique|termos|terminos)};
    return 'guia'     if $p =~ m{/(learn|blog|guia|guide|articulo|post)/};
    return 'hub'      if $p =~ m{/(servicios|services|zones|zonas|catalogo|categorias)/?$};
    return 'servicio';
}

# =============================================================================
#  SENAL POSITIVA DE MONTAJE POR JS  (la que usa SEO-14)
# =============================================================================
# 🔴 POR QUE NO VALE MEDIR LA LONGITUD (11-ago-2026).
#    SEO-14 disparaba con `length($txt) < 200 || @h1 == 0`. Eso NO mide su
#    propio titulo: mide si la pagina es CORTA. Medido sobre el HTML SERVIDO:
#
#      site-a /merci        171 car.,  1 h1, sin marcador ....... gracias, LEGITIMA
#      site-b loja.html    0 car.,  0 h1, class="skeleton" ... la tienda, DEFECTO
#      site-b produto      0 car.,  0 h1, class="skeleton" ... 52 SKU,    DEFECTO
#      site-b home     1.556 car.,  1 h1, #catGrid vacio ..... enriquece,  LEGITIMA
#      site-d roto    1.435 car.,  0 h1, sin marcador ....... le falta el h1
#
#    Entre 0 y 171 no hay NADA: el corte no es un umbral que haya que afinar,
#    es un abismo. Y el `@h1 == 0` era el defecto de SEO-09 («pagina sin h1»,
#    misma lista de URLs, linea de arriba) acusado por segunda vez bajo un
#    titulo que no es el suyo: el arbol roto de la bateria tiene 1.435
#    caracteres de contenido servido y se le decia que «solo existe con JS».
#
# 🔴 POR QUE TAMPOCO VALE EXIMIR POR noindex NI POR TIPO DE PAGINA.
#    La tienda de site-b esta ENTERA en noindex a proposito: eximir por
#    noindex la deja sin medir justo donde vive el defecto, y el dia que se
#    quite el noindex la tienda es invisible. Y una exencion por tipo
#    («gracias», «legal») se rodea renombrando la pagina. Por eso la senal es
#    POSITIVA: hay que ENSENAR el montaje por JS, no alegar una categoria.
#
# Devuelve ($esqueleto, @senal).
#    $esqueleto SOLO lo enciende un marcador de carga (skeleton / aria-busy).
#    El contenedor vacio NUNCA decide por si solo: solo pone nombre a una
#    region que YA se ha medido vacia. La home de site-b tiene dos (#catGrid,
#    #featGrid, los dos nombrados por su JS) y tiene que seguir pasando.
sub senal_montaje_js {
    my ($main, $h, $hay_main) = @_;
    $main //= ''; $h //= '';
    my $donde = $hay_main ? '<main>' : 'la region de contenido';
    my ($esq, @s) = (0);

    # 1 · marcador de carga: el propio marcado dice que eso no es la pagina
    if ($main =~ /\bclass\s*=\s*["'][^"']*\b(skeleton|esqueleto|placeholder|shimmer|spinner|is-loading|loading)\b/i) {
        $esq = 1; push @s, "marcador de carga class=\"$1\" donde va el contenido";
    }
    if ($main =~ /\baria-busy\s*=\s*["']true["']/i) {
        $esq = 1; push @s, 'aria-busy="true": el marcado declara que aun no hay contenido';
    }

    # 2 · contenedor VACIO que un <script> de la pagina rellena
    my $js  = join "\n", ($h =~ m{<script\b[^>]*>(.*?)</script>}gsi);
    my $mod = ($h =~ /<script[^>]*\btype\s*=\s*["']module["']/i) ? 1 : 0;
    my %visto;
    while ($main =~ m{<(div|section|article|ul|span)\b([^>]*)>(.*?)</\1>}gsi) {
        my ($at, $dentro) = ($2, $3);
        my ($id) = $at =~ /(?:^|\s)id\s*=\s*["']([^"']+)["']/i;
        next unless defined $id && $id ne '' && !$visto{$id}++;
        my $t = tag_text($dentro); $t =~ s/^\s+|\s+$//g;
        next if length $t;
        if    ($js =~ /\Q$id\E/) { push @s, "contenedor vacio #$id dentro de $donde, y un <script> de la pagina lo nombra" }
        elsif ($mod)             { push @s, "contenedor vacio #$id dentro de $donde, y la pagina carga un <script type=\"module\">" }
    }
    return ($esq, @s);
}

# Por debajo de esto la region servida no trae ni una frase. Se elige por la
# medida de arriba (0 / 171 / 1.435 / 1.556), no por gusto: no hay ninguna
# pagina cerca de 40, asi que moverlo entre 1 y ~150 no cambia ningun veredicto.
my $VACIA_CAR = 40;

# =============================================================================
#  4 · LENTE 1 · SEO
#     Procedencia: 03-contenido-y-seo.md · web-page-standard SKILL.md ·
#                  09-tipos-de-pagina.md · G4 · G5 · G10 · X3 · X4
# =============================================================================
# =============================================================================
#  GEO · LO QUE UN MOTOR DE RESPUESTAS SACA DE LA PAGINA (7-nov-2026)
#  SEO-18 a SEO-21. Vienen de un benchmark GEO hecho para una universidad: los
#  costes de la carrera, todos en un acordeon cerrado; 17 paginas en ingles que
#  eran cascaras y mandaban a la holandesa; la marca nombrada de dos formas, y
#  la respuesta de la IA partida entre las dos. Censo antes del check, el 7-nov,
#  sobre 50 paginas de 10 sitios (HTML servido): 23 cifras que solo estaban
#  dentro de un <details> cerrado, en 9 paginas (plazos, impuestos, la zona);
#  0 tablas sin cabecera de 9; 0 alternativas vacias de 10; y dos sitios con su
#  nombre repartido entre el title, el schema y og:site_name.
#  Lo que no ven: lo que pinta el JavaScript (un acordeon que no es <details>),
#  y lo que un motor hace de verdad con un bloque cerrado. Los cuatro AVISAN.
# =============================================================================
sub _dec { my $s = shift // ''; return $s if Encode::is_utf8($s); return eval { Encode::decode('UTF-8', $s, Encode::FB_CROAK()) } // $s }
sub _ent { my $s = shift // ''; $s =~ s/&nbsp;|&#160;|&#xa0;/ /gi; $s =~ s/&amp;/&/g; $s =~ s/&(?:#0*39|apos|rsquo);/'/g; $s =~ s/&(?:#\d+|#x[0-9a-f]+|[a-z][a-z0-9]{1,7});/ /gi; return $s }
# La clase de una unidad: lo que convierte un numero en un dato que alguien cita.
sub _clase_unidad {
    my $x = lc(shift // '');
    return 'eur' if $x =~ /^(?:€|eur|euros?)$/;
    return 'pct' if $x eq '%';
    return $x    if $x eq 'km' || $x eq 'kg';
    return 'm2'  if $x =~ /^m(?:²|2)$/;
    return 'h'   if $x =~ /^(?:h|hrs?|horas?|heures?|hours?|uur)$/;
    return 'min' if $x =~ /^min/;
    return 'dia' if $x =~ /^(?:d[i\x{ed}]as?|jours?|days?|dagen|dag)$/;
    return 'sem' if $x =~ /^(?:semanas?|semaines?|weeks?|weken)$/;
    return 'mes' if $x =~ /^(?:mes|meses|mois|months?|maanden)$/;
    return 'ano' if $x =~ /^(?:a[\x{f1}n]os?|ans|years?|jaar)$/;
    return '';
}
# Las cifras con unidad de un texto: {"14|dia" => "14 dias", ...}. Un numero
# suelo (un telefono, un ano, el numero de una calle) no es una cifra que decida.
# La unidad casa con limite de palabra: la primera pasada del censo contaba
# «4 an» (de «4 and») como cuatro anos.
sub cifras_de {
    my $t = _ent(_dec(shift)); my %v;
    my $num = sub { my $n = shift; $n =~ tr/,/./; $n =~ s/\.0+$//; return $n };
    while ($t =~ /(?<![\p{L}\d.,])(\d+(?:[.,]\d+)?)\s?(€|eur(?:os?)?|%|km|kg|m²|m2|h|hrs?|horas?|heures?|hours?|uur|min(?:utos?|utes?)?|d[i\x{ed}]as?|jours?|days?|dagen|dag|semanas?|semaines?|weeks?|weken|mes(?:es)?|mois|months?|maanden|a[\x{f1}n]os?|ans|years?|jaar)(?![\p{L}\d])/gi) {
        my ($n, $un) = ($1, $2); my $c = _clase_unidad($un); next unless $c;
        $v{$num->($n).'|'.$c} //= "$n $un";
    }
    while ($t =~ /€\s?(\d+(?:[.,]\d+)?)(?!\d)/g) { $v{$num->($1).'|eur'} //= "€$1" }
    return %v;
}
# Parte la region en lo que se ve y lo que queda dentro de un <details> cerrado.
# El <summary> de un bloque cerrado SE VE; el de uno abierto, todo.
sub _details_cerrados {
    my $m = shift // ''; my ($fuera, $pos, @dentro) = ('', 0);
    while ($m =~ m{<details\b([^>]*)>(.*?)</details>}gsi) {
        my ($at, $in, $ini, $fin) = ($1, $2, $-[0], $+[0]);
        $fuera .= substr($m, $pos, $ini - $pos); $pos = $fin;
        if ($at =~ /\bopen\b/i) { $fuera .= " $in "; next }
        my ($sum) = $in =~ m{(<summary\b.*?</summary>)}si;
        $fuera .= ' '.($sum // '').' ';
        (my $resto = $in) =~ s{<summary\b.*?</summary>}{ }si;
        push @dentro, $resto;
    }
    $fuera .= substr($m, $pos);
    return ($fuera, @dentro);
}
sub _palabras { my $t = _dec(tag_text(shift)); my $n = () = $t =~ /\S*\p{L}\S*/g; return $n }
sub _norm_nombre { my $s = lc(_ent(_dec(shift))); $s =~ s/\s+/ /g; $s =~ s/^[\s"'«»“”]+|[\s"'«»“”.,;:]+$//g; return $s }
# Los nombres de organizacion del JSON-LD: solo los nodos de primer nivel (y los
# de @graph). Uno anidado -el editor, la sociedad que esta detras- es otra
# entidad, no otra forma del nombre.
my $RE_ORG = qr/^(?:Organization|Corporation|LocalBusiness|OnlineStore|Store|ProfessionalService|MedicalBusiness|MedicalClinic|MedicalOrganization|Dentist|Physician|EducationalOrganization|NGO|\w+(?:Business|Organization|Store))$/;
sub _nombres_org {
    my $h = shift; my @n;
    for my $raw ($h =~ m{<script[^>]*application/ld\+json[^>]*>(.*?)</script>}gsi) {
        my $j = eval { JSON::PP->new->utf8->relaxed->decode($raw) } // eval { JSON::PP->new->relaxed->decode($raw) };
        next unless ref $j;
        my @nodos = ref $j eq 'ARRAY' ? @$j : ($j);
        @nodos = map { ref $_ eq 'HASH' && ref $_->{'@graph'} eq 'ARRAY' ? ($_, @{ $_->{'@graph'} }) : ($_) } @nodos;
        for my $o (grep { ref $_ eq 'HASH' } @nodos) {
            my @t = ref $o->{'@type'} eq 'ARRAY' ? @{ $o->{'@type'} } : ($o->{'@type'} // '');
            next unless grep { /$RE_ORG/ } @t;
            push @n, $o->{name} if defined $o->{name} && !ref $o->{name} && $o->{name} =~ /\S/;
        }
    }
    return @n;
}

# SEO-22 · el autor y la fecha de un articulo (D-065 punto 8). Censo antes del check, el 7-nov,
# sobre las paginas con Article/BlogPosting/TechArticle de 10 sitios (HTML servido; 42 en 5 sitios):
# un autor que es «<marca> Admin», el usuario por defecto del gestor (9 de 9 en un sitio); un autor
# que el marcado solo nombra por un @id de OTRO sitio, sin nombre en la pagina (5 de 5); un autor que
# no enlaza a ninguna pagina suya (15 de 15); 13 articulos «modificados» anos antes de su
# publicacion (la fecha de publicacion es la de la migracion); y 3 guias que ensenan «octubre de
# 2026» con el marcado en el 1 de noviembre. Lo que no ve: si la pagina del autor dice quien es, y
# lo que pinta el JavaScript.
sub _plano { my $s = lc(_ent(_dec(shift // '')));
    if (eval { require Unicode::Normalize; 1 }) { $s = Unicode::Normalize::NFD($s); $s =~ s/\p{Mn}//g }
    $s =~ s/\s+/ /g; return $s }
my %MESES = (
    es => [qw(enero febrero marzo abril mayo junio julio agosto septiembre octubre noviembre diciembre)],
    fr => [qw(janvier fevrier mars avril mai juin juillet aout septembre octobre novembre decembre)],
    en => [qw(january february march april may june july august september october november december)],
    pt => [qw(janeiro fevereiro marco abril maio junho julho agosto setembro outubro novembro dezembro)],
    nl => [qw(januari februari maart april mei juni juli augustus september oktober november december)],
);
# ¿Esta escrita en el texto (ya _plano) la fecha ISO? Al dia, o al mes («octubre de 2026»).
sub _fecha_escrita {
    my ($iso, $txt) = @_;
    my ($y, $m, $d) = ($iso // '') =~ /^(\d{4})-(\d{2})(?:-(\d{2}))?/ or return 0;
    my @mes = map { $MESES{$_}[$m - 1] } sort keys %MESES;
    my $M = join '|', map { my $f = $_; ($f, substr($f, 0, 3).'\.?') } @mes;
    if (defined $d) {
        my ($dd, $mo) = (0 + $d, 0 + $m);
        return 1 if $txt =~ /\b$y-$m-$d\b/;
        return 1 if $txt =~ /(?<!\d)0?$dd[\/.\-]0?$mo[\/.\-]$y(?!\d)/;
        return 1 if $txt =~ /(?<!\d)0?$dd(?:er|º|o)?\s*(?:de\s+)?(?:$M)\s*(?:de\s+|,\s*)?$y\b/;
        return 1 if $txt =~ /\b(?:$M)\s+0?$dd(?:st|nd|rd|th)?,?\s+$y\b/;
    }
    return 1 if $txt =~ /\b(?:$M)\s+(?:de\s+)?$y\b/;
    return 0;
}
my $RE_ART = qr/^(?:Article|BlogPosting|NewsArticle|TechArticle|Report|ScholarlyArticle|AnalysisNewsArticle)$/;
my $RE_RELLENO = qr/\b(?:admin|administrador|administrator|administrateur|webmaster|wordpress|user|usuario|utilisateur|default)\b/i;
# Los problemas de autor y fecha de una pagina, o () si no es un articulo. Devuelve (es_articulo, @problemas).
sub _autor_y_fecha {
    my ($h, $base) = @_;
    my ($origen) = ($base // '') =~ m{^(https?://[^/?#]+)}i; $origen //= '';
    my ($dir) = ($base // '') =~ m{^(https?://[^?#]*/)}i; $dir //= "$origen/";
    my $abs = sub { my $x = shift // ''; $x =~ s/^\s+|\s+$//g;
        return $x if $x =~ m{^https?://}i; return "https:$x" if $x =~ m{^//}; return "$origen$x" if $x =~ m{^/}; return "$dir$x" };
    my (@nodos, %por_id);
    for my $raw ($h =~ m{<script[^>]*application/ld\+json[^>]*>(.*?)</script>}gsi) {
        my $j = eval { JSON::PP->new->utf8->relaxed->decode($raw) } // eval { JSON::PP->new->relaxed->decode($raw) };
        next unless ref $j;
        my @p = ref $j eq 'ARRAY' ? @$j : ($j);
        while (@p) { my $n = shift @p; next unless ref $n eq 'HASH'; push @nodos, $n; push @p, @{ $n->{'@graph'} } if ref $n->{'@graph'} eq 'ARRAY' }
    }
    for my $n (@nodos) { $por_id{ $n->{'@id'} } = $n if defined $n->{'@id'} && !ref $n->{'@id'} }
    my $tipos = sub { my $o = shift; ref $o->{'@type'} eq 'ARRAY' ? @{ $o->{'@type'} } : ($o->{'@type'} // '') };
    my ($art) = grep { my $o = $_; grep { /$RE_ART/ } $tipos->($o) } @nodos;
    return (0) unless $art;
    my ($cuerpo) = $h =~ m{(<body\b.*</body>)}si; $cuerpo //= $h;
    my $vis = _plano(tag_text($cuerpo));
    my @as = map { [ attr($_->[0], 'href'), _plano(tag_text($_->[1])) ] } map { [ $_ =~ m{^(<a\b[^>]*>)(.*)</a>$}si ] } ($cuerpo =~ m{(<a\b[^>]*>.*?</a>)}gsi);
    my $sin_barra = sub { my $x = $abs->(shift); $x =~ s{[?#].*$}{}; $x =~ s{/+$}{}; return lc $x };
    my @mal;
    # el autor
    my $au = $art->{author};
    my @au = !defined $au ? () : ref $au eq 'ARRAY' ? @$au : ($au);
    my @con_nombre;
    for my $a (@au) {
        if (!ref $a) { push @con_nombre, { name => $a } if $a =~ /\S/; next }
        next unless ref $a eq 'HASH';
        my $r = (defined $a->{'@id'} && !ref $a->{'@id'} && $por_id{ $a->{'@id'} }) || {};
        my $nom = $a->{name} // $r->{name}; my $url = $a->{url} // $r->{url};
        push @con_nombre, { name => $nom, url => $url } if defined $nom && !ref $nom && $nom =~ /\S/;
    }
    if (!@au) { push @mal, 'sin autor en el marcado' }
    elsif (!@con_nombre) { push @mal, 'autor sin nombre en el marcado: solo un @id que esta pagina no define' }
    for my $a (@con_nombre) {
        my $nom = _ent(_dec($a->{name})); my $p = _plano($nom); $p =~ s/^\s+|\s+$//g;
        if ($nom =~ $RE_RELLENO) { push @mal, "autor de relleno «$nom»"; next }
        unless (index($vis, $p) >= 0) { push @mal, "el autor no se ve «$nom»"; next }
        my $u = defined $a->{url} && !ref $a->{url} ? $sin_barra->($a->{url}) : '';
        my $enlaza = grep { my ($hr, $tx) = @$_; defined $hr && $hr !~ /^\s*(?:#|javascript:)/i
                            && (($u ne '' && $sin_barra->($hr) eq $u) || ($tx =~ /^\s*\Q$p\E\s*$/)) } @as;
        push @mal, "el autor no enlaza a su pagina «$nom»" unless $enlaza;
    }
    # la fecha
    my ($pub, $mod) = map { defined $_ && !ref $_ ? $_ : undef } ($art->{datePublished}, $art->{dateModified});
    if (!defined $pub && !defined $mod) { push @mal, 'sin fecha en el marcado' }
    else {
        my ($dp) = ($pub // '') =~ /^(\d{4}-\d{2}-\d{2})/; my ($dm) = ($mod // '') =~ /^(\d{4}-\d{2}-\d{2})/;
        push @mal, "modificado antes de publicado: publicado $dp, modificado $dm" if $dp && $dm && $dm lt $dp;
        my @times = map { attr($_, 'datetime') // '' } ($cuerpo =~ /(<time\b[^>]*>)/gi);
        my $se_ve = sub { my $f = shift; defined $f && ( _fecha_escrita($f, $vis)
                            || grep { my $t = substr($_, 0, 10); $t ne '' && (index($f, $t) == 0 || index($t, substr($f, 0, 10)) == 0) } @times ) };
        my ($tt) = $cuerpo =~ m{<time\b[^>]*>(.*?)</time>}si;
        $tt = defined $tt ? _ent(_dec(tag_text($tt))) : ''; $tt =~ s/^\s+|\s+$//g;
        my $ensena = $tt ne '' ? ", la pagina ensena «$tt»" : '';
        if (!grep { $se_ve->($_) } ($pub, $mod)) {
            push @mal, 'la fecha no se ve: el marcado dice '.($dp // $dm // $pub // $mod).$ensena;
        }
        # Se ve la publicacion y no la modificacion, de otro mes (7-nov-2026: una guia con «octubre de 2026» a la vista
        # y dateModified el 1 de noviembre; antes bastaba con que se viera una de las dos). El marcado anuncia una
        # puesta al dia que el lector no encuentra. Una modificacion del mismo mes que la publicacion no pide nada.
        elsif ($dp && $dm && substr($dm, 0, 7) ne substr($dp, 0, 7) && !$se_ve->($mod)) {
            push @mal, "la modificacion no se ve: el marcado dice modificado $dm$ensena";
        }
    }
    return (1, @mal);
}

sub lente_seo {
    unless ($NET_OK) {
        nv(lente=>'SEO', id=>'SEO-00', titulo=>'la lente entera',
           umbral=>'requiere red', proc=>'qa-maestro',
           hacer=>"la descarga de $ROOT/ ha fallado: no hay medicion, y eso NO es un aprobado");
        return;
    }
    my (@titles, %ogimg, @sin_ogalt, @sin_twimg, @sin_can, @sin_desc, @sin_h1, @multi_h1,
        @img_sin_alt, @sin_jsonld, @sin_bread, @solo_js, @desc_corta, @title_largo, @sin_title);
    my @meta3;   # [url, title, h1, description] -> SEO-02b y SEO-05/05b
    # SEO-18 a SEO-20 y SEO-22 (7-nov-2026, ver encima de esta lente)
    my (@cifra_cerrada, @tabla_sin_th, %nom_og, %nom_org, %nom_suf, @art_mal);
    my ($n_cerrados, $n_tablas, $n_articulos) = (0, 0, 0);

    # 🔴 EL TEXTO QUE SALE DE LA PAGINA LLEGA EN BYTES, Y STDOUT YA CODIFICA.
    #    Con `use utf8` (226) los literales de este fichero son CARACTERES y la
    #    capa `:encoding(UTF-8)` de la linea 235 los codifica una vez: correcto.
    #    Una cadena leida del HTML son BYTES, y esa misma capa trata cada byte
    #    como un codigo: "qué" salio como C3 83 C2 A9 en la primera version de
    #    SEO-02b/05/05b. Doble-codificado es UTF-8 VALIDO, asi que no da error,
    #    no lo caza `iconv` y solo se ve mirando los bytes.
    #    Se decodifica AQUI, en la frontera, y se recorta DESPUES: recortar
    #    bytes primero parte una secuencia por la mitad y el arreglo se cae.
    #    ⚠️ SEO-02 tenia el mismo defecto LATENTE desde siempre —imprime el
    #    title crudo— y no se habia visto porque hace falta un title duplicado
    #    Y con acento a la vez. Pasa por aqui tambien.
    my $rec = sub {
        my ($s, $n) = @_;
        my $c = $s;
        $c = $s unless utf8::decode($c);   # HTML que no sea UTF-8: bytes crudos
        return substr($c, 0, $n);
    };
    # 🔴 22-sep-2026 · CERO PAGINAS LEIDAS SALIA POR PASA EN ESTA LENTE. El bucle
    #    se saltaba en silencio toda pagina que no fuera 200 con HTML, y los
    #    veredictos de abajo agregan sobre listas vacias: con la home en 404
    #    (index.html quitado de un sitio de la produccion de mentira) salian
    #    quince PASA, entre ellos «SEO-02 titles unicos · 0 documentos
    #    distintos», VEREDICTO PASA y exit 0. $NET_OK no lo ve porque la red SI
    #    contesta: una home que responde 404 con cuerpo no es «sin red». Las
    #    lentes de accesibilidad y estructura ya tenian esta guarda; esta no.
    #    Ahora se cuentan las leidas, se DICE cuales no, y con cero la lente
    #    entera es NO VERIFICADO y se para ahi -tambien SEO-15/16/17: sin una
    #    sola pagina legible, «sitemap con la pagina dentro» hablaria de una URL
    #    que da 404, y con --sin-red robots y sitemap salian FALLO sin haberlos
    #    pedido-. El recibo lee eso como «la lente corrio y no midio NADA», y la
    #    puerta no sella.
    #    ⚠️ Una home en 404 NO apaga $NET_OK, y es a proposito: con el sitemap
    #       expandido las otras ocho paginas de ese mismo sitio SI se leen, y esta
    #       lente encuentra cuatro FALLO de verdad en ellas. Tratar la 404 como
    #       «sin red» los tiraria a la basura y daria un motivo falso.
    my (@leidas_seo, @no_leidas_seo);
    for my $u (@PAGES) {
        my $r = fetch($u);
        if ($r->{code} != 200 || ($r->{body} // '') !~ /</) { push @no_leidas_seo, "$u (HTTP $r->{code})"; next }
        push @leidas_seo, $u;
        my $h = sin_com($r->{body});
        my $tipo = tipo_de($u);

        my ($t) = $h =~ m{<title[^>]*>(.*?)</title>}si;
        $t //= ''; $t =~ s/\s+/ /g; $t =~ s/^\s+|\s+$//g;
        push @titles, [$u, $t];
        my $lt = largo_visible($t);
        push @title_largo, "$u ($lt)" if $lt > 65 || ($lt < 15 && $t ne '');
        # 🔴 6-nov-2026 · UNA PAGINA SIN <title> SALIA «title presente y en rango». La
        #    linea de arriba solo mira el largo de un title que existe (`$t ne ''`), y no
        #    habia otra: sin title no entraba en ninguna lista y SEO-01 decia PASA. Lo
        #    destapo un caso del banco de D-057 que quita el title a una portada para
        #    tener un FALLO que produccion no tiene, y no lo hubo.
        push @sin_title, $u if $t eq '';

        my $d = meta_of($h, 'description');
        if (!defined $d || $d eq '') { push @sin_desc, $u }
        elsif (largo_visible($d) < 50 || largo_visible($d) > 165) { push @desc_corta, "$u (".largo_visible($d).")" }

        # SEO-04 · canonical
        # 🔴 ARREGLO P2 (10-ago-2026) · esto castigaba una canonicalizacion BIEN
        #    HECHA. `loja.html?cat=redondos` sirve el MISMO documento que
        #    `loja.html` y declara canonical a `loja.html`: eso es exactamente lo
        #    que hay que hacer con una variante de filtro, y salia como FALLO
        #    «canonical no apunta a si misma» siete veces seguidas. La regla no
        #    es «canonical == mi URL», es «canonical == el documento que sirvo»:
        #    si el destino devuelve 200 y es el MISMO fichero byte a byte, la
        #    canonicalizacion esta bien.
        #    ⚠️ Lo que NO se perdona sigue sin perdonarse: sin canonical (los
        #    produto.html?sku=* de site-b) o apuntando a OTRO documento.
        my ($can) = $h =~ /<link[^>]*rel=["']canonical["'][^>]*>/i ? ($h =~ /<link[^>]*rel=["']canonical["'][^>]*href=["']([^"']+)["']/i)[0] : undef;
        $can //= ($h =~ /<link[^>]*href=["']([^"']+)["'][^>]*rel=["']canonical["']/i)[0];
        if (!defined $can) { push @sin_can, "$u (sin canonical)" }
        else {
            my ($a,$b) = ($can, $r->{url}); s{/$}{} for ($a,$b);
            if (lc($a) ne lc($b)) {
                # 🔴 22-sep-2026 · SE COMPARABAN DOS COSAS DISTINTAS. Aqui ponia
                #    `md5_hex($h)`, y `$h` es esta pagina SIN COMENTARIOS (sin_com,
                #    arriba), mientras que el destino se hashea CRUDO. En cuanto la
                #    pagina lleva un comentario HTML, los dos md5 difieren siendo
                #    el mismo fichero, y una canonicalizacion bien hecha sale
                #    acusada: el defecto que el arreglo P2 vino a quitar, de vuelta
                #    por la puerta de atras. Medido con fixtures-seo04: el mismo
                #    loja.html con comentario FALLO, sin comentario PASA.
                #    La regla escrita encima dice «byte a byte»: crudo contra crudo.
                #    (El unico md5 del gate que partia de `sin_com`; G11, REN-12 y
                #    la deduplicacion ya comparaban crudo en los dos lados.)
                my $mio    = md5_hex($r->{body});
                my $canabs = abs_url($can, $r->{url}) // $can;
                my $rc     = is_internal($canabs) ? fetch($canabs) : undef;
                my $mismo  = ($rc && $rc->{code} == 200 && defined $rc->{body}
                              && md5_hex($rc->{body}) eq $mio) ? 1 : 0;
                push @sin_can, "$u -> $can" unless $mismo;
            }
        }

        my $oi = meta_of($h,'og:image');
        $ogimg{$oi}++ if defined $oi && $oi ne '';
        push @sin_ogalt, $u unless defined meta_of($h,'og:image:alt');
        push @sin_twimg, $u unless defined(meta_of($h,'twitter:image')) || defined(meta_of($h,'twitter:card'));

        my @h1 = $h =~ /<h1\b[^>]*>/gi;
        push @sin_h1,   $u if @h1 == 0;
        push @multi_h1, $u." (".scalar(@h1).")" if @h1 > 1;

        # El TEXTO del h1, para SEO-05. Se saca aparte del recuento de arriba
        # porque el h1 lleva <span>, <br> o <em> dentro mas veces de las que
        # parece, y contar etiquetas no necesita el texto.
        my ($h1txt) = $h =~ m{<h1\b[^>]*>(.*?)</h1>}si;
        $h1txt = '' unless defined $h1txt;
        $h1txt =~ s/<[^>]*>/ /g;
        $h1txt =~ s/\s+/ /g; $h1txt =~ s/^\s+|\s+$//g;
        push @meta3, [$u, $t, $h1txt, (defined $d ? $d : '')];

        # X3 · el check de `alt` de 03 §2 esta ROTO: cuenta alt="" como ausencia.
        # alt="" es una imagen DECORATIVA correctamente marcada. Falla solo si
        # NO existe el atributo.
        my $n_noalt = 0;
        for my $img ($h =~ /(<img\b[^>]*>)/gi) { $n_noalt++ unless defined attr($img,'alt') }
        push @img_sin_alt, "$u ($n_noalt)" if $n_noalt;

        my $ld = join "\n", ($h =~ m{<script[^>]*application/ld\+json[^>]*>(.*?)</script>}gsi);
        # 🔴 19-ago-2026 · SEO-11 y SEO-13 ACUSABAN A PAGINAS `noindex`.
        # Su propio umbral dice «en cada INDEXABLE», y la de gracias de site-c
        # -que es noindex a proposito, porque es donde se mide la conversion-
        # salia como FALLO. Estuve a punto de anadirle JSON-LD a una pagina que
        # Google no va a mirar nunca. Un dato estructurado en una pagina fuera
        # del indice es peso muerto: la regla ya lo decia y el check no.
        my $noindex = $h =~ /<meta[^>]+name=["']robots["'][^>]*content=["'][^"']*noindex/i;
        push @sin_jsonld, $u if $ld !~ /\S/ && !$noindex;
        # 6-nov-2026 · LA HOME ES LA RAIZ, LA DECLARE COMO LA DECLARE. Una portada con <main data-tipo="nosotros">
        #    (la de una marca que se presenta) hacia que tipo_de() dijera «nosotros», y SEO-13 le pedia migas a la
        #    raiz, que no tiene nada por encima: un AVISO falso en cada QA de esa web (nota del 31-oct). La exencion
        #    va por la RUTA, no por el tipo: una pagina interior del mismo tipo sigue avisando.
        #    Control: seo-raiz-otro-tipo, la raiz (ausente) y /sobre/ (AVISO).
        my ($ruta_b) = $u =~ m{^https?://[^/?#]+(/[^?#]*)?}; $ruta_b //= '/';
        push @sin_bread,  $u if $tipo ne 'home' && $ruta_b ne '/' && $ld !~ /BreadcrumbList/ && !$noindex;

        # SEO-18 · la cifra que solo esta dentro de un bloque cerrado. SEO-19 · la tabla sin una sola celda <th>:
        # nadie (ni un lector de pantalla ni el que convierte la pagina en texto) sabe cual es la fila de cabecera.
        # <thead> es como lo escribe la plantilla del benchmark; lo que se mide es lo que lo hace legible, el <th>.
        {
            my ($mreg) = $h =~ m{<main\b[^>]*>(.*?)</main>}si; $mreg //= $h;
            my ($fuera, @dentro) = _details_cerrados($mreg);
            $n_cerrados += @dentro;
            my %den; for my $d (@dentro) { my %c = cifras_de(tag_text($d)); @den{keys %c} = values %c }
            if (%den) {
                my %fue = cifras_de(tag_text($fuera));
                my @solo = sort grep { !exists $fue{$_} } keys %den;
                push @cifra_cerrada, "$u (".scalar(@solo).': '.join(', ', map { $den{$_} } @solo[0..($#solo>3?3:$#solo)]).')' if @solo;
            }
            my ($nt, $ns) = (0, 0);
            for my $tb ($mreg =~ m{(<table\b.*?</table>)}gsi) {
                my ($ab) = $tb =~ /^(<table\b[^>]*>)/i;
                next if ($ab // '') =~ /\brole\s*=\s*["']?(?:presentation|none)\b/i;
                $nt++; $ns++ unless $tb =~ /<th\b/i;
            }
            $n_tablas += $nt;
            push @tabla_sin_th, "$u ($ns de $nt)" if $ns;
        }
        # SEO-20 · las formas del nombre: og:site_name, el name de la organizacion del JSON-LD y el final del title.
        {
            my $og = meta_of($h, 'og:site_name');
            if (defined $og && $og =~ /\S/) { my $k = _norm_nombre($og); $nom_og{$k}{n}++; $nom_og{$k}{ver} //= _ent(_dec($og)) }
            for my $on (_nombres_org($h)) { my $k = _norm_nombre($on); $nom_org{$k}{n}++; $nom_org{$k}{ver} //= $on }
            my @trozos = split /\s+[|\x{2013}\x{2014}\x{b7}-]\s+|\s*::\s*/, _ent(_dec($t));
            if (@trozos >= 2 && $trozos[-1] =~ /\p{L}/) { my $k = _norm_nombre($trozos[-1]); $nom_suf{$k}{n}++; $nom_suf{$k}{ver} //= $trozos[-1] }
        }

        # SEO-22 · el autor y la fecha de un articulo (ver _autor_y_fecha). Una pagina noindex no cuenta.
        {
            my ($es, @mal) = _autor_y_fecha($h, $u);
            if ($es && !$noindex) { $n_articulos++; push @art_mal, [$u, @mal] if @mal }
        }

        # G10 · el HTML SERVIDO frente al DOM. produto.html de site-b pesa 1.503
        # bytes en vivo: mismo <title> para 52 SKU, sin h1, sin JSON-LD. El JS lo
        # arregla — y los scrapers de WhatsApp y LinkedIn no ejecutan JS.
        #
        # 🔴 ARREGLO P2 · aqui es donde vive de verdad el defecto de site-b, y
        #    por eso SEO-02 puede dejar de contarlo 50 veces sin que se pierda:
        #    se dice CUANTAS URLs sirve este mismo documento. «1 documento sirve
        #    50 URLs con el mismo title y su contenido lo monta JS» es el
        #    hallazgo entero, en una linea, sin inflar ningun denominador.
        my ($main) = $h =~ m{<main\b[^>]*>(.*?)</main>}si;
        my $hay_main = defined $main ? 1 : 0;
        $main //= $h;
        my $txt = tag_text($main); $txt =~ s/^\s+|\s+$//g;
        my ($esqueleto, @senal) = senal_montaje_js($main, $h, $hay_main);
        # DOS caminos, y los dos exigen una senal POSITIVA, no una longitud:
        #  (1) la region servida esta VACIA -> no hay pagina que rastrear.
        #  (2) trae un ESQUELETO y ni siquiera su h1 -> la cascara no es la
        #      pagina. Este camino existe para que no se rodee el (1) metiendo
        #      un migado o un parrafo de relleno alrededor del esqueleto.
        my $porque = '';
        if (length($txt) < $VACIA_CAR) {
            $porque = @senal
                ? 'la region de contenido servida esta VACIA · '.join(' · ', @senal)
                : 'la region de contenido servida esta VACIA · sin senal de montaje en el HTML: no puedo nombrar la causa, pero servido no hay nada';
        } elsif ($esqueleto && @h1 == 0) {
            $porque = 'sirve un ESQUELETO en lugar de la pagina · '.join(' · ', @senal);
        }
        if ($porque ne '') {
            my $nurls = scalar @{ urls_del_doc($u) };
            push @solo_js, "$u (".length($txt)." car. de texto, ".scalar(@h1)." h1) "
                         . $porque
                         . ($nurls > 1 ? ", y este MISMO documento se sirve en $nurls URLs con el mismo title" : '');
        }
    }

    alcance('SEO', [@leidas_seo], undef, 'SEO-01..14, 18, 19 y 22 sobre todas las leidas de la lista · SEO-15/16/17/20/21 son del sitio');
    @no_leidas_seo and nv(lente=>'SEO', id=>'SEO-0x', titulo=>'paginas que no he podido leer',
                          donde=>join(' · ', @no_leidas_seo[0..($#no_leidas_seo>3?3:$#no_leidas_seo)]),
                          ev=>[@no_leidas_seo],
                          dato=>scalar(@no_leidas_seo).' de '.scalar(@PAGES),
                          umbral=>'todas las de la lista responden 200 con HTML',
                          proc=>'qa-maestro', hacer=>'lo que no se ha leido no esta medido, y los PASA de esta lente no hablan de ello');
    if (!@leidas_seo) {
        nv(lente=>'SEO', id=>'SEO-00', titulo=>'la lente entera',
           dato=>'0 de '.scalar(@PAGES).' paginas legibles',
           umbral=>'al menos una pagina 200 con HTML', proc=>'qa-maestro',
           hacer=>'sin una sola pagina leida no hay SEO que medir, y eso NO es un aprobado');
        return;
    }

    # --- veredictos ---
    # 🔴 ARREGLO P2 · @PAGES ya viene deduplicado por DOCUMENTO, asi que aqui
    #    «paginas» son ficheros distintos y no cadenas de URL distintas. Antes,
    #    site-b daba «2 title repetidos en 25 paginas» contando un fichero
    #    cuatro veces. Lo que SI es un defecto —50 URLs sirviendo el mismo
    #    title— no desaparece: lo dice SEO-14, y una vez.
    my %seen_t; my @dups;
    for my $p (@titles) { push @dups, $p->[1] if $seen_t{lc $p->[1]}++ && $p->[1] ne '' }
    @dups = do { my %u; grep { !$u{$_}++ } @dups };
    @dups ? fallo(lente=>'SEO', id=>'SEO-02', titulo=>'titles duplicados',
                  donde=>join(' · ', map { '"'.$rec->($_, 60).'"' } @dups[0..($#dups>2?2:$#dups)]),
                  ev=>[map { '"'.$rec->($_, 60).'"' } @dups],
                  dato=>scalar(@dups)." title repetidos en ".scalar(@titles)." documentos distintos",
                  umbral=>'0 duplicados · se cuentan DOCUMENTOS (md5 del HTML servido), no cadenas de URL',
                  proc=>'qa-final.sh §2 · 03-contenido-y-seo §2 · arreglo P2: un fichero servido en 8 URLs no son 8 paginas con el mismo title (ver SEO-14)',
                  hacer=>'cada pagina responde a una pregunta distinta: si dos comparten title, o se fusionan o una lleva noindex (09 §5, canibalizacion)')
          : pasa(lente=>'SEO', id=>'SEO-02', titulo=>'titles unicos', dato=>scalar(@titles).' documentos distintos');

    # ══ SEO-02b · descriptions duplicadas ══════════════════════════════════
    # El gemelo que faltaba. Habia check de titles duplicados desde el
    # principio y ninguno de descriptions: asimetria pura, y el defecto es el
    # mismo. Una description repetida en N paginas no la reusa el buscador —
    # la reescribe el, y entonces la frase que decide el clic la elige otro.
    # Se cuentan DOCUMENTOS distintos, igual que SEO-02: un fichero servido en
    # ocho URLs no son ocho descriptions repetidas (ver el arreglo P2 de
    # SEO-14). @meta3 sale de @PAGES, que ya viene deduplicada por md5.
    my (%vistas_d, %rep_d);
    for my $p (@meta3) {
        next if $p->[3] eq '';
        my $k = lc $p->[3];
        $rep_d{$k}++ if $vistas_d{$k}++;
    }
    my $con_desc = scalar grep { $_->[3] ne '' } @meta3;
    if (%rep_d) {
        my @muestra = map { '"'.$rec->($_, 60).'"' } sort keys %rep_d;
        my $afectadas = 0; $afectadas += $rep_d{$_} + 1 for keys %rep_d;
        fallo(lente=>'SEO', id=>'SEO-02b', titulo=>'descriptions duplicadas',
              donde=>join(' · ', @muestra[0..($#muestra>2?2:$#muestra)]),
              ev=>[@muestra],
              dato=>scalar(keys %rep_d)." description repetida(s) en $afectadas de $con_desc documentos",
              umbral=>'0 duplicadas · se cuentan DOCUMENTOS (md5 del HTML servido), no cadenas de URL',
              proc=>'03-content-and-seo §2 · gemelo de SEO-02',
              hacer=>'cada pagina promete algo distinto: si dos comparten description, o la plantilla la esta generando sola o las dos paginas sobran (09 §5, canibalizacion)');
    } else {
        pasa(lente=>'SEO', id=>'SEO-02b', titulo=>'descriptions unicas',
             dato=>"$con_desc documentos con description");
    }

    # ══ SEO-05 / SEO-05b · title, h1 y description hablan de lo MISMO ══════
    # Lo que NADIE comprobaba, y es el hueco que deja pasar la pagina peor
    # escrita: title de 58 caracteres, description de 140, h1 presente y
    # unico — las cinco comprobaciones de metadatos en verde — hablando cada
    # uno de una cosa distinta. El caso real esta documentado en este mismo
    # fichero: un sitio publico <h1>hero</h1>, que es HTML valido, longitud
    # correcta y no lo miraba nada.
    #
    # 🔑 El listón es INTERSECCION VACIA, no un porcentaje de parecido. Cero
    #    palabras en comun es una señal fuerte; "poco parecido" es ruido, y un
    #    gate que se equivoca enseña a saltarse la puerta.
    #
    # ⚠️ Lo que este check NO sabe, y se dice para que nadie lo lea de mas:
    #    no compara con lo que la pagina DICE en el cuerpo, solo las tres
    #    superficies entre si. Y compara bytes: "auditoria" y "auditoría" son
    #    palabras distintas para el. Normalizar acentos exigiria capas de
    #    codificacion sobre texto leido en crudo, que es como se dobla un
    #    fichero entero sin que nada de un error.
    my %PARADA = map { $_ => 1 } qw(
        los las del una uno por que con sin para como este esta esto pero mas
        muy todo toda todos todas cada desde hasta entre sobre tambien porque
        cuando donde otro otra ante bajo tras segun son ser sus nos
        les des sur par est aux ses son pour avec dans votre notre vous nous
        mais plus tout tous toute toutes cette ces une sont chez sous apres
        avant aussi meme tres bien leur leurs elle
        com sem seu sua nosso nossa voce pelo pela das dos numa ate apos antes
        muito quando onde
        the and for are you our its has was with your from that this these
        those they them their have been will what when where which who how
        more most than then into over under about after before also very just
        only some such each both other
        van het een dat deze die ook meer maar naar door wordt worden zijn hun
        onze wat waar hoe dan als
    );

    my $sig = sub {
        my ($s) = @_;
        my %w;
        for my $pal ($s =~ /([0-9A-Za-z\x80-\xFF]+)/g) {
            my $l = lc $pal;
            next if length($l) < 3;
            next if $PARADA{$l};
            $w{$l} = 1;
        }
        return \%w;
    };

    # 🔑 Las palabras de CROMO se MIDEN, no se escriben. Las que aparecen en el
    #    title de >=60% de las paginas son la marca y el sufijo de plantilla de
    #    ESTE sitio: derivarlas del sitio evita una lista por cliente, que
    #    envejeceria sola en cuanto alguien cambie el sufijo. Por debajo de 5
    #    paginas la frecuencia no mide nada y no se aplica ningun filtro.
    # 🔴 SIN ESTO EL CHECK ACUSA A UNA PAGINA BIEN ESCRITA. Medido el 1-sep
    #    sobre un sitio real: title "...what ships and what is only claimed" /
    #    h1 "What is actually shipping" salia DESALINEADO, porque "ships" y
    #    "shipping" son dos cadenas distintas. Dos palabras cuentan como la
    #    misma si son iguales o si miden >=5 y comparten los 4 primeros bytes.
    #    Es un stemmer tosco a proposito y su direccion de error es la barata:
    #    solo puede AÑADIR coincidencias, o sea convertir un rojo en un verde,
    #    nunca al reves. Compara bytes, asi que un prefijo puede partir una
    #    secuencia UTF-8 por la mitad: da igual, los dos lados se cortan igual
    #    y no se escribe en ningun sitio.
    my $comparte = sub {
        my ($a, $b) = @_;
        for my $w (keys %$a) {
            return 1 if $b->{$w};
            next if length($w) < 5;
            my $pre = substr($w, 0, 4);
            for my $x (keys %$b) {
                return 1 if length($x) >= 5 && substr($x, 0, 4) eq $pre;
            }
        }
        return 0;
    };

    my %cromo;
    if (@meta3 >= 5) {
        my %fr;
        for my $p (@meta3) { $fr{$_}++ for keys %{ $sig->($p->[1]) } }
        my $umbral = 0.6 * scalar(@meta3);
        for (keys %fr) { $cromo{$_} = 1 if $fr{$_} >= $umbral }
    }

    my (@desalin, @desc_ajena);
    my $sin_sustancia = 0;
    for my $p (@meta3) {
        my ($u, $t, $h1, $d) = @$p;
        next if $t eq '' || $h1 eq '';        # SEO-01 y SEO-09 ya los cazan
        my $st = $sig->($t);
        my $sh = $sig->($h1);
        delete $st->{$_} for keys %cromo;
        delete $sh->{$_} for keys %cromo;
        # Si al quitar el cromo no queda nada, la pagina tiene otro problema
        # (un title que es solo la marca) y llamarlo "desalineado" seria un
        # rojo por el motivo equivocado. Se cuenta aparte y se dice.
        if (!keys %$st || !keys %$sh) { $sin_sustancia++; next }

        push @desalin, sprintf('%s · title "%s" / h1 "%s"',
                               $u, $rec->($t, 45), $rec->($h1, 45))
            unless $comparte->($st, $sh);

        next if $d eq '';                     # SEO-03 ya lo caza
        my $sd = $sig->($d);
        delete $sd->{$_} for keys %cromo;
        next unless keys %$sd;
        push @desc_ajena, sprintf('%s · description "%s"', $u, $rec->($d, 60))
            unless $comparte->($sd, $st) || $comparte->($sd, $sh);
    }

    my $juzgadas = scalar(@meta3) - $sin_sustancia;
    my $nota_cromo = %cromo ? ' · cromo medido: '.scalar(keys %cromo).' palabra(s) en >=60% de los titles'
                            : ' · sin filtro de cromo (menos de 5 paginas)';

    # 🟡 AVISO a proposito en su primera version, y esto NO es tibieza: es la
    #    norma de la casa. Un gate nuevo se cablea para que SE VEA, se mira
    #    unas cuantas corridas sobre sitios reales, y ENTONCES se sube el
    #    liston. Uno que bloquea con su primer falso positivo enseña a la gente
    #    a saltarse la puerta, y eso cuesta mas que el defecto que caza.
    #    Sube a FALLO cuando haya pasado un ciclo sin falsos positivos.
    @desalin ? aviso(lente=>'SEO', id=>'SEO-05', titulo=>'title y h1 no comparten ni una palabra',
                     donde=>join(' · ', @desalin[0..($#desalin>2?2:$#desalin)]),
                     ev=>[@desalin],
                     dato=>scalar(@desalin)." de $juzgadas paginas juzgadas".$nota_cromo,
                     umbral=>'>=1 palabra significativa en comun, quitando marca y palabras vacias',
                     proc=>'03-content-and-seo §2 · 09-page-types §1-bis',
                     hacer=>'el title es la promesa en el buscador y el h1 la promesa al llegar: si no coinciden, el visitante que hizo clic aterriza en otra pagina de la que creia')
             : pasa(lente=>'SEO', id=>'SEO-05', titulo=>'title y h1 alineados',
                    dato=>"$juzgadas paginas juzgadas".($sin_sustancia ? ", $sin_sustancia sin sustancia tras quitar el cromo" : '').$nota_cromo);

    # Lleva rama PASA a proposito, y se aparta de la costumbre de este fichero
    # —SEO-03b y otros avisos no la tienen—: un check que solo habla cuando
    # acusa es indistinguible de un check apagado, y esa es la enfermedad que
    # persigue medio repositorio. Si SEO-05b no imprime linea, no ha corrido.
    @desc_ajena ? aviso(lente=>'SEO', id=>'SEO-05b', titulo=>'description que no comparte nada con title ni h1',
                        donde=>join(' · ', @desc_ajena[0..($#desc_ajena>2?2:$#desc_ajena)]),
                        ev=>[@desc_ajena],
                        dato=>scalar(@desc_ajena)." de $juzgadas",
                        umbral=>'>=1 palabra significativa compartida con el title o con el h1',
                        proc=>'03-content-and-seo §2',
                        hacer=>'la description amplia la promesa del title; si habla de otra cosa, el buscador la descarta y escribe la suya')
                : pasa(lente=>'SEO', id=>'SEO-05b', titulo=>'description alineada con title o h1',
                       dato=>"$juzgadas paginas juzgadas");

    @sin_title ? fallo(lente=>'SEO', id=>'SEO-01', titulo=>'pagina sin <title>',
                       donde=>join(' · ', @sin_title[0..($#sin_title>2?2:$#sin_title)]),
                       ev=>[@sin_title],
                       dato=>scalar(@sin_title).' de '.scalar(@titles).' paginas sin title'
                             .(@title_largo ? ' · y '.scalar(@title_largo).' fuera de 15-65' : ''),
                       umbral=>'toda pagina lleva <title>', proc=>'03-contenido-y-seo §2',
                       hacer=>'sin title el buscador escribe uno con lo que encuentre: ponerle el suyo, que diga lo que promete la pagina')
  : @title_largo ? aviso(lente=>'SEO', id=>'SEO-01', titulo=>'longitud del title fuera de 15-65',
                         donde=>join(' · ', @title_largo[0..($#title_largo>2?2:$#title_largo)]),
                         ev=>[@title_largo],
                         umbral=>'15-65 caracteres', proc=>'03-contenido-y-seo §2',
                         hacer=>'recortar hasta que quepa entero en el resultado de busqueda')
                : pasa(lente=>'SEO', id=>'SEO-01', titulo=>'title presente y en rango');

    @sin_desc ? fallo(lente=>'SEO', id=>'SEO-03', titulo=>'sin meta description',
                      donde=>join(' · ', @sin_desc[0..($#sin_desc>2?2:$#sin_desc)]),
                      ev=>[@sin_desc],
                      dato=>scalar(@sin_desc).' de '.scalar(@PAGES),
                      umbral=>'100% de las indexables', proc=>'03-contenido-y-seo §2',
                      hacer=>'una frase que diga lo que hay dentro y por que abrirla; no un resumen del title')
              : pasa(lente=>'SEO', id=>'SEO-03', titulo=>'meta description en todas');
    @desc_corta and aviso(lente=>'SEO', id=>'SEO-03b', titulo=>'meta description fuera de 50-165',
                          donde=>join(' · ', @desc_corta[0..($#desc_corta>2?2:$#desc_corta)]),
                          ev=>[@desc_corta],
                          umbral=>'50-165 caracteres', proc=>'03-contenido-y-seo §2',
                          hacer=>'si sobra, Google la corta; si falta, la reescribe el');

    @sin_can ? fallo(lente=>'SEO', id=>'SEO-04', titulo=>'canonical ausente o no apunta a si misma',
                     donde=>join(' · ', @sin_can[0..($#sin_can>2?2:$#sin_can)]),
                     ev=>[@sin_can],
                     umbral=>'canonical == URL final', proc=>'qa-final.sh §2',
                     hacer=>'canonical absoluta a la URL final servida (ojo con la barra final y con el 301)')
             : pasa(lente=>'SEO', id=>'SEO-04', titulo=>'canonical apunta a si misma');

    # G4 · el check existe y mide la dimension equivocada: `grep -q og:image`
    # mide PRESENCIA, no utilidad. Sale [ok] en sitios al 0% de og:image:alt.
    @sin_ogalt ? fallo(lente=>'SEO', id=>'SEO-06', titulo=>'og:image:alt ausente',
                       donde=>join(' · ', @sin_ogalt[0..($#sin_ogalt>2?2:$#sin_ogalt)]),
                       ev=>[@sin_ogalt],
                       dato=>scalar(@sin_ogalt).' de '.scalar(@PAGES),
                       umbral=>'100% · 🔴 OBLIGATORIO desde el 5-ago-2026',
                       proc=>'web-page-standard SKILL.md:80 · G4 (4 de 5 webs al 0%, incluida donde vive el estandar)',
                       hacer=>'<meta property="og:image:alt" content="lo que se VE en la imagen"> en cada pagina')
               : pasa(lente=>'SEO', id=>'SEO-06', titulo=>'og:image:alt en todas');

    @sin_twimg ? aviso(lente=>'SEO', id=>'SEO-07', titulo=>'sin twitter:image ni twitter:card',
                       donde=>join(' · ', @sin_twimg[0..($#sin_twimg>2?2:$#sin_twimg)]),
                       ev=>[@sin_twimg],
                       umbral=>'twitter:card + twitter:image', proc=>'G4 (0% en 3 de 5 webs)',
                       hacer=>'anadir twitter:card=summary_large_image y twitter:image (puede reusar la og:image)')
               : pasa(lente=>'SEO', id=>'SEO-07', titulo=>'tarjeta de Twitter/X presente');

    my $n_ogimg = scalar keys %ogimg;
    if (@PAGES >= 5 && $n_ogimg <= 1) {
        fallo(lente=>'SEO', id=>'SEO-08', titulo=>'una sola og:image para todo el sitio',
              dato=>"$n_ogimg imagen distinta para ".scalar(@PAGES).' paginas',
              umbral=>'og:image propia por pagina (o por tipo, declarado)',
              proc=>'G4 · site-a 1, site-b 1, site-c 1 · climentmedia 28 y site-d 25',
              hacer=>'la misma imagen en todas es la misma tarjeta al compartir cualquiera: se pierde el clic en el unico canal donde el titular no manda');
    } elsif (@PAGES >= 5) {
        pasa(lente=>'SEO', id=>'SEO-08', titulo=>'og:image variada', dato=>"$n_ogimg distintas");
    }

    @sin_h1 ? fallo(lente=>'SEO', id=>'SEO-09', titulo=>'pagina sin h1',
                    donde=>join(' · ', @sin_h1[0..($#sin_h1>2?2:$#sin_h1)]),
                    ev=>[@sin_h1],
                    umbral=>'exactamente 1 h1', proc=>'09-tipos-de-pagina §1',
                    hacer=>'el h1 es la promesa de la pagina: sin el, ni el buscador ni el lector saben de que va')
            : pasa(lente=>'SEO', id=>'SEO-09', titulo=>'h1 presente');
    @multi_h1 and fallo(lente=>'SEO', id=>'SEO-09b', titulo=>'mas de un h1',
                        donde=>join(' · ', @multi_h1), umbral=>'exactamente 1',
                        proc=>'09-tipos-de-pagina §1', hacer=>'degradar los sobrantes a h2');

    @img_sin_alt ? fallo(lente=>'SEO', id=>'SEO-10', titulo=>'<img> SIN atributo alt',
                         donde=>join(' · ', @img_sin_alt[0..($#img_sin_alt>2?2:$#img_sin_alt)]),
                         ev=>[@img_sin_alt],
                         umbral=>'0 imagenes sin el ATRIBUTO. alt="" es correcto: marca decorativa',
                         proc=>'X3 · el check de 03 §2 esta mal escrito y cuenta alt="" como ausencia',
                         hacer=>'alt descriptivo si aporta; alt="" si es decoracion. Lo que no vale es no ponerlo')
                 : pasa(lente=>'SEO', id=>'SEO-10', titulo=>'todas las <img> llevan alt (alt="" cuenta como correcto)');

    @sin_jsonld ? fallo(lente=>'SEO', id=>'SEO-11', titulo=>'sin JSON-LD',
                        donde=>join(' · ', @sin_jsonld[0..($#sin_jsonld>2?2:$#sin_jsonld)]),
                        ev=>[@sin_jsonld],
                        umbral=>'JSON-LD coherente con el tipo en cada indexable',
                        proc=>'web-page-standard §1 · mejor modelo: site-d 100% en 41 paginas',
                        hacer=>'schema por tipo, no uno generico: site-c, mismo modelo de negocio que site-d, tiene 0 Organization, 0 LocalBusiness y 0 breadcrumb')
                : pasa(lente=>'SEO', id=>'SEO-11', titulo=>'JSON-LD presente (solo que lo haya: si se LEE lo juzga PT-01 de page-type-gate.pl, en la puerta)');
    # 🔴 26-dic-2026 · ESTE VERDE NO DICE QUE EL BLOQUE SE LEA. Un salto de linea crudo dentro de un texto del JSON-LD (una
    #    respuesta de FAQ en dos parrafos que el generador no escapaba) rompio la ficha entera de una clinica durante tres
    #    commits con SEO-11 en PASA. No se duplica aqui: PT-01 de page-type-gate.pl ya lo da FALLO, con el bloque y el
    #    motivo, y bloquea en la puerta (2-septies) desde el 19-nov; no salto porque esa pieza aun no habia ido a la puerta.
    #    Antes de la puerta: perl gates/page-type-gate.pl <fichero.html>. El texto lo dice para que nadie lea este verde como el otro.

    @sin_bread and aviso(lente=>'SEO', id=>'SEO-13', titulo=>'sin BreadcrumbList',
                         donde=>join(' · ', @sin_bread[0..($#sin_bread>2?2:$#sin_bread)]),
                         ev=>[@sin_bread],
                         umbral=>'todas menos la home', proc=>'site-d 88% · G5',
                         hacer=>'BreadcrumbList en el JSON-LD y la miga visible: es como el buscador entiende la jerarquia');

    # G10
    @solo_js ? fallo(lente=>'SEO', id=>'SEO-14', titulo=>'la pagina SERVIDA no tiene contenido (solo existe si se ejecuta JS)',
                     donde=>join(' · ', @solo_js[0..($#solo_js>2?2:$#solo_js)]),
                     ev=>[@solo_js],
                     umbral=>'la region de contenido del HTML SERVIDO trae contenido (>=40 car.) O, si trae un esqueleto, trae al menos su h1 · NO es un umbral de longitud: una pagina CORTA con su h1 y sin senal de montaje PASA (site-a /merci: 171 car., 1 h1) · el h1 ausente es SEO-09, no este',
                     proc=>'G10 · 09 §2 marca «solo con JS» PROHIBIDO en la ficha de producto',
                     hacer=>'title, canonical, h1, og y JSON-LD tienen que estar en el HTML servido: los scrapers de WhatsApp y LinkedIn no ejecutan JS')
             : pasa(lente=>'SEO', id=>'SEO-14', titulo=>'el HTML servido ya trae la pagina');

    # SEO-18 / SEO-19 / SEO-20 · D-065 puntos 4 y 7 (ver encima de esta lente)
    @cifra_cerrada ? aviso(lente=>'SEO', id=>'SEO-18', titulo=>'cifra que solo esta dentro de un bloque cerrado',
                           donde=>join(' · ', @cifra_cerrada[0..($#cifra_cerrada>2?2:$#cifra_cerrada)]),
                           ev=>[@cifra_cerrada],
                           dato=>scalar(@cifra_cerrada)." pagina(s) · $n_cerrados <details> cerrado(s) en total",
                           umbral=>'la cifra que decide (precio, plazo, porcentaje, zona) sale tambien en el texto que se ve',
                           proc=>'D-065 punto 4 · benchmark GEO: los costes de la carrera, todos dentro de un acordeon cerrado',
                           hacer=>'una frase visible con la cifra, o una tabla; la pregunta frecuente se queda como esta. Una pregunta cerrada es normal: lo que no vale es que el dato solo viva ahi')
                   : pasa(lente=>'SEO', id=>'SEO-18', titulo=>'ninguna cifra vive solo dentro de un bloque cerrado',
                          dato=>"$n_cerrados <details> cerrado(s) mirados · lo que pinta el JS no se ve");
    @tabla_sin_th ? aviso(lente=>'SEO', id=>'SEO-19', titulo=>'tabla sin celda de cabecera (<th>)',
                          donde=>join(' · ', @tabla_sin_th[0..($#tabla_sin_th>2?2:$#tabla_sin_th)]),
                          ev=>[@tabla_sin_th], dato=>"$n_tablas tabla(s) mirada(s)",
                          umbral=>'cada tabla de datos con su fila (o columna) de cabecera en <th>; role="presentation" no cuenta',
                          proc=>'D-065 punto 4 · la 52 de la plantilla GEO (tablas con <thead>), escrita sin instrumento',
                          hacer=>'la primera fila en <thead> con <th scope="col">: es como un motor (y un lector de pantalla) sabe que dice cada columna')
                  : pasa(lente=>'SEO', id=>'SEO-19', titulo=>'toda tabla lleva su cabecera en <th>', dato=>"$n_tablas tabla(s)");
    {
        # Cuenta como forma del nombre: todo og:site_name, todo name de organizacion y el final del title que
        # se repite en dos paginas o mas Y comparte una palabra con uno de los otros dos (sin ellos, el que se
        # repite). Un final de title que es el lugar o la categoria no es el nombre.
        my %pal; for my $k (keys %nom_og, keys %nom_org) { $pal{$_} = 1 for grep { length($_) >= 3 } split /[^\p{L}\d]+/, $k }
        my %forma;
        for my $k (keys %nom_og)  { $forma{$k}{og}  = $nom_og{$k}{n};  $forma{$k}{ver} //= $nom_og{$k}{ver} }
        for my $k (keys %nom_org) { $forma{$k}{org} = $nom_org{$k}{n}; $forma{$k}{ver} //= $nom_org{$k}{ver} }
        for my $k (keys %nom_suf) {
            next unless $nom_suf{$k}{n} >= 2 || exists $forma{$k};
            next if %pal && !grep { $pal{$_} } split /[^\p{L}\d]+/, $k;
            $forma{$k}{title} = $nom_suf{$k}{n}; $forma{$k}{ver} //= $nom_suf{$k}{ver};
        }
        my @f = sort { ($forma{$b}{og}//0)+($forma{$b}{org}//0)+($forma{$b}{title}//0) <=> ($forma{$a}{og}//0)+($forma{$a}{org}//0)+($forma{$a}{title}//0) || $a cmp $b } keys %forma;
        my $dice = join(' · ', map { my $x = $forma{$_}; "«$x->{ver}» (".join(', ', map { "$_ en $x->{$_}" } grep { $x->{$_} } qw(og org title)).')' } @f);
        $dice =~ s/\bog en/og:site_name en/g; $dice =~ s/\borg en/schema en/g;
        if (@f > 1) {
            aviso(lente=>'SEO', id=>'SEO-20', titulo=>'la marca se nombra de mas de una forma',
                  dato=>scalar(@f)." formas: $dice",
                  umbral=>'og:site_name, el name de la organizacion del schema y el final del title dicen lo mismo',
                  proc=>'D-065 punto 7 · benchmark GEO: la IA nombraba a la universidad de dos formas y partia su propia senal',
                  hacer=>'una sola forma en los tres sitios. Si la larga es la de la ficha de Google a proposito, que sea esa en los tres; la corta, en el texto');
        } else {
            pasa(lente=>'SEO', id=>'SEO-20', titulo=>'la marca se nombra de una sola forma',
                 dato=>(@f ? $dice : 'sin og:site_name, organizacion ni final de title repetido: nada que comparar'));
        }
    }

    # SEO-22 · D-065 punto 8 (ver _autor_y_fecha, encima de esta lente)
    if (!$n_articulos) {
        pasa(lente=>'SEO', id=>'SEO-22', titulo=>'autor y fecha: ninguna pagina leida es un articulo',
             dato=>'sin Article, BlogPosting ni TechArticle en el marcado de las paginas leidas');
    } elsif (@art_mal) {
        my %cuenta;
        for my $f (@art_mal) { my ($x, @m) = @$f; my %una; for (@m) { (my $k = $_) =~ s/\s*[«:].*$//; $cuenta{$k}++ unless $una{$k}++ } }
        aviso(lente=>'SEO', id=>'SEO-22', titulo=>'articulo sin autor que se vea y enlace, o sin fecha que se vea y cuadre',
              dato=>scalar(@art_mal)." de $n_articulos articulo(s): ".join(' · ', map { "$cuenta{$_} $_" } sort { $cuenta{$b} <=> $cuenta{$a} || $a cmp $b } keys %cuenta),
              donde=>join(' · ', map { "$_->[0] (".join('; ', @{$_}[1..$#$_]).')' } @art_mal[0..($#art_mal>2?2:$#art_mal)]),
              ev=>[map { $_->[0] } @art_mal],
              umbral=>'en cada articulo: el autor del marcado con nombre, que se ve y enlaza a su pagina; y la fecha del marcado escrita en la pagina (tambien la de modificacion, si cae en otro mes), sin modificar antes de publicar',
              proc=>'D-065 punto 8 · benchmark GEO: autor con su pagina y fecha visible en noticias y articulos',
              hacer=>'el nombre del autor visible y enlazado a su pagina (la de autor o la de quien somos), el mismo en el marcado; la fecha del marcado escrita en la pagina, y si dateModified cae en otro mes, tambien esa («actualizado el …»); si no hubo un cambio de verdad, dateModified vuelve a la de publicacion. Un autor «Admin» es el usuario del gestor: se cambia por la persona. dateModified nunca antes que datePublished');
    } else {
        pasa(lente=>'SEO', id=>'SEO-22', titulo=>'cada articulo ensena su autor, que enlaza, y su fecha',
             dato=>"$n_articulos articulo(s) · no se pide la pagina del autor: que diga quien es se mira a mano");
    }

    # robots / sitemap
    my $rb = fetch("$ROOT/robots.txt");
    if ($rb->{code} != 200) {
        fallo(lente=>'SEO', id=>'SEO-15', titulo=>'robots.txt no responde 200', dato=>"HTTP $rb->{code}",
              umbral=>'200', proc=>'qa-final.sh §1', hacer=>'publicar robots.txt con el sitemap declarado');
    # 🔴 26-sep-2026 · ESTA RAMA ERA INALCANZABLE. `!~ /Allow:/i` casa tambien DENTRO de
    #    «Disallow:» -sin distinguir mayusculas, «allow:» es parte de la palabra-, asi que
    #    cuando la primera condicion era cierta la segunda era siempre falsa: un robots.txt
    #    de staging con `Disallow: /` salia «robots.txt correcto». Medido con la expresion
    #    exacta sobre ese fichero. `Allow:` va ahora anclado al principio de linea.
    } elsif ($rb->{body} =~ /^\s*Disallow:\s*\/\s*$/mi && $rb->{body} !~ /^\s*Allow:/mi) {
        fallo(lente=>'SEO', id=>'SEO-15', titulo=>'robots.txt bloquea el sitio entero',
              umbral=>'sin Disallow: /', proc=>'qa-final.sh §1', hacer=>'quitar el Disallow: / (tipico resto de staging)');
    } else {
        pasa(lente=>'SEO', id=>'SEO-15', titulo=>'robots.txt correcto');
    }
    my $sm = fetch("$ROOT/sitemap.xml");
    my @locs = $sm->{body} =~ m{<loc>\s*([^<\s]+)\s*</loc>}gi;
    if ($sm->{code} != 200 || !@locs) {
        fallo(lente=>'SEO', id=>'SEO-16', titulo=>'sitemap.xml ausente o vacio', dato=>"HTTP $sm->{code}, ".scalar(@locs).' URLs',
              umbral=>'200 y >=1 <loc>', proc=>'qa-final.sh §1', hacer=>'generarlo desde la spec, no a mano');
    } else {
        my %in = map { my $x=$_; $x =~ s{/$}{}; (lc $x => 1) } @locs;
        # ⚠️ Contra lo que se PIDIO, no contra la lista expandida: la expansion
        #    SALE del sitemap, asi que compararla consigo misma daria PASA
        #    siempre y este check dejaria de medir nada.
        my @fuera = grep { my $x=$_; $x =~ s{/$}{}; !$in{lc $x} } @URLS_PEDIDAS;
        @fuera ? aviso(lente=>'SEO', id=>'SEO-16', titulo=>'la pagina analizada NO esta en el sitemap',
                       donde=>join(' · ', @fuera), dato=>scalar(@locs).' URLs en el sitemap',
                       umbral=>'toda indexable en el sitemap', proc=>'qa-final.sh §1',
                       hacer=>'o entra en el sitemap, o lleva noindex a proposito. Las dos cosas se declaran; lo que no vale es el limbo')
                : pasa(lente=>'SEO', id=>'SEO-16', titulo=>'sitemap.xml con la pagina dentro', dato=>scalar(@locs).' URLs');
    }

    # PC14 · hreflang: 0 de 148 paginas. Una sola mencion en toda la skill, y es
    # la exclusion razonada de climentmedia. En las otras cuatro no se planteo.
    my $any_hreflang = 0;
    for my $u (@PAGES) { my $r = fetch($u); $any_hreflang = 1 if $r->{body} && $r->{body} =~ /hreflang=/i }
    nv(lente=>'SEO', id=>'SEO-17', titulo=>'hreflang / cobertura de idiomas',
       dato=>($any_hreflang ? 'hay etiquetas hreflang, sin comprobar reciprocidad' : 'ninguna etiqueta hreflang'),
       umbral=>'decidir y DECLARAR: o el sitio es monolingue a proposito, o hay hreflang reciproco',
       proc=>'PC14 · 0 de 148 paginas nuestras lo ejercitan · site-a.example sirve Belgica solo en frances',
       hacer=>'escribir la decision en el CLAUDE.md del proyecto. Un sitio belga solo en frances es una decision, pero hoy no consta que se tomara');

    # SEO-21 · D-065 punto 5. SEO-17 sigue siendo la DECISION de idiomas (se firma a mano); esto mide lo que se
    #    publico: cada alternativa del hreflang (no x-default, no ella misma) responde 200, enlaza de vuelta y
    #    tiene el 40 % de las palabras de su par o mas. En el benchmark, 17 paginas en ingles eran cascaras.
    my (@hl_mal, @hl_vacia, @hl_vuelta); my ($hl_n, $hl_tope) = (0, 0);
    my $nrm = sub { my $x = lc(shift // ''); $x =~ s/#.*//; $x =~ s{/$}{}; return $x };
    for my $u (@leidas_seo) {
        my $r = fetch($u); my $h = sin_com($r->{body} // '');
        next unless $h =~ /hreflang=/i;
        my %yo = map { $nrm->($_) => 1 } grep { defined } ($u, $r->{url});
        my ($mreg) = $h =~ m{<main\b[^>]*>(.*?)</main>}si; my $w = _palabras($mreg // $h);
        for my $l ($h =~ /(<link\b[^>]*>)/gi) {
            my $hl = attr($l, 'hreflang') // next; my $rel = attr($l, 'rel') // '';
            next unless $rel =~ /\balternate\b/i && $hl !~ /^x-default$/i;
            my $alt = abs_url(attr($l, 'href'), $r->{url} // $u) // next;
            next if $yo{$nrm->($alt)};
            if ($hl_n >= 60) { $hl_tope++; next }
            $hl_n++;
            my $ra = fetch($alt);
            if (($ra->{code} // 0) != 200) { push @hl_mal, "$u -> $alt ($hl, HTTP ".($ra->{code} // 0).')'; next }
            my $ha = sin_com($ra->{body} // '');
            my $vuelve = 0;
            for my $la ($ha =~ /(<link\b[^>]*>)/gi) {
                next unless defined attr($la, 'hreflang');
                my $b = abs_url(attr($la, 'href'), $ra->{url} // $alt);
                $vuelve = 1, last if defined $b && $yo{$nrm->($b)};
            }
            push @hl_vuelta, "$u -> $alt ($hl)" unless $vuelve;
            my ($ma) = $ha =~ m{<main\b[^>]*>(.*?)</main>}si; my $wa = _palabras($ma // $ha);
            push @hl_vacia, "$u -> $alt ($hl: $wa palabras de $w, ".int(100 * $wa / $w).' %)' if $w && $wa < 0.4 * $w;
        }
    }
    my $tope = $hl_tope ? " · $hl_tope sin pedir (tope de 60)" : '';
    if (!$hl_n && !$hl_tope) {
        pasa(lente=>'SEO', id=>'SEO-21', titulo=>'hreflang: ninguna alternativa que medir',
             dato=>'sin hreflang hacia otra pagina · la decision de idiomas es SEO-17');
    } elsif (@hl_mal || @hl_vacia || @hl_vuelta) {
        my @todo = (@hl_vacia, @hl_mal, map { "$_ sin enlace de vuelta" } @hl_vuelta);
        aviso(lente=>'SEO', id=>'SEO-21', titulo=>'hreflang hacia una version que no responde, no vuelve o esta vacia',
              donde=>join(' · ', @todo[0..($#todo>2?2:$#todo)]), ev=>[@todo],
              dato=>"$hl_n alternativa(s) pedidas: ".scalar(@hl_vacia).' con menos del 40 % de las palabras, '.scalar(@hl_mal).' sin 200, '.scalar(@hl_vuelta)." sin vuelta$tope",
              umbral=>'cada alternativa responde 200, enlaza de vuelta con su hreflang y tiene el 40 % de las palabras de su par o mas',
              proc=>'D-065 punto 5 · benchmark GEO: 17 paginas en ingles eran cascaras que mandaban a la holandesa',
              hacer=>'una version de otro idioma o se escribe entera o sale del hreflang: una cascara manda la pregunta de ese idioma a una pagina vacia');
    } else {
        pasa(lente=>'SEO', id=>'SEO-21', titulo=>'hreflang: cada alternativa responde, vuelve y tiene texto',
             dato=>"$hl_n alternativa(s) pedidas$tope");
    }
}

# =============================================================================
#  5-bis · `unicode-range`  ·  QUE FUENTES BAJA EL NAVEGADOR DE VERDAD
# =============================================================================
#  🔴 POR QUE (arreglo 11-ago-2026, verificado a mano antes de tocar nada).
#     REN-04 sumaba los .woff2 DECLARADOS. site-a declara 4 (254 KB) y
#     Chrome baja 2 (112,9 KB): los otros dos son los cortes `latin-ext`, y el
#     navegador NO PIDE un fichero cuyo `unicode-range` no interseca con lo que
#     la pagina escribe. Medido aparte del gate sobre el arbol entero de site-a:
#     25 ficheros, 37 codepoints no-ASCII, **0 en latin-ext**. El sitio esta en
#     frances, y `œ` (U+0153) va dentro del corte `latin`, no del `latin-ext`.
#     Sumar los 4 no es un umbral estricto: es medir mal.
#
#  ⚠️ ESTO NO ES UN DESCUENTO GENERAL. Solo se descuenta un fichero cuando se
#     cumplen las TRES: tiene `unicode-range`, NO va en un `<link rel=preload>`
#     —eso el navegador lo baja si o si— y NINGUNO de sus rangos toca un
#     caracter de la muestra. Una fuente SIN `unicode-range` sigue sumando
#     entera, y una con un rango que el sitio SI usa tambien.
#
#  ⚠️ FALLA HACIA EL LADO CARO. Si un token del rango no se entiende, si no se
#     ha podido leer el texto, o si aparece una entidad HTML con nombre que no
#     esta en la tabla, NO se descuenta nada: el juego de caracteres se declara
#     incierto y se cuentan los ficheros como antes. Descontar de menos infla el
#     presupuesto; descontar de mas absuelve a un sitio pesado.
#
#  ⚠️ Esto solo toca REN-04. REN-01 (peso de pagina) sigue sumando lo DECLARADO,
#     que es la direccion conservadora para un presupuesto de bytes; por eso el
#     informe puede decir «font 254 KB» en REN-01 y «2 ficheros · 113 KB» en
#     REN-04, y por eso REN-04 escribe su metodo dentro del DATO.

# Entidades con nombre que se saben traducir. Lo que NO este aqui vuelve
# `incierto` y desactiva el descuento: es preferible a adivinar un codepoint.
my %ENT_CP = (
    nbsp=>0xA0, amp=>38, lt=>60, gt=>62, quot=>34, apos=>39, iexcl=>0xA1, cent=>0xA2,
    pound=>0xA3, curren=>0xA4, yen=>0xA5, sect=>0xA7, uml=>0xA8, copy=>0xA9, ordf=>0xAA,
    laquo=>0xAB, not=>0xAC, shy=>0xAD, reg=>0xAE, macr=>0xAF, deg=>0xB0, plusmn=>0xB1,
    sup2=>0xB2, sup3=>0xB3, acute=>0xB4, micro=>0xB5, para=>0xB6, middot=>0xB7,
    cedil=>0xB8, sup1=>0xB9, ordm=>0xBA, raquo=>0xBB, frac14=>0xBC, frac12=>0xBD,
    frac34=>0xBE, iquest=>0xBF, Agrave=>0xC0, Aacute=>0xC1, Acirc=>0xC2, Atilde=>0xC3,
    Auml=>0xC4, Aring=>0xC5, AElig=>0xC6, Ccedil=>0xC7, Egrave=>0xC8, Eacute=>0xC9,
    Ecirc=>0xCA, Euml=>0xCB, Igrave=>0xCC, Iacute=>0xCD, Icirc=>0xCE, Iuml=>0xCF,
    ETH=>0xD0, Ntilde=>0xD1, Ograve=>0xD2, Oacute=>0xD3, Ocirc=>0xD4, Otilde=>0xD5,
    Ouml=>0xD6, times=>0xD7, Oslash=>0xD8, Ugrave=>0xD9, Uacute=>0xDA, Ucirc=>0xDB,
    Uuml=>0xDC, Yacute=>0xDD, THORN=>0xDE, szlig=>0xDF, agrave=>0xE0, aacute=>0xE1,
    acirc=>0xE2, atilde=>0xE3, auml=>0xE4, aring=>0xE5, aelig=>0xE6, ccedil=>0xE7,
    egrave=>0xE8, eacute=>0xE9, ecirc=>0xEA, euml=>0xEB, igrave=>0xEC, iacute=>0xED,
    icirc=>0xEE, iuml=>0xEF, eth=>0xF0, ntilde=>0xF1, ograve=>0xF2, oacute=>0xF3,
    ocirc=>0xF4, otilde=>0xF5, ouml=>0xF6, divide=>0xF7, oslash=>0xF8, ugrave=>0xF9,
    uacute=>0xFA, ucirc=>0xFB, uuml=>0xFC, yacute=>0xFD, thorn=>0xFE, yuml=>0xFF,
    OElig=>0x152, oelig=>0x153, Scaron=>0x160, scaron=>0x161, Yuml=>0x178, fnof=>0x192,
    circ=>0x2C6, tilde=>0x2DC, ensp=>0x2002, emsp=>0x2003, thinsp=>0x2009,
    ndash=>0x2013, mdash=>0x2014, lsquo=>0x2018, rsquo=>0x2019, sbquo=>0x201A,
    ldquo=>0x201C, rdquo=>0x201D, bdquo=>0x201E, dagger=>0x2020, Dagger=>0x2021,
    bull=>0x2022, hellip=>0x2026, permil=>0x2030, lsaquo=>0x2039, rsaquo=>0x203A,
    euro=>0x20AC, trade=>0x2122, larr=>0x2190, uarr=>0x2191, rarr=>0x2192,
    darr=>0x2193, harr=>0x2194, minus=>0x2212, nbsp4=>0xA0,
);

# cps_del_texto(\@cuerpos) -> (\%codepoints, $incierto)
sub cps_del_texto {
    my ($cuerpos) = @_;
    my (%cps, $incierto);
    for my $raw (@$cuerpos) {
        next unless defined $raw && length $raw;
        # 🔴 EL ORDEN IMPORTA, Y ME MORDIO AL ESCRIBIRLO: primero DECODIFICAR
        #    los bytes, y solo despues traducir las entidades. Al reves, meter
        #    un chr(0x2019) dentro de una cadena de BYTES la asciende a
        #    caracteres a mitad, `decode` revienta, y el resultado era que TODOS
        #    los sitios salian con el juego «INCIERTO» y no se descontaba nunca
        #    nada. El fallo no daba error: daba el numero de antes.
        my $t = eval { Encode::decode('UTF-8', $raw, Encode::FB_CROAK()) };
        # Un cuerpo que no es UTF-8 valido no se puede recorrer por caracteres:
        # se declara incierto en vez de contar bytes sueltos como codepoints.
        if (!defined $t) { $incierto ||= 'un cuerpo no decodifica como UTF-8'; next }
        $t =~ s/&#x([0-9a-f]+);/chr(hex($1))/gie;
        $t =~ s/&#(\d+);/chr($1)/ge;
        $t =~ s/&([a-zA-Z][a-zA-Z0-9]{1,31});/
                  exists $ENT_CP{$1} ? chr($ENT_CP{$1}) : do { $incierto ||= "entidad &$1; sin traducir"; '' }
               /ge;
        $cps{ord $_} = 1 for split //, $t;
    }
    return (\%cps, $incierto);
}

# ur_toca($cadena_unicode_range, \%cps) -> 1 si el navegador PEDIRIA el fichero
sub ur_toca {
    my ($ur, $cps) = @_;
    my $tokens = 0;
    for my $tok (split /\s*,\s*/, ($ur // '')) {
        $tok =~ s/^\s+|\s+$//g;
        next if $tok eq '';
        return 1 unless $tok =~ s/^[uU]\+//;          # token que no entiendo -> cuenta
        my ($lo, $hi);
        if    ($tok =~ /^([0-9a-fA-F]+)-([0-9a-fA-F]+)$/) { ($lo,$hi) = (hex($1), hex($2)) }
        elsif ($tok =~ /^([0-9a-fA-F]*)(\?+)$/)           { my ($b,$q) = ($1,$2);
                                                            $lo = hex($b.('0' x length $q));
                                                            $hi = hex($b.('F' x length $q)) }
        elsif ($tok =~ /^([0-9a-fA-F]+)$/)                { $lo = $hi = hex($1) }
        else                                              { return 1 }
        $tokens++;
        for my $cp (keys %$cps) { return 1 if $cp >= $lo && $cp <= $hi }
    }
    return $tokens ? 0 : 1;    # sin un solo token valido no se descuenta nada
}

# =============================================================================
#  5 · LENTE 2 · RENDIMIENTO
#     Procedencia: G3 · PC2 · PC12 · PC17 · 13-rendimiento.md (propuesto)
#     🔴 Los umbrales NO son estandar de industria: son el liston que nuestra
#        PROPIA mejor web ya alcanza (site-c: 0,037-0,041 B/px y 2 ficheros de
#        fuente / 45 KB). Eso es defendible y comprobable; un numero inventado no.
# =============================================================================
sub lente_rendimiento {
    unless ($NET_OK) {
        nv(lente=>'RENDIMIENTO', id=>'REN-00', titulo=>'la lente entera',
           umbral=>'requiere red', proc=>'qa-maestro', hacer=>'sin descarga no hay peso que medir');
        return;
    }
    # 🔴 ARREGLO 0.3 · esta lente tambien empezaba con `my $u = $URLS[0]`.
    #    Pero es la CARA: descarga cada recurso del primer render. Multiplicar
    #    por 25 lo que ya tarda 13 s no es un arreglo, es otro problema. Se
    #    MUESTREA —y se dice el tamano de la muestra, que es la mitad que
    #    faltaba: un informe que no declara su alcance se lee como si lo
    #    cubriera todo.
    # 🔴 ARREGLO P1b (10-ago-2026) · `--muestra 3` NO cogia una muestra: cogia
    #    LAS TRES PRIMERAS de la lista. En un sitio expandido por sitemap eso es
    #    «la home y sus dos vecinas de fichero», que suelen ser la misma plantilla
    #    —y en site-b, literalmente el mismo documento—. Una muestra sesgada al
    #    principio de la lista mide la home tres veces y llama a eso cobertura.
    #    Ahora se reparte por la lista entera, de forma DETERMINISTA (mismo
    #    resultado en cada corrida) y conservando SIEMPRE la primera, que es la
    #    URL que se ha tecleado y de la que hablan el tipo, el --dom y REN-06.
    my $u = $URLS[0];
    my $tope = int($opt{muestra} || 3); $tope = 1 if $tope < 1;
    my @muestra;
    if (@PAGES <= $tope) {
        @muestra = @PAGES;
    } else {
        my %ya;
        for my $i (0 .. $tope-1) {
            my $j = $tope == 1 ? 0 : int($i * ($#PAGES) / ($tope - 1) + 0.5);
            push @muestra, $PAGES[$j] unless $ya{$j}++;
        }
    }
    alcance('RENDIMIENTO', [@muestra], undef,
            'MUESTRA repartida por la lista (descarga cada recurso de cada pagina) · --muestra N para ampliar · REN-01 y REN-06 son por pagina');

# 🔴 EL CASO HONESTO DE «NO PUEDO ENUMERAR MI EVIDENCIA COMPLETA».
#    Esta lente descarga cada recurso de cada pagina, asi que mira una MUESTRA
#    (3 por defecto) y no el sitio entero. Sus hallazgos son ciertos, pero su
#    AUSENCIA no prueba nada del resto: aceptar «REN-02 · 4 imagenes pesadas»
#    medido sobre 3 paginas de 25 NO es aceptar que el sitio no tenga mas.
#    Por eso la huella de estos checks sale con EVP en vez de EV, y el recibo
#    lo dice con todas las letras. Una aceptacion que no puede garantizar su
#    alcance no puede presentarse como si lo hiciera.
#    Si se mide entero (--muestra >= paginas), esto queda vacio y vuelve a ser
#    una aceptacion normal — con OTRA huella, que es lo correcto: es otra
#    garantia, y hay que volver a decidirla con el dato bueno.
#    🔴 Y EL DENOMINADOR ES EL SITIO, NO LA LISTA (11-ago-2026). Esta linea
#    decia «3 de 25» en un sitio de 40: la muestra se sacaba de una lista que YA
#    venia recortada por --max-urls, asi que arrastraba el mismo error un piso
#    mas abajo —y con el agravante de sonar precisa—. Son dos recortes
#    encadenados (techo y muestra) y el que manda es el de fuera.
my $REN_DE = (defined $SITIO_URLS && $SITIO_URLS > scalar(@PAGES))
             ? $SITIO_URLS : scalar(@PAGES);
my $REN_PARCIAL = (@muestra < $REN_DE)
    ? sprintf('MUESTRA: se han mirado %d de %d paginas%s (--muestra %d). Lo que no salga aqui puede estar en las otras %d',
              scalar(@muestra), $REN_DE,
              ($REN_DE != scalar(@PAGES) ? ' del SITIO (la lista venia ya recortada por --max-urls)' : ''),
              $tope, $REN_DE - scalar(@muestra))
    : '';

    my $r = fetch($u);
    my $h = sin_com($r->{body});
    # 🔴 Sin una sola pagina descargada no hay peso que medir, y un inventario
    #    vacio saldria por PASA en REN-01, REN-04, REN-07 y REN-13 a la vez.
    if (!grep { fetch($_)->{code} == 200 } @muestra) {
        nv(lente=>'RENDIMIENTO', id=>'REN-00', titulo=>'la lente entera',
           dato=>'ninguna de las '.scalar(@muestra).' paginas de la muestra se ha podido descargar',
           umbral=>'al menos una pagina 200', proc=>'qa-maestro',
           hacer=>'sin descarga no hay peso que medir, y un inventario vacio NO es un presupuesto cumplido');
        return;
    }

    # --- inventario de recursos del HTML servido -----------------------------
    # %font_ur       url del .woff2 -> lista de `unicode-range` declarados
    # %font_preload  url que ademas va en <link rel=preload as=font>: esa la baja
    #                el navegador SI o SI, sin mirar que caracteres hay.
    my (%res, @imgs, %en_pag, %font_ur, %font_preload);
    my $anota = sub {                      # fusiona sin pisar lo ya sabido
        my ($url, $pag, %a) = @_;
        $res{$url} ||= {};
        for my $k (keys %a) {
            next unless defined $a{$k};
            if ($k =~ /^(blocking|tercero)$/) { $res{$url}{$k} ||= $a{$k} }
            else { $res{$url}{$k} //= $a{$k} }
        }
        $en_pag{$pag}{$url} = 1;
    };
    for my $pg (@muestra) {
        my $rp = fetch($pg);
        next unless $rp->{code} == 200;
        my $hp = sin_com($rp->{body});
        my $bp = base_ef($pg);           # base EFECTIVA: ver el comentario de base_ef
        $anota->($pg, $pg, tipo=>'html', wire=>$rp->{wire}, enc=>$rp->{enc}, cc=>$rp->{cc});
        for my $t ($hp =~ /(<link\b[^>]*>)/gi) {
            my $rel = lc(attr($t,'rel') // '');
            my $href = abs_url(attr($t,'href'), $bp) or next;
            if    ($rel =~ /stylesheet/)               { $anota->($href, $pg, tipo=>'css')  }
            elsif ($rel =~ /icon/)                     { $anota->($href, $pg, tipo=>'icon') }
            elsif ($rel =~ /preload/ && (attr($t,'as')//'') eq 'font') { $anota->($href, $pg, tipo=>'font'); $font_preload{$href} = 1 }
        }
        for my $t ($hp =~ /(<script\b[^>]*>)/gi) {
            my $src = attr($t,'src') or next;
            my $a = abs_url($src, $bp) or next;
            $anota->($a, $pg, tipo=>'js', blocking=>(($t =~ /\b(defer|async|type=["']module["'])/i) ? 0 : 1));
        }
        for my $t ($hp =~ /(<img\b[^>]*>)/gi) {
            my $src = attr($t,'src') // attr($t,'data-src');
            # 14-nov-2026 · con srcset de descriptores w, lo que se juzga es lo que se baja a 1298 (ver candidato_srcset).
            my $cand = candidato_srcset($t, 1298);
            $src = $cand if defined $cand;
            my $a = abs_url($src, $bp) or next;
            my ($w,$hh) = (attr($t,'width'), attr($t,'height'));
            push @imgs, { url=>$a, w=>$w, h=>$hh, pag=>$pg, lazy=>((attr($t,'loading')//'') eq 'lazy'),
                          (defined $cand ? (srcset=>1) : ()) };
            $anota->($a, $pg, tipo=>'img', w=>$w, h=>$hh) unless (attr($t,'loading')//'') eq 'lazy';
        }
    }
    # 🔴 Las etiquetas NO se declaran con <script src>: GTM y gtag se inyectan
    #    desde un script INLINE que CONSTRUYE la URL con concatenacion. Contando
    #    solo los src= salia «0 KB de terceros» en la web donde el 93% del peso
    #    son etiquetas (site-d: 711 KB de tags sobre 55 KB de web propia).
    #    Se reconstruye la URL exacta que descargaria el navegador.
    for my $pg (@muestra) {
        my $hp = sin_com(fetch($pg)->{body});
        for my $id ($hp =~ /\b(GTM-[A-Z0-9]+)\b/g) {
            $anota->("https://www.googletagmanager.com/gtm.js?id=$id", $pg, tipo=>'js', tercero=>1);
        }
        { my %vistos_id;
          for my $id ($hp =~ /\b(AW-\d+|G-[A-Z0-9]{8,})\b/g) {
            next if $vistos_id{$id}++;
            $anota->("https://www.googletagmanager.com/gtag/js?id=$id", $pg, tipo=>'js', tercero=>1);
          } }
        $anota->('https://connect.facebook.net/en_US/fbevents.js', $pg, tipo=>'js', tercero=>1) if $hp =~ /fbevents\.js/;
    }

    # fuentes declaradas en el CSS
    # 🔴 ARREGLO P1a (10-ago-2026) · AQUI VIVIA LA ULTIMA LOTERIA DEL ORDEN.
    #    Esta linea era `$anota->($a, $u, tipo=>'font')`: TODAS las @font-face de
    #    TODAS las hojas se cargaban a `$URLS[0]`, la primera de la lista, en vez
    #    de a las paginas que cargan esa hoja. Cuatro lineas mas arriba, el
    #    inventario de <link rel=preload as=font> ya lo hacia BIEN (`$pg`): el
    #    modelo estaba en el propio fichero.
    #    Consecuencia MEDIDA en site-a.example, la misma pagina:
    #        home la PRIMERA de la lista  -> 1053 KB (font 254 KB)
    #        home la SEGUNDA de la lista  ->  912 KB (font 113 KB)
    #    141 KB de fuentes se le atribuian a otra pagina. Y la direccion del
    #    error es la mala: INFRAVALORA el peso de todas las paginas menos una,
    #    asi que un sitio pesado podia colarse por debajo del tope segun en que
    #    orden se escribiera la lista.
    my %fam;
    # que paginas de la muestra cargan cada hoja
    my %pgs_de_css;
    for my $pg (keys %en_pag) {
        for my $ru (keys %{ $en_pag{$pg} }) {
            push @{ $pgs_de_css{$ru} }, $pg if ($res{$ru}{tipo} // '') eq 'css';
        }
    }
    for my $cu (grep { ($res{$_}{tipo}//'') eq 'css' } sort keys %res) {
        my $c = fetch($cu);
        next unless $c->{code} == 200;
        # Si la hoja no consta en ninguna pagina (no deberia pasar), se le
        # atribuye a la tecleada, pero NO en silencio: es mejor que perderla.
        my @dest = @{ $pgs_de_css{$cu} // [$u] };
        for my $blk ($c->{body} =~ /\@font-face\s*\{(.*?)\}/gs) {
            my ($f) = $blk =~ /font-family\s*:\s*['"]?([^;'"]+)/;
            $fam{$f}++ if $f;
            # `unicode-range` decide si el navegador LLEGA A PEDIR el fichero.
            # Se guarda por URL y se ACUMULA: la misma URL puede salir en dos
            # @font-face con rangos distintos, y entonces vale la union.
            my ($ur) = $blk =~ /unicode-range\s*:\s*([^;}]+)/i;
            for my $s ($blk =~ /url\(\s*['"]?([^'")]+)/g) {
                my $a = abs_url($s, $cu) or next;
                $anota->($a, $_, tipo=>'font') for @dest;
                push @{ $font_ur{$a} }, $ur if defined $ur && $ur =~ /\S/;
            }
        }
    }

    # --- descarga de todo lo del primer render -------------------------------
    my ($total, $terceros, $por_tipo) = (0, 0, {});
    my (@sin_comprimir, @sellado_nostore, @pesadas, @blocking, @rotos, @fuera_del_arbol, @terceros_vacios);
    for my $ru (sort keys %res) {
        my $x = fetch($ru, (($res{$ru}{tipo} // "") =~ /^(img|icon)$/ ? (accept => $ACCEPT_IMG) : ()));
        my $t = $res{$ru}{tipo} // '?';
        # 🔴 ARREGLO 0.6 · ANTES ESTO ERA `next unless code == 200`, y un recurso
        #    que no responde se quedaba a cero bytes y salia por PASA. Caso real:
        #    site-d.example declara <link rel="icon" href="/favicon.svg">,
        #    la URL devuelve 404, y el gate emitia
        #        [PASA] REN-07 favicon ligero · DATO 0 KB
        #    Medir peso no es medir estado: 0 KB puede ser «ligero» o puede ser
        #    «no existe», y son cosas opuestas.
        if ($x->{code} != 200) {
            # 🔴 24-ago-2026 · EN MODO CANDIDATO, UN 404 PUEDE SER DEL SERVIDOR DE
            #    PRUEBAS, NO DE LA PAGINA. El candidato sirve SOLO el arbol que se
            #    va a subir; si la pagina declara un recurso que vive en OTRO
            #    backend del mismo dominio, aqui no esta y devuelve 404 por
            #    construccion. No es una hipotesis: site-b.example son dos webs bajo
            #    un dominio —69 paginas estaticas nuestras y WordPress— y sus
            #    fichas referencian 330 imagenes de `/wp-content/uploads/`.
            #    Medido ese dia: el gate acuso 1 rota; las 330 responden 200 en
            #    PRODUCCION, y en el candidato fallan todas las que le toque mirar.
            #    Acusar ahi es bloquear un despliegue por un hueco del instrumento.
            #    -> El discriminador NO es «es externa»: es si el fichero ESTA EN
            #       EL ARBOL. Si esta y no responde, es un defecto nuestro de
            #       verdad y sigue saliendo FALLO. Si no esta, solo produccion
            #       puede contestar, y lo contesta despues.
            #    ⚠️ EL DISCRIMINADOR NO PUEDE SER «¿existe el fichero?». Con eso,
            #       una ruta MAL ESCRITA a algo nuestro (`/css/styls.css`) tampoco
            #       existe, y quedaria absuelta — justo el defecto que hay que
            #       cazar. La pregunta correcta es de QUIEN ES esa zona del
            #       dominio: si el arbol tiene ese primer segmento, la sirve el
            #       arbol y un 404 es nuestro; si no lo tiene (`/wp-content/`),
            #       la sirve otro backend y aqui no hay nada que preguntar.
            my $en_arbol = 1;
            if ($CAND_ON && $opt{repo} ne '') {
                my $ruta = $ru; $ruta =~ s{^[a-z]+://[^/]+}{}i; $ruta =~ s/[?#].*$//;
                if ($ruta =~ m{^/(.+)$}) {
                    my $resto = $1;
                    if ($resto =~ m{^([^/]+)/}) {
                        # tiene carpeta: la zona es nuestra solo si esa carpeta esta en el arbol
                        $en_arbol = (-d "$opt{repo}/$1") ? 1 : 0;
                    }
                    # sin carpeta (fichero en la raiz) la zona es nuestra por definicion
                }
            }
            if ($en_arbol) {
                push @rotos, "$ru ($t · HTTP $x->{code})";
                $res{$ru}{roto} = $x->{code};
            } else {
                push @fuera_del_arbol, "$ru ($t)";
            }
            next;
        }
        if ($x->{wire} == 0 && $t ne 'html') {
            # 5-nov-2026 · Un TERCERO que contesta 200 con 0 bytes no es un recurso
            #   nuestro roto. Una tienda Shopify daba FALLO por el preloads.js que
            #   inyecta la plataforma desde shop.app (200, 0 bytes al gate): ni el
            #   arbol lo declara ni se puede quitar. Se dice aparte, como aviso
            #   (REN-13c). Uno NUESTRO a 0 bytes sigue siendo FALLO: ese si se arregla.
            if (!is_internal($x->{url} || $ru)) {
                push @terceros_vacios, "$ru ($t · 200 pero 0 bytes)";
                next;
            }
            push @rotos, "$ru ($t · 200 pero 0 bytes)";
            $res{$ru}{roto} = '0B';
            next;
        }
        $res{$ru}{wire} = $x->{wire};
        $total += $x->{wire};
        $por_tipo->{$t} += $x->{wire};
        # 🔴 Se ANOTA quien es tercero, con la URL EFECTIVA (tras redirecciones),
        #    para que el cociente POR PAGINA de REN-05 use exactamente la misma
        #    decision que esta suma y no una re-derivada que pueda discrepar.
        if ($res{$ru}{tercero} || !is_internal($x->{url})) { $res{$ru}{ter} = 1; $terceros += $x->{wire} }
        # PC17 · texto sin comprimir
        push @sin_comprimir, $ru if $t =~ /^(html|css|js)$/ && ($x->{enc} eq '' || $x->{enc} =~ /identity/i);
        # PC12 · sellado ?v= + no-store: las dos tecnicas se cancelan
        push @sellado_nostore, $ru if $ru =~ /\?v=/ && $x->{cc} =~ /no-store/i;
        push @blocking, $ru if $res{$ru}{blocking};
    }

    # REN-13 · recurso declarado que no responde (arreglo 0.6, generalizado)
    @rotos ? fallo(lente=>'RENDIMIENTO', id=>'REN-13', titulo=>'recurso declarado en el HTML que NO responde 200',
                   donde=>join("\n                 ", @rotos[0..($#rotos>3?3:$#rotos)]),
                   ev=>[@rotos],
                   ev_parcial=>$REN_PARCIAL,
                   dato=>scalar(@rotos).' de '.scalar(keys %res).' recursos',
                   umbral=>'todo href/src del primer render devuelve 200 y >0 bytes',
                   proc=>'arreglo 0.6 del 10-ago-2026 · el gate media TAMANO y no ESTADO: el favicon 404 de site-d.example salia como «favicon ligero · 0 KB · PASA»',
                   hacer=>'publicar el fichero o quitar la etiqueta. Un 404 declarado es una peticion perdida en cada visita, y aqui tapaba dos checks de peso (REN-07 y REN-04)')
           : pasa(lente=>'RENDIMIENTO', id=>'REN-13', titulo=>'todos los recursos declarados responden', dato=>scalar(keys %res).' recursos');
    @terceros_vacios and aviso(lente=>'RENDIMIENTO', id=>'REN-13c', titulo=>'recurso de TERCEROS que contesta 200 con 0 bytes',
                   donde=>join("\n                 ", @terceros_vacios[0..($#terceros_vacios>3?3:$#terceros_vacios)]),
                   ev=>[@terceros_vacios],
                   dato=>scalar(@terceros_vacios).' recurso(s) de otro dominio',
                   umbral=>'un tercero vacio no es un recurso nuestro roto; puede depender de cookies o cabeceras que el gate no manda',
                   proc=>'5-nov-2026 · una tienda Shopify: el preloads.js de shop.app, que inyecta la plataforma, salia como FALLO de REN-13',
                   hacer=>'si lo declara el arbol, mirar en el navegador si llega con contenido y, si no, quitar la etiqueta; si lo inyecta la plataforma, no hay nada que hacer');

    # Los que el candidato NO PUEDE contestar se dicen en voz alta, con nombre.
    # Callarlos seria peor que acusarlos: un recurso que nadie ha mirado y que no
    # sale en ningun sitio se lee como un PASA. Los contesta produccion.
    nv_cand(lente=>'RENDIMIENTO', id=>'REN-13b',
            titulo=>'recursos declarados que NO estan en el arbol: solo produccion puede contestarlos',
            motivo=>'el candidato sirve el arbol que se sube; estos recursos los sirve otro backend del mismo dominio',
            dato=>scalar(@fuera_del_arbol).' recurso(s) fuera del arbol',
            donde=>join("\n                 ", @fuera_del_arbol[0..($#fuera_del_arbol>3?3:$#fuera_del_arbol)]),
            umbral=>'los 200 se comprueban contra PRODUCCION, no contra el candidato',
            proc=>'24-ago-2026 · site-b.example son dos webs bajo un dominio: las fichas declaran 330 imagenes de /wp-content/ que jamas estaran en el arbol estatico',
            hacer=>'comprobarlos contra produccion (o con G11 despues de subir). Si alguno da 404 ALLI, entonces si es un defecto')
      if @fuera_del_arbol;

    # terceros que no estan en $res (GTM inyectado inline, pixel, etc.)
    my @third_hosts;
    { my %th;
      for my $pg (@muestra) {
        my $hp = sin_com(fetch($pg)->{body});
        for my $d ($hp =~ /["']https?:\/\/([a-z0-9.-]+)/gi) { $th{lc $d}++ unless $d =~ /\Q$HOST\E$/i || $d =~ /^(schema\.org|www\.w3\.org)$/ }
      }
      @third_hosts = sort keys %th; }

    # REN-01 · peso inicial · POR PAGINA (sumar las de la muestra seria inventar
    # una pagina que nadie visita). Se reporta la peor, y se dice cual es.
    my ($tk, $det, $peor) = (0, '', $u);
    for my $pg (@muestra) {
        my ($tp, %pt) = (0);
        for my $ru (keys %{ $en_pag{$pg} // {} }) {
            next unless defined $res{$ru}{wire};
            $tp += $res{$ru}{wire}; $pt{ $res{$ru}{tipo} } += $res{$ru}{wire};
        }
        next unless $tp/1024 > $tk;
        $tk = $tp/1024; $peor = $pg;
        # ⚠️ El desempate por NOMBRE no es cosmetico: sin el, dos tipos que pesan
        #    lo mismo (site-a: icon 313 KB e img 313 KB) salen en el orden del hash
        #    de Perl, que cambia en cada proceso. Dos corridas del MISMO comando
        #    imprimian DATO distintos, y eso hace imposible comparar dos informes.
        $det = join(' · ', map { "$_ ".kb($pt{$_}) }
                           sort { $pt{$b} <=> $pt{$a} or $a cmp $b } keys %pt);
    }
    my $sufijo = @muestra > 1 ? sprintf(' · la mas pesada de %d paginas', scalar @muestra) : '';
    # ⚠️ El peso SI se mide contra el candidato —es del arbol, no del host— pero
    #    el texto propio viaja en gzip y produccion en brotli o zstd segun el
    #    host. Medido: +323/+330/+454 B contra brotli, -378 B contra zstd. Unos
    #    cientos de bytes, tres ordenes por debajo de los umbrales, pero NO es el
    #    mismo instrumento: se dice en el DATO en vez de callarlo, porque un
    #    numero que no declara como se tomo acaba comparado con otro que se tomo
    #    de otra forma, y de ahi salen los «ha empeorado» que no existen.
    $sufijo .= ' · CANDIDATO (gzip local; produccion usa br o zstd: +-unos cientos de B por fichero de texto)' if $CAND_ON;
    if ($tk > 1600) {
        fallo(lente=>'RENDIMIENTO', id=>'REN-01', titulo=>'peso del primer render por encima del tope',
              donde=>$peor, dato=>sprintf('%.0f KB en el cable · %s%s', $tk, $det, $sufijo),
              umbral=>'FALLO >1.600 KB · AVISO >500 · objetivo <=300',
              proc=>'G3 · PC2 (0 apariciones de LCP/CLS/brotli/srcset en SKILL.md + 13 references + web-page-standard)',
              hacer=>'mirar el reparto de arriba: si manda «img», reencodear a WebP; si manda «js» de terceros, ver REN-05');
    } elsif ($tk > 500) {
        aviso(lente=>'RENDIMIENTO', id=>'REN-01', titulo=>'peso del primer render alto',
              donde=>$peor, dato=>sprintf('%.0f KB · %s%s', $tk, $det, $sufijo),
              umbral=>'AVISO >500 KB · objetivo <=300', proc=>'G3',
              hacer=>'no bloquea, pero se paga en cada visita movil');
    } else {
        pasa(lente=>'RENDIMIENTO', id=>'REN-01', titulo=>'peso del primer render', dato=>sprintf('%.0f KB · %s%s', $tk, $det, $sufijo));
    }

    # REN-02 · imagen individual
    # 🔴 ARREGLO P4 (10-ago-2026) · UN VECTOR NO TIENE RESOLUCION.
    #    Este check acusaba de «sobredimensionados» a tres SVG de ~700 B de
    #    climentmedia (meta.svg 738 B, googleads.svg 755 B, ga4.svg 404 B),
    #    declarados a 18x18, por 2,278 / 2,330 / 1,247 «B/px». Bytes-por-pixel
    #    mide si un BITMAP trae mas pixeles de los que se pintan; un SVG no trae
    #    pixeles, trae instrucciones, y se ve igual de nitido a 18 px que a 1800.
    #    Peor: el HACER que emitia era «reencodear a WebP» un logo vectorial, o
    #    sea, romperlo a proposito. Tres FALLO falsos y un consejo daninho.
    #    Un SVG SI puede ser un problema, pero por PESO ABSOLUTO —un mapa o un
    #    icono con un bitmap incrustado dentro—, asi que se vigila con su propio
    #    umbral y se dice que es otro criterio.
    my (@svg_gordos, %svg_vistos);
    for my $i (@imgs) {
        my $x = fetch($i->{url}, accept => $ACCEPT_IMG); next unless $x->{code} == 200 && $x->{wire} > 0;   # 15-nov: lo que baja Chrome
        my $es_svg = ($i->{url} =~ /\.svgz?(\?|$)/i) || (($x->{ctype}//'') =~ m{image/svg}i);
        if ($es_svg) {
            $svg_vistos{ $i->{url} } = 1;
            # 100 KB de vector ya no es un vector: es un bitmap disfrazado o un
            # mapa entero. Los de climentmedia pesan 0,4-0,7 KB.
            push @svg_gordos, sprintf('%s (%.0f KB de SVG)', $i->{url}, $x->{wire}/1024)
                if $x->{wire} > 100*1024;
            next;
        }
        my $why = '';
        $why = sprintf('%.0f KB', $x->{wire}/1024) if $x->{wire} > 500*1024;
          # 🔴 18-ago-2026 · EL B/px NECESITA UN SUELO EN BYTES ABSOLUTOS.
          #  Sin el, este check acusaba al logotipo de site-d: 12.444 B a 45x48
          #  = 5,76 B/px. Se hizo LO QUE SU PROPIO `hacer` MANDA -reencodear a
          #  WebP al tamano en que se muestra-: 2.342 B, y **seguia fallando**
          #  (1,08 B/px). Para bajar de 0,30 en 45x48 harian falta 648 bytes, que
          #  es territorio SVG, no raster. Un check cuyo remedio declarado no lo
          #  satisface esta roto: o se cumple o se cambia el remedio.
          #  Y era incoherente en la otra direccion: ignoraba una foto de 400 KB a
          #  1600x1200 (0,21 B/px) mientras acusaba a un icono de 2 KB.
          #  El suelo son 4 KB, y no me lo invento: el objetivo de peso de pagina
          #  de este mismo check son 300 KB, asi que 4 KB es el 1,3% -- por debajo
          #  de eso el asset NO PUEDE ser el problema. Lo gordo sigue cazado por
          #  la rama de >500 KB, que no depende del ratio.
          my $SUELO_BPX = 4 * 1024;
          if ($x->{wire} > $SUELO_BPX
              && $i->{w} && $i->{h} && $i->{w} =~ /^\d+$/ && $i->{h} =~ /^\d+$/ && $i->{w}*$i->{h} > 0) {
              my $bpp = $x->{wire} / ($i->{w}*$i->{h});
              $why .= sprintf('%s%.3f B/px', ($why?' · ':''), $bpp) if $bpp > 0.30;
          }
        push @pesadas, "$i->{url} ($why)" if $why;
    }
    @pesadas = do { my %v; grep { !$v{$_}++ } @pesadas };
    @svg_gordos = do { my %v; grep { !$v{$_}++ } @svg_gordos };
    # Se cuentan los que se han RECONOCIDO como vector (extension o
    # content-type), no los que lo parecen por el nombre: un SVG servido sin
    # extension existe, y si no se cuenta aqui REN-02b no llegaria a mirarlo.
    my $n_svg = scalar keys %svg_vistos;
    @pesadas ? fallo(lente=>'RENDIMIENTO', id=>'REN-02', titulo=>'imagen sobredimensionada',
                     donde=>join("\n                 ", @pesadas[0..($#pesadas>2?2:$#pesadas)]),
                     ev=>[@pesadas],
                     ev_parcial=>$REN_PARCIAL,
                     umbral=>'FALLO >500 KB o >0,30 B/px SOBRE LOS PIXELES EN QUE SE MUESTRA (width x height del marcado) · objetivo <=0,10 B/px · los SVG NO entran: un vector no tiene resolucion (ver REN-02b)',
                     proc=>'G3 · el liston es el que ya alcanza site-c (0,037-0,041 B/px), no un numero de industria',
                     hacer=>'reencodear a WebP al tamano en que se MUESTRA. Un B/px de tres cifras no es un error del calculo: es un asset gigante metido en un hueco pequeno (el logo de site-a es 1080x1080 declarado a 40x40 = 729x en pixeles)')
              : pasa(lente=>'RENDIMIENTO', id=>'REN-02', titulo=>'ninguna imagen sobredimensionada',
                     dato=>scalar(@imgs).' imagenes'.($n_svg ? " ($n_svg SVG, medidos por peso en REN-02b)" : ''));

    # REN-02b · el vector se vigila por PESO ABSOLUTO, que es lo unico que
    # significa algo en un formato sin resolucion.
    if ($n_svg) {
        @svg_gordos ? aviso(lente=>'RENDIMIENTO', id=>'REN-02b', titulo=>'SVG pesado',
                            donde=>join("\n                 ", @svg_gordos[0..($#svg_gordos>2?2:$#svg_gordos)]),
                            ev=>[@svg_gordos],
                            ev_parcial=>$REN_PARCIAL,
                            dato=>scalar(@svg_gordos).' de '.$n_svg.' SVG',
                            umbral=>'AVISO >100 KB de peso ABSOLUTO · no se le aplica B/px',
                            proc=>'arreglo P4 del 10-ago-2026 · REN-02 acusaba a tres SVG de 0,4-0,7 KB por «2,278 B/px» y mandaba reencodearlos a WebP',
                            hacer=>'un SVG de mas de 100 KB casi siempre lleva un bitmap incrustado o un trazado sin simplificar: mirarlo antes que reencodearlo')
                    : pasa(lente=>'RENDIMIENTO', id=>'REN-02b', titulo=>'SVG de peso razonable', dato=>"$n_svg SVG, ninguno >100 KB");
    }

    # REN-12 · el mismo fichero servido con dos nombres. Barato, y encontrado en
    # vivo la primera vez que se corrio esto: site-a sirve el MISMO PNG
    # (320.221 B, md5 identico) como /favicon.png y como el logo del <header>.
    # 640 KB en el primer render para una imagen.
    {
        my %porhash;
        for my $ru (grep { ($res{$_}{tipo}//'') =~ /^(img|icon|font)$/ } sort keys %res) {
            my $x = fetch($ru); next unless $x->{code} == 200 && $x->{wire} > 20*1024;
            push @{ $porhash{ md5_hex($x->{body}) } }, $ru;
        }
        my @dupfile = grep { @{$porhash{$_}} > 1 } sort keys %porhash;
        @dupfile ? fallo(lente=>'RENDIMIENTO', id=>'REN-12', titulo=>'el mismo fichero servido con dos nombres (se descarga dos veces)',
                         donde=>join("\n                 ", map { join(" == ", sort @{$porhash{$_}}) } @dupfile),
                         dato=>scalar(@dupfile).' duplicados byte a byte',
                         umbral=>'0 · un asset, una URL',
                         proc=>'encontrado por este gate el 10-ago-2026 en site-a.example: favicon.png y assets/logo-kad-*.png son el MISMO PNG de 320.221 B',
                         hacer=>'dejar una sola URL y referenciarla desde los dos sitios. Es peso puro, sin contrapartida')
                 : pasa(lente=>'RENDIMIENTO', id=>'REN-12', titulo=>'sin assets duplicados');
    }

    # REN-03 · width/height (CLS)
    my @sin_dim = do { my %v; grep { !$v{$_->{url}}++ } grep { !($_->{w} && $_->{h}) } @imgs };
    @sin_dim ? fallo(lente=>'RENDIMIENTO', id=>'REN-03', titulo=>'<img> sin width/height',
                     donde=>join(' · ', map { $_->{url} } @sin_dim[0..($#sin_dim>2?2:$#sin_dim)]),
                     ev=>[map { $_->{url} } @sin_dim],
                     ev_parcial=>$REN_PARCIAL,
                     dato=>scalar(@sin_dim).' imagenes distintas sin dimensionar en '.scalar(@muestra).' paginas',
                     umbral=>'0', proc=>'G3 (site-b 50/56, site-a 1/8 —justo el PNG de 2,3 MB—, climentmedia 1/9)',
                     hacer=>'width y height en el marcado reservan el hueco: sin ellos el texto salta cuando carga la imagen (CLS)')
             : pasa(lente=>'RENDIMIENTO', id=>'REN-03', titulo=>'todas las <img> con dimensiones');

    # REN-04 · tipografia
    #  ⚠️ Mismo patron que REN-07: un .woff2 que devuelve 404 pesaba 0 KB y
    #     ABARATABA el presupuesto. Se cuentan aparte y se dicen.
    my @declaradas = grep { ($res{$_}{tipo}//'') eq 'font' } sort keys %res;
    # 🔴 SE CUENTA LO QUE EL NAVEGADOR BAJARIA · ver el bloque «5-bis».
    #    El juego de caracteres se saca de los cuerpos ENTEROS de la muestra
    #    (HTML + CSS + JS internos), no del texto visible: incluir de mas es la
    #    direccion segura —un caracter de sobra hace que la fuente SI cuente—.
    my ($cps, $incierto) = cps_del_texto([
        map { fetch($_)->{body} }
        grep { fetch($_)->{code} == 200 }
        (@muestra, grep { (($res{$_}{tipo}//'') =~ /^(css|js)$/) && !$res{$_}{tercero} } sort keys %res)
    ]);
    $incierto ||= 'no se ha podido leer texto de ninguna pagina' unless keys %$cps;
    my (@fontfiles, @nobajadas, $bytes_nobajados);
    $bytes_nobajados = 0;
    for my $fu (@declaradas) {
        my $ur = $font_ur{$fu};
        if (!$incierto && $ur && @$ur && !$font_preload{$fu}
            && !grep { ur_toca($_, $cps) } @$ur) {
            push @nobajadas, $fu;
            $bytes_nobajados += ($res{$fu}{wire} // 0);
            next;
        }
        push @fontfiles, $fu;
    }
    # ⚠️ Un fichero que no responde 200 sigue contando AUNQUE el rango no se use:
    #    lo mide REN-13 y no se le quita peso a un fallo real por este camino.
    my @font_rotas = grep { $res{$_}{roto} } @declaradas;
    push @fontfiles, grep { my $r = $_; !grep { $_ eq $r } @fontfiles } @font_rotas;
    my $fontbytes = 0; $fontbytes += ($res{$_}{wire}//0) for @fontfiles;
    my $nfam = scalar keys %fam;
    # 🔴 EL METODO, DENTRO DEL DATO: el numero tiene que ser rastreable, porque
    #    ya no coincide con «cuantos @font-face hay» ni con el font de REN-01.
    my $metodo = $incierto
        ? "juego de caracteres INCIERTO ($incierto): NO se descuenta nada, se cuentan los ".scalar(@declaradas).' declarados'
        : sprintf('metodo: unicode-range cruzado con los %d caracteres distintos de la muestra', scalar keys %$cps);
    $metodo .= sprintf(' · %d de %d NO se bajan (%s): %s',
                       scalar(@nobajadas), scalar(@declaradas), kb($bytes_nobajados),
                       join(', ', map { s{.*/}{}r } sort @nobajadas)) if @nobajadas;
    my $font_dato = "$nfam familias · ".scalar(@fontfiles).' ficheros · '.kb($fontbytes)
                  . (@font_rotas ? ' · ⚠ '.scalar(@font_rotas).' NO responden (ver REN-13), su peso NO cuenta' : '')
                  . ' · '.$metodo;
    if ($nfam >= 3 || @fontfiles > 4 || $fontbytes > 200*1024 || @font_rotas) {
        fallo(lente=>'RENDIMIENTO', id=>'REN-04', titulo=>'presupuesto tipografico excedido',
              donde=>(@font_rotas ? join(' · ', @font_rotas) : ''),
              dato=>$font_dato,
              umbral=>'FALLO >=3 familias, >4 ficheros QUE SE BAJEN, >200 KB bajados, o cualquier fichero que no responda 200 · objetivo <=2 ficheros y <=60 KB',
              proc=>'G3 · site-c sirve 2 ficheros / 45 KB · site-d: 0 webfonts y aun asi la mejor maqueta · 11-ago-2026: se descuenta lo que el navegador NO pide por unicode-range (site-a declara 4/254 KB y Chrome baja 2/112,9 KB)',
              hacer=>'subset a los caracteres que se usan, un peso por familia, woff2 y font-display:swap');
    } else {
        pasa(lente=>'RENDIMIENTO', id=>'REN-04', titulo=>'presupuesto tipografico', dato=>$font_dato);
    }

    # REN-05 · terceros
    # ⚠️ DECLARADO AL ARREGLAR P1b (10-ago-2026), porque el arreglo lo destapo:
    #    los KB de terceros son un hecho, pero el PORCENTAJE es un cociente sobre
    #    la union de recursos de las paginas MUESTREADAS —una pagina que nadie
    #    visita—, asi que depende del tamano de la muestra. Medido en
    #    site-d.example, mismos 151 KB de etiquetas:
    #        3 primeras paginas (muestra sesgada al principio) -> 54%  FALLO
    #        3 repartidas por la lista                          -> 43%  PASA
    #        las 25                                             -> 10%  PASA
    #    El 54% no era una web peor: era una muestra de las tres paginas mas
    #    ligeras del sitio. El numero de KB no se mueve; el cociente si. Se
    #    imprime el tamano de la muestra AL LADO del porcentaje para que nadie
    #    lo lea como un dato del sitio, y se recuerda ampliarla antes de creerlo.
    # 🔴 ARREGLO (11-ago-2026) · EL COCIENTE ES POR PAGINA, NO SOBRE LA UNION.
    #    El aviso de arriba era honesto y aun asi el gate seguia decidiendo con
    #    el numero que el propio aviso desaconsejaba: **el `if` no lee el DATO**.
    #    Medido en site-d.example, mismos 152 KB de etiquetas:
    #        1 pagina -> 56% FALLO   ·   muestra 3 -> 46% PASA   ·   40 -> 8% PASA
    #    El numerador no se movia; crecia el denominador (la union de recursos de
    #    las paginas muestreadas). O sea: **ampliar la cobertura APAGABA el
    #    fallo**, que es la unica direccion que un gate no se puede permitir.
    #
    #    Ahora se calcula el cociente DENTRO de cada pagina y manda la PEOR.
    #    «Los terceros son el 56% del peso de esta pagina» es un hecho del sitio
    #    y no se mueve al medir mas; «el 8% de la union de 40 paginas» era un
    #    hecho del muestreo. Ampliar cobertura ahora solo puede EMPEORAR el
    #    veredicto (aparece una pagina peor), nunca apagarlo.
    #
    #    La rama ABSOLUTA (>300 KB) se queda como estaba: son bytes, no cociente.
    # ⚠️ Arranca en -1, no en 0. Con 0 y comparacion estricta, una web SIN
    #    terceros —climentmedia hoy— no fijaba ninguna pagina y el DATO salia
    #    «sin pagina medible», que se lee como «no he podido mirar» cuando la
    #    verdad es «he mirado y es cero». Son cosas opuestas.
    my ($peor_pct, $peor_pag, $peor_ter, $peor_tot) = (-1, '', 0, 0);
    for my $pg (@muestra) {
        my ($tp, $terp) = (0, 0);
        for my $ru (keys %{ $en_pag{$pg} // {} }) {
            next if $res{$ru}{roto};
            my $w = $res{$ru}{wire} // 0;
            $tp += $w;
            $terp += $w if $res{$ru}{ter};
        }
        next unless $tp > 0;
        my $p = 100 * $terp / $tp;
        # 🔴 5-nov-2026 · EL EMPATE NO PUEDE DECIDIRLO EL ORDEN DE LA MUESTRA. Dos
        #    paginas al 66% (las dos con el mismo GTM de 159 KB): ganaba la primera
        #    que llegaba, y la huella -que lleva la peor pagina en DATO y DONDE-
        #    cambiaba de una corrida a otra. Un aceptado firmado no casaba al dia
        #    siguiente, en dos webs. Empate = el mismo % impreso; lo gana la URL
        #    menor en orden alfabetico, siempre la misma.
        my ($pr, $wr) = (sprintf('%.0f', $p), sprintf('%.0f', $peor_pct));
        ($peor_pct, $peor_pag, $peor_ter, $peor_tot) = ($p, $pg, $terp, $tp)
            if ($pr ne $wr && $p > $peor_pct) || ($pr eq $wr && $pg lt $peor_pag);
    }
    my $pct = $total ? 100*$terceros/$total : 0;     # union: solo para el detalle
    my $peor_dice = $peor_pag ne ''
        ? sprintf(' · peor pagina %s: %s de %s = %.0f%% (peor de %d medida%s)',
                  $peor_pag, kb($peor_ter), kb($peor_tot), $peor_pct,
                  scalar(@muestra), (@muestra == 1 ? '' : 's'))
        : ' · sin pagina medible';
    if ($terceros > 300*1024 || ($peor_pct > 50 && $peor_ter > 100*1024)) {
        # 🔴 6-nov-2026 · LA CLAVE (ver `huella_hallazgo`): la decision que se acepta es «estos
        #    terceros se quedan», y eso es la lista de hosts, la rama del umbral que salta y el
        #    peso en tramos de 100 KB. Ni la peor pagina, ni cuantas se midieron, ni los KB
        #    exactos, que se mueven de una corrida a otra sin que cambie la web. Un host mas, o
        #    pasar de tramo, es otra decision y vuelve a preguntar. Controles en el banco:
        #    site-d con 1, 3 y 40 paginas (la misma huella), terceros-otro (un host mas en el
        #    mismo tramo: otra) y terceros-crece (los mismos hosts y 100 KB mas: otra).
        #    ⚠️ Los hosts de la clave son los de los RECURSOS de terceros que pesan, no
        #    @third_hosts: esa lista coge cualquier URL entre comillas del HTML, enlaces
        #    incluidos (wa.me, una red social del pie), y cambia con las paginas de la
        #    muestra. Medido el 6-nov en una web nuestra: el aceptado del 5-nov llevaba wa.me
        #    y la corrida del 6, con otras tres paginas, no. Un enlace no pesa nada.
        my %hosts_peso;
        for my $ru (keys %res) {
            next unless $res{$ru}{ter} && !$res{$ru}{roto} && ($res{$ru}{wire} // 0) > 0;
            my ($hh) = $ru =~ m{^https?://([^/:?#]+)}i;
            $hosts_peso{lc $hh}++ if defined $hh;
        }
        my @hosts_peso = sort keys %hosts_peso;
        my $tramo = 100 * (int(($terceros / 1024 - 1e-9) / 100) + 1);
        my $clave_ren05 = sprintf('terceros %s · %s · hasta %d KB',
                                  (@hosts_peso ? join(' ', @hosts_peso) : '(sin host)'),
                                  ($terceros > 300*1024 ? 'mas de 300 KB en total' : 'mas del 50% de una pagina'),
                                  $tramo);
        fallo(lente=>'RENDIMIENTO', id=>'REN-05', titulo=>'presupuesto de terceros excedido',
              clave=>$clave_ren05,
              donde=>$peor_pag,
              dato=>sprintf('%s de terceros en total%s · %s', kb($terceros), $peor_dice, join(' ', @third_hosts)),
              umbral=>'FALLO >300 KB en total, o >50% del peso DE UNA PAGINA con >100 KB · ⚠️ el % es POR PAGINA desde el 11-ago-2026: sobre la union dependia de cuantas midieras · ⚠️ medido sobre el PRIMER render: lo que un tercero carga A SU VEZ no se ve sin el panel de red (bloque B), asi que este numero es un SUELO',
              proc=>'G3 (site-d: 93% del peso son etiquetas, 711 KB sobre 55 KB de web propia, medido con navegador)',
              hacer=>'la web propia no puede pesar menos que su medicion. Quitar duplicados (ver REN-06) y cargar lo que no sea critico despues del load');
    } else {
        pasa(lente=>'RENDIMIENTO', id=>'REN-05', titulo=>'presupuesto de terceros',
             dato=>sprintf('%s en total (%.0f%% de la union)%s', kb($terceros), $pct, $peor_dice));
    }

    # REN-06 · id de medicion duplicado
    my %ids;
    $ids{$_}++ for ($h =~ /\b(AW-\d+|G-[A-Z0-9]{8,}|GTM-[A-Z0-9]+)\b/g);
    my $fb = () = $h =~ /fbevents\.js/g;
    my @dupids = grep { $ids{$_} > 2 } sort keys %ids;   # >2: la etiqueta suele citarse 2 veces por instalacion
    if (@dupids || $fb > 1) {
        aviso(lente=>'RENDIMIENTO', id=>'REN-06', titulo=>'identificador de medicion citado de mas',
              dato=>join(' · ', (map { "$_ x$ids{$_}" } @dupids), ($fb>1 ? "fbevents.js x$fb" : ())),
              umbral=>'un id, una instalacion', proc=>'G3 (site-d carga gtag.js del MISMO AW- dos veces + fbevents duplicado)',
              hacer=>'comprobar en el panel de red si se descarga dos veces; si si, quitar la instalacion directa y dejar solo la del contenedor');
    } else {
        pasa(lente=>'RENDIMIENTO', id=>'REN-06', titulo=>'sin identificadores de medicion duplicados');
    }

    # REN-07 · favicon
    # 🔴 ARREGLO 0.6 · medir TAMANO no es medir ESTADO. Este check emitia
    #    «[PASA] REN-07 favicon ligero · DATO 0 KB» sobre
    #    https://site-d.example/favicon.svg, que devuelve 404 (796 bytes de
    #    pagina de error). 0 KB puede ser «ligero» o puede ser «no existe».
    # 🔴 `sort keys`, NO `keys`. Perl aleatoriza el orden de las claves de un
    #    hash EN CADA PROCESO. Sin ordenar, REN-07 emitia los dos iconos unas
    #    veces en un orden y otras en el otro, y con ellos su huella: 4 de 10
    #    corridas del MISMO comando sobre site-b daban una huella distinta.
    #    Una aceptacion de REN-07 habria dejado de casar sola, sin que nadie
    #    tocara la web. Se ordena en ORIGEN —aqui, donde nace la lista— y no
    #    normalizando la huella: el orden de hash tambien ensucia el DONDE que
    #    lee una persona, y eso no lo arregla ninguna huella.
    #    Mismo motivo en los otros `sort keys` de esta lente.
    my @icons = grep { ($res{$_}{tipo}//'') eq 'icon' } sort keys %res;
    my @icon_rotos = grep { $res{$_}{roto} } @icons;
    my ($ipeso) = (0); $ipeso += ($res{$_}{wire}//0) for @icons;
    if (@icon_rotos) {
        fallo(lente=>'RENDIMIENTO', id=>'REN-07', titulo=>'el favicon declarado NO existe',
              donde=>join(' · ', map { "$_ (".($res{$_}{roto} =~ /^\d+$/ ? "HTTP $res{$_}{roto}" : '0 bytes').")" } @icon_rotos),
              dato=>scalar(@icon_rotos).' de '.scalar(@icons).' iconos declarados no responden',
              umbral=>'200 y >0 bytes · y <=10 KB',
              proc=>'arreglo 0.6 · antes se media el peso y no el estado, asi que un 404 salia como «favicon ligero · 0 KB · PASA»',
              hacer=>'publicar el fichero o quitar el <link rel="icon">. Mientras tanto el navegador pide /favicon.ico y se lleva otro 404');
    } elsif ($ipeso > 10*1024) {
        fallo(lente=>'RENDIMIENTO', id=>'REN-07', titulo=>'favicon pesado',
              donde=>join(' · ', @icons), dato=>kb($ipeso),
              umbral=>'<=10 KB', proc=>'G3 · X9 (el check que hay mide IDENTIDAD, nunca peso: los 320 KB de site-a CUMPLEN el check actual)',
              hacer=>'SVG, o PNG de 32px. climentmedia lo sirve como data: URI: 0 peticiones');
    } elsif (@icons) {
        pasa(lente=>'RENDIMIENTO', id=>'REN-07', titulo=>'favicon ligero', dato=>kb($ipeso).' · '.scalar(@icons).' declarado(s), todos responden');
    } else {
        # 19-ago-2026 - FALSO POSITIVO. La lista de iconos son RECURSOS DESCARGADOS,
        #   y un favicon en `data:` no se descarga: nunca entra en la lista. Asi que
        #   una web que lo declara del mejor modo posible -cero peticiones- salia
        #   como "sin favicon declarado en el HTML". Le pasaba a climentmedia, y el
        #   propio texto de este check ya decia "climentmedia lo sirve como data:
        #   URI". Se mira el HTML, que es donde esta la respuesta.
        my $htmlIcono = fetch($URLS[0])->{body} // '';
        my $iconoEnLinea = ($htmlIcono =~ /<link[^>]*rel=["'][^"']*icon[^"']*["'][^>]*href=["']data:/i)
                            || ($htmlIcono =~ /<link[^>]*href=["']data:[^>]*rel=["'][^"']*icon/i);
        if ($iconoEnLinea) {
            pasa(lente=>'RENDIMIENTO', id=>'REN-07', titulo=>'favicon en linea (data: URI)',
                 dato=>'0 peticiones: no hay fichero que pedir');
        } else {
            aviso(lente=>'RENDIMIENTO', id=>'REN-07', titulo=>'sin favicon declarado en el HTML',
                  umbral=>'<link rel="icon">', proc=>'02-diseno', hacer=>'declararlo: si no, el navegador pide /favicon.ico y suele ser un 404');
        }
    }

    # PC17 · compresion — el unico punto ciego que sale BIEN. Se reporta IGUAL,
    # con fecha: sin la comprobacion, «seguro que esta puesto» es una suposicion.
    #
    # 🔴 CONTRA EL CANDIDATO NO SE MIDE. Quien comprime aqui es el servidor de
    #    pruebas de este mismo fichero, asi que un PASA seria este fichero
    #    aprobandose a si mismo. La compresion es del HOST, no del arbol.
    if ($CAND_ON) {
        nv_cand(lente=>'RENDIMIENTO', id=>'REN-08', titulo=>'compresion del texto servido',
                dato=>'medido contra el CANDIDATO: comprime el servidor local (gzip), no el de produccion',
                umbral=>'brotli o zstd o gzip en html/css/js',
                proc=>'PC17 · la compresion es configuracion del HOST, no del arbol del repo',
                motivo=>'la compresion la pone el servidor, y aqui el servidor es el de pruebas',
                hacer=>'se contesta DESPUES de subir: perl qa-master.pl <URL real> --repo DIR (sin --candidato)');
    } else {
    @sin_comprimir ? fallo(lente=>'RENDIMIENTO', id=>'REN-08', titulo=>'texto servido SIN comprimir',
                           donde=>join(' · ', @sin_comprimir[0..($#sin_comprimir>2?2:$#sin_comprimir)]),
                           ev=>[@sin_comprimir],
                           ev_parcial=>$REN_PARCIAL,
                           umbral=>'brotli o zstd o gzip en html/css/js', proc=>'PC17 (verificado 10-ago-2026: las 5 webs comprimen)',
                           hacer=>'activarlo en el servidor. Es gratis y es el mayor porcentaje de peso que se quita de una vez')
                   : pasa(lente=>'RENDIMIENTO', id=>'REN-08', titulo=>'html/css/js comprimidos',
                          dato=>join(' ', map { ($res{$_}{tipo}//'').'='.(fetch($_)->{enc}||'?') } grep { ($res{$_}{tipo}//'') =~ /^(html|css|js)$/ } sort keys %res));
    }

    # PC12 · sellado ?v= + no-store
    # 🔴 Igual que REN-08: `Cache-Control` lo pone el host. El servidor del
    #    candidato no manda ninguna, asi que «no hay no-store» saldria PASA
    #    siempre y por construccion.
    if ($CAND_ON) {
        nv_cand(lente=>'RENDIMIENTO', id=>'REN-09', titulo=>'cabeceras de cache frente al sellado ?v=',
                dato=>'medido contra el CANDIDATO: el servidor local no manda Cache-Control',
                umbral=>'sellado ?v= => Cache-Control: immutable, nunca no-store',
                proc=>'PC12 · las cabeceras de cache son configuracion del HOST',
                motivo=>'Cache-Control lo pone el servidor de produccion; aqui no hay ninguna que leer',
                hacer=>'se contesta DESPUES de subir, midiendo la URL real');
    } else {
    @sellado_nostore ? fallo(lente=>'RENDIMIENTO', id=>'REN-09', titulo=>'asset sellado con ?v= y servido con no-store',
                             donde=>join(' · ', @sellado_nostore[0..($#sellado_nostore>2?2:$#sellado_nostore)]),
                             ev=>[@sellado_nostore],
                             ev_parcial=>$REN_PARCIAL,
                             umbral=>'sellado ?v= => Cache-Control: immutable',
                             proc=>'PC12 (loja.site-b: ~43 KB re-descargados en cada navegacion, para siempre)',
                             hacer=>'las dos tecnicas se cancelan: el sello existe PARA poder cachear eternamente y el no-store lo prohibe. Quitar el no-store')
                     : pasa(lente=>'RENDIMIENTO', id=>'REN-09', titulo=>'cabeceras de cache coherentes con el sellado');
    }

    @blocking ? aviso(lente=>'RENDIMIENTO', id=>'REN-10', titulo=>'script bloqueante en el <head>',
                      donde=>join(' · ', @blocking), umbral=>'0 · defer, async o type=module',
                      proc=>'PC17 (render-blocking: 0 en las cinco webs, hoy)',
                      hacer=>'anadir defer. Es la unica de estas que se arregla escribiendo una palabra')
              : pasa(lente=>'RENDIMIENTO', id=>'REN-10', titulo=>'sin scripts bloqueantes');

    # PC2 · lo que NO se puede medir sin navegador
    # D-057 (6-nov): lo que sale de este bloque sale del DOM, y produccion no lo
    # tiene sin el suyo (se marca al final del bloque, ver d057_del_dom)
    my $r_dom = @R;
    if ($DOM_NO_VALE) {
        nv(lente=>'RENDIMIENTO', id=>'REN-11', titulo=>'LCP y CLS reales',
           dato=>"el DOM de $opt{dom} no es la pagina: $DOM_NO_VALE",
           umbral=>'LCP <=2.500 ms · CLS <=0,1',
           proc=>'testigo del DOM (3-nov-2026): el 28-oct el snippet midio el 403 de una CDN y dio cifras sin error',
           hacer=>'volver a capturar con un navegador de agente normal: node gates/run-gate.js <url> 1298 900 snippet.js');
    } elsif ((exists $DOM{lcp_ms} || exists $DOM{cls})
             && !(defined $DOM{lcp_ms} && defined $DOM{cls})
             && !((defined $DOM{lcp_ms} && $DOM{lcp_ms} > 2500) || (defined $DOM{cls} && $DOM{cls} > 0.1))) {
        # 🔴 5-nov-2026 · UN null NO ES 0. Antes `$DOM{lcp_ms}//0` convertia el
        #    «no lo pude medir» del snippet en «0 ms» y REN-11 salia PASA en todo
        #    recibo con --dom (una web nuestra). Lo que falta se dice; lo que se
        #    midio y pasa del umbral sigue siendo FALLO aunque falte lo otro.
        nv(lente=>'RENDIMIENTO', id=>'REN-11', titulo=>'LCP y CLS reales',
           dato=>sprintf('LCP %s · CLS %s',
                         defined $DOM{lcp_ms} ? sprintf('%.0f ms', $DOM{lcp_ms}) : 'sin medir',
                         defined $DOM{cls} ? sprintf('%.3f', $DOM{cls}) : 'sin medir'),
           umbral=>'LCP <=2.500 ms · CLS <=0,1',
           proc=>'5-nov-2026 · el DOM trae la clave pero vacia: el snippet no lo pudo medir, y vacio no es 0',
           hacer=>'volver a capturar con el snippet de hoy (perl qa-master.pl --snippet), que lee LCP y CLS con PerformanceObserver');
    } elsif (exists $DOM{lcp_ms} || exists $DOM{cls}) {
        my ($lcp,$cls) = ($DOM{lcp_ms}//0, $DOM{cls}//0);
        # 🔴 6-nov-2026 · LA CLAVE DE REN-11 ES LA FRANJA, NO LOS MILISEGUNDOS. El DATO
        #    lleva el LCP al milisegundo, y dos capturas de la misma pagina no dan nunca el
        #    mismo: un aceptado firmado con el DATO caducaba en la captura siguiente, y
        #    D-057 (que compara instancias, y sin `ev` la instancia es la huella) no podia
        #    llamar viejo a un LCP lento que produccion tiene igual, porque el candidato y
        #    produccion no tardan lo mismo. La clave lleva solo lo que falla y en que franja
        #    de Google cae (LCP: de 2,5 a 4 s necesita mejorar, mas de 4 s es malo; CLS: de
        #    0,1 a 0,25 y mas de 0,25). Pasar de franja, o que falle tambien la otra, es
        #    otra huella. Lo que no esta medido no entra: un CLS null no es «CLS 0».
        my @franja;
        push @franja, ($lcp > 4000 ? 'LCP por encima de 4 s' : 'LCP de 2,5 a 4 s') if $lcp > 2500;
        push @franja, ($cls > 0.25 ? 'CLS por encima de 0,25' : 'CLS de 0,1 a 0,25') if $cls > 0.1;
        ($lcp > 2500 || $cls > 0.1)
          ? fallo(lente=>'RENDIMIENTO', id=>'REN-11', titulo=>'Core Web Vitals de campo',
                  clave=>join(' · ', @franja),
                  dato=>sprintf('LCP %s · CLS %s',
                                defined $DOM{lcp_ms} ? sprintf('%.0f ms', $lcp) : 'sin medir',
                                defined $DOM{cls} ? sprintf('%.3f', $cls) : 'sin medir'),
                  umbral=>'LCP <=2.500 ms · CLS <=0,1', proc=>'PC2 · snippet de qa-maestro',
                  hacer=>'si el LCP es una imagen: dimensionarla y precargarla. Si el CLS: REN-03')
          : pasa(lente=>'RENDIMIENTO', id=>'REN-11', titulo=>'Core Web Vitals',
                 dato=>sprintf('LCP %.0f ms · CLS %.3f', $lcp, $cls));
    } else {
        nv(lente=>'RENDIMIENTO', id=>'REN-11', titulo=>'LCP y CLS reales',
           umbral=>'LCP <=2.500 ms · CLS <=0,1',
           proc=>'PC2 · 0 apariciones de LCP/CLS en toda la documentacion, verificado',
           hacer=>'perl qa-master.pl --snippet > s.js  ·  node gates/run-gate.js <url> 1298 900 s.js | tail -n +2 > s.json (agente de Chrome normal)  ·  --dom s.json');
    }
    # REN-11b · 30-nov-2026 · LA IMAGEN DEL LCP NO SE CARGA EN DIFERIDO. Copiado de
    #    next/image (nextjs.org/docs/app/api-reference/components/image, leido el
    #    30-nov): la imagen de la primera pantalla lleva loading="eager" y
    #    fetchPriority="high"; el resto, lazy. Ningun gate miraba QUE elemento es el
    #    LCP: REN-11 mide cuanto tarda, no por que. Lo mide el Chrome que pinta (el
    #    elemento de la ultima entrada de largest-contentful-paint), no una conjetura
    #    sobre «la primera <img>». Un DOM de un snippet de antes del 30-nov no trae la
    #    clave y esta regla no dice nada: REN-11 sigue juzgando el tiempo.
    if (!$DOM_NO_VALE && ref $DOM{lcp_elemento} eq 'HASH' && uc($DOM{lcp_elemento}{tag} // '') eq 'IMG') {
        my $e = $DOM{lcp_elemento};
        my $src = $e->{src} // ''; $src =~ s{^https?://[^/]+}{};
        if (lc($e->{loading} // '') eq 'lazy') {
            fallo(lente=>'RENDIMIENTO', id=>'REN-11b', titulo=>'la imagen del LCP se carga en diferido',
                  clave=>$src, dato=>"<img loading=\"lazy\"> es el LCP: $src",
                  umbral=>'la imagen de la primera pantalla: loading="eager" (o sin loading) y fetchpriority="high"',
                  proc=>'next/image (Vercel): above the fold, eager + fetchPriority high',
                  hacer=>'quitar loading="lazy" a esa imagen y ponerle fetchpriority="high"');
        } elsif (lc($e->{fetchpriority} // '') ne 'high') {
            aviso(lente=>'RENDIMIENTO', id=>'REN-11b', titulo=>'la imagen del LCP sin fetchpriority="high"',
                  clave=>$src, dato=>"el LCP es <img> sin prioridad: $src",
                  umbral=>'fetchpriority="high" en la imagen del LCP',
                  proc=>'next/image (Vercel): above the fold, eager + fetchPriority high',
                  hacer=>'poner fetchpriority="high" a esa imagen (y solo a esa)');
        } else {
            pasa(lente=>'RENDIMIENTO', id=>'REN-11b', titulo=>'la imagen del LCP sin diferir y con prioridad',
                 dato=>$src);
        }
    }
    d057_del_dom($r_dom);
}

# =============================================================================
#  LA PAGINA DEL FORMULARIO · UNA regla para las dos lentes que lo miran
# =============================================================================
#  🔴 22-sep-2026 · ACCESIBILIDAD Y MEDICION ELEGIAN «EL FORMULARIO» CADA UNA A
#     SU MANERA, y las dos dependian del ORDEN de la lista.
#       · MEDICION miraba solo la primera URL si ninguna nombraba «contacto».
#       · ACCESIBILIDAD empezaba por `$h`, que NO es la home: es la PRIMERA URL
#         de la lista. Medido con fixtures-lenses/a11y-formulario-orden: a.html
#         primera, A11Y-10 PASA; b.html primera, A11Y-10 FALLO, y encima con
#         DONDE (y HUELLA) en la home, que no tiene formulario ninguno.
#     Y dos lentes con dos reglas para «el formulario» acaban hablando de dos
#     formularios distintos bajo el mismo nombre -la misma leccion que el cepo
#     de A11Y-11 dejo escrita con forms-gate.js F3-. Por eso una sola funcion,
#     y un orden que NO sale de la lista:
#       1. la de --contacto, si se ha dado;
#       2. las URLs que nombran contacto;
#       3. el resto (la home es la mas corta, asi que va primera de estas);
#     dentro de cada grupo la URL mas corta y, a igualdad, la primera
#     alfabeticamente -el criterio del representante de 3c-. Se detecta el
#     formulario SIN comentarios: un <form> dentro de un comentario no es uno.
#     Devuelve (url, cuerpo crudo, cuantas se miraron); url vacia si ninguna
#     de las leidas trae formulario. fetch esta memorizado: no cuesta red.
sub pagina_del_formulario {
    my @contacto = sort { length($a) <=> length($b) or $a cmp $b }
                   grep {  m{/(contact|contacto|kontakt)} } @PAGES;
    my @resto    = sort { length($a) <=> length($b) or $a cmp $b }
                   grep { !m{/(contact|contacto|kontakt)} } @PAGES;
    my %visto;
    my @cand = grep { !$visto{$_}++ }
               (($opt{contacto} ne '' ? ("$ROOT$opt{contacto}") : ()), @contacto, @resto);
    for my $u (@cand) {
        my $cuerpo = fetch($u)->{body} // '';
        return ($u, $cuerpo, scalar @cand) if sin_com($cuerpo) =~ /<form\b/i;
    }
    return ('', '', scalar @cand);
}

# ¿El ARBOL que se va a subir tiene algun formulario? (5-nov-2026)
#  Una web sin <form> sacaba A11Y-09/10/11 y MED-09/10/11 NO VERIFICADO en cada
#  recibo, sin forma de decir que no aplican (una web nuestra: 83 de 83 paginas sin
#  formulario), y la puerta pedia --aun-asi en cada subida. Las paginas leidas no
#  bastan para afirmarlo (un --max-urls las recorta), pero el ARBOL entero si:
#  se lee cada .html, .htm, .php y .js que se subiria, sin las carpetas internas
#  (las que empiezan por «_» o «.»). Un <form> o un createElement('form') en
#  cualquiera, y ya no se afirma nada. Ni un <textarea> o un <input> de escribir
#  sueltos: unos campos y un fetch recogen leads sin <form>.
#  Lo que NO cuenta, medido en esa web el mismo dia: el «<form>» de un comentario
#  /* ... */ o <!-- ... --> (decia «el sitio no tiene ni un <form>») y el
#  <textarea> readonly que se crea para copiar al portapapeles. Los comentarios
#  // de linea NO se quitan: cortarian «https://...» y lo que le siga.
#  Devuelve N (paginas del arbol, ninguna con formulario), 0 (hay formulario) o
#  undef (sin --repo o sin paginas: no se puede saber, y sigue NO VERIFICADO).
my @ARBOL_FORM_JS;   # .js del arbol con un <form> en su texto (lo rellena arbol_sin_formulario)
my $ARBOL_FORM_HECHO;
sub arbol_sin_formulario {
    return undef unless defined $opt{repo} && $opt{repo} ne '' && -d $opt{repo};
    my ($paginas, $con) = (0, 0);
    @ARBOL_FORM_JS = ();
    no warnings 'once';
    require File::Find;
    File::Find::find({ no_chdir => 1, wanted => sub {
        my $p = $File::Find::name;
        if (-d $p) {
            my $b = (split m{[\\/]}, $p)[-1];
            $File::Find::prune = 1 if $p ne $opt{repo} && $b =~ /^(?:[._]|node_modules$|vendor$)/;
            return;
        }
        return unless $p =~ /\.(?:html?|php|js)$/i;
        open(my $fh, '<', $p) or return;
        local $/; my $t = <$fh> // ''; close $fh;
        $paginas++ if $p =~ /\.(?:html?|php)$/i;
        $t =~ s{/\*.*?\*/}{ }gs;
        $t =~ s{<!--.*?-->}{ }gs;
        # Un formulario no siempre es un <form>: unos campos sueltos y un fetch
        # recogen leads igual. Cuenta tambien cualquier <textarea> y cualquier
        # <input> de escribir (sin type, o text/email/tel/number/url/date/password);
        # no cuentan los file, hidden, checkbox, radio, search ni botones.
        my $creado = 0;
        while ($t =~ /createElement\(\s*['"](form|input|textarea)['"]\s*\)(.{0,240})/gis) {
            my ($que, $tras) = (lc $1, $2);
            next if $que ne 'form' && $tras =~ /readonly/i;   # el de copiar al portapapeles
            $creado = 1; last;
        }
        $con++ if $creado
               || $t =~ /<form\b/i
               || $t =~ /<textarea\b(?![^>]*\breadonly\b)/i
               || $t =~ /<input\b(?![^>]*\btype\s*=)[^>]*>/i
               || $t =~ /<input\b[^>]*\btype\s*=\s*["']?(?:text|email|tel|number|url|date|password)\b/i;
        if ($p =~ /\.js$/i && $t =~ /<form\b|createElement\(\s*['"]form['"]/i) {
            (my $rel = substr($p, length $opt{repo})) =~ s{\\}{/}g;
            $rel =~ s{^/*}{/};
            push @ARBOL_FORM_JS, $rel;
        }
    }}, $opt{repo});
    @ARBOL_FORM_JS = sort @ARBOL_FORM_JS;
    $ARBOL_FORM_HECHO = 1;
    return undef unless $paginas;
    return $con ? 0 : $paginas;
}

# ── UNA WEB SIN CAMPAÑAS DE ADS · 6-nov-2026 · D-063 ────────────────────────
#  MED-13 pedia una conversion en la interfaz de Ads, y una web con GA4 y sin
#  campañas no la tiene nunca: no hay forma honesta de firmarlo, y paraba tres
#  webs. La web lo declara en <repo>/_deploy/deploy.conf con SIN_ADS="<motivo>"
#  (o NO_ADS), y entonces MED-13 se mide en GA4. La declaracion se comprueba
#  contra el arbol: una etiqueta de Ads fuera de un comentario la desmiente.
#  Una etiqueta de Ads DENTRO del contenedor de GTM no se ve desde el arbol.
sub conf_de_subida {       # <claves...> -> el valor de la primera que este, o undef
    my @claves = @_;
    return undef unless defined $opt{repo} && $opt{repo} ne '' && -f "$opt{repo}/_deploy/deploy.conf";
    open(my $fh, '<:encoding(UTF-8)', "$opt{repo}/_deploy/deploy.conf") or return undef;
    my %v;
    while (my $l = <$fh>) {
        next if $l =~ /^\s*#/;
        $v{$1} = $3 if $l =~ /^\s*(?:export\s+)?([A-Z_][A-Z0-9_]*)=(["']?)(.*?)\2\s*(?:#.*)?$/;
    }
    close $fh;
    for my $k (@claves) { return $v{$k} if defined $v{$k} }
    return undef;
}
sub arbol_con_ads {        # -> '' (ninguna), «/ruta: lo que lleva», o undef sin --repo
    return undef unless defined $opt{repo} && $opt{repo} ne '' && -d $opt{repo};
    my $hay = '';
    no warnings 'once';
    require File::Find;
    File::Find::find({ no_chdir => 1, wanted => sub {
        return if $hay ne '';
        my $p = $File::Find::name;
        if (-d $p) {
            my $b = (split m{[\\/]}, $p)[-1];
            $File::Find::prune = 1 if $p ne $opt{repo} && $b =~ /^(?:[._]|node_modules$|vendor$)/;
            return;
        }
        return unless $p =~ /\.(?:html?|php|js)$/i;
        open(my $fh, '<', $p) or return;
        local $/; my $t = <$fh> // ''; close $fh;
        $t =~ s{/\*.*?\*/}{ }gs;
        $t =~ s{<!--.*?-->}{ }gs;
        if ($t =~ /(\bAW-\d{6,}\b|googleadservices\.com|googleads\.g\.doubleclick\.net)/) {
            my $lleva = $1;    # antes de las sustituciones de abajo: cada una que casa borra $1
            (my $rel = substr($p, length $opt{repo})) =~ s{\\}{/}g;
            $rel =~ s{^/*}{/};
            $hay = "$rel: $lleva";
        }
    }}, $opt{repo});
    return $hay;
}

# ── LA PIEZA QUE PONE LA MEDICION · 3-dic-2026 · P-20261203-4 ────────────────
#  MED-13 pide que UNA conversion haya llegado. Cuando la pieza que se sube es
#  la que pone la etiqueta (el GTM, el AW- o el G- de una landing), esa
#  conversion no puede existir antes de subirla: el gate pedia lo que la propia
#  pieza iba a crear, y la puerta no la dejaba pasar. Caso: una landing de
#  invierno con `GTM_ID = ''` en produccion y el id en el arbol, un «bloquea»
#  que vencio sin servir (t-20261202-pg7m4x). Ahora, en modo candidato, se
#  comparan los ids de medicion de cada fichero del arbol con el MISMO fichero
#  servido en produccion. Si el arbol trae uno que produccion no sirve, MED-13
#  es la pregunta de DESPUES (nv_cand): no para la subida, sale en el recibo y
#  se mide y firma despues de subir, con fecha. En cuanto produccion lo sirve,
#  MED-13 vuelve a ser lo de siempre: no hay forma de saltarselo dos veces.
#  Produccion se pide DIRECTAMENTE (no por `fetch`, que en candidato va al
#  servidor local). QA_PRODUCCION_DIR, solo para la bateria: un directorio que
#  hace de produccion (fichero que falta = 404).
sub trae_produccion {      # <ruta> -> (codigo, cuerpo); codigo 0 si no se pudo pedir
    my ($rel) = @_;
    if (defined $ENV{QA_PRODUCCION_DIR} && $ENV{QA_PRODUCCION_DIR} ne '') {
        my $f = "$ENV{QA_PRODUCCION_DIR}$rel";
        return (404, '') unless -f $f;
        open(my $fh, '<', $f) or return (0, '');
        local $/; my $t = <$fh> // ''; close $fh;
        return (200, $t);
    }
    (my $u = $rel) =~ s{/index\.html?$}{/}i;
    my @cmd = ('curl', '-sSL', '--max-time', '20', '-A', $UA, '-w', "\n%{http_code}", "$ROOT$u");
    my $out = '';
    if (open my $ph, '-|', @cmd) { local $/; $out = <$ph> // ''; close $ph }
    return (0, '') unless $out =~ s/\n(\d{3})\z//;
    return ($1 + 0, $out);
}
sub medicion_que_pone_la_pieza {   # -> '' (ninguna), «/ruta: ID, …», o undef si no se puede medir
    return undef unless $CAND_ON && !$opt{'sin-red'} && defined $opt{repo} && $opt{repo} ne '' && -d $opt{repo};
    my %ids;               # ruta -> [ids]
    no warnings 'once';
    require File::Find;
    File::Find::find({ no_chdir => 1, wanted => sub {
        my $p = $File::Find::name;
        if (-d $p) {
            my $b = (split m{[\\/]}, $p)[-1];
            $File::Find::prune = 1 if $p ne $opt{repo} && $b =~ /^(?:[._]|node_modules$|vendor$)/;
            return;
        }
        return unless $p =~ /\.(?:html?|php|js)$/i;
        open(my $fh, '<', $p) or return;
        local $/; my $t = <$fh> // ''; close $fh;
        $t =~ s{/\*.*?\*/}{ }gs;
        $t =~ s{<!--.*?-->}{ }gs;
        my %v; $v{$1} = 1 while $t =~ /\b(GTM-[A-Z0-9]{5,9}|AW-\d{6,}|G-[A-Z0-9]{8,12})\b/g;
        delete $v{$_} for grep { /^(?:GTM|G)-X+$/ } keys %v;    # los de ejemplo
        return unless %v;
        (my $rel = substr($p, length $opt{repo})) =~ s{\\}{/}g;
        $rel =~ s{^/*}{/};
        $ids{$rel} = [sort keys %v];
    }}, $opt{repo});
    # Un id es NUEVO solo si produccion no lo sirve en NINGUNO de los ficheros mirados: una pagina nueva (404 arriba) con el
    # GTM de siempre no pone la medicion, y si contara, MED-13 se saltaria en cada subida que anade una pagina.
    my (%servido, %del);
    my $n = 0;
    for my $rel (sort keys %ids) {
        last if ++$n > 40;
        my ($code, $body) = trae_produccion($rel);
        return undef unless $code == 200 || $code == 404 || $code == 410;   # sin respuesta no es «no lo sirve»
        $del{$rel} = 1;
        next unless $code == 200;
        for my $id (@{$ids{$rel}}) { $servido{$id} = 1 if index($body, $id) >= 0 }
    }
    my @nuevas;
    for my $rel (sort keys %del) {
        my @faltan = grep { !$servido{$_} } @{$ids{$rel}};
        push @nuevas, "$rel: " . join(', ', @faltan) if @faltan;
    }
    return join(' · ', @nuevas);
}

# ── EL FORMULARIO QUE CREA EL JS · 5-nov-2026 ────────────────────────────────
#  Una tienda nuestra monta su formulario de leads dentro de su configurador
#  (`<form class="...">` en una cadena de su JS, que la pagina inserta al elegir
#  el producto). Ninguna pagina servida trae un <form>, asi que A11Y-09/10/11 y
#  MED-09/10/11 salian NO VERIFICADO en cada recibo, con el formulario entero
#  escrito en el JS: el autocomplete, la region viva, el cepo, el boton que se
#  deshabilita y el destino del envio. Eran seis preguntas con la respuesta
#  delante.
#  Ahora, si ninguna pagina leida trae un <form>, se miran los scripts de esas
#  paginas (los PROPIOS y los que van en linea: los mismos que `trozos_de_script`
#  da a MEDICION) y el primero que trae el marcado entero, de <form a </form>,
#  es el formulario. Se mide con las MISMAS reglas que uno servido. Lo que se lee
#  es lo que `fetch` trae: en candidato el ARBOL, en red lo SERVIDO.
#  Lo que NO entra, y sigue NO VERIFICADO diciendo por que:
#   · un form hecho con createElement (no hay marcado que leer);
#   · un <form> sin su </form> en el mismo texto (va a trozos: se leeria a medias);
#   · un .js con <form> que ninguna pagina leida carga: un fichero que no se
#     carga no recoge nada, y medirlo seria aprobar lo que no se sirve.
#  Devuelve { pagina, cuerpo, marcado, js, txt, n } o { n, nota } sin marcado.
my $FORM_JS;
sub formulario_del_js {
    return $FORM_JS if $FORM_JS;
    my @contacto = sort { length($a) <=> length($b) or $a cmp $b }
                   grep {  m{/(contact|contacto|kontakt)} } @PAGES;
    my @resto    = sort { length($a) <=> length($b) or $a cmp $b }
                   grep { !m{/(contact|contacto|kontakt)} } @PAGES;
    my %visto;
    my @cand = grep { !$visto{$_}++ } (@contacto, @resto);
    my $a_trozos = '';
    for my $u (@cand) {
        my $cuerpo = sin_com(fetch($u)->{body} // '');
        my @js = js_de_la_pagina($u, $cuerpo);
        my $todo = join "\n", map { $_->{txt} } @js;
        for my $x (@js) {
            next unless $x->{txt} =~ /<form\b/i;
            if ($x->{txt} =~ /(<form\b.*?<\/form\s*>)/is) {
                return $FORM_JS = { pagina => $u, cuerpo => $cuerpo, marcado => $1,
                                    js => $x->{donde}, txt => $x->{txt}, todo => $todo,
                                    n => scalar @cand };
            }
            $a_trozos ||= $x->{donde};
        }
    }
    my $nota = '';
    if ($a_trozos ne '') {
        $nota = "$a_trozos trae un <form> sin su </form> en el mismo texto: va a trozos y se leeria a medias";
    } else {
        arbol_sin_formulario() unless $ARBOL_FORM_HECHO;
        $nota = 'el arbol lo crea en el JS ('.join(', ', @ARBOL_FORM_JS[0 .. ($#ARBOL_FORM_JS < 2 ? $#ARBOL_FORM_JS : 2)])
              .'), pero ninguna pagina leida trae el marcado entero: o se hace con createElement, o lo carga una pagina que no se leyo'
            if @ARBOL_FORM_JS;
    }
    return $FORM_JS = { n => scalar @cand, nota => $nota };
}

# js_de_la_pagina(url, html_sin_comentarios): el JavaScript que esa pagina
#   ejecuta y es suyo, en orden: sus <script> en linea y propios
#   (`trozos_de_script`) y, detras, los MODULOS que importan, siguiendo cada
#   `import ... from './x.js'`, `export ... from`, `import './x.js'` e
#   `import('./x.js')` con ruta relativa o desde la raiz. Una pagina que carga
#   `<script type="module">import {...} from './js/configurator.js'</script>`
#   no tiene ningun src: sin seguir los import, su formulario no existia
#   (medido en una tienda nuestra el 5-nov-2026: 11 paginas leidas, 0 formularios,
#   y el formulario entero en un modulo importado). Un especificador sin ruta
#   (`'lit'`) es de un paquete: no es de la pagina y no se sigue.
#   Cada uno: { donde, txt } y, para quien necesite saber CUANDO corre (MED-02):
#     linea     1 si es un <script> en linea (su texto ya esta en el HTML)
#     trozo     el <script> de la pagina, con su doc/async/defer (los de arriba)
#     importado 1 si llego por un import; `via` dice quien lo importo
#     url       el fichero (normalizado), '' en linea
#     hijos     [url, dinamico] de cada import interno que escribe, tambien los
#               ya vistos: con ellos se sabe desde que <script> se llega a cada
#               modulo, y si solo por un import() dinamico.
#   Tope de 40 ficheros por pagina.
sub js_de_la_pagina {
    my ($pag, $html) = @_;
    my (@cola, @r, %visto);
    for my $x (trozos_de_script($pag, $html)) {
        next unless $x->{propio} || $x->{src} eq '';
        next if $x->{src} ne '' && $visto{$x->{src}}++;
        push @cola, { base => ($x->{src} eq '' ? base_ef($pag) : $x->{src}),
                      donde => ($x->{src} eq '' ? 'un <script> en linea' : ruta_corta($x->{src})),
                      txt => $x->{txt}, trozo => $x, linea => ($x->{src} eq '' ? 1 : 0),
                      importado => 0, url => $x->{src}, via => '', hijos => [] };
    }
    while (my $m = shift @cola) {
        push @r, $m;
        last if @r >= 40;
        my @spec;
        while ($m->{txt} =~
            /\b(?:import|export)\b[^'";]*?\bfrom\s*['"]([^'"]+)['"]|\bimport\s*['"]([^'"]+)['"]|\bimport\(\s*['"]([^'"]+)['"]\s*\)/g) {
            push @spec, defined $1 ? [$1, 0] : defined $2 ? [$2, 0] : [$3, 1];
        }
        for my $sp (@spec) {
            my ($s, $din) = @$sp;
            next unless $s =~ m{^(?:\.{1,2}/|/)};
            my $a = abs_url($s, $m->{base}) or next;
            # abs_url pega `./x.js` tal cual: se quitan los «.» y «..» del camino
            # para que /js/./config.js y /js/config.js sean el mismo fichero.
            if (my ($ori, $cam, $q) = $a =~ m{^(https?://[^/]+)(/[^?#]*)(.*)\z}s) {
                my @seg;
                for my $p (split m{/}, $cam, -1) {
                    if ($p eq '..') { pop @seg if @seg > 1 } elsif ($p ne '.') { push @seg, $p }
                }
                $a = $ori . join('/', @seg) . $q;
                $a = "$ori/" if $a eq $ori;
            }
            next unless is_internal($a);
            push @{ $m->{hijos} }, [$a, $din];
            next if $visto{$a}++;
            my $r = fetch($a);
            next unless $r->{code} == 200 && ($r->{ctype} // '') !~ /html/i
                     && ($r->{body} // '') !~ /\A\s*</;
            push @cola, { base => $a, donde => ruta_corta($a), txt => js_sin_com($r->{body}),
                          importado => 1, url => $a, via => $m->{donde}, linea => 0, hijos => [] };
        }
    }
    return @r;
}

# registros_de_subida(repo): las huellas que la puerta guardo al subir, en este checkout y en sus worktrees, de la mas nueva
#   a la mas vieja: { fecha, sello (la escribio la puerta dentro), de (carpeta), h => { ruta => md5_8 } }. Sin fecha dentro
#   (subidas anteriores al 30-dic-2026) vale la del fichero. Solo si repo es la raiz de su git: un fixture que vive dentro
#   de otro repo leeria los worktrees de ese otro.
sub registros_de_subida {
    my ($repo) = @_;
    my @arb = ($repo);
    if (-e "$repo/.git" && open my $ph, '-|', 'git', '-C', $repo, 'worktree', 'list', '--porcelain') {
        while (my $l = <$ph>) { $l =~ s/[\r\n]+\z//; push @arb, $1 if $l =~ /^worktree (.+)/ }
        close $ph;
    }
    my (@r, %visto);
    for my $d (@arb) {
        my $f = "$d/_deploy/.desplegado-huellas.txt";
        open my $fh, '<:raw', $f or next;
        my $t = do { local $/; <$fh> // '' }; close $fh;
        next unless $t =~ /^# huellas-v2 / && !$visto{ md5_hex($t) }++;
        my %h; $h{$2} = $1 while $t =~ /^([0-9a-f]{8}) \d+ (.+?)\r?$/mg;
        next unless %h;
        my ($sello) = $t =~ /^# subida (\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d)/m;
        my @m = localtime((stat $f)[9]);
        (my $de = $d) =~ s{.*[/\\]}{};
        push @r, { sello => $sello ? 1 : 0, de => $de, h => \%h,
                   fecha => $sello // sprintf('%04d-%02d-%02dT%02d:%02d:%02d', $m[5]+1900, $m[4]+1, @m[3,2,1,0]) };
    }
    return sort { $b->{fecha} cmp $a->{fecha} } @r;
}

# receptor_de_plataforma(cuerpo, <form ...>, action absoluto): el nombre de la
#   plataforma si el formulario va al receptor que ella atiende, o ''.
#   5-nov-2026 · Una tienda Shopify daba FALLO de MED-10: su formulario de
#   boletin va por POST a /contact (form_type=customer), y Shopify contesta 404
#   a un GET a esa ruta por diseño. Se reconoce por las TRES cosas a la vez: la
#   pagina es de Shopify (window.Shopify / Shopify.shop / cdn.shopify.com), el
#   formulario es POST con el form_type de contacto o de boletin, y el action es
#   /contact del mismo dominio (con o sin prefijo de idioma, /es o /en-us). Un
#   tema que manda a otra ruta (/contacto) no la atiende nadie y sigue en FALLO.
sub receptor_de_plataforma {
    my ($cb, $fo, $a) = @_;
    return '' unless $cb =~ /\bwindow\.Shopify\b|\bShopify\.shop\b|cdn\.shopify\.com/;
    return '' unless lc(attr($fo, 'method') // '') eq 'post';
    my $i = index($cb, $fo);
    return '' if $i < 0;
    my $j = index($cb, '</form>', $i);
    my $blk = substr($cb, $i, ($j < 0 ? length($cb) : $j) - $i);
    my ($ft) = $blk =~ /<input\b[^>]*\bname\s*=\s*["']form_type["'][^>]*\bvalue\s*=\s*["']([a-z_]+)["']/i;
    ($ft) = $blk =~ /<input\b[^>]*\bvalue\s*=\s*["']([a-z_]+)["'][^>]*\bname\s*=\s*["']form_type["']/i unless defined $ft;
    return '' unless defined $ft && $ft =~ /^(contact|customer)$/;
    return '' unless is_internal($a);
    my ($ruta) = $a =~ m{^[a-z]+://[^/]+([^?#]*)}i;
    return '' unless ($ruta // '') =~ m{^(?:/[a-z]{2}(?:-[a-z]{2})?)?/contact/?$}i;
    return "Shopify, form_type=$ft";
}

# receptor_del_js(form_js, mas_js): a donde envia el JS un formulario sin action.
#   Busca el manejador de submit (addEventListener('submit'...) u onsubmit) y,
#   DESPUES de el, el primer fetch( / sendBeacon( / .open('POST', . Si el destino
#   es una cadena, es ese; si es un nombre (CONFIG.LEAD_ENDPOINT), se busca su
#   valor -`LEAD_ENDPOINT: '/api/lead'`- en los scripts propios de la pagina.
#   Devuelve (destino, expresion): destino '' si no se resuelve; expresion ''
#   si no hay manejador de submit que envie nada.
sub receptor_del_js {
    my ($txt, $mas) = @_;
    return ('', '') unless $txt =~ /addEventListener\(\s*['"]submit['"]|\bonsubmit\s*=/gi;
    my $desde = pos($txt);
    my $tras = substr($txt, $desde);
    my ($expr) = $tras =~ /(?:\bfetch|\bsendBeacon)\(\s*([^,)]+?)\s*[,)]/i;
    ($expr) = $tras =~ /\.open\(\s*['"]POST['"]\s*,\s*([^,)]+?)\s*[,)]/i unless defined $expr;
    return ('', '') unless defined $expr && $expr ne '';
    return ($1, $expr) if $expr =~ /^['"`]([^'"`\$]+)['"`]$/;
    if ($expr =~ /^[A-Za-z_\$][\w\$]*(?:\.[A-Za-z_\$][\w\$]*)*$/) {
        my ($nombre) = $expr =~ /([A-Za-z_\$][\w\$]*)$/;
        for my $t ($txt, $mas // '') {
            return ($1, $expr) if $t =~ /\b\Q$nombre\E\s*[:=]\s*['"`]([^'"`\$\s]+)['"`]/;
        }
    }
    return ('', $expr);
}

# ancestro_oculto(fuente, posicion): ¿hay un elemento ABIERTO con
#   aria-hidden="true" antes de esa posicion? Un cepo dentro de un
#   <p aria-hidden="true"> esta oculto al lector de pantalla igual que si lo
#   llevara el propio campo (el arbol de accesibilidad hereda el aria-hidden).
#   Un elemento ya cerrado antes del campo (un icono <svg aria-hidden>) no cuenta,
#   ni uno vacio (img, input...), que no puede contener nada.
sub ancestro_oculto {
    my ($src, $pos) = @_;
    my $antes = substr($src, 0, $pos);
    while ($antes =~ /<([a-z][a-z0-9-]*)\b[^>]*\baria-hidden\s*=\s*["']?true\b[^>]*>/gi) {
        my $tag = lc $1;
        next if $tag =~ /^(?:img|input|br|hr|meta|link|source|wbr|area|col|embed|track)$/;
        my $resto  = substr($antes, pos($antes));
        my $abre   = () = $resto =~ /<\Q$tag\E\b/gi;
        my $cierra = () = $resto =~ /<\/\Q$tag\E\s*>/gi;
        return 1 if $cierra <= $abre;
    }
    return 0;
}

# =============================================================================
#  6 · LENTE 3 · ACCESIBILIDAD
#     Procedencia: G2 · G8 · X7 · PC8 · PC13 · sospecha de metodo (44x44)
# =============================================================================
sub lente_a11y {
    unless ($NET_OK) {
        nv(lente=>'ACCESIBILIDAD', id=>'A11Y-00', titulo=>'la lente entera', umbral=>'requiere red',
           proc=>'qa-maestro', hacer=>'sin descarga no hay HTML que leer');
        return;
    }
    my $u = $URLS[0];
    my $h = sin_com(fetch($u)->{body});

    # 🔴 ARREGLO 0.3 · LA LOTERIA DEL ORDEN.
    #    Esta lente empezaba con `my $u = $URLS[0]` y no volvia a mirar ninguna
    #    otra pagina. Experimento reproducible, las MISMAS dos URLs, cambiando
    #    solo el orden:
    #        home primero    -> [FALLO] A11Y-08 saltos de nivel de titular
    #        /tarot/ primero -> [PASA ] A11Y-08 jerarquia sin saltos
    #    Y en site-c: 1 URL -> A11Y-08 FALLO · 25 URLs -> A11Y-08 PASA.
    #    Ampliar la cobertura APAGABA un fallo real, que es la peor direccion
    #    posible del error. Ahora se AGREGA sobre @PAGES: un id, un veredicto,
    #    y la lista de paginas que lo incumplen. El resultado no depende del
    #    orden porque no depende de la primera.
    my @vistas = @PAGES;
    my (@sin_lang, @sin_skip, @svg_mal, @mudos, @main_mal, @saltos_pag, @no_leidas, @leidas);
    my $n_svg_mal = 0;
    for my $p (@vistas) {
        my $r = fetch($p);
        if ($r->{code} != 200 || $r->{body} !~ /</) { push @no_leidas, "$p (HTTP $r->{code})"; next }
        push @leidas, $p;
        my $hp = sin_com($r->{body});

        # A11Y-01 · lang
        my ($html_tag) = $hp =~ /(<html\b[^>]*>)/i;
        my $lang = $html_tag ? attr($html_tag,'lang') : undef;
        push @sin_lang, $p unless $lang && $lang =~ /^[a-z]{2}/i;

        # A11Y-02 · enlace de salto (arreglo 0.5b, ver abajo)
        push @sin_skip, $p unless tiene_skip_link($hp);

        # A11Y-05 · SVG decorativo sin marcar
        my $nsvg = 0;
        for my $s ($hp =~ /(<svg\b[^>]*>)/gi) { $nsvg++ unless $s =~ /aria-hidden|role=["']img["']|aria-label/i }
        if ($nsvg) { push @svg_mal, "$p ($nsvg)"; $n_svg_mal += $nsvg }

        # A11Y-06 · enlace/boton sin nombre accesible
        for my $m ($hp =~ m{(<a\b[^>]*>.*?</a>|<button\b[^>]*>.*?</button>)}gsi) {
            my ($open) = $m =~ /^(<[^>]*>)/;
            next if attr($open,'aria-label') || attr($open,'title') || attr($open,'aria-labelledby');
            my $txt = tag_text($m); $txt =~ s/^\s+|\s+$//g;
            # 🔴 14-nov-2026 · UN ENLACE CON SOLO UNA IMAGEN SE LLAMA COMO SU ALT. tag_text quita las etiquetas, y el
            #    alt de un <img> se iba con ellas: las 16 tarjetas del blog de una tienda Shopify (un <a> con un <img alt="…">
            #    dentro) salian mudas, y no lo son (su repo, f7eefc3, _medicion/capa3-20261112/). El nombre se
            #    calcula del contenido, como el navegador: el alt no vacio de un <img> o <area>, el aria-label de un
            #    hijo y el <title> de un <svg>. Un alt="" sigue sin dar nombre (es decorativa).
            if ($txt eq '') {
                my $nombre = 0;
                for my $t ($m =~ /(<(?:img|area)\b[^>]*>)/gi) { my $al = attr($t, 'alt'); $nombre = 1 if defined $al && $al =~ /\S/ }
                my @hijas = $m =~ /(<[a-z][^>]*>)/gi; shift @hijas;    # la primera es la del propio enlace
                for my $t (@hijas) { my $al = attr($t, 'aria-label'); $nombre = 1 if defined $al && $al =~ /\S/ }
                $nombre = 1 if $m =~ m{<title\b[^>]*>\s*[^<\s]}i;
                $txt = 'nombre-del-contenido' if $nombre;
            }
            push @mudos, substr($open,0,70)." <- $p" if $txt eq '';
        }

        # A11Y-07 · un solo <main>
        # 🔴 17-ago-2026 · SIN QUITAR LOS COMENTARIOS, ESTE CHECK ACUSA A QUIEN
        #    HABLA DE EL. Salio escribiendo su propio caso de prueba: el fixture
        #    llevaba un comentario explicando el defecto -«A11Y-07 DOS <main>:
        #    el salto ir-al-contenido deja de ser determinista»- y el gate conto
        #    ESE `<main` como una etiqueta mas. La pagina tenia uno y el gate
        #    decia dos.
        #    Es la misma familia que el mojibake de `_check.sh` marcandose a si
        #    mismo: un barrido que no distingue codigo de prosa acusa a la
        #    documentacion de ser el defecto que documenta.
        (my $hp_sin_com = $hp) =~ s/<!--.*?-->//gs;
        my $nmain = () = $hp_sin_com =~ /<main\b/gi;
        push @main_mal, "$p (hay $nmain)" if $nmain != 1;

        # A11Y-08 · saltos de nivel de titular
        my @lv = map { /<h([1-6])\b/i ? $1 : () } ($hp =~ /(<h[1-6]\b)/gi);
        my @s; my $prev = 0;
        for my $i (0..$#lv) { push @s, "h$prev->h$lv[$i]" if $prev && $lv[$i] > $prev+1; $prev = $lv[$i] }
        push @saltos_pag, "$p (".join(' ', @s).")" if @s;
    }
    # 🔴 Una pagina que no se ha podido leer NO se salta en silencio: si se
    #    saltara, un checkeo agregado sobre CERO paginas saldria por PASA, que es
    #    justo el fallo que este fichero existe para no cometer.
    my $leidas = scalar(@vistas) - scalar(@no_leidas);
    alcance('ACCESIBILIDAD', [@leidas], undef,
            'A11Y-01/02/05/06/07/08 sobre todas las leidas · la PALETA sobre la union de sus hojas · A11Y-09/10/11 la pagina del formulario, la misma que MEDICION (orden fijo, no el de la lista), o el <form> que escribe el JS de una de ellas, siguiendo sus import');
    @no_leidas and nv(lente=>'ACCESIBILIDAD', id=>'A11Y-0x', titulo=>'paginas que no he podido leer',
                      donde=>join(' · ', @no_leidas[0..($#no_leidas>3?3:$#no_leidas)]),
                      ev=>[@no_leidas],
                      dato=>scalar(@no_leidas).' de '.scalar(@vistas),
                      umbral=>'todas las de la lista responden 200 con HTML',
                      proc=>'qa-maestro', hacer=>'lo que no se ha leido no esta medido, y los PASA de esta lente no hablan de ello');
    if (!$leidas) {
        nv(lente=>'ACCESIBILIDAD', id=>'A11Y-00', titulo=>'la lente entera',
           dato=>'0 de '.scalar(@vistas).' paginas legibles',
           umbral=>'al menos una pagina descargable', proc=>'qa-maestro',
           hacer=>'sin una sola pagina leida no hay accesibilidad que medir, y eso NO es un aprobado');
        return;
    }

    @sin_lang ? fallo(lente=>'ACCESIBILIDAD', id=>'A11Y-01', titulo=>'<html> sin lang',
                      donde=>join(' · ', @sin_lang[0..($#sin_lang>2?2:$#sin_lang)]),
                      ev=>[@sin_lang],
                      dato=>scalar(@sin_lang).' de '.scalar(@vistas).' paginas',
                      umbral=>'lang valido', proc=>'WCAG 3.1.1 (A)',
                      hacer=>'sin lang el lector de pantalla lee en el idioma del sistema: un texto en frances leido con voz espanola')
              : pasa(lente=>'ACCESIBILIDAD', id=>'A11Y-01', titulo=>'<html lang>', dato=>scalar(@vistas).' paginas');

    @sin_skip ? fallo(lente=>'ACCESIBILIDAD', id=>'A11Y-02', titulo=>'sin enlace de salto al contenido',
                      donde=>join(' · ', @sin_skip[0..($#sin_skip>2?2:$#sin_skip)]),
                      ev=>[@sin_skip],
                      dato=>scalar(@sin_skip).' de '.scalar(@vistas).' paginas',
                      umbral=>'1 como primer foco · en castellano, frances o portugues tambien cuenta',
                      proc=>'lo hacen 4 de 5 webs · climentmedia 0 de 45 paginas',
                      hacer=>'<a class="skip" href="#main">Saltar al contenido</a> como primer hijo de <body>')
              : pasa(lente=>'ACCESIBILIDAD', id=>'A11Y-02', titulo=>'enlace de salto al contenido', dato=>scalar(@vistas).' paginas');

    # ── A11Y-03/04 · LA PALETA (G2) ─────────────────────────────────────────
    # 🔴 Un fallo de contraste de un TOKEN se reporta como N fallos de pagina.
    #    El arreglo es UNA variable; el informe son 40 lineas. Se mide la paleta.
    my (%vars, %comments, @cssrc);
    if ($opt{css} ne '') { @cssrc = ($opt{css}) }
    else {
        my %ya;
        for my $p (@vistas) {
            my $hp = sin_com(fetch($p)->{body});
            for my $t ($hp =~ /(<link\b[^>]*>)/gi) {
                next unless (attr($t,'rel')//'') =~ /stylesheet/i;
                my $a = abs_url(attr($t,'href'), base_ef($p)) or next;
                next if $a =~ m{^https?://fonts\.(googleapis|gstatic)\.com}i;   # no trae paleta
                push @cssrc, $a unless $ya{$a}++;
            }
        }
    }
    my $css = '';
    for my $c (@cssrc) {
        if ($c =~ m{^https?://}) { my $x = fetch($c); $css .= $x->{body} if $x->{code} == 200 }
        elsif (-f $c) { if (open my $fh,'<:raw',$c) { local $/; $css .= <$fh> // ''; close $fh } }
    }
    # tokens de :root + el comentario que los acompana (X7)
    for my $line (split /\n/, $css) {
        if ($line =~ /(--[\w-]+)\s*:\s*([^;]+);/) {
            my ($n,$v) = ($1,$2); $v =~ s/\s+$//;
            $vars{$n} = $v unless exists $vars{$n};
            $comments{$n} = $1 if $line =~ m{/\*(.*?)\*/};
        }
    }
    if (!%vars) {
        nv(lente=>'ACCESIBILIDAD', id=>'A11Y-03', titulo=>'contraste de la PALETA',
           umbral=>'cada par (fondo, texto) usado en boton o texto >=4,5:1',
           proc=>'G2 · structure-gate.js §4c devuelve #010000 para todo bajo nuestras propias banderas',
           hacer=>'pasar la hoja de tokens con --css URL_O_FICHERO. Sin tokens no hay paleta que medir, y eso no es un aprobado');
    } else {
        # 🔴 Los pares NO se inventan: se leen de las REGLAS que la hoja declara.
        #    La primera version de esto emparejaba cada --X con su --X-foreground
        #    "por convencion", y acusaba a --whatsapp y --success de fallar como
        #    texto sin que nadie los use como texto. Eso es medir mi hipotesis,
        #    no el hecho: la regla de la casa dice que antes de barrer se abren
        #    dos ficheros y se mira como escriben eso de verdad. Aqui se hace
        #    solo: se recorre cada regla que declara COLOR y FONDO a la vez —que
        #    es exactamente lo que resolveria el navegador— y se mide ese par.
        my $sincom = $css; $sincom =~ s{/\*.*?\*/}{}gs;

        # ── 1) EL FONDO DE LA PAGINA, LEIDO. NO ASUMIDO (arreglo 0.1) ───────
        my ($bg_pagina, $bg_crudo) = fondo_de_pagina($sincom, \%vars);

        # ── 2) Mapa de fondos declarados, para resolver el de un ANCESTRO ───
        #    `.cta-band p { color:#c5d2df }` no dice su fondo: lo pone
        #    `.cta-band { background: linear-gradient(...) }`. Heredar ahi el
        #    fondo de la pagina es el MISMO error que asumir blanco, un nivel
        #    mas abajo. Se busca el fondo del ancestro en la propia hoja.
        my (%BG_SEL, %BG_ULT);
        {
            my $cp = $sincom;
            while ($cp =~ /([^{}]*)\{([^{}]*)\}/g) {
                my ($sel, $body) = ($1, $2);
                my ($bv) = $body =~ /background(?:-color)?\s*:\s*([^;]+)/;
                next unless defined $bv;
                for my $s (split /\s*,\s*/, $sel) {
                    $s =~ s/^\s+|\s+$//g; next if $s eq '' || $s =~ /^[\@]/;
                    # ⚠️ Un ::before con `background` es una LINEA decorativa, no
                    #    el fondo del elemento. Tomarlo por fondo hizo que
                    #    `.or-divider` se midiera contra el gris de su propia
                    #    rayita: 2,56:1 inventado.
                    next if $s =~ /::/;
                    # ⚠️ Y el fondo de un ESTADO no es el fondo en reposo. Con
                    #    `.cc__link{background:none}` + `.cc__link:hover{...}`
                    #    la clase parecia tener «2 fondos distintos» y el par se
                    #    declaraba no medible: eso APAGABA su 4,11:1, que es real.
                    next if $s =~ /:(hover|focus|focus-visible|active|checked|visited|target)\b/;
                    push @{ $BG_SEL{$s} }, $bv;
                    my @p = grep { length } split /\s*(?:>|\s)\s*/, $s;
                    next unless @p;
                    (my $ult = $p[-1]) =~ s/:{1,2}[\w-]+(\([^)]*\))?//g;   # sin pseudo
                    # ⚠️ Y SOLO por clase o id. Indexar por el nombre del
                    #    elemento (`li`, `p`, `svg`) empareja cualquier cosa con
                    #    cualquier cosa: `.about-facts li` salio medido contra el
                    #    naranja de una lista que no tiene nada que ver (1,01:1).
                    push @{ $BG_ULT{$ult} }, $bv if $ult =~ /^[.#][\w-]+$/;
                }
            }
        }
        # Resuelve una lista de valores a UN color, o dice por que no puede.
        my $unico = sub {
            my ($lista) = @_;
            return (undef,'') unless $lista && @$lista;
            my (%d, $ok);
            for my $v (@$lista) {
                my $c = css_rgba($v, \%vars);
                if (!$c) { return (undef,'no resoluble (degradado o imagen)') }
                my $op = componer($c, $bg_pagina);
                return (undef,'translucido sin fondo de pagina conocido') unless $op;
                $d{ sprintf('%02x%02x%02x', @$op) } = $op; $ok = $op;
            }
            return (undef,'la hoja le da '.scalar(keys %d).' fondos distintos') if keys(%d) > 1;
            return ($ok,'');
        };
        # Un componente de selector (clase o id) -> el fondo que le pinta la hoja.
        # Incluye la convencion BEM que usan las cinco hojas: `.lightbox__close`
        # vive dentro de `.lightbox`, y `.lightbox` SI declara su fondo. Sin
        # esto, el boton de cerrar del visor se media contra el lienzo de la
        # pagina (1,05:1) en vez de contra el velo oscuro que tiene detras.
        my $por_clase = sub {
            my ($k) = @_;
            return () unless defined $k && $k =~ /^[.#][\w-]+$/;
            if ($BG_ULT{$k}) { my ($c,$w) = $unico->($BG_ULT{$k}); return ($c,$w,"por $k") }
            if ($k =~ /^\.([\w-]+)__[\w-]+$/ && $BG_ULT{".$1"}) {
                my ($c,$w) = $unico->($BG_ULT{".$1"}); return ($c,$w,"bloque .$1");
            }
            return ();
        };
        # SOLO ancestros: nunca el propio elemento. Es lo que hay DEBAJO de el, y
        # por eso sirve tambien para componer su propio fondo translucido.
        my $solo_ancestros = sub {
            my ($sel) = @_;
            my @p = grep { length } split /\s*(?:>|\s)\s*/, $sel;
            for (my $i = $#p-1; $i >= 0; $i--) {                 # del mas cercano al mas lejano
                my $pref = join ' ', @p[0..$i];
                if ($BG_SEL{$pref}) { my ($c,$w) = $unico->($BG_SEL{$pref}); return ($c,$w,"ancestro $pref") }
                (my $ult = $p[$i]) =~ s/:{1,2}[\w-]+(\([^)]*\))?//g;
                my @r = $por_clase->($ult);
                return ($r[0], $r[1], "ancestro $r[2]") if @r;
            }
            if (@p) {                                            # BEM: el bloque del propio elemento
                (my $ult = $p[-1]) =~ s/:{1,2}[\w-]+(\([^)]*\))?//g;
                if ($ult =~ /^\.([\w-]+)__[\w-]+$/ && $BG_ULT{".$1"}) {
                    my ($c,$w) = $unico->($BG_ULT{".$1"}); return ($c,$w,"bloque .$1");
                }
            }
            return (undef,'','');
        };
        my $fondo_heredado = sub {
            my ($sel) = @_;
            my @r = $solo_ancestros->($sel);
            return @r if defined $r[0] || $r[1];
            # el propio elemento, pintado por una regla con mas contexto:
            # `.result--catalog .result__banner { background: ... }` para
            # `.result__banner { color:#fff }`
            my @p = grep { length } split /\s*(?:>|\s)\s*/, $sel;
            if (@p) {
                (my $ult = $p[-1]) =~ s/:{1,2}[\w-]+(\([^)]*\))?//g;
                my @s = $por_clase->($ult);
                return ($s[0], $s[1], $s[2]) if @s;
            }
            return (undef,'','');
        };

        my (@pares, %vistos, @no_medibles);
        while ($sincom =~ /([^{}]*)\{([^{}]*)\}/g) {
            my ($sel, $body) = ($1, $2);
            $sel =~ s/^\s+|\s+$//g;
            next if $sel =~ /^[\@:]/ || $sel eq '';        # @font-face, :root, @media...
            next if $sel =~ /::(before|after|selection)/;   # pseudo-elementos decorativos
            my ($cv) = $body =~ /(?:^|;|\s)color\s*:\s*([^;]+)/;
            my ($bv) = $body =~ /background(?:-color)?\s*:\s*([^;]+)/;
            next unless defined $cv;
            my $fg_a = css_rgba($cv, \%vars) or next;      # gradiente/currentColor => no medible
            my $bgc;                                        # fondo OPACO sobre el que se pinta
            my $origen_bg;
            my $b_propio = defined $bv ? css_rgba($bv, \%vars) : undef;
            if (defined $bv && !$b_propio) {
                push @no_medibles, substr($sel,0,52).' (su propio fondo no es un color: degradado o imagen)'; next;
            }
            # Un fondo declarado con alfa CERO (`none`, `transparent`,
            # `rgba(...,0)`) no pinta nada: lo que se ve es el de detras. Se
            # trata igual que si no lo hubiera declarado.
            undef $bv if $b_propio && defined $b_propio->[3] && $b_propio->[3] <= 0.001;
            if (defined $bv) {
                my $b = $b_propio;
                # Un fondo TRANSLUCIDO se compone sobre lo que tiene DEBAJO, que
                # es el ancestro, no el lienzo de la pagina. `.lightbox__close`
                # es rgba(255,255,255,.16) sobre el velo oscuro de `.lightbox`:
                # componerlo sobre el lienzo daba 1,05:1, que no existe.
                my $alfa = defined $b->[3] ? $b->[3] : 1;
                my $debajo = $bg_pagina;
                $origen_bg = 'declarado en la regla';
                if ($alfa < 0.999) {
                    my ($c,$why,$de) = $solo_ancestros->($sel);
                    if ($c) { $debajo = $c; $origen_bg = "translucido sobre $de" }
                }
                $bgc = componer($b, $debajo);
                if (!$bgc) { push @no_medibles, substr($sel,0,52).' (fondo translucido y no se que hay debajo)'; next }
            } else {
                # ⚠️ Una regla de ESTADO que cambia solo el color no dice cual es
                #    su fondo: lo pone la regla hermana del mismo estado. Asumir
                #    el fondo de pagina ahi produjo un falso suspenso real
                #    (.chips--link li:hover a = «1,03:1», que no existe: el
                #    li:hover pinta el fondo).
                if ($sel =~ /:(hover|focus|active|checked|visited)|\[aria-/) {
                    push @{$vistos{__estado}}, substr($sel,0,52); next;
                }
                my ($c,$why,$de) = $fondo_heredado->($sel);
                if ($c) { $bgc = $c; $origen_bg = $de }
                elsif ($why) { push @no_medibles, substr($sel,0,52)." ($why)"; next }
                elsif ($bg_pagina) { $bgc = $bg_pagina; $origen_bg = 'el de la pagina' }
                else { push @no_medibles, substr($sel,0,52).' (no se el fondo de la pagina)'; next }
            }
            my $fg = componer($fg_a, $bgc);
            if (!$fg) { push @no_medibles, substr($sel,0,52).' (texto translucido sin fondo conocido)'; next }
            # texto grande: 3:1 en vez de 4,5:1 (WCAG 1.4.3)
            my ($fs) = $body =~ /font-size\s*:\s*([\d.]+)(rem|px|em)/;
            my $px = defined $fs ? ($2 eq 'px' ? $fs : $fs*16) : 16;
            my $bold = $body =~ /font-weight\s*:\s*(bold|[7-9]00)/ ? 1 : 0;
            my $min = ($px >= 24 || ($px >= 18.66 && $bold)) ? 3.0 : 4.5;
            my $clave = sprintf('%02x%02x%02x-%02x%02x%02x-%s', @$fg, @$bgc, $min);
            next if $vistos{$clave}++;
            push @pares, { nombre=>substr($sel,0,52), a=>$fg, b=>$bgc, min=>$min, de=>$origen_bg };
        }

        # ── 3) CENTINELA · un 1,00:1 es imposible entre colores distintos ───
        #    Si el resolutor devuelve el MISMO color para texto y fondo, no es
        #    que la web sea invisible: es que este instrumento se ha equivocado.
        #    Antes salia como FALLO («.st-live #35d07f sobre #35d07f») y era el
        #    alfa perdido. Se queda como centinela por si vuelve por otra via:
        #    grita, y NO cuenta como defecto de la web.
        my (@malos, @imposibles);
        for my $p (@pares) {
            my $r = contrast($p->{a}, $p->{b});
            my $mismo = (sprintf('%02x%02x%02x',@{$p->{a}}) eq sprintf('%02x%02x%02x',@{$p->{b}})) ? 1 : 0;
            if ($mismo || $r < 1.0005) {
                push @imposibles, sprintf('%s : #%02x%02x%02x sobre #%02x%02x%02x = %.2f:1 (fondo: %s)',
                                          $p->{nombre}, @{$p->{a}}, @{$p->{b}}, $r, $p->{de});
                next;
            }
            push @malos, sprintf('%s : #%02x%02x%02x sobre #%02x%02x%02x = %.2f:1 (necesita %.1f · fondo %s)',
                                 $p->{nombre}, @{$p->{a}}, @{$p->{b}}, $r, $p->{min}, $p->{de}) if $r < $p->{min};
        }
        @imposibles and nv(lente=>'ACCESIBILIDAD', id=>'A11Y-03z', titulo=>'CENTINELA: el instrumento ha devuelto un ratio imposible',
                           donde=>join("\n                 ", @imposibles[0..($#imposibles>3?3:$#imposibles)]),
                           ev=>[@imposibles],
                           dato=>scalar(@imposibles).' pares con ratio 1,00:1',
                           umbral=>'ningun par con dos colores distintos puede dar 1,00:1',
                           proc=>'centinela anadido el 10-ago-2026 · el caso original era `rgba(var(--ok-rgb),.16)` con el alfa tirado, que devolvia el color del texto como fondo',
                           hacer=>'🔴 NO arregles la web por esto: arregla el gate. Estos pares NO cuentan como fallo de contraste');

        if (!$bg_pagina) {
            nv(lente=>'ACCESIBILIDAD', id=>'A11Y-03a', titulo=>'el fondo de la pagina no se ha podido resolver',
               dato=>'la hoja no declara un `body { background: ... }` que este resolutor entienda',
               umbral=>'`body { background: <color> }` resoluble, o medirlo en navegador',
               proc=>'arreglo 0.1 · antes se ASUMIA blanco y eso emitia 12 celdas falsas en climentmedia (fondo real rgb(7,7,8)) y suspendia entera a site-c (oklch(16% ...))',
               hacer=>'pasar la hoja correcta con --css, o medir en navegador. Solo se han medido los pares que declaran su fondo: los demas van en A11Y-03b');
        }

        if (!@pares) {
            nv(lente=>'ACCESIBILIDAD', id=>'A11Y-03', titulo=>'contraste de la PALETA',
               dato=>'la hoja no declara ninguna regla con color y fondo resolubles',
               umbral=>'>=4,5:1 texto normal · >=3:1 texto grande y UI',
               proc=>'G2', hacer=>'medirlo en navegador, o pasar la hoja de tokens correcta con --css. «No medible» no es «aprobado»');
        } elsif (@malos) {
            fallo(lente=>'ACCESIBILIDAD', id=>'A11Y-03', titulo=>'la PALETA no llega a AA',
                  donde=>join("\n                 ", @malos),
                  dato=>scalar(@malos).' pares de '.scalar(@pares)
                        .' · fondo de pagina: '.($bg_crudo ? sprintf('%s = #%02x%02x%02x', $bg_crudo, @$bg_pagina) : 'NO RESUELTO'),
                  umbral=>'>=4,5:1 texto normal · >=3:1 texto grande y elementos de UI (WCAG 1.4.3 / 1.4.11)',
                  proc=>'G2 · el arreglo es UNA variable, no 40 paginas. Calibrado: reproduce el navegador (0,58 -> 4,11 y 4,01; 0,54 -> 4,79)',
                  hacer=>'bajar la luminosidad del token hasta que pase, y VOLVER A CORRER esto. En site-d la tabla es L=0,58 -> 4,02 FALLA · 0,55 -> 4,59 raspando · 0,54 -> 4,79 PASA');
        } else {
            pasa(lente=>'ACCESIBILIDAD', id=>'A11Y-03', titulo=>'la paleta llega a AA',
                 dato=>scalar(@pares).' pares medidos sobre fondo '
                       .($bg_crudo ? sprintf('%s = #%02x%02x%02x', $bg_crudo, @$bg_pagina) : 'declarado en cada regla'));
        }
        {
            my @e = (($vistos{__estado} ? @{$vistos{__estado}} : ()), @no_medibles);
            @e and nv(lente=>'ACCESIBILIDAD', id=>'A11Y-03b', titulo=>'reglas cuyo fondo real no se puede saber leyendo la hoja',
                      donde=>join(' · ', @e[0..($#e>3?3:$#e)]),
                      ev=>[@e],
                      dato=>scalar(@e).' reglas',
                      umbral=>'>=4,5:1 tambien en hover, focus y sobre degradado',
                      proc=>'G2 · asumir el fondo de pagina aqui produjo un falso suspenso de 1,03:1 en site-a que no existe · y «.cta-band p sobre blanco» cuando .cta-band pinta un degradado oscuro',
                      hacer=>'pasar el raton por encima con el inspector abierto, o medirlo con el snippet. Un hover ilegible es un defecto que solo ve quien usa el raton despacio');
        }

        # X7 · el comentario de un color NO es una medicion
        my @mienten;
        for my $tok (sort keys %comments) {
            my $c = css_color($vars{$tok} // '', \%vars) or next;
            my ($dec) = $comments{$tok} =~ /(\d+[.,]\d+)\s*:\s*1/ or next;
            (my $decn = $dec) =~ s/,/./;
            my $ref = $comments{$tok} =~ /blanco|white|fond|background/i
                    ? [255,255,255]
                    : (css_color($vars{'--primary-foreground'} // '#ffffff', \%vars) // [255,255,255]);
            my $real = contrast($c, $ref);
            my $alt  = contrast($c, [255,255,255]);
            # se le concede el mejor de los dos candidatos: acusar por elegir mal
            # la referencia seria acusar al instrumento, no al codigo.
            my $best = abs($real-$decn) < abs($alt-$decn) ? $real : $alt;
            push @mienten, sprintf('%s dice %s:1 y son %.2f:1', $tok, $dec, $best) if abs($best - $decn) > 0.15;
        }
        @mienten ? fallo(lente=>'ACCESIBILIDAD', id=>'A11Y-04', titulo=>'el comentario del color no coincide con el color',
                         donde=>join("\n                 ", @mienten),
                         umbral=>'|comentario - real| <= 0,15',
                         proc=>'X7 · site-a/styles.css:27 dice «4,84:1 sobre blanco» y son 4,11:1 · el CSS de site-d avisa dos lineas antes: «no fiarse de un comentario para un color»',
                         hacer=>'corregir el comentario Y el color. Un comentario falso sobrevive a la migracion y nadie lo vuelve a medir')
                : (%comments ? pasa(lente=>'ACCESIBILIDAD', id=>'A11Y-04', titulo=>'los comentarios de contraste coinciden con el color') : ());
    }

    # A11Y-05 · SVG decorativo sin marcar dentro de enlace o boton (todas)
    @svg_mal ? fallo(lente=>'ACCESIBILIDAD', id=>'A11Y-05', titulo=>'SVG sin aria-hidden ni nombre',
                     donde=>join(' · ', @svg_mal[0..($#svg_mal>2?2:$#svg_mal)]),
                     ev=>[@svg_mal],
                     dato=>"$n_svg_mal SVG en ".scalar(@svg_mal).' de '.scalar(@vistas).' paginas',
                     umbral=>'0 · decorativo => aria-hidden="true"; informativo => role="img" + aria-label',
                     proc=>'lo hacen bien 4 de 5 webs · site-b: 184 SVG sin marcar dentro de enlaces',
                     hacer=>'un SVG sin marcar dentro de un enlace hace que el lector lea el enlace dos veces o no lo lea')
             : pasa(lente=>'ACCESIBILIDAD', id=>'A11Y-05', titulo=>'SVG marcados', dato=>scalar(@vistas).' paginas');

    # A11Y-06 · enlace/boton sin nombre accesible (todas)
    @mudos ? fallo(lente=>'ACCESIBILIDAD', id=>'A11Y-06', titulo=>'enlace o boton sin nombre accesible',
                   donde=>join("\n                 ", @mudos[0..($#mudos>2?2:$#mudos)]),
                   ev=>[@mudos],
                   dato=>scalar(@mudos).' en '.scalar(@vistas).' paginas',
                   umbral=>'0', proc=>'WCAG 4.1.2 (A)',
                   hacer=>'aria-label con lo que HACE, no con lo que es ("Llamar al 91...", no "telefono")')
           : pasa(lente=>'ACCESIBILIDAD', id=>'A11Y-06', titulo=>'todos los controles tienen nombre', dato=>scalar(@vistas).' paginas');

    # A11Y-07 · un solo <main> (todas)
    @main_mal ? fallo(lente=>'ACCESIBILIDAD', id=>'A11Y-07', titulo=>'<main>: no hay exactamente uno',
                      donde=>join(' · ', @main_mal[0..($#main_mal>2?2:$#main_mal)]),
                      ev=>[@main_mal],
                      dato=>scalar(@main_mal).' de '.scalar(@vistas).' paginas',
                      umbral=>'exactamente 1', proc=>'WCAG 1.3.1 · el enlace de salto necesita destino',
                      hacer=>'un solo <main id="main">, y que el skip link apunte ahi')
              : pasa(lente=>'ACCESIBILIDAD', id=>'A11Y-07', titulo=>'un <main>', dato=>scalar(@vistas).' paginas');

    # A11Y-08 · saltos de nivel de titular (todas)
    #  🔴 Este es EL caso de la loteria del orden: medido sobre una sola pagina,
    #     el veredicto cambiaba segun cual fuera la primera de la lista.
    @saltos_pag ? fallo(lente=>'ACCESIBILIDAD', id=>'A11Y-08', titulo=>'saltos de nivel de titular',
                        donde=>join("\n                 ", @saltos_pag[0..($#saltos_pag>3?3:$#saltos_pag)]),
                        ev=>[@saltos_pag],
                        dato=>scalar(@saltos_pag).' de '.scalar(@vistas).' paginas con saltos',
                        umbral=>'0', proc=>'WCAG 1.3.1 · site-d: 10 saltos',
                        hacer=>'los niveles son el indice por el que navega un lector de pantalla: no se saltan para elegir un tamano, se elige el tamano con CSS')
                : pasa(lente=>'ACCESIBILIDAD', id=>'A11Y-08', titulo=>'jerarquia de titulares sin saltos', dato=>scalar(@vistas).' paginas');

    # ── FORMULARIO (G8) ─────────────────────────────────────────────────────
    # 🔴 22-sep-2026 · la pagina la elige `pagina_del_formulario`, la MISMA
    #    funcion que usa MEDICION: antes se empezaba por `$h` -que es la PRIMERA
    #    URL de la lista, no la home- y el DONDE decia la home aunque el
    #    formulario saliera de otra pagina. Ver la cabecera de esa funcion.
    #    La huella sigue identificando algo: `$form_de` es la URL de la que ha
    #    salido el formulario, y nada mas.
    my ($form_de, $form_crudo, $form_cand) = pagina_del_formulario();
    my $formsrc = sin_com($form_crudo);
    # 19-ago-2026 - SIN --contacto, LAS TRES DE ABAJO NO SE EMITIAN. Ni PASA, ni
    #   FALLO, ni NO VERIFICADO: desaparecian del informe. La linea era
    #   `$formsrc = fetch(...)->{body} // $h`, y ese `// $h` sustituia por la
    #   PORTADA -que no tiene formulario- en cuanto la bandera venia vacia, que es
    #   su valor por defecto. Medido en site-c.example: con la bandera A11Y-10
    #   sale FALLO; sin ella el informe baja de 2 fallos a 1 y no dice que falte
    #   nada. El veredicto dependia de que alguien se acordara de una bandera.
    #   Ahora el formulario SE BUSCA entre las paginas ya leidas (fetch cachea, no
    #   cuesta red) y, si no aparece en ninguna, se DICE en vez de callarse.
    # 5-nov-2026 · Y si ninguna lo trae, el que escribe el JS de una de ellas
    #   (`formulario_del_js`): se mide con las mismas reglas que uno servido.
    my $fjs = $form_de eq '' ? formulario_del_js() : {};
    if ($form_de eq '' && $fjs->{marcado}) {
        $form_de = "$fjs->{pagina} (el <form> lo crea $fjs->{js})";
        $formsrc = $fjs->{marcado};
    }
    if ($form_de eq '') {
        my $sin = arbol_sin_formulario();
        for my $f (['A11Y-09','campos con autocomplete'],
                       ['A11Y-10','region viva para los errores del formulario'],
                       ['A11Y-11','honeypot blindado para lector de pantalla']) {
            if ($sin) {
                pasa(lente=>'ACCESIBILIDAD', id=>$f->[0], titulo=>"NO APLICA: $f->[1]",
                     dato=>"el arbol no tiene formulario: 0 <form> y 0 campos de escribir en sus $sin paginas ni en su JS",
                     proc=>'5-nov-2026 · sin formulario, estas tres salian NO VERIFICADO siempre (una web nuestra, 83 de 83 paginas) y la puerta pedia --aun-asi');
                next;
            }
            nv(lente=>'ACCESIBILIDAD', id=>$f->[0], titulo=>$f->[1],
               dato=>'ninguna de las '.$form_cand.' paginas leidas trae un <form>'
                     .($fjs->{nota} ? "; $fjs->{nota}" : ''),
               umbral=>'si el sitio tiene formulario, esto TIENE que medirse: es la unica conversion de la mayoria',
               proc=>'G8 - antes del 19-ago estas tres se saltaban en silencio cuando no habia --contacto',
               hacer=>($fjs->{nota}
                   ? 'el <form> lo crea el JS: si su marcado va entero en una cadena (<form ...>...</form>) de un script que carga una pagina leida, este check lo mide solo; si no, abrirlo en el navegador y medirlo a mano'
                   : 'si hay formulario y no sale aqui, pasar --contacto /ruta/ y volver a correr: el gate no lo esta viendo'));
        }
    }
    if ($formsrc =~ /<form\b/i) {
        my (@sin_ac, $honeypot_ok, $honeypot);
        while ($formsrc =~ /(<input\b[^>]*>|<textarea\b[^>]*>)/gi) {
            my ($inp, $en) = ($1, $-[0]);
            my $type = lc(attr($inp,'type') // 'text');
            next if $type =~ /^(hidden|submit|button|checkbox|radio)$/;
            my $name = lc(attr($inp,'name') // attr($inp,'id') // '');
            # 🔴 17-ago-2026 · EL DETECTOR NO VEIA EL CEPO QUE TENEMOS EN VIVO.
            #    Buscaba `honeypot|hp_|_gotcha|bot-field`, y el de
            #    site-d.example se llama **`website`** -- el nombre clasico
            #    de cepo, precisamente porque parece un campo normal. Resultado:
            #    A11Y-11 no se disparaba NUNCA sobre el unico formulario del
            #    parque que tiene uno, y ese cepo estaba VISIBLE en pantalla.
            #    Se anaden los tres nombres clasicos (`website`, `url`, `fax`) y
            #    el `tabindex=-1`, que es marcado de ocultacion accesible.
            #    Se alinea a proposito con `forms-gate.js` F3: dos gates
            #    que miran lo mismo con dos listas distintas acaban discrepando.
            if ($inp =~ /(honeypot|hp_|_gotcha|bot-field)/i
                || $name =~ /^(website|url|fax)$/
                || $inp =~ /tabindex=["']?-1/i
                || ($inp =~ /style=["'][^"']*(display:\s*none|left:\s*-9)/i)) {
                $honeypot = 1;
                # 5-nov-2026 · el aria-hidden vale en el campo o en un elemento
                #   que lo contiene (`<p aria-hidden="true"><label>...<input>`):
                #   el lector de pantalla no anuncia nada de lo que hay dentro.
                #   Solo en el campo, ese cepo -bien hecho- salia AVISO.
                $honeypot_ok = 1 if ($inp =~ /aria-hidden/i || ancestro_oculto($formsrc, $en))
                                 && $inp =~ /tabindex=["']?-1/i && $inp =~ /autocomplete=["']off/i;
                next;
            }
            next unless $name =~ /(nom|name|mail|tel|phone|apellido|surname|prenom)/;
            push @sin_ac, ($name || substr($inp,0,40)) unless attr($inp,'autocomplete');
        }
        @sin_ac ? fallo(lente=>'ACCESIBILIDAD', id=>'A11Y-09', titulo=>'campos sin autocomplete',
                        donde=>join(' · ', @sin_ac), dato=>scalar(@sin_ac).' campos',
                        umbral=>'given-name / family-name / email / tel en todo campo de identidad',
                        proc=>'G8 · WCAG 1.3.5 (AA) · lo hace bien site-c (3/3); site-a 18 campos sin el, site-d 3',
                        hacer=>'autocomplete="given-name|family-name|email|tel". Ahorra teclear en movil, que es donde llega el lead')
                : pasa(lente=>'ACCESIBILIDAD', id=>'A11Y-09', titulo=>'campos con autocomplete', donde=>$form_de);

        # 16-nov-2026 · CAJA 3. Solo valian aria-live= y role="alert". Pero role="status" y role="log" son
        #   tambien regiones vivas en ARIA (aria-live="polite" implicito), y 6 paginas de formulario de un sitio con
        #   role="status" en su caja de resultado salian FALLO (fixture a11y-role-status). Y al reves: aria-live="off"
        #   pasaba, y "off" es justo NO anunciar (fixture a11y-live-off, que tiene que FALLAR).
        ($formsrc =~ /aria-live=["']?(?:polite|assertive)\b|role=["'](?:alert|status|log)["']/i)
          ? pasa(lente=>'ACCESIBILIDAD', id=>'A11Y-10', titulo=>'region viva para los errores del formulario',
                donde=>$form_de)
          : fallo(lente=>'ACCESIBILIDAD', id=>'A11Y-10', titulo=>'sin region viva para los errores',
                  donde=>$form_de,
                  umbral=>'un contenedor con aria-live="polite" o "assertive", o con role="status", "alert" o "log" (aria-live="off" no anuncia)',
                  proc=>'G8 · 0 en site-d, site-a y site-c',
                  hacer=>'quien no ve la pantalla no se entera de que el formulario ha fallado: se queda esperando');

        if ($honeypot) {
            $honeypot_ok ? pasa(lente=>'ACCESIBILIDAD', id=>'A11Y-11', titulo=>'honeypot accesible', donde=>$form_de)
                         : aviso(lente=>'ACCESIBILIDAD', id=>'A11Y-11', titulo=>'honeypot sin blindar para lector de pantalla',
                                 umbral=>'aria-hidden="true" + tabindex="-1" + autocomplete="off"',
                                 proc=>'buena practica sin documentar: la hacen TRES webs nuestras y no esta escrita en ningun sitio',
                                 hacer=>'sin los tres atributos, un lector de pantalla anuncia el campo trampa y el usuario lo rellena: se le descarta el lead');
        }
    }

    # ── Lo que NO se puede afirmar sin navegador ni sin persona ──────────────
    # Sospecha de metodo: 44x44 es AAA. El criterio AA aplicable (2.5.8, 24x24)
    # lo pasan las cinco webs. NO se promueve a fallo: seria acusar por un
    # criterio que no aplica.
    aviso(lente=>'ACCESIBILIDAD', id=>'A11Y-12', titulo=>'tamano tactil: 44x44 es AAA, NO es fallo',
          umbral=>'AA = 24x24 (WCAG 2.2 SC 2.5.8) con la excepcion de espaciado · 44x44 es solo referencia',
          proc=>'sospecha de metodo de la sintesis: sin implementar la excepcion de espaciado salian 16 falsos suspensos solo en la home de site-d',
          hacer=>'no arreglar nada por este numero. Si se quiere subir a 44, es decision de diseno, no correccion de defecto');

    nv(lente=>'ACCESIBILIDAD', id=>'A11Y-13', titulo=>'teclado real y lector de pantalla',
       umbral=>'recorrer con Tab: orden logico, foco siempre visible, sin trampa en el banner ni en el menu movil',
       proc=>'PC8 · el foco se midio con .focus() programatico, que NO es tabular; 1.094 elementos quedaron fuera por invisibles',
       hacer=>'10 minutos con Tab y 10 con NVDA/VoiceOver. Es lo unico que prueba esto, y no lo sustituye ningun script');

    # 6-nov-2026 · el degradado de CSS ya no es de este check: structure-gate.js lo mide en el
    #    navegador (el peor punto del texto, con sus paradas) y cuenta aparte lo que no sabe leer
    #    (una imagen, letra pintada por su fondo, una cabecera flotante sobre otra cosa). Queda la foto.
    nv(lente=>'ACCESIBILIDAD', id=>'A11Y-14', titulo=>'texto sobre foto',
       umbral=>'>=4,5:1 sobre la zona real de la imagen',
       proc=>'PC13 · 167 elementos no medibles con getComputedStyle en las 5 webs (site-b 70 · site-a 40 · cm 35 · site-c 18 · bc 4) · el degradado de CSS lo mide structure-gate desde el 6-nov: sus NO MEDIBLES («contrasteSobreFoto») son los que quedan aqui',
       hacer=>'gates/measure-contrast-on-photo.py YA EXISTE. «No medible» no es «aprobado»');
}

# =============================================================================
#  7 · LENTE 4 · MEDICION Y LEGAL
#     Procedencia: G1 · G9 · G12 · G13 · PC1 · PC3 · PC5 · 04-medicion.md
# =============================================================================

# ── LOS SCRIPTS PROPIOS DE UNA PAGINA · 26-sep-2026 ──────────────────────────
#  🔴 LA MEDICION DE LA CASA NO ESTA EN EL HTML. Nuestras webs cargan un
#     consent.js PROPIO que declara el Consent Mode v2 en `denied` e inyecta
#     googletagmanager.com/gtm.js SOLO cuando el visitante acepta. El id del
#     contenedor vive en ese fichero y en ninguna pagina. Esta lente lo buscaba
#     solo en el HTML servido, asi que decia MED-01 «sin medicion ninguna» sobre
#     webs que miden, y MED-02/03/07 no corrian nunca. La linea falsa salia en
#     cada recibo. Es la leccion que audit-vs-spec.pl aprendio el mismo dia
#     (docs/traps/85.md): un script PROPIO de la pagina es parte de la pagina.
#
#  QUE ES «PROPIO»: un <script src> que resuelve al MISMO host que se mide y
#  responde 200 con algo que no es HTML (una ruta que no existe y devuelve la
#  404, o la portada, no es un script). Un tercero NO se descarga nunca: lo que
#  diga su fichero no es la medicion del sitio, y en modo candidato ademas
#  saldria a internet. Tampoco cuenta un fichero del arbol que ninguna pagina
#  carga: sin <script> no mide nada.
#  En modo candidato `fetch` traduce el mismo host al servidor local, asi que se
#  lee el ARBOL; en modo red, lo SERVIDO. Es la frontera de todo el programa, sin
#  un camino aparte que pueda medir un objeto distinto al de las paginas.

# js_sin_com: el JavaScript sin sus comentarios.
#   Un consent.js bien documentado NOMBRA identificadores en sus comentarios: el
#   marcador de la plantilla, el contenedor anterior, el pixel que se descarto.
#   Leidos como codigo, el gate se queda con el primer id que ve -que es el del
#   comentario- o suma un proveedor que nadie carga. Es la misma trampa que
#   `sin_com` cerro para el HTML el 17-ago.
#   ⚠️ Solo `/* ... */` y las `//` que ABREN una linea. Una `//` a media linea
#      suele estar dentro de una cadena -`"https://www.googletagmanager.com/..."`-
#      y es justo la URL que se busca.
sub js_sin_com {
    my $x = shift; return '' unless defined $x;
    $x =~ s{/\*.*?\*/}{}gs;
    $x =~ s{^[ \t]*//[^\n]*}{}gm;
    return $x;
}

# =============================================================================
#  MED-03 · LO QUE EL CONTENEDOR ESCUCHA, LEIDO DE SUS PREDICADOS (6-nov-2026)
# =============================================================================
# El gtm.js publicado lleva `"macros":[…]` (la variable Event es la macro con
# `"function":"__e"`) y `"predicates":[…]`, cada uno `{"function":"_re",
# "arg0":["macro",N],"arg1":"…"}`. Medido en cuatro contenedores reales el 6-nov:
# en los cuatro se leen con un JSON corriente.
# El [...] equilibrado que sigue a "clave":, sin contar lo que va dentro de cadenas.
sub gtm_lista {
    my ($c, $k) = @_;
    return undef unless defined $c && $c =~ /"\Q$k\E"\s*:\s*\[/g;
    my $i = pos($c) - 1;
    my ($d, $s, $e) = (0, 0, 0);
    for my $j ($i .. length($c) - 1) {
        my $ch = substr($c, $j, 1);
        if ($s) {
            if    ($e)          { $e = 0 }
            elsif ($ch eq "\\") { $e = 1 }
            elsif ($ch eq '"')  { $s = 0 }
            next;
        }
        if    ($ch eq '"') { $s = 1 }
        elsif ($ch eq '[') { $d++ }
        elsif ($ch eq ']') { $d--; return substr($c, $i, $j - $i + 1) unless $d }
    }
    return undef;
}
# Los predicados sobre la variable Event, sin los negados. undef si no se pueden
# leer: quien llama no lo convierte en «no escucha».
sub gtm_predicados_de_evento {
    my ($cjs) = @_;
    my ($rm, $rp) = (gtm_lista($cjs, 'macros'), gtm_lista($cjs, 'predicates'));
    return undef unless defined $rm && defined $rp;
    my $J = JSON::PP->new->relaxed;
    my $m = eval { $J->decode($rm) };
    my $p = eval { $J->decode($rp) };
    return undef unless ref $m eq 'ARRAY' && ref $p eq 'ARRAY';
    my %ev = map { $_ => 1 } grep { ref $m->[$_] eq 'HASH' && ($m->[$_]{function} // '') eq '__e' } 0 .. $#$m;
    return undef unless %ev;
    return [ grep { ref $_ eq 'HASH' && ref $_->{arg0} eq 'ARRAY' && ($_->{arg0}[0] // '') eq 'macro'
                    && $ev{ $_->{arg0}[1] // -1 } && !$_->{negate} && defined $_->{arg1} && !ref $_->{arg1} } @$p ];
}
# ¿Algun predicado deja pasar este nombre de evento? Como lo aplica GTM.
sub gtm_escucha {
    my ($preds, $n) = @_;
    for my $p (@$preds) {
        my ($f, $a, $i) = ($p->{function} // '', "$p->{arg1}", $p->{ignore_case});
        my ($x, $y) = $i ? (lc $n, lc $a) : ($n, $a);
        return 1 if $f eq '_eq' && $x eq $y;
        return 1 if $f eq '_cn' && index($x, $y) >= 0;
        return 1 if $f eq '_sw' && index($x, $y) == 0;
        return 1 if $f eq '_ew' && length($y) && length($x) >= length($y) && substr($x, -length($y)) eq $y;
        if ($f eq '_re') {
            my $re = eval { $i ? qr/$a/i : qr/$a/ };
            return 1 if $re && $n =~ $re;
        }
    }
    return 0;
}

# trozos_de_script(url_de_la_pagina, html_sin_comentarios)
#   Cada <script> de la pagina, en orden de documento:
#     { doc, async, defer, src, propio, txt }
#   `txt` es lo que ESE script ejecuta: el contenido si va en linea; el fichero
#   sin comentarios si es propio; y la URL si es de un tercero (la URL basta para
#   saber que carga gtm.js, y el fichero no es nuestro).
#   `async`/`defer` solo cuentan con `src` (en un script en linea no hacen nada),
#   y `type=module` es diferido por defecto, tambien en linea.
sub trozos_de_script {
    my ($pag, $html) = @_;
    my @t;
    my $n = 0;
    while (($html // '') =~ /(<script\b[^>]*>)(.*?)<\/script\s*>/gis) {
        my ($tag, $dentro) = ($1, $2);
        $n++;
        my $src = attr($tag, 'src');
        $src = undef if defined $src && $src eq '';
        # los booleanos se miran con el src QUITADO: un `/async.js` no es `async`
        (my $resto = $tag) =~ s/\bsrc\s*=\s*(?:"[^"]*"|'[^']*'|[^\s>]+)//i;
        my $modulo = lc(attr($tag, 'type') // '') eq 'module' ? 1 : 0;
        my $async  = (($src || $modulo) && $resto =~ /[\s<]async\b/i) ? 1 : 0;
        my $defer  = (!$async && (($src && $resto =~ /[\s<]defer\b/i) || $modulo)) ? 1 : 0;
        my %x = (doc => $n, async => $async, defer => $defer, src => '', propio => 0, txt => $dentro);
        if (defined $src) {
            my $a = abs_url($src, $pag);
            $x{src} = $a // $src;
            $x{txt} = $x{src};
            if ($a && is_internal($a)) {
                my $r = fetch($a);
                if ($r->{code} == 200 && ($r->{ctype} // '') !~ /html/i
                    && ($r->{body} // '') !~ /\A\s*</) {
                    $x{txt}    = js_sin_com($r->{body});
                    $x{propio} = 1;
                }
            }
        }
        push @t, \%x;
    }
    return @t;
}

# ruta_corta: `https://host/consent.js?v=abc` -> `/consent.js`. Es lo que se
#   imprime en el DATO de MED-01: dice DONDE se encontro sin arrastrar el sello
#   de cache, que cambia en cada despliegue y no dice nada.
sub ruta_corta {
    my $u = shift // '';
    $u =~ s{^https?://[^/]+}{};
    $u =~ s/[?#].*\z//s;
    return $u eq '' ? '/' : $u;
}

# id_marcador: el id de una plantilla todavia sin rellenar (GTM-XXXXXXX,
#   G-XXXXXXXXXX). La web esta montada y NO mide: no es «sin medicion», y
#   tampoco es un contenedor que se pueda descargar.
sub id_marcador { my $i = shift // ''; return $i =~ /X{4,}/i ? 1 : 0 }

# ids_en_pagina(url, cuerpo, patron): [id, donde] del HTML (sin comentarios), de
#   cada script propio y de cada MODULO que importan (sin comentarios: es
#   `js_de_la_pagina`). `donde` es '' para el HTML -el DATO de siempre-, la ruta
#   del script si salio de uno, y la del modulo con quien lo importa.
# 🔴 5-nov-2026 · LAS PAGINAS QUE CARGAN SU JS COMO MODULOS NO MEDIAN. Una tienda
#    nuestra carga todo con un `<script type="module">import { boot } from
#    './js/site.js'</script>` en linea, sin un solo src: el id del contenedor vive
#    en js/config.js, que importa js/site.js. Aqui se miraban el HTML y los src
#    propios, asi que MED-01 decia «sin medicion ninguna» sobre una web que mide,
#    y MED-02/03/07 no corrian nunca. Es el mismo agujero que tenia el formulario
#    del JS ese mismo dia, y se cierra con la misma funcion.
sub ids_en_pagina {
    my ($pag, $cuerpo, $re) = @_;
    my $b = sin_com($cuerpo // '');
    my @r = map { [$_, ''] } ($b =~ /$re/g);
    for my $x (js_de_la_pagina($pag, $b)) {
        next if $x->{linea};   # su texto ya va en el HTML de arriba
        my $d = $x->{importado} ? "$x->{donde} (lo importa $x->{via})" : $x->{donde};
        push @r, map { [$_, $d] } ($x->{txt} =~ /$re/g);
    }
    return @r;
}

# modulos_alcanzados(js_de_la_pagina): desde que <script> de la pagina se llega
#   a cada modulo importado. { url => { doc => dinamico } }: dinamico 0 si hay un
#   camino solo de `import` estaticos, 1 si todos pasan por un `import()`.
sub modulos_alcanzados {
    my @js = @_;
    my %mod = map { ($_->{url} => $_) } grep { $_->{importado} } @js;
    my %alc;
    for my $t (grep { !$_->{importado} } @js) {
        my $doc = $t->{trozo}{doc};
        my @pila = map { [@$_] } @{ $t->{hijos} };
        while (my $e = pop @pila) {
            my ($u, $din) = @$e;
            my $m = $mod{$u} or next;
            my $ya = $alc{$u}{$doc};
            next if defined $ya && $ya <= $din;   # ya se llego igual o mejor (estatico)
            $alc{$u}{$doc} = $din;
            push @pila, map { [$_->[0], ($din || $_->[1]) ? 1 : 0] } @{ $m->{hijos} };
        }
    }
    return \%alc;
}

# antes(a, b): la clave [fase, doc, posicion] a se ejecuta antes que b.
sub antes {
    my ($a, $b) = @_;
    for my $i (0 .. 2) { return 1 if $a->[$i] < $b->[$i]; return 0 if $a->[$i] > $b->[$i] }
    return 0;
}

sub lente_medicion {
    unless ($NET_OK) {
        nv(lente=>'MEDICION', id=>'MED-00', titulo=>'la lente entera', umbral=>'requiere red',
           proc=>'qa-maestro', hacer=>'sin descarga no hay contenedor que cruzar');
        return;
    }
    my $h = sin_com($HOME->{body});
    my @vistas = @PAGES;
    # 🔴 ARREGLO 0.3 · el contenedor, la politica y el cruce son del SITIO y se
    #    miden en la home; pero el orden del consent y las casillas premarcadas
    #    son de CADA pagina, y aqui se miraba solo una. Se declara que mira que.
    alcance('MEDICION', [@vistas], undef,
            'MED-02 y MED-06 sobre todas · MED-01/03/05/07/08 son del sitio (home + contenedor) · MED-09/10/11 la primera de las leidas con <form> (--contacto, las que nombran contacto, el resto; orden fijo, no el de la lista) o, si ninguna, el <form> que escribe el JS de una de ellas · el contenedor y el consent default se buscan en el HTML, en los scripts PROPIOS que carga cada pagina y en los modulos que importan');

    # El contenedor: home primero, luego cada pagina; en cada una el HTML y sus
    # scripts propios. Gana el primer id REAL; un marcador de plantilla solo se
    # usa si no aparece ninguno real.
    # 🔴 26-sep-2026 · la segunda busqueda (pagina a pagina) leia el cuerpo SIN
    #    quitar los comentarios: una pagina sin un solo script de medicion y con
    #    `<!-- pendiente: GTM-... -->` salia PASA «contenedor». Ahora las dos
    #    pasan por `ids_en_pagina`, que quita los del HTML y los del JS.
    my $RE_GTM = qr/\b(GTM-[A-Z0-9]+)\b/;
    my ($gtm, $gtm_donde, $marcador, $marcador_donde);
    for my $par ([ "$ROOT/", $HOME->{body} ], map { [ $_, fetch($_)->{body} ] } @vistas) {
        for my $x (ids_en_pagina($par->[0], $par->[1], $RE_GTM)) {
            if (id_marcador($x->[0])) { ($marcador, $marcador_donde) = @$x unless defined $marcador; next }
            ($gtm, $gtm_donde) = @$x; last;
        }
        last if $gtm;
    }
    my $en = sub { my ($i, $d) = @_; return $d ne '' ? "$i · en $d" : $i };

    # 🔴 22-sep-2026 · MED-01 AFIRMABA «sin medicion ninguna» SIN HABER LEIDO NADA.
    #    Con --sin-red, o con la home en 404 y --una-sola, no hay ni una pagina
    #    200 con HTML, y la busqueda del contenedor de arriba recorre cuerpos
    #    vacios o de la pagina 404: no encontrar GTM ahi no dice nada del sitio.
    #    Aqui NO se para la lente entera, como en SEO: MED-05 se mide en el REPO
    #    (--repo) y funciona sin paginas -lo prueban sus casos con --sin-red-.
    #    Solo cae lo que sale de las paginas: el contenedor y lo que cuelga de el.
    my $alguna_leida = ($HOME->{code} == 200 && ($HOME->{body} // '') =~ /</)
                       || grep { my $r = fetch($_); $r->{code} == 200 && ($r->{body} // '') =~ /</ } @vistas;
    if (!$alguna_leida) {
        nv(lente=>'MEDICION', id=>'MED-01', titulo=>'contenedor o medicion directa',
           dato=>'ni la home ni ninguna de las '.scalar(@vistas).' paginas responde 200 con HTML',
           umbral=>'al menos una pagina legible donde buscar el contenedor',
           proc=>'qa-final.sh §3 · antes del 22-sep esto salia «sin medicion ninguna» sin haber leido una sola pagina',
           hacer=>'que la web conteste y volver a correr: sin paginas no se puede saber si mide o no, y eso NO es un aviso de que no mide');
    } elsif (!$gtm && !defined $marcador) {
        # Medicion directa (gtag): en el HTML de la home o en sus scripts propios
        # -un consent.js de tipo "gtag" lleva el G- dentro, como el GTM-.
        my ($ga, $ga_donde);
        for my $x (ids_en_pagina("$ROOT/", $HOME->{body}, qr/\b(G-[A-Z0-9]{8,}|AW-\d+)\b/)) {
            next if id_marcador($x->[0]);
            ($ga, $ga_donde) = @$x; last;
        }
        $ga ? aviso(lente=>'MEDICION', id=>'MED-01', titulo=>'medicion directa, sin contenedor', dato=>$en->($ga, $ga_donde),
                    umbral=>'GTM si hay publicidad', proc=>'04-medicion §1',
                    hacer=>'sin contenedor no se puede cambiar la medicion sin tocar la web. Correcto si el cliente no hace publicidad')
            : aviso(lente=>'MEDICION', id=>'MED-01', titulo=>'sin medicion ninguna',
                    umbral=>'correcto si el cliente no mide · FALLO si hace publicidad', proc=>'qa-final.sh §3',
                    hacer=>'climentmedia.com esta asi: cero eventos, y sus CTA apuntan a servidor NUESTRO —se podrian contar en el log sin anadir un tercero. «Vendemos medicion de anuncios y no sabemos cuanta gente pulsa el boton» (PC16)');
    } else {
        if ($gtm) {
            pasa(lente=>'MEDICION', id=>'MED-01', titulo=>'contenedor', dato=>$en->($gtm, $gtm_donde));
        } else {
            aviso(lente=>'MEDICION', id=>'MED-01', titulo=>'contenedor declarado con un MARCADOR: aun no mide',
                  dato=>$en->($marcador, $marcador_donde),
                  umbral=>'el id real del contenedor',
                  proc=>'26-sep-2026 · webs montadas con la plantilla de consent.js antes de que exista su contenedor. Antes se contaba como una web que no mide, y no es lo mismo: esta ya esta montada',
                  hacer=>'poner el id del contenedor cuando exista. Hasta entonces la web NO mide: el orden del consentimiento se comprueba igual (MED-02), y el cruce con el contenedor espera al id');
        }

        # MED-02 · orden del consent
        # ⚠️ Patron tolerante a espacios: `consent', 'default'` no casa con
        #    `consent'*,*'*default`. Ese error dio un falso FALLO en la auditoria.
        #
        # 🔴 26-sep-2026 · EL ORDEN ES DE EJECUCION, NO DE TEXTO, y ahora cruza
        #    los scripts propios. Con la medicion de la casa el default vive en
        #    consent.js y la carga de gtm.js TAMBIEN, detras; la pagina no nombra
        #    ni una cosa ni otra. Cada <script> de la pagina es un trozo con su
        #    clave [fase, orden en el documento, posicion dentro]:
        #      fase 0  en linea, o externo sin async/defer: corre al leerse
        #      fase 1  defer (y type=module): corre al terminar el documento
        #      async   el PEOR caso de cada lado: para cargar gtm.js cuenta como
        #              fase 0 (puede correr en cuanto se lee), para declarar el
        #              default como fase 2 (puede llegar la ultima)
        #    Asi `<script defer src=consent.js>` arriba y el fragmento de GTM
        #    abajo en linea sale FALLO: en el texto el default va antes, pero el
        #    fragmento corre primero. Ordenar por texto lo aprobaba.
        #    ⚠️ Dentro de un mismo fichero manda el TEXTO: el default tiene que
        #    estar escrito antes que el codigo que inyecta gtm.js. Una funcion
        #    que lo inyecta definida arriba y llamada despues saldria FALLO
        #    aunque no cargue nada antes: es el lado barato del error, y lo que
        #    pide la forma de la casa.
        #
        # 🔴 5-nov-2026 · LOS MODULOS. Una pagina que carga su JS con
        #    `<script type="module">import ... from './js/site.js'</script>` no
        #    tiene src: el default y la carga de gtm.js viven en modulos que se
        #    importan. Sin seguirlos, la pagina no «tenia contenedor», se saltaba,
        #    y MED-02 salia PASA sobre 0 paginas medidas en cuanto MED-01 encontraba
        #    el id en un modulo. Ahora cada modulo que importa la pagina (seguido por
        #    `js_de_la_pagina`) entra, fechado por el <script> desde el que se llega
        #    a el: corre en el turno de ese <script> (un modulo es diferido; con async,
        #    el peor caso de cada lado, como arriba), y si solo se llega por un
        #    import() dinamico, el default puede llegar el ultimo.
        #    Lo que NO se puede saber: el orden entre dos ficheros distintos que
        #    corren en el MISMO turno (el modulo en linea y lo que importa, o dos
        #    modulos que importa el mismo). Los `import` se evaluan antes que el
        #    cuerpo que los escribe, y el default y la carga suelen ir en funciones
        #    exportadas que se llaman despues: el orden es el de las llamadas, y este
        #    gate no las sigue. Eso es NO VERIFICADO, diciendo cuales; no un PASA
        #    por orden de texto ni un FALLO por adivinar. Dentro de un mismo fichero
        #    sigue mandando su texto.
        my (@sin_consent, @consent_tarde, @incierto, @sin_carga);
        my $medidas = 0;
        for my $p (@vistas) {
            my $b = sin_com(fetch($p)->{body});   # los comentarios fuera ANTES del filtro: uno que nombre GTM hacia entrar aqui a una pagina sin contenedor
            my @tr = trozos_de_script($p, $b);
            my @js   = js_de_la_pagina($p, $b);
            my @mods = grep { $_->{importado} } @js;
            my $RE_CONT = qr/\bGTM-[A-Z0-9]+\b|googletagmanager\.com/;
            my $arriba = $b =~ $RE_CONT || grep { $_->{propio} && $_->{txt} =~ $RE_CONT } @tr;
            my @en_mod = grep { $_->{txt} =~ $RE_CONT } @mods;
            next unless $arriba || @en_mod;   # sin contenedor no aplica
            $medidas++;
            # 🔴 17-ago-2026 · SIN QUITAR LOS COMENTARIOS, ESTE CHECK SE APRUEBA
            #    CON UN COMENTARIO. Salio escribiendo su propio caso: el fixture
            #    llevaba `<!-- MED-02 · GTM PRIMERO y el consent default
            #    DESPUES -->` ANTES del contenedor, y el gate leyo ESE «consent
            #    default» como la declaracion. Una pagina que carga GTM antes
            #    del consentimiento salia PASA.
            #    Es PEOR que el mismo fallo en A11Y-07, que solo daba un falso
            #    positivo: aqui un comentario APRUEBA un check de cumplimiento
            #    que deberia suspender, y el dano cae en el visitante al que se
            #    le ponen cookies sin haber aceptado nada.
            # Cada default y cada carga de gtm.js: { k => [fase, doc, posicion],
            # id => de que texto sale, mod => 1 si es de un modulo importado }.
            my $RE_DEF = qr/consent['"]?\s*,?\s*['"]?default/;
            my $RE_GJS = qr{googletagmanager\.com/gtm\.js};
            my (@dd, @gg);
            for my $x (@tr) {
                my $t = $x->{txt} // '';
                push @dd, { k => [ ($x->{async} ? 2 : $x->{defer} ? 1 : 0), $x->{doc}, $-[0] ], id => "doc$x->{doc}", mod => 0,
                            donde => ($x->{src} eq '' ? 'un <script> en linea' : ruta_corta($x->{src})) } if $t =~ $RE_DEF;
                push @gg, { k => [ ($x->{async} ? 0 : $x->{defer} ? 1 : 0), $x->{doc}, $-[0] ], id => "doc$x->{doc}", mod => 0,
                            donde => ($x->{src} eq '' ? 'un <script> en linea' : ruta_corta($x->{src})) } if $t =~ $RE_GJS;
            }
            if (@mods) {
                my $alc = modulos_alcanzados(@js);
                my %raiz = map { ($_->{doc} => $_) } @tr;
                my $min = sub { my ($x, $c) = @_; return $c if !$x || $c->[0] < $x->[0] || ($c->[0] == $x->[0] && $c->[1] < $x->[1]); $x };
                for my $m (@mods) {
                    my $de = $alc->{ $m->{url} } or next;
                    # carga: lo antes que puede correr · default: lo mas tarde
                    my ($lo, $hi);
                    for my $doc (keys %$de) {
                        my $r = $raiz{$doc} or next;
                        $lo = $min->($lo, [ ($r->{async} ? 0 : $r->{defer} ? 1 : 0), $doc ]);
                        $hi = $min->($hi, [ ($r->{async} ? 2 : $r->{defer} ? 1 : 0), $doc ]) unless $de->{$doc};
                    }
                    next unless $lo;
                    $hi ||= [2, 1e9];   # solo por import(): puede llegar el ultimo
                    push @dd, { k => [ @$hi, $-[0] ], id => $m->{url}, mod => 1, donde => $m->{donde} } if $m->{txt} =~ $RE_DEF;
                    push @gg, { k => [ @$lo, $-[0] ], id => $m->{url}, mod => 1, donde => $m->{donde} } if $m->{txt} =~ $RE_GJS;
                }
            }
            # 1 = el default corre antes · -1 = la carga puede correr antes · 0 = no se sabe
            my $orden = sub {
                my ($d, $g) = @_;
                return antes($d->{k}, $g->{k}) ? 1 : -1 unless $d->{mod} || $g->{mod};   # la regla de siempre
                return $d->{k}[2] < $g->{k}[2] ? 1 : -1 if $d->{id} eq $g->{id};         # un fichero: su texto
                for my $i (0, 1) { return 1 if $d->{k}[$i] < $g->{k}[$i]; return -1 if $d->{k}[$i] > $g->{k}[$i] }
                return 0;   # mismo turno, ficheros distintos, un import por medio
            };
            if (!@dd) { push @sin_consent, $p; next }
            if (grep { my $d = $_; !grep { $orden->($d, $_) != 1 } @gg } @dd) {
                # 🔴 Sin una sola carga de gtm.js a la vista, «antes del contenedor»
                #    no se ha medido. Con el contenedor en el HTML o en un src es la
                #    regla de siempre; si solo lo nombra un modulo (el id en config.js),
                #    la carga esta en algun sitio que no se ha leido.
                push @sin_carga, "$p (el contenedor lo nombra ".$en_mod[0]{donde}.', y no se ve donde se carga gtm.js)'
                    if !@gg && !$arriba;
                next;
            }
            if (!grep { my $d = $_; !grep { $orden->($d, $_) == -1 } @gg } @dd) { push @consent_tarde, $p; next }
            # Ni pasa ni falla: hay un default al que ninguna carga adelanta seguro,
            # y una carga con la que no se sabe. Se nombra ESA pareja.
            my ($d) = grep { my $x = $_; !grep { $orden->($x, $_) == -1 } @gg } @dd;
            my ($g) = grep { $orden->($d, $_) == 0 } @gg;
            push @incierto, "$p (el default en $d->{donde}, gtm.js en $g->{donde})";
        }
        if (@sin_consent) {
            fallo(lente=>'MEDICION', id=>'MED-02', titulo=>'sin consent default: cookies antes de aceptar',
                  donde=>join(' · ', @sin_consent[0..($#sin_consent>2?2:$#sin_consent)]),
                  ev=>[@sin_consent],
                  dato=>scalar(@sin_consent).' de '.scalar(@vistas).' paginas',
                  umbral=>'gtag("consent","default",...) ANTES de cargar el contenedor, en la pagina o en un script propio que carga', proc=>'04-medicion §3',
                  hacer=>'el bloque de consent default va inline en el <head>, delante de todo, o arriba del consent.js propio que inyecta el contenedor');
        } elsif (@consent_tarde) {
            fallo(lente=>'MEDICION', id=>'MED-02', titulo=>'consent default DESPUES del contenedor',
                  donde=>join(' · ', @consent_tarde[0..($#consent_tarde>2?2:$#consent_tarde)]),
                  ev=>[@consent_tarde],
                  dato=>scalar(@consent_tarde).' de '.scalar(@vistas).' paginas',
                  umbral=>'antes, en orden de EJECUCION: un script con defer corre despues de todo lo que va en linea', proc=>'04-medicion §3', hacer=>'moverlo arriba: cuando llega, las cookies ya estan puestas. Si el default vive en un consent.js con defer, ninguna pagina puede cargar gtm.js por su cuenta');
        } elsif (@incierto) {
            nv(lente=>'MEDICION', id=>'MED-02', titulo=>'orden del consent default entre modulos',
               donde=>join(' · ', @incierto[0..($#incierto>2?2:$#incierto)]),
               dato=>scalar(@incierto).' de '.$medidas.' paginas con contenedor: el default y la carga de gtm.js estan en ficheros distintos que corren en el mismo turno (un <script type=module> y lo que importa)',
               umbral=>'el default corre antes que gtm.js, en orden de EJECUCION',
               proc=>'5-nov-2026 · los import se evaluan antes que el cuerpo que los escribe, y el orden real es el de las llamadas a las funciones exportadas, que este gate no sigue',
               hacer=>'poner el default y la carga en el MISMO fichero, el default escrito antes, o el default en linea en el <head>: asi se mide solo. MED-02 no se firma en measured.conf (el gate lo mide si el codigo se deja leer); mientras, mirarlo en el navegador (en el dataLayer, el consent default antes del evento gtm.js) y decirlo en el --aun-asi');
        } elsif (@sin_carga) {
            nv(lente=>'MEDICION', id=>'MED-02', titulo=>'contenedor en un modulo, sin carga de gtm.js a la vista',
               donde=>join(' · ', @sin_carga[0..($#sin_carga>2?2:$#sin_carga)]),
               dato=>scalar(@sin_carga).' de '.$medidas.' paginas con contenedor: hay consent default, pero ninguna carga de googletagmanager.com/gtm.js en el JS que se lee',
               umbral=>'el default corre antes que gtm.js, en orden de EJECUCION',
               proc=>'5-nov-2026 · sin la carga no hay orden que medir, y un PASA aqui seria sobre nada',
               hacer=>'escribir la URL de gtm.js entera en el fichero que la carga: asi se mide sola. Mientras, mirar el orden en el navegador y decirlo en el --aun-asi (MED-02 no se firma en measured.conf)');
        } elsif (!$medidas) {
            nv(lente=>'MEDICION', id=>'MED-02', titulo=>'ninguna pagina leida carga el contenedor',
               dato=>'0 de '.scalar(@vistas).' paginas: '.($gtm // $marcador).' sale de la home, y en las leidas no hay contenedor cuyo orden mirar',
               umbral=>'el default corre antes que gtm.js, en cada pagina que lo carga',
               proc=>'5-nov-2026 · un PASA sobre 0 paginas medidas es la trampa de siempre',
               hacer=>'medir tambien la home (o una pagina que cargue el contenedor)');
        } else {
            pasa(lente=>'MEDICION', id=>'MED-02', titulo=>'consent default antes del contenedor',
                 dato=>"$medidas de ".scalar(@vistas).' paginas cargan contenedor, y en todas el default va antes');
        }

        # ── MED-03 · EL CRUCE (G1) · el gate mas caro que faltaba ────────────
        # 8-sep-2026 - EL CONTENEDOR PUEDE VENIR DE UN FICHERO. Ver --contenedor:
        # sin esta costura, MED-03/05/07 solo se podian probar contra webs vivas.
        my $cont;
        if (!$gtm) {
            # 26-sep-2026 · solo hay un MARCADOR de plantilla: no hay contenedor
            # que descargar (y con --contenedor se estaria cruzando un fixture
            # contra una web que todavia no carga ninguno).
            $cont = { code => 0, body => '', marcador => 1 };
        } elsif ($opt{contenedor} ne '') {
            if (open my $fh, '<:raw', $opt{contenedor}) {
                local $/; my $b = <$fh>; close $fh;
                $cont = { code => 200, body => $b };
            } else {
                die "no pude abrir el contenedor de fixture: $opt{contenedor}\n";
            }
        } else {
            $cont = fetch("https://www.googletagmanager.com/gtm.js?id=$gtm");
        }
        if ($cont->{marcador}) {
            nv(lente=>'MEDICION', id=>'MED-03', titulo=>'cruce eventos <-> disparadores del contenedor',
               dato=>"$marcador es un marcador de plantilla: no hay gtm.js que cruzar",
               umbral=>'todo evento emitido tiene disparador, y todo disparador tiene emisor',
               proc=>'G1 · 26-sep-2026',
               hacer=>'se cruza cuando el contenedor exista y su id este puesto. No es un aprobado');
            nv(lente=>'MEDICION', id=>'MED-07', titulo=>'la politica nombra a los proveedores del contenedor',
               dato=>"$marcador es un marcador de plantilla: el contenedor todavia no carga ningun proveedor",
               umbral=>'cada proveedor real, por su nombre, con sus cookies y su plazo',
               proc=>'G9 · 26-sep-2026',
               hacer=>'volver a medir con el id real: es entonces cuando la politica tiene que nombrar lo que el contenedor carga');
        } elsif ($cont->{code} != 200 || length($cont->{body}) < 1000) {
            nv(lente=>'MEDICION', id=>'MED-03', titulo=>'cruce eventos <-> disparadores del contenedor',
               dato=>"gtm.js?id=$gtm devolvio HTTP $cont->{code}",
               umbral=>'todo evento emitido tiene disparador, y todo disparador tiene emisor',
               proc=>'G1 · qa-final.sh §3 cuenta las dos listas y NUNCA las cruza',
               hacer=>'reintentar; si el contenedor no es publico, el cruce se hace en la interfaz de GTM a mano');
        } else {
            my $cjs = $cont->{body};
            # eventos que EMITE el sitio: marcado + JS servido + la de gracias
            my %emit;
            my $compuestos = 0;
            my @scan = ($h);
            # 26-sep-2026 · el JS propio entra SIN sus comentarios (`js_sin_com`):
            # un consent.js documentado nombra el pixel que se descarto o el evento
            # que se evito, y aqui eso se leia como un proveedor cargado o un
            # evento emitido.
            # 🔴 5-nov-2026 · Y LOS MODULOS QUE IMPORTAN (`js_de_la_pagina`). Con el
            #    contenedor encontrado en un modulo, aqui solo entraban los src: un
            #    evento o un pixel escrito en js/site.js no existia, MED-03 cruzaba lo
            #    que trae el HTML y MED-07 aprobaba una politica que no nombra al
            #    pixel. Lo que va en linea ya esta en $h.
            push @scan, map { $_->{txt} } grep { !$_->{linea} } js_de_la_pagina("$ROOT/", $h);
            if ($opt{gracias} ne '') {
                my $g = fetch("$ROOT$opt{gracias}");
                if ($g->{code} == 200) {
                    push @scan, $g->{body};
                    push @scan, map { $_->{txt} } grep { !$_->{linea} }
                                js_de_la_pagina("$ROOT$opt{gracias}", sin_com($g->{body} // ''));
                }
            }
            # 🔴 29-nov-2026 · TRES COSAS QUE SE LEEN DEL JS ENTERO, antes de contar (lo pidio una web de
            #    servicios: MED-03 le cerraba la puerta con «4 de 4 eventos emitidos» y GA4 recibia los cuatro).
            #    1 · GA4 DIRECTO. La pagina carga su propio gtag.js con un G- (`gtag/js?id=G-…`): un
            #        `gtag('event', 'x')` va a GA4 sin pasar por el contenedor, y un REENVIO con el nombre en
            #        una variable (`gtag('event', o.event, { send_to })`, dentro del ayudante que empuja al
            #        dataLayer) manda ahi todo lo que empuja. Lo que el contenedor no escucha y va asi no es
            #        la conversion muerta de site-d: llega a GA4. Es AVISO, porque ninguna etiqueta del
            #        contenedor (Ads, Meta) lo ve. Sin el gtag.js de un G-, o sin reenvio ni gtag literal,
            #        sigue siendo FALLO. Control: med03-gtag-directo (AVISO), med03-gtag-sin-reenvio y
            #        med03-reenvio-sin-ga (FALLO).
            #    2 · EL AYUDANTE LOCAL. `function push(o) { dataLayer.push(o); … }` y despues
            #        `push({ event: 'lead_thanks' })`: la llamada no lleva el punto de `.push(` y no se leia.
            #        Se leen las llamadas a una funcion de un solo argumento que empuja ESE argumento.
            #    3 · data-thanks NO SIEMPRE ES EL NOMBRE. El blueprint lo empuja como evento
            #        (`push({ event: ev })`); esa web lo lee en una variable y la manda como parametro
            #        (`push({ event: 'lead_thanks', lead_type: gracias })`), y aqui se cruzaba «lead», un
            #        evento que no existe. Si el JS lee data-thanks en una variable y esa variable va de valor
            #        de otra clave y nunca de `event`, el valor no es un evento. Si no se encuentra el lector,
            #        cuenta como siempre (site-d: el elemento en la variable, getAttribute en el push).
            my $todo = join "\n", grep { defined } @scan;
            my ($ga_id) = $todo =~ m{googletagmanager\.com/gtag/js\?id=(G-[A-Z0-9]+)}i;
            my $reenvio = $todo =~ /gtag\(\s*['"]event['"]\s*,\s*(?!['"])[A-Za-z_\$][\w.\$]*(?:\[[^\]]*\])?\s*[,)]/;
            my %gtag_lit;
            my %ayudante;
            $ayudante{$1} = 1 while $todo =~ /function\s+([A-Za-z_\$][\w\$]*)\s*\(\s*([A-Za-z_\$][\w\$]*)\s*\)\s*\{[^{}]*?dataLayer\.push\(\s*\2\s*\)/g;
            $ayudante{$1} = 1 while $todo =~ /(?<![\w.\$])([A-Za-z_\$][\w\$]*)\s*=\s*(?:function\s*)?\(\s*([A-Za-z_\$][\w\$]*)\s*\)\s*(?:=>\s*)?\{?[^{}]*?dataLayer\.push\(\s*\2\s*\)/g;
            my @lector = $todo =~ /(?:var|let|const)\s+([A-Za-z_\$][\w\$]*)\s*=\s*[^;\n]*?(?:getAttribute\(\s*['"]data-thanks['"]\s*\)|\.dataset\.thanks\b)/g;
            my $thanks_param = @lector
                && !(grep { my $v = $_; $todo =~ /(?<![\w.\$])['"]?event['"]?\s*:\s*\Q$v\E(?![\w\$])/ } @lector)
                && (grep { my $v = $_; $todo =~ /(?<![\w.\$])['"]?[A-Za-z_\$][\w\$]*['"]?\s*:\s*\Q$v\E(?![\w\$])/ } @lector);
            for my $s (@scan) {
                next unless defined $s;
                # ⚠️ `$emit{$1}++ for $s =~ /.../g` ES UN BUG SILENCIOSO: en un
                #    `for` modificador, `$1` ya no cambia por elemento —guarda la
                #    ULTIMA captura— asi que N eventos distintos se cuentan todos
                #    bajo el nombre del ultimo. Me mordio al escribir esto: el
                #    cruce de site-d reportaba 2 eventos donde habia 7.
                #    Con `$_` cada elemento es el suyo.
                $emit{$_}++ for $s =~ /data-event\s*=\s*["']([a-z0-9_]+)["']/gi;
                # 6-nov-2026 · LA CLAVE SIN COMILLAS (`dataLayer.push({ event: "x" })`), que es como la
                #    escribe medio mundo: una web que emitia tres eventos salia «no emite ningun evento».
                #    Y un nombre que se COMPONE (`event: "cm_" + nombre`) no se lee: el trozo entre
                #    comillas seguido de `+` no es un nombre (se cruzaria «cm_», que no existe), asi que se
                #    cuenta aparte y se dice. Control: med03-sin-comillas.
                $emit{$_}++ for $s =~ /['"]event['"]\s*:\s*['"]([a-z0-9_]+)['"](?!\s*\+)/gi;
                #    Las dos formas nuevas se leen solo DENTRO de un `.push({ … })`: un `{event: x}` suelto en
                #    el JS de una libreria (un plugin de WordPress, jQuery) no es un evento del dataLayer, y
                #    aqui se cruzaria contra el contenedor como si lo fuera.
                $emit{$_}++ for $s =~ /\.push\(\s*\{[^{}]*?(?<![\w.\$'"])event\s*:\s*['"]([a-z0-9_]+)['"](?!\s*\+)/gi;
                $compuestos += () = $s =~ /\.push\(\s*\{[^{}]*?(?<![\w.\$'"])['"]?event['"]?\s*:\s*(?:['"][^'"\n]*['"]\s*\+|[A-Za-z_\$][\w.\$]*\s*[,}+])/g;
                # 🔴 6-nov-2026 · Y LA CLAVE ABREVIADA (`push({ event, site: 'static', ...params })`), sin dos
                #    puntos: el nombre llega en la variable `event`, que es como lo escribe un ayudante
                #    `track(event, params)`. Las tres reglas de arriba piden `event:` y no la veian: una tienda
                #    que empuja todos sus eventos asi salia «no emite ningun evento con nombre» (medido el
                #    6-nov en su arbol). Cuenta como compuesto: se emite, y el nombre no se lee aqui.
                #    `event` tiene que ser una CLAVE: justo tras `{` o tras una coma, y seguida de `,` o `}`.
                #    `{ origen: event }` (el evento del DOM como valor) y `{ event_id, … }` no cuentan.
                #    Control: med03-abreviada (2 de 4 push; cualquier otra cifra, en rojo).
                $compuestos += () = $s =~ /\.push\(\s*\{(?:[^{}]*?,)?\s*event\s*[,}]/g;
                # 🔴 15-nov-2026 · Y EL OBJETO QUE SE EMPUJA POR UNA VARIABLE (`var payload = { event: evento };
                #    … dataLayer.push(payload)`). Es como lo escribe un ayudante que anade las claves en un
                #    bucle (una web nuestra, 14-nov). Las reglas de arriba piden el objeto escrito DENTRO del
                #    `push(`, y los eventos de ese ayudante no existian para el gate. Ahora un `push(IDENT)`
                #    cuenta cuando IDENT se asigna en el mismo JS a un objeto con la clave `event` (justo tras
                #    `{` o tras una coma): con el nombre entero entre comillas, como ese nombre, y se cruza;
                #    con una variable o un nombre que se compone, como compuesto. No cuentan un objeto sin la
                #    clave `event`, `{ origen: event }`, `{ event_id }` ni `push(arguments)`. Como las reglas
                #    de arriba, solo objetos sin llaves dentro.
                #    Control: med03-push-variable (devis_envoye por su patron y 2 compuestos, de 6 push).
                my %obj_ev;
                while ($s =~ /(?<![\w.\$])([A-Za-z_\$][\w\$]*)\s*=\s*\{([^{}]*)\}/g) {
                    my ($id, $c) = ($1, $2);
                    if ($c =~ /(?:^|,)\s*(['"]?)event\1\s*:\s*['"]([a-z0-9_]+)['"]\s*(?:,|\z)/i) { $obj_ev{$id} = $2 }
                    elsif ($c =~ /(?:^|,)\s*(['"]?)event\1\s*(?::|,|\z)/) { $obj_ev{$id} = '' }
                }
                for my $id ($s =~ /\.push\(\s*([A-Za-z_\$][\w\$]*)\s*\)/g) {
                    next unless exists $obj_ev{$id};
                    if ($obj_ev{$id} ne '') { $emit{$obj_ev{$id}}++ } else { $compuestos++ }
                }
                for my $n ($s =~ /gtag\(\s*['"]event['"]\s*,\s*['"]([a-z0-9_]+)['"]/gi) { $emit{$n}++; $gtag_lit{$n} = 1 }
                for my $f (sort keys %ayudante) {
                    $emit{$_}++ for $s =~ /(?<![\w.\$])\Q$f\E\(\s*\{[^{}]*?(?<![\w.\$'"])['"]?event['"]?\s*:\s*['"]([a-z0-9_]+)['"](?!\s*\+)/gi;
                }
                unless ($thanks_param) { $emit{$_}++ for $s =~ /data-thanks\s*=\s*["']([a-z0-9_]+)["']/gi }
            }
            my $nota_comp = $compuestos ? " · y $compuestos con un nombre que el JS compone (sin cruzar: no se puede leer)" : '';
            delete $emit{$_} for qw(gtm_js gtm_dom gtm_load js config);
            # nombres que el CONTENEDOR conoce
            # 🔴 6-nov-2026 · Y LOS QUE ESCUCHA POR PATRON. Un activador «evento personalizado» con
            #    «usar coincidencias de expresiones regulares» no escribe el nombre entre comillas: escribe
            #    `"arg1":"^(phone_click|email_click|devis_envoye)$"` en un predicado `_re` sobre {{Event}}.
            #    una web de servicios salia FALLO con `--gracias` por `devis_envoye`, y su contenedor si
            #    lo escuchaba (medido el 5-nov). Ahora se leen los predicados sobre la macro `__e` y se
            #    aplica cada uno como lo aplica GTM (_eq, _re, _cn, _sw, _ew; los negados no cuentan). Una
            #    mencion entre comillas ESCAPADAS no cuenta: en ese contenedor es la configuracion de una
            #    etiqueta de GA4, que no dispara nada. Y si hay disparadores por patron que no se pueden
            #    leer, lo que no aparece escrito queda NO VERIFICADO: no se sabe, que no es «no escucha».
            #    🔴 Y CUANDO SE LEEN, MANDAN ELLOS. El nombre entre comillas en cualquier sitio del fichero
            #    daba PASA a un evento que solo nombraba un predicado sobre la URL o uno NEGADO (el control
            #    med03-patron-otro, que paso en VERDE con la regla vieja y con la primera version de esta).
            #    Los activadores de evento de GTM son predicados sobre {{Event}}: si se leen, son la lista.
            #    La busqueda entre comillas queda para el contenedor cuyos predicados no se pueden leer.
            #    Control: med03-patron (PASA), med03-patron-otro (FALLO: el patron no lo cubre, y ni la
            #    mencion escapada, ni el predicado de la URL, ni el negado lo salvan) y
            #    med03-patron-ilegible (NO VERIFICADO).
            #    🔑 MEDIDO ANTES DE CREERSELO, en nueve webs nuestras el 6-nov: la de servicios pasa de FALLO
            #    a PASA (su patron), y otras dos pasaban de PASA a FALLO por `phone_click` y
            #    `generate_lead`. Ninguno de los dos se pierde: el contenedor de una lo manda a GA4 desde
            #    un activador de clic en enlace (tel:), y el de la otra escucha `cm_generate_lead` y lo manda
            #    con el nombre `generate_lead`. Es decir: el nombre es el `vtp_eventName` de una etiqueta,
            #    el contenedor lo ENVIA por otro activador, y lo que la pagina empuja con ese nombre no lo
            #    escucha nadie. Eso no es la conversion muerta de site-d: es AVISO, con lo que hay que mirar
            #    (que el otro activador cubra el mismo clic). Control: med03-patron-envia (AVISO).
            my $preds = gtm_predicados_de_evento($cjs);
            my $oye = sub {
                my $n = shift;
                return gtm_escucha($preds, $n) if $preds;
                return index($cjs, "\"$n\"") >= 0 || index($cjs, "'$n'") >= 0;
            };
            my $envia = sub { $cjs =~ /"vtp_eventName"\s*:\s*"\Q$_[0]\E"/ };
            my @por_patron = $preds ? grep { $oye->($_) && index($cjs, "\"$_\"") < 0 } sort keys %emit : ();
            my @por_otro   = $preds ? grep { !$oye->($_) && $envia->($_) } sort keys %emit : ();
            my %otro = map { $_ => 1 } @por_otro;
            my @sinescucha = grep { !$oye->($_) && !$otro{$_} } sort keys %emit;
            my @por_gtag = $ga_id ? grep { $reenvio || $gtag_lit{$_} } @sinescucha : ();
            my %pg = map { $_ => 1 } @por_gtag;
            @sinescucha = grep { !$pg{$_} } @sinescucha;
            my $patron_ilegible = !$preds && $cjs =~ /"function"\s*:\s*"_(?:re|cn|sw|ew)"/;
            if (@sinescucha && $patron_ilegible) {
                nv(lente=>'MEDICION', id=>'MED-03', titulo=>'cruce eventos <-> disparadores del contenedor',
                   dato=>scalar(@sinescucha).' de '.scalar(keys %emit).' eventos no aparecen escritos en gtm.js ('.join(' · ', @sinescucha).'), y el contenedor tiene disparadores por patron que no se han podido leer'.$nota_comp,
                   umbral=>'0 · todo nombre emitido lo escucha un disparador',
                   proc=>'G1 · 6-nov-2026: un patron sin leer no es «no escucha»',
                   hacer=>'mirar en GTM el activador de esos eventos (Vista previa, o el activador con su expresion regular)');
            } elsif (@sinescucha) {
                fallo(lente=>'MEDICION', id=>'MED-03', titulo=>'evento emitido que el contenedor NO escucha',
                      donde=>join(' · ', @sinescucha),
                      # La nota de los compuestos va en `hacer`, NO en el dato: el dato de un FALLO es su
                      # HUELLA, y una aceptacion firmada (la de una web de cliente, hasta el 25-nov)
                      # caducaria por una frase nueva del gate, sin que cambie nada del sitio.
                      dato=>scalar(@sinescucha).' de '.scalar(keys %emit).' eventos emitidos',
                      umbral=>'0 · todo nombre emitido aparece en gtm.js',
                      proc=>'G1 · site-d emite page_view_gracias y el contenedor escucha thank_you_view: TRES etiquetas de Ads que no han disparado nunca',
                      hacer=>'o se renombra el evento en la pagina, o se anade el disparador en GTM. Y despues se comprueba en Ads que llega (MED-13)'.($compuestos ? ". Ademas, $compuestos push con un nombre que compone el JS, sin cruzar: mirarlos en GTM Vista previa" : '').(@por_gtag ? '. Aparte, '.scalar(@por_gtag).' van a GA4 directos por gtag.js ('.join(' · ', @por_gtag).')' : ''));
            } elsif (@por_gtag) {
                aviso(lente=>'MEDICION', id=>'MED-03', titulo=>'el evento va a GA4 directo por gtag.js: el contenedor no lo escucha',
                      donde=>join(' · ', @por_gtag),
                      dato=>scalar(@por_gtag).' de '.scalar(keys %emit)." eventos emitidos no los escucha ningun activador del contenedor, y la pagina los manda a GA4 ($ga_id) con gtag('event', ".($reenvio ? '…) desde un reenvio con el nombre en una variable' : "'nombre')").(@por_otro ? ' · y '.scalar(@por_otro).' que el contenedor manda por otro activador ('.join(' · ', @por_otro).')' : '').$nota_comp,
                      umbral=>'todo nombre emitido lo escucha un activador sobre {{Event}}, o llega a GA4 por otro camino que se ha comprobado',
                      proc=>'G1 · 29-nov-2026: una web de servicios, cuatro eventos que GA4 recibe sin GTM y MED-03 en FALLO',
                      hacer=>'comprobar en GA4 (Tiempo real, o el informe de eventos) que llegan; y con ANUNCIOS, que ninguna conversion del contenedor (Ads, Meta) los espera: lo que va directo a GA4 no dispara ninguna etiqueta de GTM');
            } elsif (@por_otro) {
                aviso(lente=>'MEDICION', id=>'MED-03', titulo=>'el contenedor manda el evento por OTRO activador: lo que empuja la pagina no lo escucha nadie',
                      donde=>join(' · ', @por_otro),
                      dato=>scalar(@por_otro).' de '.scalar(keys %emit).' eventos emitidos: ninguno de sus activadores de evento lo escucha, y una etiqueta lo envia con ese nombre (vtp_eventName)'.$nota_comp,
                      umbral=>'todo nombre emitido lo escucha un activador sobre {{Event}}',
                      proc=>'G1 · 6-nov-2026: dos webs nuestras, phone_click (por un clic en tel:) y generate_lead (desde cm_generate_lead)',
                      hacer=>'comprobar en GTM que el otro activador cubre el mismo clic o envio que la pagina empuja; si lo cubre, el push de la pagina sobra');
            } elsif (%emit) {
                pasa(lente=>'MEDICION', id=>'MED-03', titulo=>'todo evento emitido tiene disparador',
                     dato=>join(' ', sort keys %emit).(@por_patron ? ' · por un disparador con patron: '.join(' ', @por_patron) : '').$nota_comp);
            } elsif ($compuestos) {
                # Solo nombres compuestos: el sitio SI emite, y el gate no puede leer cuales. Decir
                # «no emite ningun evento» seria falso; NO VERIFICADO pararia la puerta por una forma
                # de escribir JS. Es un aviso que dice lo que no se ha cruzado.
                aviso(lente=>'MEDICION', id=>'MED-03', titulo=>'el JS compone el nombre del evento: no se puede cruzar con el contenedor',
                      dato=>"$compuestos push con un nombre que se construye en el JS (una variable, o \"prefijo_\" + variable), ninguno escrito entero",
                      umbral=>'todo nombre emitido lo escucha un activador sobre {{Event}}', proc=>'G1 · 6-nov-2026',
                      hacer=>'mirar en GTM Vista previa que cada evento compuesto llega con un activador; o escribir el nombre entero en el JS para que se pueda cruzar');
            } else {
                aviso(lente=>'MEDICION', id=>'MED-03', titulo=>'el sitio no emite ningun evento con nombre',
                      umbral=>'>=1 evento de conversion', proc=>'G1',
                      hacer=>'puede ser correcto si el disparador es por URL (site-a usa _cn(PATH,"/merci")). Comprobar en GTM que existe ese disparador, y anotarlo: es el mecanismo REAL, no el que documentamos');
            }

            # ── MED-15 · DATOS PERSONALES HACIA LA MEDICION · 3-nov-2026 ──────
            # MED-03 cruza el NOMBRE de cada evento; nadie miraba lo que el evento
            # LLEVA. Un `email` en un dataLayer.push, o una etiqueta de GA4 con un
            # parametro que lee el campo del telefono, mete datos personales en
            # GA4: sus condiciones lo prohiben y no hay forma de sacarlos despues.
            # Lo pedian dos listas de auditoria de medicion de una agencia (Data
            # Quality y Cookie & CMP), y ningun gate lo miraba.
            # Dos mitades: (1) lo que empuja la propia web (@scan: pagina + JS
            # servido, sin comentarios) y (2) las variables del contenedor publico:
            # una variable de la capa de datos, un elemento de la pagina o un JS
            # propio que lee correo, telefono o nombre, usada en una etiqueta que
            # no esta en pausa. NO cuenta `user_data` (conversiones mejoradas:
            # Google lo cifra y es decision de quien lleva los anuncios); la recogida
            # AUTOMATICA de esos datos sale en AVISO por eso mismo.
            # 🔴 Una clave se reconoce solo tras `{` o `,`: `link:'tel:+32...'` no es
            #    una clave `tel`, y leerla asi tumbaba cada web con un clic al telefono.
            {
                my $PII = qr/^(?:e-?mail|correo|mail|phone|phone_?number|tel|telefono|tel\x{e9}fono|telephone|t\x{e9}l\x{e9}phone|mobile|movil|m\x{f3}vil|first_?name|last_?name|full_?name|nombre|apellidos?|prenom|pr\x{e9}nom|address|direccion|direcci\x{f3}n|adresse|dni|nif|nie|iban|birth_?date|fecha_?nacimiento)$/i;
                my $PIISEL = qr/(?:e-?mail|correo|phone|t[e\x{e9}]l[e\x{e9}]?f|telefono|nombre|apellido|\bnom\b|\bname\b|dni|nif)/i;
                my (@malos, @avisos);
                for my $s (@scan) {
                    next unless defined $s;
                    while ($s =~ /(dataLayer\.push\s*\(|gtag\s*\(\s*['"]event['"]\s*,[^,{)]*,)\s*\{([^{}]{0,600})\}/gi) {
                        my ($quien, $obj) = ($1, $2);
                        my @k = $obj =~ /(?:^|[{,])\s*['"]?([A-Za-z_\x{e0}-\x{ff}][\w\x{e0}-\x{ff}-]*)['"]?\s*:/g;
                        push @malos, map { "la web manda \x{ab}$_\x{bb} en ".($quien =~ /gtag/i ? "gtag('event')" : 'dataLayer.push') } grep { $_ =~ $PII } @k;
                    }
                }
                my $res;
                # Cada `var data = {` hasta el primero que sea JSON: un comentario puede nombrarlo antes.
                # (el `while //g` agota la busqueda y deja pos($cjs) sin marca para G9 de abajo)
                my @desde; push @desde, pos($cjs) while $cjs =~ /var\s+data\s*=\s*(?=\{)/g;
                PRUEBA: for my $p (@desde) {
                    for my $j (JSON::PP->new->utf8, JSON::PP->new) {
                        my ($d) = eval { $j->decode_prefix(substr($cjs, $p)) };
                        if (ref $d eq 'HASH' && ref $d->{resource} eq 'HASH') { $res = $d->{resource}; last PRUEBA; }
                    }
                }
                my $leido = $res && ref $res->{macros} eq 'ARRAY';
                my ($nvar, $ntag) = (0, 0);
                if ($leido) {
                    my @mac = @{ $res->{macros} };
                    my $txt = sub { my $v = shift; ref $v eq 'ARRAY' ? join(' ', grep { defined && !ref } @$v) : (defined $v && !ref $v ? $v : '') };
                    my %pii;
                    for my $i (0 .. $#mac) {
                        my $m = $mac[$i]; next unless ref $m eq 'HASH'; $nvar++;
                        my $f = $m->{function} // '';
                        if ($f eq '__v') {
                            my ($ult) = $txt->($m->{vtp_name}) =~ /([^.]+)$/;
                            $pii{$i} = "la variable \x{ab}".$txt->($m->{vtp_name})."\x{bb}" if defined $ult && $ult =~ $PII;
                        } elsif ($f eq '__d') {
                            my $sel = join ' ', map { $txt->($m->{$_}) } qw(vtp_elementId vtp_elementSelector);
                            $pii{$i} = "el elemento \x{ab}$sel\x{bb}" if $sel =~ $PIISEL;
                        } elsif ($f eq '__jsm') {
                            $pii{$i} = 'un JS propio que lee un campo del formulario'
                                if $txt->($m->{vtp_javascript}) =~ /(?:querySelector|getElementById|getElementsByName)[^;]{0,80}$PIISEL[^;]{0,80}\.value/i;
                        }
                    }
                    my $anda; $anda = sub {
                        my ($nodo, $ruta, $out) = @_;
                        if (ref $nodo eq 'ARRAY') {
                            if (@$nodo == 2 && ($nodo->[0] // '') eq 'macro' && ($nodo->[1] // '') =~ /^\d+$/) { push @$out, [$ruta, $nodo->[1]]; return; }
                            my $nom = '';
                            if (@$nodo && ($nodo->[0] // '') eq 'map') {
                                for (my $k = 1; $k < $#$nodo; $k += 2) { $nom = $nodo->[$k+1] if !ref $nodo->[$k] && $nodo->[$k] =~ /^(?:parameter|name|key)$/ && !ref $nodo->[$k+1]; }
                            }
                            $anda->($_, ($nom ne '' ? "$ruta.$nom" : $ruta), $out) for @$nodo;
                        } elsif (ref $nodo eq 'HASH') {
                            for my $k (sort keys %$nodo) { next if $k =~ /user_?data|userData|enhanced|cssProvided/i; $anda->($nodo->{$k}, "$ruta.$k", $out); }
                        }
                    };
                    for my $t (@{ $res->{tags} || [] }) {
                        next unless ref $t eq 'HASH';
                        my $f = $t->{function} // '';
                        next if $f eq '__paused';
                        if ($f eq '__ogt_1p_data_v2') {
                            push @avisos, 'la etiqueta de Google recoge sola correo, telefono o direccion de los formularios (datos de usuario automaticos)'
                                if $t->{vtp_isAutoEnabled} && ($t->{vtp_isEnabled} // 1);
                            next;
                        }
                        next if $f =~ /^__(?:ccd_|ogt_)/;
                        $ntag++;
                        my @refs; $anda->($t, '', \@refs);
                        my $ev = $txt->($t->{vtp_eventName}); $ev = $ev ne '' ? " ($ev)" : '';
                        for my $r (@refs) {
                            my ($param) = $r->[0] =~ /([^.]+)$/; $param //= '';
                            next unless $pii{ $r->[1] } || ($param =~ $PII && $r->[0] =~ /EventSettings|eventParameters|fieldsToSet|userProperties/i);
                            push @malos, "la etiqueta $f$ev manda ".($pii{ $r->[1] } // 'una variable')." como \x{ab}$param\x{bb}";
                        }
                    }
                }
                my %visto; @malos = grep { !$visto{$_}++ } @malos;
                if (@malos) {
                    fallo(lente=>'MEDICION', id=>'MED-15', titulo=>'datos personales hacia la medicion',
                          donde=>join(' · ', @malos), dato=>scalar(@malos).' envios con correo, telefono, nombre o documento',
                          umbral=>'0 · ningun evento ni etiqueta lleva datos de la persona',
                          proc=>'listas de auditoria de medicion (Data Quality, Cookie & CMP) · 3-nov-2026',
                          hacer=>'quitar el parametro. Si es para conversiones mejoradas, va por user_data, que Google cifra, y lo decide quien lleva los anuncios');
                } elsif (!$leido) {
                    aviso(lente=>'MEDICION', id=>'MED-15', titulo=>'datos personales hacia la medicion: solo se miro la web',
                          dato=>'la pagina y su JS no mandan ninguno; el contenedor no trae un JSON legible',
                          umbral=>'0 · ningun evento ni etiqueta lleva datos de la persona', proc=>'3-nov-2026',
                          hacer=>'mirar las variables de las etiquetas en la interfaz de GTM');
                } elsif (@avisos) {
                    aviso(lente=>'MEDICION', id=>'MED-15', titulo=>'datos de usuario automaticos en la etiqueta de Google',
                          dato=>join(' · ', @avisos), umbral=>'decidido y escrito por quien lleva los anuncios; en una web de salud, tambien por el cliente',
                          proc=>'3-nov-2026', hacer=>'confirmar con quien lleva los anuncios que es a proposito, o apagarlo en la etiqueta de Google');
                } else {
                    pasa(lente=>'MEDICION', id=>'MED-15', titulo=>'ningun dato personal hacia la medicion',
                         dato=>"web y contenedor: $nvar variables, $ntag etiquetas");
                }
            }

            # G9 · politica de cookies contra los proveedores REALES del contenedor
            # 8-sep-2026 - ESTO MIRABA SOLO EL CONTENEDOR, Y ESA PREMISA ES FALSA.
            # Una web puede cargar un tercero desde su PROPIO JavaScript, y hay un
            # motivo bueno para hacerlo: el Consent Mode de Google no gobierna un
            # pixel de Meta, asi que dentro de GTM harian falta dos permisos en dos
            # sitios que pueden divergir; en el JS del sitio la condicion es una y
            # es la misma casilla que la persona ve.
            # Lo destapo site-e.example al poner su pixel: MED-07 no veia a
            # Meta y MED-07b avisaba de que "la politica declara un proveedor que
            # el sitio NO carga" sobre una politica que decia la verdad. Un aviso
            # falso enseña a ignorar los avisos, que es como muere un gate.
            # @scan ya trae la pagina y el JS servido: lo monta MED-03 arriba.
            my $propio = join("\n", grep { defined } @scan);
            my %prov;
            $prov{'Google Ads'}   = 1 if $cjs =~ /AW-\d+/ || $propio =~ /AW-\d{9,}/;
            $prov{'Google Analytics'} = 1 if $cjs =~ /G-[A-Z0-9]{8,}/ || $propio =~ /G-[A-Z0-9]{9,}/;
            $prov{'Floodlight'}   = 1 if $cjs =~ /DC-\d+/ || $propio =~ /DC-\d{6,}/;
            $prov{'Meta / Facebook'} = 1 if $cjs =~ /fbevents|connect\.facebook/
                                         || $propio =~ /fbevents|connect\.facebook/;
            my $pol = '';
            my $polurl = '';
            # 🔴 26-sep-2026 · LA POLITICA SE BUSCABA SOLO EN RUTAS FIJAS, y en
            #    castellano y frances. En cuanto MED-07 empezo a correr sobre la
            #    medicion de la casa, una web con su politica en /privacy.html,
            #    enlazada desde el pie de cada pagina, salio FALLO «no hay pagina
            #    de cookies/privacidad» -y un FALLO de aqui cierra la puerta-.
            #    Las rutas fijas se quedan, y ademas cuenta cualquier enlace
            #    INTERNO de la portada cuya ruta o texto hable de privacidad o
            #    cookies: la web dice donde tiene su politica, no hay que adivinarlo.
            #    ⚠️ Solo ensancha donde se BUSCA la politica: lo que se exige que
            #       nombre sigue siendo lo mismo, y una pagina que no existe (404)
            #       sigue sin contar.
            my @rutas_pol = map { "$ROOT$_" } qw(/politica-cookies /politica-de-cookies /politique-cookies /cookies /cookie-policy /politica-privacidad /politique-confidentialite /privacidad /privacy /privacy-policy);
            { my %ya = map { $_ => 1 } @rutas_pol;
              while ($h =~ /(<a\b[^>]*>)(.*?)<\/a\s*>/gis) {
                  my ($tag, $txt) = ($1, $2);
                  my $href = attr($tag, 'href') or next;
                  my $u = abs_url($href, "$ROOT/") or next;
                  next unless is_internal($u);
                  $u =~ s/#.*\z//s;
                  (my $txt_plano = $txt) =~ s/<[^>]*>/ /g;
                  next unless $u =~ m{privac|cookie|confidential|datenschutz|rgpd|gdpr}i
                           || $txt_plano =~ /privac|cookie|confidential|datenschutz/i;
                  push @rutas_pol, $u unless $ya{$u}++;
              } }
            for my $u (@rutas_pol) {
                my $x = fetch($u);
                if ($x->{code} == 200) { $pol .= tag_text($x->{body}); $polurl ||= $u }
            }
            if ($pol eq '') {
                fallo(lente=>'MEDICION', id=>'MED-07', titulo=>'hay contenedor y no hay pagina de cookies/privacidad',
                      umbral=>'una pagina alcanzable', proc=>'qa-final.sh §5 · G9', hacer=>'publicarla antes de que el contenedor cargue nada');
            } else {
                my @nonombrados = grep { my $p = $_; my $k = ($p =~ /Google/ ? 'Google' : ($p =~ /Meta/ ? 'Facebook|Meta' : $p));
                                         $pol !~ /$k/i } sort keys %prov;
                @nonombrados
                  ? fallo(lente=>'MEDICION', id=>'MED-07', titulo=>'la politica no nombra a un proveedor que el contenedor SI carga',
                          donde=>$polurl, dato=>'sin nombrar: '.join(' · ', @nonombrados),
                          umbral=>'cada proveedor real, por su nombre, con sus cookies y su plazo',
                          proc=>'G9 · deriva en las DOS direcciones: site-d no nombra a Google y escribe cookies de publicidad; site-c declara _ga y Facebook que el sitio migrado YA NO pone',
                          hacer=>'nombrar al tercero y sus cookies (_ga, _gid, _gcl_au). Solo loja.site-b lo hace hoy')
                  : pasa(lente=>'MEDICION', id=>'MED-07', titulo=>'la politica nombra a los proveedores reales', dato=>join(' · ', sort keys %prov));
                # al reves
                my @fantasma;
                push @fantasma, 'Facebook/Meta' if $pol =~ /facebook|meta pixel/i && !$prov{'Meta / Facebook'};
                push @fantasma, 'Google Analytics' if $pol =~ /_ga\b|analytics/i && !$prov{'Google Analytics'};
                @fantasma and aviso(lente=>'MEDICION', id=>'MED-07b', titulo=>'la politica declara un proveedor que el sitio NO carga',
                                    donde=>$polurl, dato=>join(' · ', @fantasma), umbral=>'la politica describe lo que hay, ni mas ni menos',
                                    proc=>'G9 · site-c declara 98 filas de caducidad de cookies que ya no pone',
                                    hacer=>'quitarlo. Una politica que sobra tambien es una politica falsa, y se audita igual');
                # 24-ago-2026 · ESTE CHECK EXISTE PARA ESTO Y NO LO VEIA.
                # site-c.example servia su politica de privacidad con la
                # PLANTILLA POR DEFECTO DE WORDPRESS pegada dentro: 12 parrafos
                # que empiezan literalmente por "Texto sugerido:", secciones
                # sobre comentarios, registro de usuarios y Gravatar que esa web
                # no tiene, y el dominio de la agencia ANTERIOR publicado como
                # si fuera el suyo -tambien en la meta description, que es lo
                # que Google indexa-. En vivo desde el 6-ago, y qa-maestro daba
                # FALLO 0. El check solo buscaba "pendiente de revision", que es
                # UNA forma de decirlo; "Texto sugerido:" es la que sale de
                # serie en cualquier WordPress en espanol. Tres de las cinco
                # webs vienen de WordPress.
                ($pol =~ /pendiente de revisi/i
                 || $pol =~ /texto\s+sugerido\s*:/i        # WordPress ES
                 || $pol =~ /suggested\s+text\s*:/i        # WordPress EN
                 || $pol =~ /texte\s+sugg.r.\s*:/i)        # WordPress FR
                  and fallo(lente=>'MEDICION', id=>'MED-08', titulo=>'la politica esta marcada como borrador EN VIVO',
                            donde=>$polurl, umbral=>'ninguna pagina legal en produccion dice que no esta revisada',
                            proc=>'G9 · site-d lo tiene asi, bajo un formulario de clinica dental con texto libre',
                            hacer=>'o se revisa, o se quita la frase, o no se publica. Las tres son mejores que la actual');
            }
        }

        # G13 · casillas premarcadas (en TODAS las paginas: el banner puede
        # diferir entre plantillas, y aqui se miraba solo la home)
        my @premarcadas;
        { my %v;
          for my $p (@vistas) {
            my $b = fetch($p)->{body} // '';
            for my $inp ($b =~ /(<input\b[^>]*type=["']checkbox["'][^>]*>)/gi) {
                next unless $inp =~ /\bchecked\b/i;
                my $n = lc((attr($inp,'data-cc') // attr($inp,'name') // attr($inp,'id') // ''));
                # 8-sep-2026 - "necess" NO CASA CON EL CASTELLANO. La exencion cubria
                # "necessary" (EN) y "tecnic", y en espanol es "necesarias", con UNA
                # sola ese: la casilla obligatoria de un banner en castellano salia
                # acusada de premarcada. Lo destapo site-e.example el dia que
                # encendio su banner, y habria acusado igual a cualquier otra web en
                # espanol -que son tres de las cinco-.
                # Se acorta a "neces", que cubre necesaria/necesarias/necessary a la
                # vez; "tecnic" cubre tecnica/tecnicas/tecnico y el catalan "tecnic".
                next if $n =~ /neces|tecnic|essential|required/;
                my $k = ($n || substr($inp,0,50));
                push @premarcadas, $k unless $v{$k}++;
            }
          } }
        @premarcadas ? fallo(lente=>'MEDICION', id=>'MED-06', titulo=>'casilla de analitica o publicidad PREMARCADA',
                             donde=>join(' · ', @premarcadas), umbral=>'ninguna distinta de «necesarias» lleva checked',
                             proc=>'G13 · site-a y site-d. Matiz honesto: el consent default esta en denied, asi que no se dispara nada sin pulsar. Es defecto de FORMA del consentimiento, no fuga de datos',
                             hacer=>'quitar checked. Quien abre «Configurar» y pulsa «Guardar» sin tocar nada esta otorgando sin haberlo elegido')
                     : pasa(lente=>'MEDICION', id=>'MED-06', titulo=>'sin casillas premarcadas');
    }

    # ── G12 · todo data-* que escriba el generador tiene lector en el runtime ─
    #
    # 🔴 ARREGLO 11-ago-2026 · ESTE CHECK ACUSABA POR DOS MOTIVOS FALSOS, y los
    #    dos verificados a mano en site-a antes de tocar nada:
    #
    #    1 · EL PATRON DE LECTOR NO ENTENDIA UN SELECTOR CON VALOR.
    #        Era `\[data-([a-z0-9-]+)\]`, o sea: solo `[data-x]` a secas. El
    #        lector real de site-a es
    #            script.js:263  ev.target.closest('[data-pop-act="close"]')
    #        y por llevar `="close"` no casaba. El atributo TIENE lector desde
    #        que se escribio, y el gate llevaba desde entonces acusandolo.
    #        Ahora se reconocen las seis formas de selector de atributo de CSS
    #        (`=`, `~=`, `|=`, `^=`, `$=`, `*=`) ademas del `[attr]` pelado, y
    #        `dataset['popAct']` junto al `dataset.popAct` que ya se leia.
    #
    #    2 · SE ACUSABA A UN data-* QUE NO SE EMITE EN NINGUNA PAGINA.
    #        `data-col` y `data-sec` viven en `_gen.ps1` de site-a dentro de dos
    #        ramas que hoy no dispara ninguna pagina: el barrido los veia en el
    #        fichero y los daba por emitidos. Un atributo que no llega al HTML
    #        no tiene nada que leer: es NO APLICA, no FALLO.
    #        Lo EMITIDO se cuenta ahora SOLO desde .html del repo y desde las
    #        paginas realmente servidas, nunca desde el generador.
    #
    #    ⚠️ CONTROL NEGATIVO DE ESTE ARREGLO, y es el caro: site-d emitia
    #       `data-thanks` en `gracias/index.html` SIN lector, y eso era la
    #       conversion muerta. Ese caso cae del lado EMITIDO, asi que sigue
    #       saltando. Si algun dia deja de saltar, este arreglo esta roto.
    #
    #    ⚠️ Y LA GUARDA QUE IMPIDE QUE EL FILTRO CIEGUE EL CHECK: si no se ha
    #       podido leer NINGUNA fuente de emision (repo sin .html y sin red),
    #       no se filtra nada —se acusa como antes— y se dice en el DATO. Un
    #       filtro que no sabe distinguir no puede absolver.
    if ($opt{repo} ne '' && -d $opt{repo}) {
        my (%escritos, %leidos, %emitidos);
        my $fuentes = 0;    # de cuantas fuentes de EMISION se ha podido leer
        my @files;
        my @stack = ($opt{repo});
        while (@stack) {
            my $d = pop @stack;
            opendir(my $dh, $d) or next;
            for my $e (readdir $dh) {
                # 🔴 `_migrate/` ES CODIGO DEL CLIENTE, NO NUESTRO (11-ago-2026).
                #    Ahi vive su web capturada tal cual, como evidencia para
                #    auditar la migracion, y no se despliega. Escanearla hacia
                #    que MED-05 nos acusara de `data-accordion-index` y
                #    `data-bullet-index` del Elementor de site-c: 4 de los 5
                #    huerfanos que reportaba salian de su HTML viejo. Acusar a
                #    alguien del codigo de otro no es un gate estricto, es ruido
                #    — y el ruido es lo que hace que un gate se acabe apagando.
                #    ⚠️ Los generadores NUESTROS (`_gen.ps1`) SIGUEN escaneandose:
                #       la exclusion es por carpeta de ORIGEN, no por «lo que
                #       empieza por guion bajo».
                # 🔴 7-nov-2026 · Y LA EVIDENCIA Y LAS MAQUETAS, por NOMBRE y en lista
                #    cerrada, por lo mismo que `_migrate/`: no se despliegan. Una hoja de
                #    `_diseno/` (D-039) emitia el `data-dc-drop` de su herramienta de
                #    maquetar y una tienda salia FALLO; y al reves, una copia de ANTES en
                #    `_medicion/` que si leia un atributo absolvia al arbol que sube sin el.
                #    Fixtures maqueta-interna y lector-en-evidencia, en rojo contra la regla
                #    de antes. ⚠️ Fuera de la lista, a proposito: `_spec/` (plantillas del
                #    generador en cinco webs), `_src/`, `_og/` y `_candidato/` (el arbol
                #    generado), que son codigo o lo que sube.
                next if $e =~ /^\.|^node_modules$|^_deploy$|^_migrate$/;
                next if $d eq $opt{repo}
                     && $e =~ /^_(diseno|design|qa|medicion|seo|cro|notas|tareas|research|archivo|audit-arbol)$/;
                my $p = "$d/$e";
                if (-d $p) { push @stack, $p }
                # 🔴 2-sep-2026 · ENTRA `css`, Y ES UN AGUJERO QUE LLEVABA AQUI DESDE SIEMPRE.
                #    Abajo hay un patron de lectores que dice, literalmente, «las seis
                #    formas de CSS» y casa `[data-x]` con y sin valor... sobre ficheros a
                #    los que este filtro NUNCA le dejaba llegar. O sea: el lector de CSS
                #    solo se veia si el selector estaba INCRUSTADO en un .html o un .js, y
                #    un `[data-x]` en la hoja de estilos -- que es donde vive -- no contaba.
                #    Medido en climentmedia: un `content: attr(data-label)` acotado con
                #    `td[data-label]::before` en styles.css salia acusado de «data-* SIN
                #    lector», con el lector escrito y funcionando a dos lineas del atributo.
                #    Es la familia del falso positivo del 11-ago: el check era correcto y el
                #    ALCANCE del barrido, no. Un gate que acusa de mas se acaba desactivando.
                elsif ($e =~ /\.(html|js|css|ps1|sh|php)$/i) { push @files, $p }
            }
            closedir $dh;
        }
        # 🔴 NO-DETERMINISMO ARREGLADO EN ORIGEN (11-ago-2026). `readdir` no
        #    promete orden, y unas lineas mas abajo `$escritos{$_} //= $f`
        #    guarda EL PRIMER fichero donde aparece cada data-*. Sin ordenar,
        #    un atributo escrito en dos sitios se reportaba unas veces con un
        #    fichero y otras con el otro: el DONDE cambiaba solo entre corridas
        #    del mismo arbol. Eso hacia que una aceptacion VALIDA dejase de
        #    casar sin que nadie hubiera tocado nada — el camino mas corto para
        #    que alguien deje de fiarse del fichero y lo apague.
        #    Se ordena la LISTA, que es la causa, en vez de normalizar la
        #    huella, que solo taparia el sintoma.
        @files = sort @files;
        for my $f (@files) {
            open my $fh, '<:raw', $f or next; local $/; my $c = <$fh>; close $fh;
            # ⚠️ `$_`, NO `$1`: ver la nota de MED-03. Con `$1` este barrido
            #    reportaba «2 atributos» en site-d y se dejaba fuera justo
            #    data-thanks, que es EL defecto que existe para encontrar.
            $escritos{$_} //= $f for $c =~ /\bdata-([a-z][a-z0-9-]{2,})\s*=\s*["']/gi;
            # 🔴 EMITIDO ≠ ESCRITO. Solo un .html demuestra que el atributo llega
            #    de verdad al marcado; el generador tiene ramas que no dispara
            #    nadie (site-a: data-col y data-sec).
            if ($f =~ /\.html?$/i) {
                $fuentes++;
                # 🔴 INSIDE A TAG, not anywhere in the file. The pattern used to run
                #    over the whole content, so any PROSE naming `data-x="v"` counted
                #    as markup. Measured case: a page that is escaped documentation
                #    inside a <pre> — `&lt;div data-event=…` — with not one real
                #    attribute in it (0 matches of `<tag ... data-event=`). MED-05
                #    accused it of emitting data-event and data-loc with no reader,
                #    and held up a deploy.
                #    Emitted means the browser sees an ATTRIBUTE, so look only inside
                #    `<...>`, which is the only place an attribute can exist.
                #    ⚠️ What it costs: `[^>]*` stops at the first `>`, so a `>` inside
                #       an earlier attribute VALUE would hide the data-* after it.
                #       Rare in generated HTML, and it fails towards NOT accusing —
                #       the behaviour it replaces was accusing outright.
                for my $tag ($c =~ /<[a-zA-Z][^>]*>/g) {
                    $emitidos{lc $_} = 1 for $tag =~ /\bdata-([a-z][a-z0-9-]{2,})\s*=\s*["']/gi;
                }
            }
            $leidos{$_}++  for $c =~ /getAttribute\(\s*['"]data-([a-z0-9-]+)['"]/gi;
            $leidos{$_}++  for $c =~ /dataset\.([a-zA-Z0-9_]+)/g;
            $leidos{$_}++  for $c =~ /dataset\[\s*['"]([a-zA-Z0-9_-]+)['"]\s*\]/g;
            # SELECTOR DE ATRIBUTO, con valor o sin el. Las seis formas de CSS
            # (`=` `~=` `|=` `^=` `$=` `*=`) y el `[data-x]` pelado. El lector de
            # site-a —`[data-pop-act="close"]`— caia justo por el `="close"`.
            $leidos{$_}++  for $c =~ /\[\s*data-([a-z0-9-]+)\s*(?:[~|^\$*]?=|\])/gi;
            # 🔴 6-nov-2026 · EL NOMBRE EN UNA CONSTANTE. El tema de una tienda (minificado)
            #    guarda el nombre del atributo en una const y lee con ella:
            #        const HYDRATION_KEY_ATTRIBUTE="data-hydration-key", …
            #        el.getAttribute(HYDRATION_KEY_ATTRIBUTE) · querySelectorAll(`[${…}]`)
            #    Los patrones de arriba solo ven el nombre ESCRITO en la llamada, y MED-05
            #    acusaba de «sin lector» a un atributo que se lee en tres sitios (medido en
            #    el morph.js servido ese dia). Una constante con «data-x» cuenta como
            #    lector solo si se USA para leer: getAttribute/hasAttribute/getAttributeNode
            #    con ella, o un selector `[${ella}`. Escribir con ella (setAttribute) no es
            #    leer: fixture constante-que-solo-escribe, que sigue en FALLO.
            my %const_attr;
            while ($c =~ /(?:\b(?:const|let|var)\s+|,\s*)([A-Za-z_\$][\w\$]*)\s*=\s*(["'])data-([a-z0-9-]+)\2/g) {
                $const_attr{$1} = $3;
            }
            for my $nom (keys %const_attr) {
                $leidos{$const_attr{$nom}}++
                    if $c =~ /\b(?:getAttribute|hasAttribute|getAttributeNode)\s*\(\s*\Q$nom\E\s*\)/
                    || $c =~ /\[\s*\$\{\s*\Q$nom\E\s*\}/;
            }
        }
        # La otra fuente de emision: lo que el sitio SIRVE de verdad. Hace falta
        # para un repo que no versiona el HTML (se genera al desplegar): sin
        # esto, ahi %emitidos saldria vacio y el filtro cegaria el check entero.
        my $vistas_mudas = 0;
        for my $p (@vistas) {
            my $b = fetch($p)->{body} // '';
            unless (length $b) { $vistas_mudas++; next }
            $fuentes++;
            # Same tag-scoping as above, for the same reason: fix only the repo
            # branch and the gate starts accusing again the moment the page is
            # SERVED. Half a correction is the one that deceives, because the
            # symptom disappears until the next deploy.
            for my $tag ($b =~ /<[a-zA-Z][^>]*>/g) {
                $emitidos{lc $_} = 1 for $tag =~ /\bdata-([a-z][a-z0-9-]{2,})\s*=\s*["']/gi;
            }
        }
        # 🔴 EL VOCABULARIO DEL PROPIO GATE NO ES UN HUERFANO (11-ago-2026).
        #    `data-sec` y `data-tipo` no los lee ningun JS del sitio: los leo YO,
        #    aqui, desde EST-01/EST-02c y desde structure-gate.js. Y `09 §1` los
        #    EXIGE. Sin esta exencion el gate se contradice en la misma corrida:
        #    una lente pide el atributo y otra acusa de emitirlo. Medido en
        #    climentmedia, que salia FALLO por el unico `data-sec` que tenia.
        #    ⚠️ La exencion es por NOMBRE EXACTO y esta cerrada a estos dos. No
        #       vale para un `data-loquesea` que alguien declare «de herramienta»:
        #       el defecto que este check existe para cazar —el `data-thanks` de
        #       site-d, que era la conversion muerta— sigue entrando entero.
        # 31-oct-2026 · Y LOS DE forms-gate.js: `data-envio-js`, `data-guarda-doble` y `data-pasos` son declaraciones que
        #    ESE gate pide para dejar de avisar o para medir un formulario por pasos. Sin ellos aqui, climentmedia (T2) salia
        #    MED-05 FALLO por obedecer a forms-gate: la misma contradiccion de arriba, entre dos gates en vez de entre dos lentes.
        my %VOCAB_GATE = map { $_ => 1 } qw(sec tipo envio-js guarda-doble pasos);
        my (@huerfanos, @noaplica);
        for my $k (sort keys %escritos) {
            next if $VOCAB_GATE{$k};
            my $camel = $k; $camel =~ s/-(\w)/\u$1/g;
            next if $leidos{$k} || $leidos{$camel};
            # NO APLICA: escrito en el repo pero que no llega a ninguna pagina.
            # Solo se absuelve si se ha podido MIRAR alguna pagina (`$fuentes`).
            if ($fuentes && !$emitidos{lc $k}) {
                push @noaplica, "data-$k (solo en ".($escritos{$k} =~ s/^\Q$opt{repo}\E.?//r).")";
                next;
            }
            push @huerfanos, "data-$k (escrito en ".($escritos{$k} =~ s/^\Q$opt{repo}\E.?//r).")";
        }
        # 🔴 EL METODO, EN EL DATO. Un numero sin su procedencia no se puede
        #    rastrear, y este lleva un filtro nuevo dentro.
        my $metodo = $fuentes
            ? sprintf('emision leida de %d pagina%s (%d data-* llegan al marcado)',
                      $fuentes, ($fuentes==1?'':'s'), scalar(keys %emitidos))
            : 'SIN fuente de emision legible: no se filtra nada, se acusa todo lo escrito';
        $metodo .= ' · '.scalar(@noaplica).' NO APLICA (escritos y nunca emitidos): '
                 . join(', ', @noaplica[0..($#noaplica>2?2:$#noaplica)]) if @noaplica;
        @huerfanos ? fallo(lente=>'MEDICION', id=>'MED-05', titulo=>'data-* emitido por el generador SIN lector en el runtime',
                           donde=>join("\n                 ", @huerfanos[0..($#huerfanos>4?4:$#huerfanos)]),
                           ev=>[@huerfanos],
                           # 🔴 LA OTRA MITAD DEL NO-DETERMINISMO DE MED-05, y esta
                           #    NO se arregla en origen: el filtro «NO APLICA»
                           #    necesita saber que data-* LLEGAN al marcado, y eso
                           #    se lee descargando paginas. Si una no baja, el
                           #    filtro absuelve de menos y la lista de huerfanos
                           #    crece —de ahi el «3 atributos» y luego «2»—. No es
                           #    orden de hash: es que se ha medido otra cosa.
                           #    Se DICE en vez de disimularlo: aceptacion PARCIAL.
                           ev_parcial=>($vistas_mudas
                               ? sprintf('%d de %d paginas no se han podido leer: el filtro de «escrito y nunca emitido» va degradado y la lista de huerfanos puede crecer o encoger entre corridas',
                                         $vistas_mudas, scalar(@vistas))
                               : ''),
                           dato=>scalar(@huerfanos).' atributos · '.$metodo,
                           umbral=>'por cada data-X que LLEGA al marcado, un getAttribute/dataset/[data-X] (con o sin valor) en el repo · lo escrito y nunca emitido es NO APLICA',
                           proc=>'G12 · data-thanks lo escribia site-d en gracias/index.html y no existia en ningun .js: esa era la conversion muerta. Arreglo 11-ago-2026: el patron no entendia `[data-x="v"]` y se acusaba a data-* de ramas del generador que no dispara nadie',
                           hacer=>'o se anade el lector, o se quita el atributo. Un contrato que no cumple nadie es peor que no tenerlo')
                   : pasa(lente=>'MEDICION', id=>'MED-05', titulo=>'todo data-* tiene lector',
                          dato=>scalar(keys %escritos).' atributos escritos · '.$metodo);
    } else {
        nv(lente=>'MEDICION', id=>'MED-05', titulo=>'data-* emitido sin lector en el runtime',
           umbral=>'por cada data-X emitido, un lector en el JS del mismo repo',
           proc=>'G12 · es la CAUSA del fallo de conversion de site-d',
           hacer=>'volver a correr con --repo C:/ruta/al/repo. Es un grep cruzado de dos listas y tarda un segundo');
    }

    # ── Formulario: receptor y doble envio ──────────────────────────────────
    # 🔴 22-sep-2026 · LA PAGINA DEL FORMULARIO SE ELEGIA POR SU POSICION EN LA
    #    LISTA, y si no tenia formulario MED-10, MED-11 y MED-09 NO SE EMITIAN:
    #    ni PASA, ni FALLO, ni NO VERIFICADO. Era `$cu ||= $URLS[0]`: sin
    #    --contacto y sin una URL que nombrara «contacto», se miraba solo la
    #    PRIMERA de la lista. Medido con fixtures-lenses/med-formulario-en-portada
    #    (dos paginas, el formulario solo en la portada): portada primero, MED-09
    #    y MED-11 FALLO; servicios primero, las tres desaparecian del informe. El
    #    mismo sitio, dos veredictos, y el segundo en silencio. Es el defecto que
    #    la lente de ACCESIBILIDAD arreglo el 19-ago y esta no heredo.
    #    Ahora el formulario SE BUSCA entre las paginas leidas y, si no aparece en
    #    ninguna, se DICE. La pagina la elige `pagina_del_formulario`, la MISMA
    #    funcion que usa ACCESIBILIDAD (22-sep, mas tarde): las dos lentes miden
    #    el mismo formulario, en un orden que no sale de la lista.
    my ($cu, $cb, $n_cand) = pagina_del_formulario();
    # 5-nov-2026 · el formulario que escribe el JS de una pagina leida (ver
    #   `formulario_del_js`). La pagina es la que lo carga, y su cuerpo va con el
    #   marcado detras: sus scripts dan la guarda de doble envio (MED-11) y su
    #   pie el enlace de privacidad (MED-09).
    my $fjs = $cu eq '' ? formulario_del_js() : {};
    if ($cu eq '' && $fjs->{marcado}) {
        $cu = $fjs->{pagina};
        $cb = $fjs->{cuerpo} . "\n" . $fjs->{marcado};
    }
    if ($cu eq '') {
        my $sin = arbol_sin_formulario();
        for my $f (['MED-10', 'receptor del formulario'],
                   ['MED-11', 'guarda de doble envio'],
                   ['MED-09', 'plazo de conservacion de los datos del formulario']) {
            if ($sin) {
                pasa(lente=>'MEDICION', id=>$f->[0], titulo=>"NO APLICA: $f->[1]",
                     dato=>"el arbol no tiene formulario: 0 <form> y 0 campos de escribir en sus $sin paginas ni en su JS",
                     proc=>'5-nov-2026 · sin formulario, estas tres salian NO VERIFICADO siempre (una web nuestra, 83 de 83 paginas) y la puerta pedia --aun-asi');
                next;
            }
            nv(lente=>'MEDICION', id=>$f->[0], titulo=>$f->[1],
               dato=>'ninguna de las '.$n_cand.' paginas leidas trae un <form>'
                     .($fjs->{nota} ? "; $fjs->{nota}" : ''),
               umbral=>'si el sitio tiene formulario, esto TIENE que medirse: es por donde llegan los leads, y sus datos los que hay que purgar',
               proc=>'G8 · PC3 · antes del 22-sep estas tres se saltaban en silencio si la primera URL de la lista no tenia formulario',
               hacer=>($fjs->{nota}
                   ? 'el <form> lo crea el JS: si su marcado va entero en una cadena (<form ...>...</form>) de un script que carga una pagina leida, este check lo mide solo; si no, abrirlo en el navegador y medirlo a mano'
                   : 'si hay formulario y no sale aqui, pasar --contacto /ruta/ y volver a correr: el gate no lo esta viendo'));
        }
    }
    if ($cu ne '') {
        my ($fo) = $cb =~ /(<form\b[^>]*>)/i;
        my $act = attr($fo,'action');
        # 5-nov-2026 · Un formulario que crea el JS no lleva action: lo envia su
        #   manejador de submit con fetch. El destino se lee del JS (cadena, o el
        #   valor del nombre que usa: `LEAD_ENDPOINT: '/api/lead'`) y se mide como
        #   un action. Si no se resuelve, NO VERIFICADO con la expresion: un
        #   «SIN action» seria acusarlo de algo que no puede tener.
        my $via = '';
        if ($fjs->{marcado} && (!defined $act || $act eq '')) {
            my ($dest, $expr) = receptor_del_js($fjs->{txt}, $fjs->{todo});
            if ($dest ne '') {
                $act = $dest;
                $via = "lo envia $fjs->{js} por JS".($expr =~ /^['"`]/ ? '' : " ($expr)").' · ';
            } elsif ($expr ne '') {
                nv(lente=>'MEDICION', id=>'MED-10', titulo=>'receptor del formulario',
                   donde=>"$cu (el <form> lo crea $fjs->{js})",
                   dato=>"lo envia el JS a «$expr», y su valor no esta escrito en los scripts de la pagina",
                   umbral=>'no 404 · el destino del envio, medido',
                   proc=>'5-nov-2026 · formulario creado por el JS: sin action, lo envia fetch',
                   hacer=>'enviar una prueba desde la pagina y ver que llega al receptor; o escribir el destino como cadena en el JS para que se mida solo');
                $act = undef; $via = 'NV';
            }
        }
        if ($via eq 'NV') {
            # ya dicho arriba
        } elsif (!defined $act || $act eq '') {
            $cb =~ /mailto:/i
              ? fallo(lente=>'MEDICION', id=>'MED-10', titulo=>'formulario SIN action y con mailto',
                      donde=>$cu, umbral=>'action a un receptor propio', proc=>'qa-final.sh §4 (el fallo de Site A y el de BC)',
                      hacer=>'sin cliente de correo configurado no envia nada, y no queda copia en disco. Se pierde el lead sin que nadie se entere')
              : fallo(lente=>'MEDICION', id=>'MED-10', titulo=>'formulario SIN action',
                      donde=>$cu, umbral=>'action explicito', proc=>'qa-final.sh §4',
                      hacer=>'comprobar a donde envia de verdad (puede ser JS); si es JS, MED-11 y el bloque B');
        } else {
            my $a = abs_url($act, $cu) // $act;
            # 🔴 EL CANDIDATO NO EJECUTA NADA · arreglo 11-ago-2026.
            #    El servidor del candidato sirve FICHEROS del arbol; no ejecuta
            #    PHP ni resuelve rutas. Contra el, `action="/contact.php"` daba
            #    404 y este check cantaba «el receptor del formulario devuelve
            #    404» en site-a, cuando produccion contesta 405 (medido).
            #    La cabecera ya tenia la doctrina escrita —compresion, cache,
            #    estado 404 y G11 salen NO VERIFICADO por esto mismo— y este
            #    check no estaba en la lista. Ahora si: en modo candidato, lo
            #    que depende de EJECUTAR algo en el servidor no es FALLO ni
            #    PASA, es una pregunta que solo contesta produccion.
            #    ⚠️ La rama de arriba (formulario SIN action) NO entra aqui: eso
            #       es un hecho del arbol y el candidato lo mide igual de bien.
            my ($ruta_a) = $a =~ m{^[a-z]+://[^/]*([^?#]*)}i;
            my ($ext_a)  = ($ruta_a // '') =~ m{\.([a-z0-9]{1,6})$}i;
            $ext_a = lc($ext_a // '');
            my $ejecuta = $ext_a =~ /^(php\d?|phtml|cgi|pl|py|rb|asp|aspx|ashx|jsp|jspx|do|action)$/
                            ? "el receptor es un manejador de servidor (.$ext_a) y aqui no se ejecuta: se serviria el fuente o un 404"
                        : $ext_a eq ''
                            ? 'el receptor es una ruta sin fichero: la resuelve el servidor (rewrite/router), no el arbol'
                        : '';
            if (my $plat = receptor_de_plataforma($cb, $fo, $a)) {
                pasa(lente=>'MEDICION', id=>'MED-10', titulo=>'receptor del formulario: el de la plataforma',
                     donde=>$cu, dato=>"$via$a por POST ($plat) · no se ha enviado nada: un GET a este receptor da 404 por diseño y no prueba nada; que el envio llegue lo mide MED-13",
                     proc=>'5-nov-2026 · una tienda Shopify: GET /contact daba 404 y salia FALLO, con el formulario yendo por POST al receptor de Shopify');
            } elsif ($CAND_ON && $ejecuta) {
                nv_cand(lente=>'MEDICION', id=>'MED-10', titulo=>'el receptor del formulario responde',
                        donde=>$a, dato=>$via.'medido contra el CANDIDATO: '.$ejecuta,
                        motivo=>$ejecuta,
                        umbral=>'no 404 · y el metodo real es POST: un GET a un receptor bien puesto suele dar 405, que NO es un fallo',
                        proc=>'qa-final.sh §4 · site-a 11-ago-2026: el candidato daba 404 a /contact.php y produccion devuelve 405',
                        hacer=>'se contesta DESPUES de subir: perl qa-master.pl <URL real> --repo DIR (sin --candidato)');
            } else {
                my $x = fetch($a);
                # 30-dic-2026 · UN RECEPTOR DE SOLO POST PUEDE CONTESTAR 404 AL GET, y no estar roto: el de una web
                #    nuestra daba 404 al GET y recogia leads. Antes de acusar se le pregunta por OPTIONS, que no
                #    envia nada: si contesta 2xx y dice que admite POST, la ruta existe. Una ruta inventada del mismo
                #    servidor contesta 404 tambien a OPTIONS (medido), asi que el FALLO de verdad sigue saliendo.
                my ($oc, $om) = $x->{code} == 404 ? opciones_de($a) : (0, '');
                $x->{code} == 404 && $oc >= 200 && $oc < 300 && $om =~ /\bPOST\b/i
                  ? pasa(lente=>'MEDICION', id=>'MED-10', titulo=>'receptor del formulario: solo admite POST', donde=>$cu,
                         dato=>"$via$a (GET 404, OPTIONS $oc, admite $om) · la ruta existe; no se ha enviado nada: que el lead llegue lo mide MED-13")
                  : $x->{code} == 404
                  ? fallo(lente=>'MEDICION', id=>'MED-10', titulo=>'el receptor del formulario devuelve 404',
                          donde=>$a, dato=>$via.($oc ? "GET 404 y OPTIONS $oc".($om ne '' ? " (admite $om)" : ', sin decir que admita POST') : 'GET 404 y OPTIONS sin respuesta'),
                          umbral=>'no 404 al GET, o un OPTIONS 2xx que admita POST', proc=>'qa-final.sh §4', hacer=>'desplegar el receptor, o corregir el action')
                  : pasa(lente=>'MEDICION', id=>'MED-10', titulo=>'receptor del formulario', donde=>$cu, dato=>"$via$a (HTTP $x->{code})");
            }
        }
        # MED-11 · guarda de doble envio
        my $js = '';
        for my $t ($cb =~ /(<script\b[^>]*>)/gi) {
            my $src = attr($t,'src') or next; my $au = abs_url($src, base_ef($cu)) or next;
            next unless is_internal($au); my $x = fetch($au); $js .= $x->{body} if $x->{code}==200;
        }
        $js .= $cb;
        $js .= "\n$fjs->{todo}" if $fjs->{marcado};   # sus modulos importados: no tienen src
        ($js =~ /disabled\s*=\s*(true|!0)|\.disabled\s*=|enviando|sending|isSubmitting|aria-busy/i)
          ? pasa(lente=>'MEDICION', id=>'MED-11', titulo=>'guarda de doble envio', donde=>$cu)
          : fallo(lente=>'MEDICION', id=>'MED-11', titulo=>'sin guarda de doble envio',
                  donde=>$cu, umbral=>'deshabilitar el boton mientras se envia',
                  proc=>'G8 · lo dice el codigo de quien SI lo bloquea: site-b/js/configurator.js:575 «uma pessoa enviou QUATRO vezes em dois minutos por nao ver resposta»',
                  hacer=>'deshabilitar el submit y cambiar su texto a «Enviando...» hasta que responda el receptor');

        # PC3 · caducidad de los ficheros de leads
        my $pol2 = '';
        # 🔴 21-sep-2026 · CINCO RUTAS FIJAS NO SON «DONDE ESTA LA POLITICA».
        #    Una web con la politica dentro de `/mentions-legales/#confidentialite`
        #    -un solo documento legal con anclas, forma habitual en Belgica y
        #    Francia- salia «sin plazo de conservacion» con el plazo escrito, y
        #    el unico camino que le quedaba era taparlo en aceptado.conf.
        #    La ruta real ya la dice la pagina: el enlace de privacidad que
        #    acompana al formulario. Se AÑADE a la lista, nunca la sustituye, y
        #    solo si el enlace es interno y su ruta nombra privacidad o legal.
        #    ⚠️ Encontrar la pagina no es aprobar: sigue haciendo falta el plazo
        #       escrito en ella (control: med-plazo-otra-ruta-sin-plazo, FALLO).
        my @rutas_pol = qw(/politica-privacidad /politique-confidentialite /privacidad /privacy /politica-de-privacidade);
        for my $h ($cb =~ /<a\b[^>]*\bhref\s*=\s*["']([^"'#]+)/gi) {
            my $abs = abs_url($h, $cu) or next;
            next unless is_internal($abs);
            my ($ruta_pol) = $abs =~ m{^[a-z]+://[^/]+(/[^?#]*)}i;
            next unless defined $ruta_pol;
            push @rutas_pol, $ruta_pol
                if $ruta_pol =~ /confidentialit|privac|privacid|mentions-legales|aviso-legal|datenschutz|rgpd|gdpr/i;
        }
        my %pol_vista;
        for my $ruta (grep { !$pol_vista{$_}++ } @rutas_pol) {
            my $x = fetch("$ROOT$ruta"); $pol2 .= tag_text($x->{body}) if $x->{code} == 200;
        }
        # 🔴 EL NUMERO PUEDE IR EN LETRA, Y HASTA EL 21-ago-2026 ESO ERA UN
        #    FALSO POSITIVO. El patron exigia \d+, asi que la politica de
        #    site-a.example diciendo «conservees DEUX MOIS ... puis supprimees
        #    automatiquement» -- un plazo perfectamente escrito y ademas
        #    cumplido por un cron -- salia como «sin plazo de conservacion».
        #    El texto legal en frances y en espanol escribe los numeros
        #    pequenos en letra: exigir cifras es medir el ESTILO, no el hecho.
        #    Y el dano no es cosmetico: el unico camino que le quedaba a una web
        #    que hace lo correcto era taparlo en aceptado.conf, que es
        #    exactamente lo que ese fichero no debe usarse para hacer.
        # 6-nov-2026 · AL PORTUGUES LE FALTABAN TRES. La lista cubre del 1 al 12 y el 24
        #    en cada idioma, y en portugues no estaban «quatro», «doze» ni «vinte e
        #    quatro»: «guardamos os dados … doze meses» salia «sin plazo» (lo vio el
        #    Asistente leyendo la regla, con una web en portugues esperando su plazo).
        #    Fixture med-plazo-pt con la frase de esa web y el plazo puesto, visto en
        #    ROJO antes; su negativo, la frase de hoy sin plazo, sigue FALLO.
        my $NUM = qr/\d+|veinticuatro|vingt-quatre|twenty-four|vinte[- ]e[- ]quatro|una|uno|une|uma|dos|duas|dois|deux|two|tres|tr(?:e|ê|\xc3\xaa|&ecirc;)s|trois|three|cuatro|quatre|quatro|four|cinco|cinq|five|seis|six|sete|siete|sept|seven|ocho|oito|huit|eight|nueve|nove|neuf|nine|diez|dez|dix|ten|once|onze|eleven|doce|douze|doze|twelve|one|um|un/i;
        # 🔴 Y `conserva\w*` NO CASABA CON EL FRANCES, que era justo el idioma del
        #    caso que motivo el arreglo. «conservées» es conserv + e-acentuada, y
        #    `\w` no casa una vocal acentuada en una cadena de bytes: la palabra
        #    disparadora fallaba y daba igual lo bien que estuviera el numero.
        #    Mi fixture no lo vio porque estaba en espanol -«se conservan DURANTE
        #    dos meses»- y ahi disparaba `durante`. Un banco que prueba la frase
        #    parecida y no la REAL deja pasar exactamente esto.
        #    `conserv` a secas cubre conservées, conservation, conservan,
        #    conservados y conservadas de una vez.
        # 🔴 31-oct-2026 · Y EL NEERLANDES NO EXISTIA. Una politica en neerlandes
        #    con el plazo escrito y una purga que lo cumple («Twaalf maanden na je
        #    aanvraag worden je gegevens gewist») salia «sin plazo»: ni la palabra
        #    disparadora, ni el numero en letra, ni la unidad. Y el neerlandes pone
        #    el plazo DELANTE del verbo, asi que el orden se mira en los dos sentidos.
        #    Control: med-plazo-nl (PASA) y med-plazo-nl-sin-plazo (FALLO).
        my $NUM_NL = qr/een|twee|drie|vier|vijf|zes|zeven|acht|negen|tien|elf|twaalf|achttien|vierentwintig/i;
        # 31-oct-2026 · EN INGLES TAMPOCO HABIA PALABRA DISPARADORA. Ninguna era inglesa, asi que la politica de
        #    climentmedia con «we keep them for 12 months» salia «sin plazo». Fixture med-plazo-ingles, visto en ROJO antes.
        my $DISP = qr/durante|pendant|por un plazo|conserv|prazo|bewaar|bewaren|bewaard|gewist|verwijderd|keep|kept|retain|retention|stored/i;
        my $UNID = qr/mes|meses|a(?:n|ñ|\xc3\xb1|&ntilde;)os?|mois|ans|years?|months?|maand|maanden|jaar|jaren/i;
        # 9-nov-2026 · LOS DIAS. Un plazo real de 30 dias tuvo que escribirse «30 days (about one month)»
        #    para pasar: medir meses y años era medir la unidad, no el hecho. Pero «dias» no se puede
        #    añadir a $UNID: en una politica aparece para cosas que no son conservar. «No prazo de 30 dias»
        #    es lo que tardas en contestar un derecho, «durante 14 dias» el desistimiento, «stored for 30
        #    days» una cookie, y un gate que los aceptara daria por bueno un plazo que no existe. Asi que
        #    los dias van con reglas propias, cada una con su fixture que tiene que seguir en FALLO:
        #    - sin «prazo» ni «por un plazo» como disparador (ahi van los plazos de respuesta);
        #    - la unidad en plural: «un dia» no es un plazo, ni «um dia util»; y sin dias habiles (asi se
        #      cuentan los plazos de tramite, no los de conservacion);
        #    - entre el disparador y el numero no puede haber una respuesta (el «para responderte» que
        #      va DESPUES del plazo es el motivo de guardar, y ese vale);
        #    - pegado a una cookie o a una compra no cuenta.
        #    Tras un descarte se reintenta desde la letra siguiente: el primer disparador no se come al bueno.
        #    29-dic-2026 · Y LAS SEMANAS, con las mismas barreras que los dias: «kept for 6 weeks» y «durante 6
        #    semanas» salian «sin plazo», y «respond within 2 weeks» o «durante 2 semanas puedes desistir» no lo son.
        # Y LOS ACENTOS. El texto llega en bytes y estos literales son caracteres (`use utf8`): un «días» escrito
        #    tal cual no casa nunca. Por eso «2 años» y «três meses» salian «sin plazo» desde que se escribieron;
        #    se vieron al probar «30 días». Fixtures med-plazo-anos y med-plazo-tres-meses, vistas en ROJO antes.
        my $DISP_DIA = qr/durante|pendant|conserv|bewaar|bewaren|bewaard|gewist|verwijderd|keep|kept|retain|retention|stored/i;
        my $NUM_DIA  = qr/(?:$NUM|$NUM_NL|catorce|catorze|quatorze|fourteen|veertien|quince|quinze|fifteen|vijftien|veinte|vingt|vinte|twenty|twintig|treinta|trente|trinta|thirty|dertig|sesenta|sessenta|soixante|sixty|zestig|noventa|ninety|negentig)/i;
        my $DIAS     = qr/\b$NUM_DIA\b(?:\s*(?:d(?:i|í|\xc3\xad|&iacute;)as|jours|days|dagen|semanas|semaines|weeks|weken)|-(?:day|week))\b(?!\s+(?:h\S{1,8}biles|laborables|\S{1,8}teis|ouvr))/i;
        my $RESPUESTA = qr/\b(?:respond|r\S{1,8}pond|response|respuesta|resposta|r\S{1,8}ponse|reply|answer|contest|beantwoord|reageren|reactie)/i;
        my $AJENO    = qr/cookie|desist|withdraw|\br\S{1,8}tract|herroep|annul|cancel|rembours|refund|reembols|devoluc|garant|trial/i;
        my $plazo_dias = 0;
        DIAS: for my $re (qr/$DISP_DIA[^.]{0,80}?$DIAS/, qr/$DIAS[^.]{0,80}?$DISP_DIA/) {
            pos($pol2) = 0;
            while ($pol2 =~ /$re/g) {
                my ($ini, $fin) = ($-[0], $+[0]);
                my $tramo = substr($pol2, $ini, $fin - $ini);
                my $antes = substr($pol2, $ini > 60 ? $ini - 60 : 0, $ini > 60 ? 60 : $ini);
                my $luego = substr($pol2, $fin, 40);
                $luego =~ s/\..*//s;
                if ($tramo =~ $RESPUESTA || $tramo =~ $AJENO || $luego =~ $AJENO
                    || $antes =~ /(?:$AJENO)\S*(?:\s+\S+){0,3}\s*$/i) {
                    pos($pol2) = $ini + 1;
                    next;
                }
                $plazo_dias = 1;
                last DIAS;
            }
        }
        pos($pol2) = undef;
        # 17-dic-2026 · BORRAR EN ESPAÑOL. El neerlandes ya valia con «gewist» y «verwijderd», pero en español
        #    ningun verbo de borrar: «los borramos a los 12 meses de tu ultima consulta» salia «sin plazo», y
        #    es un plazo con su borrado, justo lo que pide el umbral. Pero «borrar», «eliminar» y «suprimir»
        #    salen en una politica sobre todo en los derechos («puedes pedirnos que eliminemos tus datos y te
        #    respondemos en un mes»): ese mes es lo que tardas en contestar. Asi que van con barrera propia,
        #    como los dias: fuera si el tramo trae una respuesta, una peticion o un derecho, o algo ajeno.
        #    Fixtures med-plazo-es-borrar (PASA, visto en ROJO antes), -sin-plazo y -derecho (FALLO).
        # 29-dic-2026 · Y EN INGLES, Y EN DIAS O SEMANAS. «deleted after 30 days» y «los borramos a los 30 días»
        #    salian «sin plazo»: en ingles no habia ningun verbo de borrar, y los de español solo miraban meses y
        #    años. Lo nuevo mira ademas lo que va DETRAS del plazo: «we delete your data within 30 days of your
        #    request» es lo que tardas en contestar un derecho, y «after 30 days we delete the cookie», una cookie.
        #    Fixtures med-dias-en-borrar, -es-borrar, med-semanas-* (PASA, vistos en ROJO antes) y sus -derecho.
        my $BORRA_EN = qr/\b(?:delet(?:e|es|ed|ing|ion)|eras(?:e|es|ed|ing|ure)|purg(?:e|es|ed|ing)|removed)\b/i;
        my $BORRA   = qr/(?:\b(?:borr|elimin|suprim)\w*|$BORRA_EN)/i;
        my $PIDE    = qr/derecho|solicit|\bped(?:ir|irnos|ido)|p\S{1,8}denos|puedes|podr\S{1,4}s|\brights?\b|\brequest|\bask\b|\byou\s+(?:can|may)\b|\b(?:e-?mail|write\s+to|contact)\s+us\s+and\b/i;
        my $PLAZO_B = qr/(?:\b(?:$NUM)\b\s*(?:$UNID)\b|$DIAS)/i;
        my $plazo_borra = 0;
        BORRA: for my $re (qr/$BORRA[^.]{0,80}?$PLAZO_B/, qr/$PLAZO_B[^.]{0,80}?$BORRA/) {
            pos($pol2) = 0;
            while ($pol2 =~ /$re/g) {
                my ($ini, $fin) = ($-[0], $+[0]);
                my $tramo = substr($pol2, $ini, $fin - $ini);
                my $antes = substr($pol2, $ini > 60 ? $ini - 60 : 0, $ini > 60 ? 60 : $ini);
                $antes =~ s/.*\.//s;
                my $luego = '';
                if ($tramo =~ $DIAS || $tramo =~ $BORRA_EN) {
                    $luego = substr($pol2, $fin, 60);
                    $luego =~ s/\..*//s;
                }
                if ($tramo =~ $RESPUESTA || $tramo =~ $PIDE || $tramo =~ $AJENO
                    || $antes =~ $PIDE || $antes =~ $AJENO
                    || $luego =~ $PIDE || $luego =~ /cookie/i) {
                    pos($pol2) = $ini + 1;
                    next;
                }
                $plazo_borra = 1;
                last BORRA;
            }
        }
        pos($pol2) = undef;
        ($pol2 =~ /($DISP)[^.]{0,80}\b(?:$NUM|$NUM_NL)\b\s*($UNID)\b/i
         || $pol2 =~ /\b(?:$NUM|$NUM_NL)\b\s*($UNID)\b[^.]{0,80}($DISP)/i
         || $plazo_dias || $plazo_borra)
          ? pasa(lente=>'MEDICION', id=>'MED-09', titulo=>'plazo de conservacion declarado')
          : fallo(lente=>'MEDICION', id=>'MED-09', titulo=>'sin plazo de conservacion de los datos del formulario',
                  umbral=>'un plazo escrito, en dias, semanas, meses o años, y un borrado que lo cumpla',
                  proc=>'PC3 · 4 receptores nuestros escriben nombre, telefono, email, IP y texto libre en _leads/*.jsonl: CERO purga y CERO plazo en los cuatro. En site-a y site-d ese texto libre puede ser dato de salud (categoria especial del RGPD)',
                  hacer=>'un plazo en la politica y un cron de purga. Horas de trabajo, y hoy es el riesgo legal mas grande que tenemos');
    }

    # /_leads/ expuesto
    # 🔴 EL OTRO CHECK QUE EL CANDIDATO NO PUEDE MEDIR (barrido del 11-ago-2026,
    #    junto con MED-10). Que `/_leads/` este cerrado es configuracion del
    #    HOST —.htaccess, reglas del servidor—, no del arbol: aqui esos
    #    directorios ni siquiera se sirven (`_deploy` esta excluido del
    #    candidato), asi que el bucle no encontraba nada y NO EMITIA NADA.
    #    Callarse es peor que un PASA falso: al menos un PASA se ve en el
    #    recibo. Ahora sale NO VERIFICADO con su motivo, y lo contesta G11.
    if ($CAND_ON) {
        nv_cand(lente=>'MEDICION', id=>'MED-12', titulo=>'rutas internas expuestas por web',
                dato=>'medido contra el CANDIDATO: quien cierra /_leads/ y /_secrets/ es el host, no el arbol',
                motivo=>'la proteccion la pone el servidor (.htaccess/reglas), no el repo',
                umbral=>'403 o 404 en /_leads/, /_secrets/ y /check-smtp.php',
                proc=>'qa-final.sh §5 · barrido de dependencias del candidato, 11-ago-2026',
                hacer=>'se contesta DESPUES de subir: perl qa-master.pl <URL real> (sin --candidato)');
    } else {
        # 🔴 SIN SEGUIR REDIRECCIONES. `fetch` usa `curl -sSL`, asi que si el
        #    sitio manda los 404 a la home —lo hace WordPress con el plugin
        #    «Redirect 404 to Homepage», y lo hacia site-b.example el 22-ago-2026—
        #    el codigo que vuelve es el 200 DE LA HOME y este check acusaba de
        #    exponer `_secrets/` un sitio donde ese directorio ni se sirve.
        #    Medido: 302 a `/` en las tres rutas. Es la misma familia que «el
        #    control mide algo ADYACENTE a lo que afirma», y aqui el sesgo iba
        #    hacia el falso ROJO: caro igual, porque un rojo que no se puede
        #    arreglar es un rojo que alguien acaba tapando.
        # 🔴 5-nov-2026 · Y CON TODO CERRADO, CALLABA. Este bloque solo hablaba si
        #    una ruta daba 200: con las tres cerradas no salia NADA, ni PASA, y una
        #    web lo leyo al subir como «nadie lo mide» (G11 tampoco: compara lo
        #    sellado con lo servido). Y una ruta que no contesta (sin red, un 5xx)
        #    tampoco es una ruta cerrada. Ahora salen los tres estados: FALLO si
        #    alguna se sirve, NO VERIFICADO si alguna no se pudo mirar, PASA si
        #    todas estan cerradas, con cuantas y con que codigo.
        #    Y se miran tambien las carpetas y ficheros internos de NUESTROS repos
        #    (la spec, el despliegue, el SEO, el QA, el recibo, las instrucciones
        #    del agente, el .git y el .env): si el subidor se los lleva por error,
        #    se sirven, y ahi esta como se construye la web y a veces sus claves.
        # 🔴 6-nov-2026 · UNA PAGINA HTML NO ES EL FICHERO. Una plataforma de tienda
        #    contestaba /.env y /.qa-recibo con 200 y su pagina HTML entera (medido:
        #    text/html, la tienda), y esto lo daba por expuesto: un rojo sin arreglo,
        #    porque alli no hay fichero. En una ruta de FICHERO, un cuerpo que empieza
        #    por `<!doctype html` o `<html` es la pagina de la web, no el fichero: un
        #    .env, un recibo, unas instrucciones o un HEAD de git no empiezan asi. Lo
        #    decide el CUERPO, no el Content-Type (un servidor mal puesto puede dar el
        #    .env como text/html). Y solo en ficheros: una CARPETA que da 200 con HTML
        #    puede ser su listado, y un listado es HTML. Sale en el PASA, con su motivo.
        my %ES_FICHERO = map { $_ => 1 } qw(/.qa-recibo /CLAUDE.md /.git/HEAD /.env);
        my (@expuestas, @cerradas, @sin_medir);
        my @RUTAS = qw(/_leads/ /_secrets/ /check-smtp.php /_spec/ /_deploy/ /_seo/ /_qa/
                       /.qa-recibo /CLAUDE.md /.git/HEAD /.env);
        for my $p (@RUTAS) {
            my $c = codigo_sin_seguir("$ROOT$p");
            if (!defined $c || $c == 0 || $c == 429 || $c >= 500) { push @sin_medir, "$ROOT$p (" . (defined $c ? "HTTP $c" : 'sin respuesta') . ')' }
            elsif ($c == 200 && $ES_FICHERO{$p}
                   && (fetch("$ROOT$p")->{body} // '') =~ /\A(?:\xEF\xBB\xBF)?\s*<(?:!doctype\s+html|html)\b/i) {
                push @cerradas, "$p 200 (una pagina HTML, no el fichero)";
            }
            elsif ($c == 200) { push @expuestas, "$ROOT$p (HTTP 200)" }
            else              { push @cerradas, "$p $c" }
        }
        if (@expuestas) {
            fallo(lente=>'MEDICION', id=>'MED-12', titulo=>'ruta interna expuesta por web',
                  donde=>join(' · ', @expuestas), ev=>[@expuestas],
                  dato=>scalar(@expuestas).' de '.scalar(@RUTAS).' rutas internas se sirven',
                  umbral=>'403, 404 o una redireccion en cada una (en un fichero, tambien un 200 con una pagina HTML: no es el fichero)', proc=>'qa-final.sh §5',
                  hacer=>'bloquear en el servidor, y si es una carpeta del repo, sacarla del paquete de subida (deploy.conf). En _leads/ hay nombres, telefonos e IPs');
        } elsif (@sin_medir) {
            nv(lente=>'MEDICION', id=>'MED-12', titulo=>'rutas internas: alguna no se ha podido mirar',
               donde=>join(' · ', @sin_medir), ev=>[@sin_medir],
               dato=>scalar(@sin_medir).' de '.scalar(@RUTAS).' sin respuesta valida; '.scalar(@cerradas).' cerradas',
               umbral=>'403, 404 o una redireccion en cada una',
               proc=>'qa-final.sh §5 · sin respuesta no es cerrada',
               hacer=>'volver a medir; si sigue, mirar esa ruta a mano en el servidor');
        } else {
            pasa(lente=>'MEDICION', id=>'MED-12', titulo=>'rutas internas cerradas',
                 dato=>scalar(@cerradas).' de '.scalar(@RUTAS).' cerradas: '.join(' · ', @cerradas));
        }
    }

    # ── PC1 · el punto ciego mas caro que tenemos ───────────────────────────
    # 6-nov-2026 · D-063 · sin campañas de Ads (SIN_ADS en deploy.conf), se mide en GA4. La firma
    #    va atada al DATO «SIN_ADS: <motivo>»: el dia que se enciende Ads y se quita la linea, deja
    #    de valer sola y MED-13 vuelve a pedir la conversion en Ads (ver lee_medidos).
    my $sin_ads = conf_de_subida('SIN_ADS', 'NO_ADS');
    my $ads = (defined $sin_ads && $sin_ads ne '') ? arbol_con_ads() : undef;
    # P-20261203-4 · la pieza que pone la etiqueta no puede traer ya su conversion: se mide despues de subir.
    my $pone = medicion_que_pone_la_pieza();
    if (defined $pone && $pone ne '' && !(defined $ads && $ads ne '')) {
        my @t = localtime(time + 14 * 86400);
        my $antes = sprintf('%04d-%02d-%02d', $t[5] + 1900, $t[4] + 1, $t[3]);
        nv_cand(lente=>'MEDICION', id=>'MED-13', titulo=>'que UNA conversion haya LLEGADO (la pieza pone la medicion: se mide despues de subir)',
                # Sin `dato` a proposito: una firma de measured.conf se ata al DATO, y este solo vive hasta subir.
                donde=>$pone, ev=>[$pone],
                umbral=>(defined $ads ? 'el evento del lead llega a GA4 como evento clave (SIN_ADS)' : '>=1 conversion registrada en la interfaz de Ads en los 7 dias despues de subir'),
                proc=>'P-20261203-4 · el gate pedia lo que la propia pieza va a crear (t-20261202-pg7m4x). Es condicion del aprobado, medida despues de subir',
                hacer=>"subir; medir MED-13 en produccion y firmarlo en _deploy/measured.conf antes del $antes. Si no llega nada, es un FALLO medido y va a su fila de 14 dias",
                motivo=>"la pieza pone la medicion que MED-13 mide ($pone, no servida en produccion): se mide despues de subir y se firma en measured.conf antes del $antes");
    } elsif (defined $ads && $ads ne '') {
        fallo(lente=>'MEDICION', id=>'MED-13', titulo=>'deploy.conf dice SIN_ADS y el arbol lleva una etiqueta de Ads',
              donde=>$ads, ev=>[$ads], dato=>"SIN_ADS: $sin_ads · $ads",
              umbral=>'SIN_ADS solo vale en un arbol sin AW-, googleadservices.com ni googleads.g.doubleclick.net',
              proc=>'D-063 · la declaracion se comprueba contra el arbol',
              hacer=>'o se quita SIN_ADS de deploy.conf, y MED-13 vuelve a pedir la conversion en Ads, o se quita la etiqueta');
    } elsif (defined $ads) {
        nv(lente=>'MEDICION', id=>'MED-13', titulo=>'que el lead haya LLEGADO a GA4 (la web no tiene Ads: SIN_ADS)',
           dato=>"SIN_ADS: $sin_ads",
           umbral=>'el evento del lead es un evento clave en GA4 (Admin API, keyEvents) y se ha visto llegar: en los informes de 28 dias, o en DebugView con la vista previa y sin lead falso',
           proc=>'D-063 · sin campañas no llega ninguna conversion a Ads: se mide lo que existe. La parte de Ads va a la fila de 14 dias del encendido. Una etiqueta de Ads dentro del contenedor de GTM no se ve desde el arbol: se mira en su Vista previa',
           hacer=>'medirlo y firmarlo en _deploy/measured.conf (CHECK MED-13, con este DATO). El dia que se encienda Ads se quita SIN_ADS: el DATO cambia, la firma deja de valer y MED-13 vuelve a pedir la conversion en Ads');
    } else {
        nv(lente=>'MEDICION', id=>'MED-13', titulo=>'que UNA conversion haya LLEGADO a Google Ads / GA4',
           umbral=>'>=1 conversion registrada en la interfaz de Ads en los ultimos 7 dias. Con 0, quien firma da uno de tres (D-063, 15-dic): PASA si hay >=1 conversion en Ads en 7 dias; AVISO si hay 0 conversiones y 0 peticiones reales en _leads/ esos 7 dias, el evento es clave en GA4, esta importado en Ads y una sonda de produccion posterior a la ultima subida que toco la medicion lo ve salir con el consentimiento dado (gcs G111) y sin lead falso (lleva fila en el plan a 14 dias); FALLO si la sonda no lo ve salir, no es clave o no esta importado, o si hubo una peticion real llegada por anuncio esos 7 dias con Ads en 0 y sin causa medida. Para separar «no hubo» de «no se midio» hay un cruce por web y semana del disco con GA4 (med13-cruce.mjs del montaje)',
           proc=>'PC1 · en las cinco webs la verificacion se detiene en «la etiqueta existe». Nadie ha abierto Ads ni GA4 en ningun proyecto',
           hacer=>'un acceso de lectura a Ads por cliente y una comprobacion al mes. Una web sin campañas lo declara con SIN_ADS en deploy.conf y se mide en GA4 (D-063). 🔴 Es el hueco entre dos cosas que cada una parece correcta: el contenedor bien Y la pagina bien, y cero conversiones');
    }

    nv(lente=>'MEDICION', id=>'MED-14', titulo=>'que pasa cuando el visitante pulsa RECHAZAR',
       umbral=>'0 cookies de medicion tras rechazar, y a Google todo denegado con las cuatro senales puestas: gcs=G100 y ninguna letra del gcd concedida ni sin poner (ad_user_data y ad_personalization, Consent Mode v2)',
       proc=>'PC5 · la rama de rechazo no se miraba en ninguna web. Desde el 3-nov la mide banner-probe.js en el servidor (B6, cookies) y desde el 15-nov tambien lo que llega a Google antes de decidir y tras Rechazar (B9, gcs y gcd, con la tabla de letras calibrada contra el gtag.js de Google: Google no la publica). Este gate, con curl, no ve las peticiones del navegador',
       hacer=>'node banner-probe.js <URL> en el host de medida (la puerta lo corre en la portada); con B6 y B9 en PASA, firmarlo en _deploy/measured.conf (CHECK MED-14)');
}

# =============================================================================
#  8 · LENTE 5 · ESTRUCTURA
#     Procedencia: 09-tipos-de-pagina.md · G6 · G7 · G11 · X2 · X5 · A-bis/A-ter
# =============================================================================
# %ANATOMIA vive ARRIBA, junto a `tipo_de`: es la lista de tipos que el gate
# conoce, y `data-tipo` se valida contra ella. Tenerla aqui obligaba a
# mantener a mano una segunda lista de tipos validos, y la segunda lista SE
# QUEDO CORTA el primer dia: `data-tipo="ficha"` se rechazaba por no estar en
# ella mientras %ANATOMIA si tenia `ficha`. Una sola fuente.

# ── EST-10 · desplegables medio vacios ───────────────────────────────────────
# Devuelve, por cada control de MENU con aria-controls="X", cuantos destinos
# DISTINTOS hay dentro del panel X.
#
# 🔴 De donde sale: el 13-ago se sacaron 3 agentes del megapanel «Agents» de
#    climentmedia por la razon correcta (era una seleccion a mano de 3 de 7, que
#    envejece sola), y no se miro con que se quedaba el panel: DOS enlaces, uno
#    de ellos el mismo del padre y el otro ya presente en otro panel. Un chevron
#    que promete un menu y entrega eso es peor que no tenerlo. Lo vio Manuel
#    mirando la web; ningun gate lo miraba. R10 del gate de enlazado no sirve:
#    mide destinos del cromo sobre el sitio entero, no el reparto por panel.
#
# DOS decisiones de implementacion, las dos por trampas ya sufridas:
#  1 · SOLO controles dentro de <header> o <nav>. `aria-controls` tambien lo usa
#      un acordeon de FAQ, cuyo panel legitimamente tiene CERO enlaces: sin este
#      acotado el check acusaria a las FAQ de las 5 webs.
#  2 · El panel se recorta con un CONTADOR DE PROFUNDIDAD sobre su propia
#      etiqueta, no con `.*?</div>`: el megapanel lleva <div> anidados y el
#      perezoso se queda en el primer cierre interno (07-trampas: regex
#      codicioso sobre HTML).
# ── EST-11 · VOCABULARIO INTERNO A LA VISTA DEL VISITANTE ────────────────────
#
# 🔴 De donde sale: el 14-ago-2026, remaquetando site-c.example, salieron a
#    produccion TRES cosas de esta misma familia, y ninguna la miraba nada:
#
#      <h1>hero</h1>                     el titular cayo en el nombre del ROL
#      <h2>calificacion</h2>             lo mismo, en diez secciones
#      Inicio / hipnosis-para-eliminar-una-tercera-persona / Hipnosis
#                                        una miga pintando el SLUG crudo
#      [ campo ] No rellenar             el cepo de robots, visible (site-d)
#
#    Las cuatro son HTML perfectamente valido. Un <h2> con texto es un <h2>; un
#    enlace con texto es un enlace. Ni `_audit.sh`, ni el gate de enlazado, ni
#    las cinco lentes decian una palabra. Las vio Manuel mirando la pantalla.
#
# LA REGLA, y es de una linea: **lo que ve el visitante es idioma suyo, no
# nuestro.** Un rol es vocabulario de la anatomia; un slug es una ruta; «No
# rellenar» es una instruccion para un robot. Nada de eso se le enseña a nadie.
#
# ⚠️ Solo se mira TEXTO CORTO Y SUELTO -titulares, migas, etiquetas-, nunca
#    prosa: la palabra «proceso» dentro de un parrafo es castellano normal, y
#    acusarla seria un falso positivo en todas las webs en español. Lo que se
#    persigue es un ELEMENTO ENTERO cuyo texto es exactamente un token nuestro.
my @ROLES_INTERNOS = qw(hero oferta calificacion proceso objeciones cierre prueba
                        contexto mapa hermanos cta catalogo formulario alternativas
                        evidencia catalogo);
my %ES_ROL = map { $_ => 1 } @ROLES_INTERNOS;
sub vocabulario_a_la_vista {
    my ($html) = @_;
    my @mal;
    # 1 · un titular cuyo texto es EXACTAMENTE el nombre de un rol
    while ($html =~ m{<(h[1-6])\b[^>]*>(.*?)</\1>}gsi) {
        my ($tag, $txt) = (lc $1, $2);
        $txt =~ s/<[^>]+>//g; $txt =~ s/\s+/ /g; $txt =~ s/^\s+|\s+$//g;
        push @mal, "<$tag>$txt</$tag> es el nombre de un rol" if $ES_ROL{ lc $txt };
    }
    # 2 · un escalon de miga pintado con el slug crudo. La firma es inequivoca:
    #     minusculas-con-guiones, sin espacios y con dos guiones o mas. Un
    #     titulo de verdad lleva espacios.
    if ($html =~ m{<(nav|ol)\b[^>]*(?:crumb|miga|breadcrumb)[^>]*>(.*?)</\1>}si) {
        my $m = $2;
        while ($m =~ m{>([^<>]+)<}g) {
            my $t = $1; $t =~ s/^\s+|\s+$//g;
            next unless length $t;
            push @mal, "la miga pinta el slug crudo: «$t»"
                if $t =~ /^[a-z0-9]+(?:-[a-z0-9]+){2,}$/;
        }
    }
    # 3 · 🔴 EL CEPO DE ROBOTS NO SE PUEDE DECIDIR AQUI, Y SE MIDIO ANTES DE
    #     ENCENDERLO. La primera version de este check acusaba a toda pagina
    #     cuyo marcado llevara una etiqueta «No rellenar» sin ocultar EN EL HTML.
    #     Medido con getComputedStyle sobre las tres webs que tienen formulario,
    #     antes de dar el check por bueno:
    #
    #       site-c /contacto  x=-9999  seVe=false   <- acusada EN FALSO
    #       site-a   /          0 etiquetas           <- acusada EN FALSO
    #       site-d /contacto  x=16 w=277 seVe=TRUE  <- la unica de verdad
    #
    #     DOS FALSOS DE TRES. Se esconde con `position:absolute; left:-9999px`,
    #     que es lo CORRECTO -`display:none` lo ignoran algunos bots-, y eso no
    #     se ve leyendo el HTML: hace falta el DOM.
    #     Asi que la regla se queda, pero NO aqui: pertenece a la lente que mide
    #     con navegador (`--dom`, familia EST-06). Un gate que acusa a dos
    #     formularios BIEN construidos de cada tres se apaga solo, y entonces
    #     tampoco caza el que si.
    return @mal;
}

sub paneles_de_menu {
    my ($html) = @_;
    # 1 · la region de navegacion. Puede haber varias (cabecera y pie).
    my $nav = join "\n", ($html =~ m{<header\b[^>]*>(.*?)</header>}gsi),
                         ($html =~ m{<nav\b[^>]*>(.*?)</nav>}gsi);
    return () unless $nav =~ /\S/;
    # 2 · los ids prometidos. Se recogen en UNA pasada y se procesan despues:
    #    los `pos()` de dos //g sobre la misma cadena se pisan.
    # 5-nov-2026 · Un control que abre un DIALOGO no abre un desplegable del menu.
    #   Una tienda Shopify daba FALLO por su cajon del carrito: el boton del
    #   carrito vive en la cabecera con aria-controls="cart-drawer" y
    #   aria-haspopup="dialog", y el cajon (2 enlaces) contaba como un panel del
    #   menu con menos de 3 destinos. Se salta el control con aria-haspopup="dialog"
    #   y el panel que es un <dialog>, role="dialog" o aria-modal="true". Un
    #   desplegable de verdad con 2 enlaces sigue saliendo FALLO.
    my @ids; my %visto; my %dialogo;
    while ($nav =~ m{(<[a-z][a-z0-9-]*\b[^>]*\baria-controls\s*=\s*["']([^"']+)["'][^>]*>)}gi) {
        my ($ctl, $id) = ($1, $2);
        $dialogo{$id} = 1 if $ctl =~ m{\baria-haspopup\s*=\s*["']dialog["']}i;
        push @ids, $id unless $visto{$id}++;
    }
    my @out;
    for my $id (@ids) {
        next if $dialogo{$id};
        my $h = $html;
        unless ($h =~ m{<([a-z][a-z0-9-]*)\b([^>]*)\bid\s*=\s*["']\Q$id\E["']([^>]*)>}i) {
            # El control apunta a un panel que no existe. Es un defecto distinto
            # y peor, asi que se reporta con -1 en vez de callarse.
            push @out, [$id, -1]; next;
        }
        my ($tag, $ini, $atr) = (lc $1, $+[0], "$2 $3");
        next if $tag eq 'dialog' || $atr =~ m{\brole\s*=\s*["']dialog["']|\baria-modal\s*=\s*["']true["']}i;
        my ($depth, $fin) = (1, undef);
        pos($h) = $ini;
        while ($h =~ m{<(/?)\Q$tag\E\b([^>]*)>}gi) {
            my ($cierre, $attrs) = ($1, $2);
            next if $attrs =~ m{/\s*$};        # autocerrada
            $depth += $cierre ? -1 : 1;
            if ($depth == 0) { $fin = $-[0]; last }
        }
        next unless defined $fin;              # sin cierre: HTML roto, no es cosa de este check
        my $cuerpo = substr($h, $ini, $fin - $ini);
        my %dest;
        while ($cuerpo =~ m{<a\b[^>]*\bhref\s*=\s*["']([^"']*)["']}gi) { $dest{$1} = 1 }
        push @out, [$id, scalar keys %dest];
    }
    return @out;
}

# ── EST-12 · EL PIE ──────────────────────────────────────────────────────────
# 17-ago-2026 · El paso 2 de `16-revision-paso-a-paso.md` no lo miraba ningun
# programa, y era uno de los cuatro asi. Lo que se comprueba, y de donde sale:
#
#  a · HAY pie. Sin el, lo demas no tiene donde estar.
#  b · Enlaza los LEGALES. Un sitio que recoge datos y esconde su privacidad no
#      es un problema de SEO: es el visitante el que no puede ejercer nada.
#  c · 🔴 EL TELEFONO DEL PIE ES EL DEL SCHEMA. Es el defecto de las DOS LISTAS
#      para el mismo hecho -el mismo que caza R6 con las migas-: cuando el
#      numero cambia se cambia en uno de los dos sitios, y a partir de ahi
#      Google publica un telefono y el visitante ve otro. No lo mira nadie
#      porque las dos cosas son validas por separado.
#  d · El enlace de AUTORIA a climentmedia.com. Va como AVISO y no como fallo
#      mientras las webs no lo declaren: un check nuevo que se pone en rojo en
#      las cinco a la vez ensena a ignorar el gate (misma razon que 2-bis).
#
# ⚠️ Y el matiz que hay que respetar al ponerlo, escrito aqui para que no se
#    pierda: **un enlace IGUAL en el pie de las cinco webs es un patron que
#    Google reconoce como red de enlaces.** Lo que aguanta es un enlace de
#    autoria con TEXTO DISTINTO por sitio, apuntando a una pagina que explique
#    quien hizo la web. Por eso el gate rechaza el ancla que es solo la marca.
sub pie_de {
    my ($html) = @_;
    my @pies = $html =~ m{<footer\b[^>]*>(.*?)</footer>}gsi;
    return join("\n", @pies);
}

sub lente_estructura {
    unless ($NET_OK) {
        nv(lente=>'ESTRUCTURA', id=>'EST-00', titulo=>'la lente entera', umbral=>'requiere red',
           proc=>'qa-maestro', hacer=>'sin descarga no hay maqueta que leer');
        return;
    }
    my $u = $URLS[0];
    my $h = sin_com(fetch($u)->{body});
    # ⚠️ Se calcula DESPUES del bucle, no aqui: `%TIPO_DECL` lo llena `tipo_de`,
    #    y a esta altura el bucle que la llama todavia no ha corrido. Calculado
    #    aqui salia SIEMPRE «INFERIDO», incluso con la pagina declarando su tipo
    #    y el gate aplicandolo bien (se veia `hub x1` en el resumen y la etiqueta
    #    seguia diciendo lo contrario). Un informe que se contradice a si mismo.
    my $inferido = '';

    # 🔴 ARREGLO 0.3 · aqui la loteria del orden era doble: no solo se miraba una
    #    sola pagina, es que el TIPO salia de `tipo_de($URLS[0])`. Si la primera
    #    de la lista era un aviso legal, la lente auditaba el sitio entero como
    #    si fuera un aviso legal —y «legal» no tiene roles OBL, asi que EST-01 y
    #    EST-02 se saltaban en silencio para TODAS las demas. Ahora cada pagina
    #    se juzga con SU tipo.
    my @vistas = @PAGES;
    my (@sin_sec, @sin_datasec, @anat_mal, @heur, %tipos, $con_datasec, @no_leidas, @leidas_est);
    my $datasec_sin_anat = 0;   # paginas con data-sec y un tipo sin anatomia (EST-02e)
    my @prosa_sin_roles;        # legal y 404: 0 roles en anatomy.tsv (EST-02f)
    my (@drop_pobres, @drop_rotos, $drop_mirados);
    my (@sin_pie, @pie_sin_legal, @nap_discrepa, @sin_autoria, @autoria_marca, %anclas_autoria);
    my (@legales_pagina, @capta_por);   # EST-12b: [pagina, n legales] y lo que delata que capta
    my @vocab_mal;
    for my $p (@vistas) {
        my $rp = fetch($p);
        if ($rp->{code} != 200 || $rp->{body} !~ /</) { push @no_leidas, "$p (HTTP $rp->{code})"; next }
        push @leidas_est, $p;
        my $hp = sin_com($rp->{body});
        my $tp = tipo_de($p);
        $tipos{$tp}++;
        # EST-11 · vocabulario interno a la vista. Sobre el documento entero:
        # la miga vive fuera de <main> en varias de nuestras webs.
        for my $v (vocabulario_a_la_vista($hp)) { push @vocab_mal, "$p — $v" }

        # EST-10 · sobre el DOCUMENTO entero, no sobre <main>: el menu es cromo.
        for my $par (paneles_de_menu($hp)) {
            my ($id, $n) = @$par;
            $drop_mirados++;
            if    ($n < 0)  { push @drop_rotos,  "$p (aria-controls=\"$id\" no apunta a ningun elemento)" }
            elsif ($n < 3)  { push @drop_pobres, "$p (panel \"$id\": $n destino".($n==1?'':'s').")" }
        }

        # ── EST-12 · el pie ───────────────────────────────────────────────
        my $pie = pie_de($hp);
        if ($pie !~ /\S/) {
            push @sin_pie, $p;
        } else {
            my @hrefs_pie = $pie =~ m{<a\b[^>]*href\s*=\s*["']([^"']+)["']}gi;
            # b · legales. Se buscan por RUTA y en los cuatro idiomas del parque
            #     (es/fr/en/pt), no por el texto del enlace: el texto cambia con
            #     la marca y la ruta no.
            my $legales = grep {
                m{(aviso-?legal|privacidad|privacy|cookies|terminos|terms|
                    mentions-?legales|politique|confidentialit|protecao|privacidade)}xi
            } @hrefs_pie;
            # El umbral se decide DESPUES del bucle, con el sitio entero leido:
            # ver EST-12b mas abajo.
            push @legales_pagina, [$p, $legales];

            # c · el telefono del pie contra el del schema. Solo se compara si
            #     la pagina emite uno: sin schema no hay dos listas que puedan
            #     discrepar, y acusar seria inventarse el defecto.
            my ($ld) = join "\n",
                ($hp =~ m{<script\b[^>]*type\s*=\s*["']application/ld\+json["'][^>]*>(.*?)</script>}gsi);
            my ($tel_ld) = ($ld // '') =~ m{"telephone"\s*:\s*"([^"]+)"}i;
            if (defined $tel_ld) {
                (my $n_ld = $tel_ld) =~ s/\D//g;
                my @tel_pie = $pie =~ m{href\s*=\s*["']tel:([^"']+)["']}gi;
                my @n_pie = map { my $x = $_; $x =~ s/\D//g; $x } @tel_pie;
                # Se compara por los ULTIMOS 9 digitos: el prefijo se escribe de
                # tres formas (+34, 0034, sin nada) y eso no es una discrepancia.
                my $cola = sub { my $x = shift; length($x) > 9 ? substr($x, -9) : $x };
                if (@n_pie && !grep { $cola->($_) eq $cola->($n_ld) } @n_pie) {
                    push @nap_discrepa,
                         "$p (schema $tel_ld · pie ".join(' ', @tel_pie).")";
                }
            }

            # d · el enlace de autoria
            my @aut = grep { m{climentmedia\.com}i } @hrefs_pie;
            if (!@aut) {
                push @sin_autoria, $p;
            } else {
                # El ancla, para poder mirar que NO es la misma en las cinco webs.
                my ($anc) = $pie =~ m{<a\b[^>]*href\s*=\s*["'][^"']*climentmedia\.com[^"']*["'][^>]*>(.*?)</a>}si;
                $anc //= ''; $anc =~ s/<[^>]*>//g; $anc =~ s/\s+/ /g; $anc =~ s/^\s+|\s+$//g;
                $anclas_autoria{$anc}++ if $anc ne '';
                push @autoria_marca, "$p (ancla: «$anc»)"
                    if $anc =~ /^\s*climent\s*media\s*$/i;
            }
        }

        # 🔴 26-sep-2026 · EST-12b PEDIA ≥2 LEGALES A UNA WEB QUE NO RECOGE NADA.
        #    Una web personal estatica -sin formulario, sin un solo script, sin
        #    medicion- con su politica de privacidad enlazada en el pie salia
        #    FALLO: el motivo del check («un sitio que recoge datos y esconde su
        #    politica») no aplica a quien no recoge nada, y la unica forma de
        #    ponerla en verde era inventarse una segunda pagina legal.
        #    El criterio es CONSERVADOR a proposito: basta UNA señal de que la
        #    pagina puede captar -un <form>, un <script> ejecutable (el JSON-LD no
        #    lo es), un <iframe> o un pixel conocido- para volver a exigir 2. Un
        #    identificador escondido en un .js (climentmedia.com lo carga desde
        #    consent.js) no se ve en el HTML, pero su <script src> SI: por eso se
        #    mira el script y no el identificador. Ante la duda, capta.
        {
            (my $sin_ld = $hp) =~ s{<script\b[^>]*type\s*=\s*["']application/ld\+json["'][^>]*>.*?</script>}{}gsi;
            if ($sin_ld =~ /<(form|script|iframe)\b/i) { push @capta_por, "$p (<" . lc($1) . ">)" }
            elsif ($hp =~ m{(facebook\.com/tr|google-analytics\.com|googletagmanager\.com|doubleclick\.net|analytics\.tiktok\.com)}i) {
                push @capta_por, "$p (pixel $1)";
            }
        }

        my ($mp) = $hp =~ m{<main\b[^>]*>(.*?)</main>}si; $mp //= $hp;
        my $ns = () = $mp =~ /<section\b/gi;
        push @sin_sec, "$p ($ns <section>, tipo $tp)" if $tp !~ /^(legal|404|gracias)$/ && $ns < 2;

        my @secs = $mp =~ /data-sec\s*=\s*["']([a-z-]+)["']/gi;
        # 🔴 6-nov-2026 · UNA LEGAL NO TIENE ROLES, Y EST-02 SE LOS PEDIA. anatomy.tsv da 0
        #    roles a legal y a 404 (09 §2.11: prosa a proposito). Sin data-sec, una legal
        #    entraba en @sin_datasec y dejaba el sitio entero en NO VERIFICADO: ninguna
        #    web con legales podia cerrarlo, y cuatro marcaban su prosa legal con
        #    data-sec="contexto" («quien hay detras») para esquivarlo. Con data-sec,
        #    EST-02c la daba por «anatomia completa»: un 0 de 0 · PASA. Ni una cosa ni la
        #    otra: no cuenta en EST-02 ni en EST-02c, y EST-02f dice cuantas son.
        #    Un tipo sin anatomia medida (plp, faq) sin data-sec tampoco cuenta en EST-02:
        #    no hay roles contra los que medirlo, y EST-02e ya lo dice a la vista.
        if (exists $ANATOMIA{$tp} && !@{$ANATOMIA{$tp}}) {
            push @prosa_sin_roles, "$p ($tp".(@secs ? ', con data-sec' : '').')';
        } elsif (!@secs && $TIPO_SIN_ANAT{$tp}) {
            # fuera de EST-02; EST-02e la nombra
        } elsif (!@secs) {
            push @sin_datasec, $p;
            my $need = scalar @{$ANATOMIA{$tp} // []};
            push @heur, "$p ($ns <section> para $need roles OBL de «$tp»)" if $need && $ns < $need;
        } elsif ($TIPO_SIN_ANAT{$tp}) {
            # 6-nov-2026 · un tipo sin anatomia no tiene roles que juzgar: si contara
            # aqui, EST-02c diria «anatomia completa» de una pagina que no ha mirado
            # (el «0 de 0 · PASA»). Queda fuera, y lo dice EST-02e.
            $datasec_sin_anat++;
        } else {
            $con_datasec++;
            my %hay = map { $_ => 1 } @secs;
            my @faltan = grep { !$hay{$_} } @{$ANATOMIA{$tp} // []};
            push @anat_mal, "$p «$tp» faltan: ".join(' ', @faltan) if @faltan;
        }
    }
    my $resumen_tipos = join(' ', map { "$_ x$tipos{$_}" } sort keys %tipos);
    my $leidas = scalar(@vistas) - scalar(@no_leidas);
    alcance('ESTRUCTURA', [@leidas_est], undef,
            'EST-01, EST-02 y EST-10 sobre todas, cada una con SU tipo · EST-03/04/08/09 son del sitio · EST-05/06/07 solo la pagina del --dom');
    @no_leidas and nv(lente=>'ESTRUCTURA', id=>'EST-0x', titulo=>'paginas que no he podido leer',
                      donde=>join(' · ', @no_leidas[0..($#no_leidas>3?3:$#no_leidas)]),
                      ev=>[@no_leidas],
                      dato=>scalar(@no_leidas).' de '.scalar(@vistas),
                      umbral=>'todas las de la lista responden 200 con HTML',
                      proc=>'qa-maestro', hacer=>'lo que no se ha leido no esta medido: EST-01 y EST-02 no hablan de esas paginas');
    if (!$leidas) {
        nv(lente=>'ESTRUCTURA', id=>'EST-01', titulo=>'seccionado y anatomia',
           dato=>'0 de '.scalar(@vistas).' paginas legibles',
           umbral=>'al menos una pagina descargable', proc=>'qa-maestro',
           hacer=>'sin una sola pagina leida no hay maqueta que medir, y eso NO es un aprobado');
    } else {

    # EST-01 · <section>
    @sin_sec ? fallo(lente=>'ESTRUCTURA', id=>'EST-01', titulo=>'la pagina no esta seccionada',
                     donde=>join("\n                 ", @sin_sec[0..($#sin_sec>3?3:$#sin_sec)]),
                     ev=>[@sin_sec],
                     dato=>scalar(@sin_sec).' de '.scalar(@vistas).' paginas · tipos: '.$resumen_tipos,
                     umbral=>'>=2 <section> dentro de <main>, salvo legal/404/gracias',
                     proc=>'site-d 40/40 paginas con <section> frente a 2/35 de climentmedia · se genera desde spec con orden de secciones fijo',
                     hacer=>'una seccion es un ROL, no un fondo (09 §1). Sin secciones la pagina es una tirada de <p> y ningun gate de maqueta puede decir nada de ella')
             : pasa(lente=>'ESTRUCTURA', id=>'EST-01', titulo=>'la pagina esta seccionada',
                    dato=>scalar(@vistas).' paginas · tipos: '.$resumen_tipos);

    # El informe dice DE DONDE sale el tipo, y con que reparto: una anatomia
    # exigida sobre un tipo ADIVINADO no vale lo mismo que sobre uno declarado.
    my $n_decl = scalar grep { $TIPO_DECL{$_} } @leidas_est;
    $inferido = $opt{tipo} ne ''  ? ''
              : $n_decl == 0      ? ' (INFERIDO de la ruta, no declarado)'
              : $n_decl == scalar(@leidas_est) ? ' (declarado con data-tipo)'
              : sprintf(' (%d de %d declaran data-tipo; el resto INFERIDO de la ruta)',
                        $n_decl, scalar(@leidas_est));
    # Un data-tipo con un valor inventado no se traga en silencio: si no esta en
    # la lista, la pagina cree que declara algo y el gate mide otra cosa.
    @TIPO_RAROS and aviso(lente=>'ESTRUCTURA', id=>'EST-02d', titulo=>'data-tipo con un valor que no existe',
                          donde=>join("\n                 ", @TIPO_RAROS[0..($#TIPO_RAROS>3?3:$#TIPO_RAROS)]),
                          ev=>[@TIPO_RAROS],
                          dato=>scalar(@TIPO_RAROS).' pagina(s) · se ha vuelto a inferir el tipo por la ruta',
                          umbral=>'data-tipo debe ser uno de: '.$TIPOS_LISTA.' (o un alias de page-types.tsv)',
                          proc=>'09-tipos-de-pagina §2 · page-types.tsv',
                          hacer=>'corregir el valor o quitar el atributo: declarar un tipo que el gate no conoce es creer que se declara algo mientras se mide otra cosa');
    # EST-02e · un tipo VALIDO sin anatomia medida (6-nov-2026, ver %TIPO_SIN_ANAT):
    # se acepta, y se dice que su maqueta no se juzga. Sin esta linea, declarar
    # data-tipo="plp" seria una forma callada de quedarse sin anatomia.
    if (@TIPO_SIN_ANAT) {
        my %n; $n{$_}++ for map { /(?:= |data-tipo="|--tipo )([a-z0-9-]+)"?\)$/ ? $1 : '?' } @TIPO_SIN_ANAT;
        aviso(lente=>'ESTRUCTURA', id=>'EST-02e', titulo=>'tipo declarado sin anatomia medida: su maqueta no se juzga',
              donde=>join("\n                 ", @TIPO_SIN_ANAT[0..($#TIPO_SIN_ANAT>3?3:$#TIPO_SIN_ANAT)]),
              ev=>[@TIPO_SIN_ANAT],
              dato=>scalar(@TIPO_SIN_ANAT).' pagina(s) · '.join(' ', map { "$_ x$n{$_}" } sort keys %n)
                    .' · EST-01 (secciones) si se mide; la anatomia (EST-02c) no',
              umbral=>'un tipo con anatomia en anatomy.tsv; sin ella en page-types.tsv: '.join(' ', sort keys %TIPO_SIN_ANAT),
              proc=>'09 §2: una anatomia no se exige hasta medirla en cuatro paginas de otros negocios',
              hacer=>'si el tipo es el de la pagina, nada que hacer aqui: lo que no se juzga queda a la vista. Si no lo es, declarar el que lo es');
    }

    # EST-02 · data-sec (PC4 / X2). NUNCA se reporta como PASA.
    # 🔴 5-nov-2026 · Hasta hoy el dato llevaba escrito «(0 de 121 paginas nuestras lo
    #    hacen)» y el proc «ningun generador lo emite»: era verdad en agosto y ya no lo
    #    es (contado el 5-nov en los arboles: 6 de 9 webs lo emiten en casi todas sus
    #    paginas). Una web que lo leia preguntaba «¿se decide o no?», y la decision ya
    #    estaba tomada. Una cifra de otras webs no se escribe en la salida de un gate:
    #    se queda vieja y nadie la ve. La salida dice el contrato y lo de ESTA web.
    if (@sin_datasec) {
        nv(lente=>'ESTRUCTURA', id=>'EST-02', titulo=>"anatomia por ROL de la pagina$inferido",
           donde=>join(' · ', @sin_datasec[0..($#sin_datasec>2?2:$#sin_datasec)]),
           ev=>[@sin_datasec],
           dato=>scalar(@sin_datasec).' de '.scalar(@vistas).' paginas no declaran data-sec · tipos: '.$resumen_tipos,
           umbral=>'cada seccion con data-sec="<rol>", y los roles OBL del tipo de CADA pagina (09 §2) · legal y 404 no cuentan (EST-02f), ni un tipo sin anatomia (EST-02e)',
           proc=>'X2/PC4 · 09 §1 lo EXIGE: sin data-sec, la comprobacion 2 de las 7 de 09 §7 (anatomia por rol) no se puede hacer en estas paginas',
           hacer=>'el contrato esta decidido: el generador del sitio escribe data-sec="<rol>" en cada seccion, con los roles de 09 §2, como ya hacen casi todas nuestras webs. Se anade en el generador (un atributo por seccion), no a mano en el HTML. Mientras falte, EST-02b es solo una heuristica y no un aprobado');
        # sustituto honesto, marcado como heuristica: cuenta secciones contra roles
        @heur and aviso(lente=>'ESTRUCTURA', id=>'EST-02b', titulo=>'HEURISTICA: menos secciones que roles obligatorios',
                        donde=>join("\n                 ", @heur[0..($#heur>3?3:$#heur)]),
                        ev=>[@heur],
                        dato=>scalar(@heur).' de '.scalar(@vistas).' paginas',
                        umbral=>'>= un bloque por rol OBL (heuristica: NO sustituye a data-sec)',
                        proc=>'09 §2 · sucedaneo mientras EST-02 sea inverificable',
                        hacer=>'abrir la pagina y comprobar a mano que estan los roles OBL de su tipo (09 §2)');
    }
    if ($con_datasec) {
        @anat_mal ? fallo(lente=>'ESTRUCTURA', id=>'EST-02c', titulo=>"anatomia incompleta$inferido",
                          donde=>join("\n                 ", @anat_mal[0..($#anat_mal>3?3:$#anat_mal)]),
                          ev=>[@anat_mal],
                          dato=>scalar(@anat_mal).' de '.scalar(@vistas).' paginas',
                          umbral=>'todos los roles OBL de 09 §2, por tipo de pagina', proc=>'09-tipos-de-pagina §2',
                          hacer=>'cada rol que falta tiene su consecuencia escrita en 09 §2. Los moldes estan en blueprint/moulds/')
                  : pasa(lente=>'ESTRUCTURA', id=>'EST-02c', titulo=>'anatomia completa en las paginas que declaran data-sec',
                         dato=>"$con_datasec pagina(s) con data-sec juzgada(s)" . ($datasec_sin_anat ? " · $datasec_sin_anat de un tipo sin anatomia, fuera (EST-02e)" : ''));
    }
    # EST-02f · legal y 404 son prosa (09 §2.11): 0 roles, nada que declarar ni que juzgar.
    # Una linea propia, y no un silencio: una pagina que no cuenta en ningun sitio se lee
    # como un aprobado. Con data-sec se dice tambien: sus roles no significan nada aqui.
    @prosa_sin_roles and pasa(lente=>'ESTRUCTURA', id=>'EST-02f',
          titulo=>'NO APLICA: legal y 404 son prosa, sin roles que declarar (09 §2.11)',
          donde=>join("\n                 ", @prosa_sin_roles[0..($#prosa_sin_roles>3?3:$#prosa_sin_roles)]),
          ev=>[@prosa_sin_roles],
          dato=>scalar(@prosa_sin_roles).' pagina(s) fuera de EST-02 y EST-02c'
                .((grep { /con data-sec\)$/ } @prosa_sin_roles) ? ' · '.scalar(grep { /con data-sec\)$/ } @prosa_sin_roles).' con data-sec, que aqui no significa nada' : ''));

    # ── EST-10 · un desplegable con menos de 3 destinos no es un desplegable ──
    # El umbral es 3 y no 2 a proposito: con dos entradas, el desplegable cuesta
    # mas de lo que reparte —dos gestos (abrir y elegir) para lo que cabe en uno—
    # y ademas el padre YA es uno de los destinos en el molde web-nav-001.
    @drop_rotos and fallo(lente=>'ESTRUCTURA', id=>'EST-10b', titulo=>'un control apunta a un panel que no existe',
                          donde=>join("\n                 ", @drop_rotos[0..($#drop_rotos>3?3:$#drop_rotos)]),
                          ev=>[@drop_rotos],
                          dato=>scalar(@drop_rotos).' control(es)',
                          umbral=>'todo aria-controls resuelve a un elemento con ese id',
                          proc=>'16-revision-paso-a-paso paso 1',
                          hacer=>'un boton que anuncia un panel inexistente no abre nada, y con teclado deja el foco muerto');
    if (!$drop_mirados) {
        pasa(lente=>'ESTRUCTURA', id=>'EST-10', titulo=>'desplegables del menu',
             dato=>'ninguno: el menu de este sitio no tiene desplegables');
    } else {
        @drop_pobres ? fallo(lente=>'ESTRUCTURA', id=>'EST-10', titulo=>'desplegable con menos de 3 destinos',
                             donde=>join("\n                 ", @drop_pobres[0..($#drop_pobres>3?3:$#drop_pobres)]),
                             ev=>[@drop_pobres],
                             dato=>scalar(@drop_pobres).' de '.$drop_mirados.' paneles mirados',
                             umbral=>'>=3 destinos DISTINTOS por panel de menu',
                             proc=>'climentmedia 13-ago: se sacaron 3 agentes del panel «Agents» y quedo con 2 enlaces, uno el mismo del padre. Lo vio Manuel, no un gate',
                             hacer=>'colapsar el desplegable a un <a> EN LA MISMA TANDA en que se le quitan entradas: un chevron que promete un menu y entrega dos enlaces es peor que no tenerlo')
                     : pasa(lente=>'ESTRUCTURA', id=>'EST-10', titulo=>'los desplegables del menu reparten',
                            dato=>$drop_mirados.' panel(es) mirados, todos con >=3 destinos');
    }

    # ── EST-12 · EL PIE (paso 2 de 16-revision-paso-a-paso) ─────────────────
    @sin_pie ? fallo(lente=>'ESTRUCTURA', id=>'EST-12', titulo=>'paginas sin <footer>',
                     donde=>join("\n                 ", @sin_pie[0..($#sin_pie>3?3:$#sin_pie)]),
                     ev=>[@sin_pie], dato=>scalar(@sin_pie).' de '.scalar(@vistas).' paginas',
                     umbral=>'todas las paginas llevan <footer>',
                     proc=>'16-revision-paso-a-paso paso 2',
                     hacer=>'sin pie no hay donde poner los legales, el NAP ni el mapa minimo')
            : pasa(lente=>'ESTRUCTURA', id=>'EST-12', titulo=>'todas las paginas llevan pie',
                   dato=>scalar(@vistas).' paginas');

    # EST-12b · el umbral depende de si el sitio PUEDE captar (ver el bucle).
    #    Sin ninguna señal en ninguna pagina leida, basta 1 enlace legal: la
    #    politica de privacidad. Con una sola señal, 2, como siempre.
    my $min_legales = (@capta_por || !@leidas_est) ? 2 : 1;
    @pie_sin_legal = map { "$_->[0] ($_->[1] enlace(s) legal(es) en el pie)" }
                     grep { $_->[1] < $min_legales } @legales_pagina;
    @pie_sin_legal and fallo(lente=>'ESTRUCTURA', id=>'EST-12b', titulo=>'el pie no enlaza los legales',
                     donde=>join("\n                 ", @pie_sin_legal[0..($#pie_sin_legal>3?3:$#pie_sin_legal)]),
                     ev=>[@pie_sin_legal], dato=>scalar(@pie_sin_legal).' de '.scalar(@vistas).' paginas',
                     umbral=>($min_legales == 2
                        ? '>=2 enlaces legales en el pie (aviso legal, privacidad, cookies...)'
                        : '>=1 enlace legal en el pie: el sitio no tiene formularios, scripts ni pixeles, pero la privacidad se enlaza igual'),
                     proc=>'16-revision-paso-a-paso paso 2',
                     hacer=>'un sitio que recoge datos y esconde su politica no tiene un problema de SEO: el visitante no puede ejercer nada');
    # Relajar un umbral en silencio es la forma de que nadie sepa por que paso:
    # cuando se aplica el de 1, se dice, con el motivo medido.
    !@pie_sin_legal && $min_legales == 1 && @legales_pagina
        and pasa(lente=>'ESTRUCTURA', id=>'EST-12b', titulo=>'el pie enlaza la politica de privacidad',
                 dato=>'umbral 1 y no 2: ninguna de las '.scalar(@leidas_est).' paginas leidas trae <form>, <script> ejecutable, <iframe> ni pixel · el sitio no recoge nada');

    # 🔴 El defecto de las DOS LISTAS para el mismo hecho, aplicado al telefono.
    @nap_discrepa ? fallo(lente=>'ESTRUCTURA', id=>'EST-12c', titulo=>'el telefono del pie NO es el del schema',
                     donde=>join("\n                 ", @nap_discrepa[0..($#nap_discrepa>3?3:$#nap_discrepa)]),
                     ev=>[@nap_discrepa], dato=>scalar(@nap_discrepa).' pagina(s)',
                     umbral=>'el tel: del pie coincide con "telephone" del JSON-LD',
                     proc=>'mismo fallo que caza R6 con las migas: dos listas para una jerarquia',
                     hacer=>'cuando cambia el numero se cambia en uno de los dos sitios, y a partir de ahi Google publica un telefono y el visitante ve otro')
                  : pasa(lente=>'ESTRUCTURA', id=>'EST-12c', titulo=>'el NAP del pie cuadra con el schema');

    # AVISO y no FALLO mientras no lo declare ninguna web: un check que se pone
    # rojo en las cinco a la vez ensena a ignorar el gate (misma razon que 2-bis).
    @sin_autoria and aviso(lente=>'ESTRUCTURA', id=>'EST-12d', titulo=>'el pie no lleva el enlace de autoria',
                     donde=>join(' · ', @sin_autoria[0..($#sin_autoria>2?2:$#sin_autoria)]),
                     ev=>[@sin_autoria], dato=>scalar(@sin_autoria).' de '.scalar(@vistas).' paginas',
                     umbral=>'un enlace de autoria a climentmedia.com en el pie',
                     proc=>'16-revision-paso-a-paso paso 2 · decidido por Manuel el 17-ago: en el pie, en todas',
                     hacer=>'y con TEXTO DISTINTO por sitio: el mismo enlace en las cinco webs es un patron de red de enlaces. Un enlace de autoria apunta a una pagina que explica quien hizo la web');

    # Si lo lleva, el ancla no puede ser la marca pelada: eso es exactamente el
    # patron que se quiere evitar.
    @autoria_marca and fallo(lente=>'ESTRUCTURA', id=>'EST-12e', titulo=>'el enlace de autoria usa la marca como ancla',
                     donde=>join("\n                 ", @autoria_marca[0..($#autoria_marca>3?3:$#autoria_marca)]),
                     ev=>[@autoria_marca], dato=>scalar(@autoria_marca).' pagina(s)',
                     umbral=>'ancla descriptiva, distinta en cada web',
                     proc=>'16-revision-paso-a-paso paso 2',
                     hacer=>'«Climent Media» repetido en el pie de las cinco webs es la firma de una red de enlaces. Un enlace de autoria dice QUE se hizo, no solo quien');

    keys %anclas_autoria and nv(lente=>'ESTRUCTURA', id=>'EST-12f', titulo=>'el ancla de autoria, para comparar entre webs',
                     dato=>join(' · ', map { "«$_» x$anclas_autoria{$_}" } sort keys %anclas_autoria),
                     umbral=>'ancla DISTINTA en cada una de las webs que hacemos',
                     proc=>'un solo sitio no puede saberlo: hace falta mirar las cinco',
                     hacer=>'comparar esta ancla con la de las otras cuatro webs. Si se repite, es el patron que Google lee como red de enlaces');

    # ── EST-11 · vocabulario NUESTRO delante del visitante ────────────────────
    @vocab_mal ? fallo(lente=>'ESTRUCTURA', id=>'EST-11', titulo=>'el visitante esta leyendo vocabulario interno',
                       donde=>join("\n                 ", @vocab_mal[0..($#vocab_mal>3?3:$#vocab_mal)]),
                       ev=>[@vocab_mal],
                       dato=>scalar(@vocab_mal).' caso(s) en '.scalar(@leidas_est).' paginas',
                       umbral=>'ningun texto visible es un rol, un slug ni una instruccion para robots',
                       proc=>'14-ago-2026 · site-c publico <h1>hero</h1>, diez <h2> con nombre de rol y una miga con el slug crudo; site-d enseñaba el campo cepo. Los cuatro son HTML valido y no los miraba nada',
                       hacer=>'un rol es vocabulario de la anatomia y un slug es una ruta: si el contenido no trae titular, la seccion sale SIN titular. Nunca se rellena con el nombre de la pieza')
              : pasa(lente=>'ESTRUCTURA', id=>'EST-11', titulo=>'nada de vocabulario interno a la vista',
                     dato=>scalar(@leidas_est).' paginas');
    }   # fin del bloque «al menos una pagina legible»

    # ── EST-03 · LA 404 (G7 / X5) ───────────────────────────────────────────
    # 09 §2.11 la especifica. 08-qa-final.md la menciona 0 veces. site-d sirve
    # 796 bytes con 0 enlaces: callejon sin salida en una web que paga clics.
    my $probe = "$ROOT/no-existe-qa-maestro-" . substr(md5_hex(time),0,8);
    # 🔴 NO-DETERMINISMO ENCONTRADO AL CERRAR EL AGUJERO DE LA HUELLA
    #    (11-ago-2026, site-b). El sufijo del sondeo es `md5(time)`: cambia
    #    CADA SEGUNDO. Iba dentro del DONDE, y por tanto dentro de la huella,
    #    asi que EST-03 daba una huella distinta en cada corrida y una
    #    aceptacion suya NO PODIA CASAR NUNCA — ni recien copiada del informe.
    #    Un silenciador que no se puede usar es tan malo como uno que silencia
    #    de mas: el que lo intenta cree que ha firmado algo y no ha firmado nada.
    #    La URL sigue siendo aleatoria (que es lo que garantiza que no exista);
    #    lo que no puede ser aleatorio es la EVIDENCIA, porque el hallazgo no es
    #    «esta URL concreta», es «este sitio no trata bien las URLs que no
    #    existen». Se arregla en ORIGEN: la identidad del hallazgo no lleva el
    #    token volatil.
    my $probe_ev = "$ROOT/no-existe-qa-maestro-<aleatorio>";
    my $p404 = fetch($probe);
    if ($p404->{code} != 404) {
        fallo(lente=>'ESTRUCTURA', id=>'EST-03', titulo=>'una URL inexistente no devuelve 404',
              donde=>$probe_ev, dato=>"HTTP $p404->{code}", umbral=>'404',
              proc=>'09 §2.11 · G7', hacer=>'un 200 en una URL inventada hace que el buscador indexe basura infinita');
    } else {
        my @a = $p404->{body} =~ /<a\b[^>]*href=["']([^"']+)["']/gi;
        my @int = grep { my $x = abs_url($_, $probe); $x && is_internal($x) } @a;
        my $h1  = $p404->{body} =~ /<h1\b/i ? 1 : 0;
        my $viv = 0;
        for my $x (@int[0 .. ($#int > 4 ? 4 : $#int)]) {
            my $au = abs_url($x, $probe) or next;
            $viv++ if fetch($au)->{code} == 200;
        }
        # 🔴 EST-03 TIENE DOS MITADES Y SOLO UNA ES DEL ARBOL.
        #    · el CONTENIDO del 404 (h1, salidas, cromo) esta en `404.html`: eso
        #      se mide igual de bien contra el candidato, y si esta mal se dice.
        #    · que el HOST devuelva 404 —y no un 200 con basura indexable— es
        #      configuracion, y el que ha contestado 404 aqui es mi servidor de
        #      pruebas. Asi que el candidato NO puede dar PASA a este check: da
        #      NO VERIFICADO diciendo que el contenido si cumple.
        (@int >= 3 && $h1 && $viv >= 3)
          ? ($CAND_ON
              ? nv_cand(lente=>'ESTRUCTURA', id=>'EST-03', titulo=>'la 404: contenido OK, estado sin medir',
                        dato=>scalar(@int)." enlaces internos y h1 en el 404.html del candidato ($viv vivos)",
                        umbral=>'404 real del host + h1 propio + >=3 enlaces internos vivos',
                        proc=>'09 §2.11 · G7 · el ESTADO 404 lo da el host, no el arbol',
                        motivo=>'el contenido del 404.html cumple; que el host lo sirva CON estado 404 solo se ve en produccion',
                        hacer=>'lo contesta G11 al subir (deploy.sh --subir o --servido): pide dos URLs inventadas y exige 404 CON este 404.html, no la pagina del servidor')
              : pasa(lente=>'ESTRUCTURA', id=>'EST-03', titulo=>'la pagina 404 saca de ahi', dato=>scalar(@int)." enlaces internos, $viv comprobados vivos"))
          : fallo(lente=>'ESTRUCTURA', id=>'EST-03', titulo=>'la pagina 404 es un callejon sin salida',
                  donde=>$probe_ev, dato=>sprintf('%d bytes · h1: %s · %d enlaces internos · %d vivos',
                                               length($p404->{body}), ($h1?'si':'NO'), scalar(@int), $viv),
                  umbral=>'404 + h1 propio + >=3 enlaces internos que den 200 + el mismo cromo que el resto',
                  proc=>'09 §2.11 lo especifica y 08-qa-final.md menciona «404» exactamente 0 veces · site-d sirve 796 bytes con CERO <a> · el 404 de site-c es la UNICA de sus 20 paginas que pasa structure-gate.js',
                  hacer=>'un bloque: que ha pasado, buscador si existe, y 3-5 enlaces a lo mas buscado');
    }

    # EST-04 · pagina de gracias
    if ($opt{gracias} ne '') {
        my $g = fetch("$ROOT$opt{gracias}");
        if ($g->{code} != 200) {
            fallo(lente=>'ESTRUCTURA', id=>'EST-04', titulo=>'la pagina de gracias no responde 200',
                  donde=>"$ROOT$opt{gracias}", dato=>"HTTP $g->{code}", umbral=>'200',
                  proc=>'09 §2.10', hacer=>'sin ella no hay disparador de conversion por URL, que es como funciona de verdad la unica web nuestra que mide bien');
        } else {
            my $noindex = ($g->{body} =~ /noindex/i) ? 1 : 0;
            my @sal = grep { my $x=abs_url($_,"$ROOT$opt{gracias}"); $x && is_internal($x) }
                      ($g->{body} =~ /<a\b[^>]*href=["']([^"']+)["']/gi);
            ($noindex && @sal >= 1)
              ? pasa(lente=>'ESTRUCTURA', id=>'EST-04', titulo=>'pagina de gracias', dato=>'noindex + '.scalar(@sal).' salidas')
              : fallo(lente=>'ESTRUCTURA', id=>'EST-04', titulo=>'pagina de gracias mal montada',
                      donde=>"$ROOT$opt{gracias}", dato=>($noindex?'':'sin noindex · ').scalar(@sal).' enlaces de salida',
                      umbral=>'noindex + al menos una salida + que diga QUE PASA AHORA y CUANDO',
                      proc=>'09 §2.10', hacer=>'sin noindex compite con la pagina de contacto en el buscador; sin salida, el visitante que acaba de convertir se queda en blanco');
        }
    } else {
        # 🔴 14-nov-2026 · Y CUANDO NO HAY URL DE GRACIAS A PROPOSITO. una tienda WooCommerce confirma el pedido en la misma pantalla
        #    del configurador (plazo «24h uteis» y boton de WhatsApp; la conversion la cuenta generate_lead) y una tienda Shopify
        #    (Shopify) tiene la de gracias en el checkout, que el tema no sirve y que robots.txt cierra; la compra la
        #    cuenta purchase. Sin --gracias esto queda NO VERIFICADO para siempre, y no se podia firmar. Desde hoy se firma
        #    en measured.conf, atado al DATO «sin URL de gracias»: si un dia se pasa --gracias, lo mide el gate y la
        #    firma no se usa. Lo que se mide a mano es lo mismo que pide el umbral: que diga que pasa ahora y cuando, que
        #    tenga salida y que la conversion la cuente un evento (y cual).
        nv(lente=>'ESTRUCTURA', id=>'EST-04', titulo=>'pagina de gracias',
           dato=>'sin URL de gracias',
           umbral=>'noindex + salida + plazo de respuesta',
           proc=>'09 §2.10 · G1 (el fallo mas caro vive en la unica pagina que el gate no visita)',
           hacer=>'volver a correr con --gracias /ruta. Si no existe la ruta, ESO es el hallazgo. Si no la hay a proposito (la confirmacion sale en la misma pantalla, o la gracias es la del checkout de la plataforma), medir la confirmacion (plazo, salida y el evento que cuenta la conversion) y firmarla en _deploy/measured.conf: CHECK EST-04, DATO sin URL de gracias');
    }

    # ── EST-05..07 · lo que necesita DOM ────────────────────────────────────
    my $r_dom = @R;   # D-057: lo de este bloque sale del DOM (d057_del_dom)
    if ($DOM_NO_VALE) {
        # La medida se tira entera, como con el ancho clampado (PC15), y lo dicen
        # las tres lineas: una que falta se lee como un PASA.
        nv(lente=>'ESTRUCTURA', id=>'EST-05', titulo=>'medidas de DOM: lo medido no es la pagina',
           donde=>$u, dato=>$DOM_NO_VALE,
           umbral=>'HTTP 2xx, titulo de la web y algo renderizado',
           proc=>'testigo del DOM (3-nov-2026): el 28-oct el snippet midio el 403 «Checking your browser» de una CDN y dio 1,0 pantallas y 0 CTA en 14 medidas, sin error',
           hacer=>'volver a capturar con un navegador de agente normal: node gates/run-gate.js <url> 1298 900 snippet.js (y a 390)');
        for my $id ('EST-06', 'EST-07') {
            nv(lente=>'ESTRUCTURA', id=>$id, titulo=>'sin medir: el DOM no es la pagina (ver EST-05)',
               donde=>$u, dato=>$DOM_NO_VALE, proc=>'testigo del DOM (3-nov-2026)',
               hacer=>'ver EST-05');
        }
    } elsif (%DOM) {
        my $iw = $DOM{innerWidth} // 0;
        my $ih = $DOM{innerHeight} // 0;
        # PC15 · la skill repite cuatro veces «imprimir innerWidth» y no menciona
        # innerHeight ni una vez — y measure-screens.js DIVIDE por el.
        if (!$iw || !$ih) {
            nv(lente=>'ESTRUCTURA', id=>'EST-05', titulo=>'medidas de DOM',
               dato=>"innerWidth=$iw innerHeight=$ih",
               umbral=>'el JSON tiene que traer innerWidth e innerHeight',
               proc=>'PC15 · 3 paginas se midieron a 664 en vez de 720 (--disable-web-security lo cambia): 8,4% de inflacion en pantallas de scroll',
               hacer=>'volver a capturar con el snippet completo');
        } else {
            my $pant = $DOM{screens} // 0;
            my $ctas = $DOM{ctas} // 0;
            my $desb = $DOM{blocks_over_1screen} // 0;
            my $gig  = $DOM{contenedores_gigantes} // 0;
            my $gapmax = $DOM{max_gap_screens} // 0;
            my $prosa  = $DOM{es_pagina_prosa} ? 'si' : 'no';
            my @d;
            # Sospecha de metodo: el limite de 6 pantallas NO aplica a prosa.
            # Desde el 3-nov los dos recuentos vienen de measure-screens.js (la regla
            # de la puerta): mas de una pantalla SIN UNA PARADA, y contenedor > 3.
            push @d, sprintf('bloque > 1 pantalla%s: %d', ($DOM{densidad_de} ? ' sin una parada' : ''), $desb) if $desb > 0;
            push @d, sprintf('contenedor > 3 pantallas: %d (%s)', $gig, join(' · ', @{ $DOM{que_gigante} || [] })) if $gig > 0;
            push @d, sprintf('tramo sin CTA: %.1f pantallas', $gapmax) if $gapmax > 2.5;
            # 🔴 6-nov-2026 · EL LIMITE DE LARGO ES EL DE measure-screens.js, LA REGLA DE
            #    LA PUERTA [trap:design-E3]. Aqui seguia el 6 fijo que measure-screens dejo
            #    el 19-ago por un presupuesto de palabras (6 + 1 pantalla por cada 80
            #    palabras visibles pasadas las 400, techo 12): una portada medida el 6-nov a 390
            #    (8,1 pantallas, limite 10,5 en la puerta) salia FALLO aqui y PASA alli. El snippet copia ahora
            #    el limite y las pantallas que calcula measure-screens.js, y se juzga con
            #    ellos. Un DOM capturado antes no los trae: sigue el 6, y se dice.
            my $lim    = $DOM{limite_pantallas};
            my $pant_l = $DOM{pantallas_ms} // $pant;
            my $lim_d  = defined $lim
                ? sprintf('limite %.1f para %d palabras visibles, el de measure-screens.js', $lim, $DOM{palabras_visibles} // 0)
                : 'limite 6: este DOM es de un snippet sin el limite de measure-screens.js; recapturar con qa-master.pl --snippet';
            push @d, sprintf('pagina: %.1f pantallas (%s)', $pant_l, $lim_d)
                if $pant_l > ($lim // 6) && !$DOM{es_pagina_prosa};
            # 🔴 LA UNICA EXCEPCION DECLARADA (08-qa-final): si falla SOLO por el
            # umbral de CTAs y su interaccion principal son <button>, es un FALSO
            # FALLA. Medido el 7-ago en shop.site-b.example/a-medida.html: 0 CTA en
            # una pagina que es un configurador de 6 pasos, o sea TODA ELLA
            # mecanismo de conversion. Sus botones son button.choice y
            # button.stepper__item.
            # NO se cambian las clases del componente para que el gate lo vea:
            # eso es maquillar el instrumento y deja la web peor que antes.
            my $eleccion = ($DOM{buttons_visibles} // 0) + ($DOM{radios_en_form} // 0);
            my $conf = ($ctas < 2 && $eleccion >= 3);
            if ($ctas < 2 && !$conf) { push @d, sprintf('CTAs: %d', $ctas) }
            elsif ($conf) {
                aviso(lente=>'ESTRUCTURA', id=>'EST-06b', titulo=>'FALSO FALLA de CTAs: pagina-configurador',
                      donde=>$u, dato=>"$ctas CTA con clase reconocida, pero ".($DOM{buttons_visibles} // 0).' <button> visibles y '.($DOM{radios_en_form} // 0).' respuestas tipo radio en un formulario',
                      umbral=>'excepcion declarada, no se arregla',
                      proc=>'08-qa-final «la unica excepcion declarada» · medido en shop.site-b.example/a-medida.html el 7-ago-2026',
                      hacer=>'ANOTARLO Y SEGUIR. 🔴 No cambies las clases del componente para que el gate lo vea');
            }
            # Si measure-screens.js no corrio dentro del snippet, los bloques no se han
            # medido: un 0 por defecto aprobaria lo que nadie miro.
            $DOM{densidad_error}
            ? nv(lente=>'ESTRUCTURA', id=>'EST-06', titulo=>'densidad y CTAs: los bloques no se midieron',
                 donde=>$u, dato=>$DOM{densidad_error}, proc=>'densidad de una sola fuente (3-nov-2026)',
                 hacer=>'volver a generar el snippet con qa-master.pl --snippet (lleva dentro measure-screens.js) y recapturar')
            : @d ? fallo(lente=>'ESTRUCTURA', id=>'EST-06', titulo=>'densidad y CTAs',
                       donde=>"$u a innerWidth=$iw innerHeight=$ih",
                       dato=>join(' · ', @d)." · esPaginaProsa: $prosa",
                       umbral=>'ningun bloque >1 pantalla · <=2,5 pantallas sin CTA · >=2 CTA · largo <= el limite de measure-screens.js (6 + 1 por cada 80 palabras visibles pasadas las 400, techo 12) SOLO si no es prosa',
                       proc=>'08-qa-final A-bis · sospecha de metodo: el gate aplicaba el mismo limite de 6 pantallas a paginas de PROSA (4 de 15). Lo que SI es defecto sin discusion es el tramo sin CTA y el bloque desbordado',
                       hacer=>'partir el bloque desbordado y repartir CTAs. Al migrar se conserva el CONTENIDO; la maqueta se rehace')
               : pasa(lente=>'ESTRUCTURA', id=>'EST-06', titulo=>'densidad y CTAs',
                      dato=>sprintf('%.1f pantallas (%s) · %d CTA · 0 desbordes · esPaginaProsa: %s (medido a %dx%d)', $pant_l, $lim_d, $ctas, $prosa, $iw, $ih));

            # G6 · estados de contenido real
            my @e;
            push @e, "fila coja: $DOM{filas_cojas}"          if ($DOM{filas_cojas}//0)      > 0;
            push @e, "titular huerfano: $DOM{titulares_huerfanos}" if ($DOM{titulares_huerfanos}//0) > 0;
            push @e, "alturas desiguales: $DOM{alturas_desiguales}" if ($DOM{alturas_desiguales}//0) > 0;
            push @e, "rejilla con 1 elemento: $DOM{listas_de_uno}"  if ($DOM{listas_de_uno}//0)  > 0;
            @e ? fallo(lente=>'ESTRUCTURA', id=>'EST-07', titulo=>'estados de contenido real',
                       donde=>$u, dato=>join(' · ', @e),
                       umbral=>'0 huecos en la ultima fila · 0 titulares con la ultima linea de UNA palabra · alturas de hermanos dentro del 25% · ninguna rejilla de >=2 columnas con 1 hijo',
                       proc=>'G6 · 18 filas cojas y 53 titulares huerfanos en las 5 webs. 03-rejilla lo llama «el tell mas visible» y esta en PROSA dentro del molde: no habia gate',
                       hacer=>'reequilibrar el numero de tarjetas o cambiar de columnas. Un hueco vacio en la ultima fila es lo primero que se ve')
               : pasa(lente=>'ESTRUCTURA', id=>'EST-07', titulo=>'estados de contenido real');
        }
    } else {
        nv(lente=>'ESTRUCTURA', id=>'EST-06', titulo=>'densidad, CTAs y estados de contenido (fila coja, titular huerfano, alturas)',
           umbral=>'ningun bloque >1 pantalla · <=2,5 pantallas sin CTA · >=2 CTA · 0 filas cojas',
           proc=>'08-qa-final A-bis/A-ter · G6',
           hacer=>"perl $0 --snippet > qa.js  ·  node gates/run-gate.js <url> 1298 900 qa.js | tail -n +2 > qa.json (y a 390; agente de Chrome normal)  ·  volver con --dom qa.json");
    }
    d057_del_dom($r_dom);

    # EST-08 · enlazado (grafo)
    nv(lente=>'ESTRUCTURA', id=>'EST-08', titulo=>'el grafo de enlaces: huerfanas, profundidad, anclas',
       umbral=>'0 huerfanas · profundidad <=3 · el hijo enlaza de vuelta al hub',
       proc=>'08-qa-final A-ter.3 · es el unico gate que mira el GRAFO: /blog/ de Site C listo 11 entradas sin enlazar a ninguna con todos los demas gates en verde',
       hacer=>"perl gates/crawl-links.pl $ROOT/ /tmp/cache-enlaces /tmp/g.json 400  &&  perl gates/linking-gate.pl /tmp/g.json");

    # EST-09 · repo vs produccion (G11)
    # 🔴 CONTRA EL CANDIDATO ESTE CHECK NO EXISTE, Y ES EL MAS IMPORTANTE DE
    #    DESACTIVAR BIEN: lo servido ES el repo, asi que compararlos daria
    #    «118 ficheros identicos · PASA» SIEMPRE. Seria un verde tautologico
    #    ocupando el sitio de la unica pregunta que importa despues de subir.
    #    G11 es, por definicion, la pregunta de DESPUES.
    if ($CAND_ON) {
        nv_cand(lente=>'ESTRUCTURA', id=>'EST-09', titulo=>'repo frente a produccion (G11)',
                dato=>'medido contra el CANDIDATO: aqui lo servido ES el repo, compararlos no comprueba nada',
                umbral=>'md5 de cada fichero servido == el del repo',
                proc=>'G11 · es la pregunta de DESPUES de subir, no la de antes',
                motivo=>'lo servido y el repo son el mismo arbol: la comparacion seria tautologica',
                hacer=>'DESPUES de subir: bash deploy.sh '.($opt{repo} ne '' ? $opt{repo} : 'REPO').' --servido');
    } elsif ($opt{repo} ne '' && -d $opt{repo}) {
        my @dist; my $n = 0; my @sin_leer;
        # 30-dic-2026 · CONTRA LA ULTIMA SUBIDA, NO CONTRA LA RAMA SACADA. Una web se sube desde el checkout o desde
        #    cualquiera de sus worktrees, y lo que esta en el arbol puede llevar piezas que aun no han subido: el check
        #    salia en FALLO en casi todas y acabo en la lista de «no cuentan», o sea, sin mirar. La puerta deja en cada
        #    arbol la huella de lo que subio (_deploy/.desplegado-huellas.txt); se compara con esas. Sin ninguna,
        #    se compara con el arbol, como siempre.
        my @subidas = registros_de_subida($opt{repo});
        my %serv_h;
        # 🔴 NO solo las paginas: tambien el CSS y el JS. El caso real que este
        #    gate existe para cazar es de site-d, y esta en styles.css (el
        #    arreglo de contraste de las 11:18 del 10-ago, sin desplegar). Un
        #    md5 solo sobre .html lo habria dado por verde.
        my @comparables = @PAGES;
        # 🔴 5-nov-2026 · SE PIDE LO QUE PIDE EL NAVEGADOR: LA URL SELLADA. Aqui se
        #    quitaba el ?v= tambien al PEDIR, y no solo al buscar el fichero en el
        #    disco. Una tienda servia la hoja nueva en `styles.css?v=…` (lo que pide
        #    cada visitante) y el CDN guardaba en la URL desnuda la copia de una
        #    semana antes: EST-09 FALLO por un fichero que ningun visitante ve. G11
        #    ya pedia la sellada (5-quater); EST-09 no. El ?v= se quita solo para
        #    encontrar el fichero; se pide la URL tal y como la enlaza el HTML.
        my %pedir;
        {
            my $hh = fetch($URLS[0])->{body} // '';
            for my $t ($hh =~ /(<link\b[^>]*>|<script\b[^>]*>)/gi) {
                my $href = attr($t,'href') // attr($t,'src') or next;
                next if ($t =~ /^<link/i) && (attr($t,'rel')//'') !~ /stylesheet/i;
                my $a = abs_url($href, base_ef($URLS[0])) or next;
                (my $sin = $a) =~ s/[?#].*$//;      # el sellado ?v= no viaja al disco
                next unless is_internal($sin) && !grep { $_ eq $sin } @comparables;
                push @comparables, $sin;
                $pedir{$sin} = $a if $a ne $sin;
            }
        }
        for my $u2 (@comparables) {
            my ($path) = $u2 =~ m{^https?://[^/]+(/.*)?$}; $path //= '/';
            my @cand = $path eq '/' ? ("$opt{repo}/index.html")
                     : ("$opt{repo}$path/index.html", "$opt{repo}$path.html", "$opt{repo}$path");
            my ($f) = grep { -f $_ } @cand;
            next unless $f;
            # 30-dic-2026 · no contestar no es ser distinto: un corte, un 429 o un 5xx es una pagina SIN LEER. Un 404 si cuenta.
            my $resp = fetch($pedir{$u2} // $u2);
            if (!$resp->{code} || $resp->{code} == 429 || $resp->{code} >= 500) { push @sin_leer, $path; next }
            open my $fh, '<:raw', $f or next; local $/; my $local = <$fh>; close $fh;
            $n++;
            my $serv = $resp->{body} // '';
            # se comparan bytes: es barato y binario
            my $m_local = md5_hex($local);
            my $m_serv  = md5_hex($serv);
            if (@subidas) {
                (my $rel = substr($f, length $opt{repo})) =~ s{/{2,}}{/}g; $rel =~ s{^/+}{};   # /gracias/ + /index.html
                my $sin = $serv; $sin =~ s/\?v=[A-Za-z0-9._-]+//g if $rel =~ /\.html$/;   # como la puerta: el sello no es un cambio
                $serv_h{$rel} = [ $path, substr(md5_hex($sin), 0, 8), length $serv ];
            }
            # ── 🔴 EL MD5 EN LA EVIDENCIA, NO LA LONGITUD (11-ago-2026) ──────
            #  Este check DECIDE por md5 y luego apuntaba BYTES. La huella se
            #  calcula sobre la evidencia, asi que un cambio que no mueve la
            #  longitud no movia la huella. Caso medido: cambiar un telefono
            #  (+34917737078 -> +34600000000) en un fichero que ya diferia deja
            #  16575 B antes y 16575 B despues -> misma huella byte a byte, y una
            #  aceptacion de EST-09 lo SILENCIA.
            #  Y EST-09 es «el repo NO es lo que se sirve»: el unico check que,
            #  cuando falla, deja inutiles a los otros 73. Un silenciador ahi no
            #  se puede permitir, y fallaba hacia el lado inseguro.
            #  Van los dos lados porque el hallazgo es un PAR: si cambia el repo
            #  o cambia lo servido, es otro hallazgo y vuelve a contar.
            #  Los bytes se quedan al lado: no deciden nada, pero un humano leyendo
            #  «repo 16575 B / servido 16490 B» ve de que tamano es la diferencia.
            push @dist, sprintf('%s (repo %s %d B / servido %s %d B)',
                                $path, substr($m_local, 0, 8), length($local),
                                       substr($m_serv,  0, 8), length($serv))
                if $m_local ne $m_serv;
        }
        if ($n && @subidas) {
            # La mas reciente que coincida entera. Si coincide una ANTERIOR y la mas nueva lleva fecha de la puerta,
            # produccion ha vuelto atras: es FALLO. Un registro sin fecha dentro puede ser una copia (un worktree
            # nuevo se lleva el de antes), asi que ese no acusa a nadie.
            my ($igual, @prim);
            for my $s (@subidas) {
                my @d = map { my ($p, $h, $b) = @{ $serv_h{$_} };
                              ($s->{h}{$_} // '') eq $h ? () : sprintf('%s (subida %s / servido %s %d B)', $p, $s->{h}{$_} // 'no iba', $h, $b) }
                        sort keys %serv_h;
                @prim = @d if $s == $subidas[0];
                if (!@d) { $igual = $s; last }
            }
            my $pend = @dist ? ' · '.scalar(@dist).' de ellos son distintos en este arbol (piezas sin subir, o un arbol atrasado)' : '';
            $pend .= ' · '.scalar(@sin_leer).' sin leer ('.join(' ', @sin_leer).')' if @sin_leer;
            my $atras = $igual && $igual != $subidas[0] && $subidas[0]{sello} && $igual->{fecha} lt $subidas[0]{fecha};
            if ($igual && !$atras) {
                pasa(lente=>'ESTRUCTURA', id=>'EST-09', titulo=>'se sirve lo ultimo que se subio',
                     dato=>"$n ficheros identicos a la subida del $igual->{fecha} ($igual->{de})$pend");
            } else {
                fallo(lente=>'ESTRUCTURA', id=>'EST-09', titulo=>$atras ? 'se sirve una subida ANTERIOR a la ultima' : 'lo servido NO es lo que se subio',
                      donde=>join("\n                 ", @prim[0..($#prim>3?3:$#prim)]), ev=>[@prim],
                      dato=>scalar(@prim)." de $n ficheros distintos de la ultima subida ($subidas[0]{fecha}, $subidas[0]{de})"
                            .($atras ? " · coincide con la del $igual->{fecha} ($igual->{de})" : ' · ninguna de las '.scalar(@subidas).' subidas registradas coincide').(@sin_leer ? ' · '.scalar(@sin_leer).' sin leer ('.join(' ', @sin_leer).')' : ''),
                      umbral=>'la huella de cada fichero servido == la de la ultima subida',
                      proc=>'G11 · 30-dic-2026: comparaba con la rama sacada y daba FALLO por piezas sin subir',
                      hacer=>'mirar quien ha cambiado produccion fuera de la puerta (o que copia guarda el CDN) y volver a subir');
            }
        } elsif (!$n) {
            nv(lente=>'ESTRUCTURA', id=>'EST-09', titulo=>'repo frente a produccion',
               dato=>'no he sabido mapear ninguna URL a un fichero del repo',
               umbral=>'md5 identico', proc=>'G11 · G5 (el mapeo URL->fichero tiene tres modos: dir, flat, extensionless)',
               hacer=>'comprobar la estructura del repo; sin el mapeo, esto no se ha medido');
        } elsif (@dist) {
            fallo(lente=>'ESTRUCTURA', id=>'EST-09', titulo=>'el repo NO es lo que se sirve',
                  donde=>join("\n                 ", @dist[0..($#dist>3?3:$#dist)]),
                  ev=>[@dist],
                  dato=>scalar(@dist).' de '.$n.' ficheros distintos',
                  umbral=>'md5 identico tras desplegar',
                  proc=>'G11 · verificado 10-ago: cm, site-a y site-c sirven los bytes del repo; site-d no —el arreglo de contraste de las 11:18 no estaba desplegado. Si el barrido dijera que las cinco estan mal, el sospechoso seria el barrido',
                  hacer=>'desplegar. 🔴 Un gate verde en local no dice NADA sobre lo que ve el visitante: este es el gate que hace inutiles a todos los demas cuando falla');
        } else {
            pasa(lente=>'ESTRUCTURA', id=>'EST-09', titulo=>'el repo es lo que se sirve', dato=>"$n ficheros identicos");
        }
    } else {
        nv(lente=>'ESTRUCTURA', id=>'EST-09', titulo=>'repo frente a produccion',
           umbral=>'md5 de cada fichero servido == el del repo',
           proc=>'G11 · es el gate que hace inutiles a todos los demas cuando falla',
           hacer=>'volver a correr con --repo C:/ruta/al/repo');
    }
}

# =============================================================================
#  9 · EL SNIPPET  ·  lo unico que necesita navegador
# =============================================================================
sub snippet_js {
    # 🔴 3-nov-2026 · LA DENSIDAD TIENE UNA SOLA FUENTE: measure-screens.js, la que
    #  corre en la puerta con su banco. Este snippet contaba «hijo de <main> mas alto
    #  que una pantalla» -la regla de antes del 18-ago- y acusaba la rejilla de un
    #  catalogo (9 pantallas de 50 tarjetas, cada una con su imagen y su titulo) como
    #  un bloque sin leer. La puerta, con la regla de la UNIDAD y del tramo sin
    #  parada, no veia ningun bloque desbordado en esas mismas paginas. Dos copias de
    #  una regla divergen (trap design-E3): ahora se incrusta el fichero entero.
    my ($midir) = $0 =~ m{^(.*)[\\/][^\\/]+$}; $midir = '.' unless defined $midir;
    my $f = "$midir/measure-screens.js";
    # Con :encoding, no :raw: la plantilla son CARACTERES (use utf8) y STDOUT lleva
    # capa UTF-8; pegar BYTES dentro los codificaba dos veces (el «—» salia «â»).
    open my $fh, '<:encoding(UTF-8)', $f or do {
        print STDERR "NO MEDIDO: el snippet necesita $f (la regla de densidad de la puerta) y no se puede abrir: $!\n";
        exit 3;
    };
    local $/; my $ms = <$fh>; close $fh;
    my $js = snippet_js_plantilla();
    my $n = ($js =~ s{/\*__MEASURE_SCREENS__\*/}{$ms});
    die "snippet: el hueco de measure-screens.js tenia que aparecer 1 vez y aparecio " . ($n || 0) . "\n" unless $n == 1;
    return $js;
}

sub snippet_js_plantilla {
    return <<'JS';
/* ===========================================================================
   qa-maestro · SNIPPET DE NAVEGADOR
   ---------------------------------------------------------------------------
   Se pega en la consola (o en javascript_tool del panel) de la pagina ya
   cargada, y devuelve un JSON. Se guarda ese JSON y se vuelve con:
       perl qa-master.pl <url> --dom fichero.json

   🔴 SE CORRE DOS VECES: a escritorio y a 390. En movil todo se apila, y un
      bloque que cabe a 1280 puede ocupar tres pantallas a 390.

   ⚠️ LO PRIMERO que se mira NO es el veredicto: es innerWidth Y innerHeight.
      · Chrome headless en Windows CLAMPA --window-size a ~500px, y
        --hide-scrollbars no devuelve los 18px: para 1280 hay que PEDIR 1298.
      · innerHeight tambien miente: --disable-web-security lo cambio de 720 a
        664 y eso son 8,4% de inflacion en «pantallas de scroll». La skill
        repite cuatro veces «imprimir innerWidth» y no menciona innerHeight ni
        una vez, y este calculo DIVIDE por el.
      Si los dos numeros no son los que se pidieron, la medicion se tira entera.
   =========================================================================== */
(() => {
  const out = { innerWidth: innerWidth, innerHeight: innerHeight,
                url: location.href, ts: new Date().toISOString() };

  // ── TESTIGO · ¿lo medido es LA PAGINA? (3-nov-2026) ─────────────────────
  // 🔴 28-oct-2026 · este snippet, corrido con puppeteer en el servidor contra
  //    una web de Hostinger, recibio el 403 «Checking your browser» de su CDN
  //    (el agente decia HeadlessChrome) y devolvio 1,0 pantallas y 0 CTA en las
  //    14 medidas, SIN ERROR. innerWidth estaba bien: el ancho no dice si lo
  //    medido es la web o la pagina de error. Por eso viaja el codigo HTTP de la
  //    carga y el titulo, y qa-master tira la medida si no son los de la web.
  //    El navegador con agente normal ya existe: gates/run-gate.js (lo mide asi).
  let http = null;
  try { const n = performance.getEntriesByType('navigation')[0];
        http = (n && n.responseStatus) || null; } catch (e) {}
  out.http = http;                      // null = este navegador no lo expone
  out.titulo = (document.title || '').slice(0, 90);
  out.ua_headless = /HeadlessChrome/.test(navigator.userAgent);
  out.hay_main = !!document.querySelector('main');
  out.secciones = document.querySelectorAll('section,article').length;
  out.texto_len = ((document.body && document.body.innerText) || '').length;
  {
    const RETO = /checking your browser|just a moment|attention required|verifying you are human|enable javascript|ddos|cloudflare/i;
    const motivos = [];
    if (http !== null && (http < 200 || http > 299)) motivos.push('HTTP ' + http);
    if (RETO.test(out.titulo)) motivos.push('titulo de muro anti-bot: ' + out.titulo);
    if (!out.hay_main && out.secciones === 0 && out.texto_len < 400) motivos.push('render vacio');
    out.testigo = { valido: motivos.length === 0, motivos };
  }

  const main = document.querySelector('main') || document.body;
  const vh = innerHeight || 1;

  // ── densidad y CTAs (08-qa-final A-bis) ──────────────────────────────────
  const doc = document.documentElement;
  out.screens = +(doc.scrollHeight / vh).toFixed(2);
  const bloques = [...main.children].filter(e => e.getBoundingClientRect().height > 4);
  out.blocks = bloques.length;
  // Bloques y contenedores: lo que diga measure-screens.js (incrustado por
  // qa-master al generar este snippet). Si no corre, NO se cuenta a mano: se
  // dice, y qa-master lo deja en NO VERIFICADO.
  out.densidad_de = 'measure-screens.js';
  try {
    const ms = JSON.parse(/*__MEASURE_SCREENS__*/);
    out.blocks_over_1screen = ms.resumen.queDesbordan.length;
    out.contenedores_gigantes = ms.resumen.contenedoresGigantes.length;
    out.que_desborda = ms.resumen.queDesbordan;
    out.que_gigante = ms.resumen.contenedoresGigantes;
    // 6-nov-2026 · el limite de largo tambien es el suyo (EST-06): presupuesto de
    // palabras visibles con techo 12, y sus pantallas (body.scrollHeight / vh).
    out.limite_pantallas = ms.resumen.limitePantallas;
    out.pantallas_ms = ms.resumen.pantallasDeScroll;
    out.palabras_visibles = ms.resumen.palabrasVisibles;
  } catch (e) {
    out.blocks_over_1screen = null; out.contenedores_gigantes = null;
    out.densidad_error = 'measure-screens.js no corrio: ' + String(e && e.message || e);
  }

  // ⚠️ Limite conocido: no cuenta los <button> que son la interaccion principal
  //    de una pagina-configurador. Se cuentan aparte, para poder distinguir un
  //    FALLA real de un falso FALLA (08-qa-final, «la unica excepcion declarada»).
  const sel = 'a.btn,a.cta,[class*="btn"],[class*="cta"],a[href^="tel:"],a[href^="https://wa.me"],button[type=submit],form';
  const cta = [...main.querySelectorAll(sel)].filter(e => e.getBoundingClientRect().height > 0);
  out.ctas = cta.length;
  // 14-dic-2026 · EL MISMO RECUENTO QUE measure-screens.js, con sus mismas exclusiones [trap:design-E3]: antes este
  //  contaba todo <button> con texto (tambien los de un acordeon, unas pestanas o un submit) y measure-screens no, asi
  //  que una pagina de 0 CTA con un acordeon salia AVISO aqui y FALLA en la puerta. Un boton sin texto cuenta si dice que
  //  es una eleccion (aria-pressed o role radio/option/checkbox) y tiene aria-label; las respuestas tipo radio, dentro
  //  de un <form> y vistas por su <label>.
  const elige = b => b.hasAttribute('aria-pressed') || /^(radio|option|checkbox|menuitemradio)$/.test(b.getAttribute('role') || '');
  out.buttons_visibles = [...main.querySelectorAll('button:not([disabled])')].filter(b =>
      b.getBoundingClientRect().height > 0 &&
      ((b.innerText || '').trim() || (elige(b) && (b.getAttribute('aria-label') || '').trim())) &&
      !b.hasAttribute('aria-expanded') && b.getAttribute('role') !== 'tab' &&
      String(b.type || '').toLowerCase() !== 'submit' && !b.closest('nav,header,footer')).length;
  out.radios_en_form = [...main.querySelectorAll('form input[type=radio]:not([disabled])')]
      .map(r => (r.labels && r.labels[0]) || r.closest('label') || r)
      .filter(e => e.getBoundingClientRect().height > 0 && !e.closest('nav,header,footer')).length;

  // 7-dic-2026 · the CTAs are counted inside <main>, so the last stretch closes where <main>
  // ends, not at doc.scrollHeight: the footer sits outside <main> and is the same on every page.
  // Closing at scrollHeight put 1,23 screens of footer into «stretch without CTA» and read 2,91
  // on four articles whose real last stretch was 1,82-2,52 (one shop, measured on the server).
  const fin = main === document.body ? doc.scrollHeight : main.getBoundingClientRect().bottom + scrollY;
  const tops = cta.map(e => e.getBoundingClientRect().top + scrollY).sort((a,b) => a-b);
  let gap = tops.length ? tops[0] : fin, prev = tops[0] || 0;
  for (const t of tops) { gap = Math.max(gap, t - prev); prev = t; }
  gap = Math.max(gap, fin - prev);
  out.max_gap_screens = +(gap / vh).toFixed(2);

  // pagina-prosa: hijos directos de <main> que son <p> sueltos
  const ps = [...main.children].filter(e => e.tagName === 'P').length;
  out.es_pagina_prosa = ps >= 8 && ps / Math.max(bloques.length,1) > 0.5;

  // ── G6 · estados de contenido real ───────────────────────────────────────
  // fila coja: se agrupan los hijos por offsetTop REAL (no por la clase CSS,
  // que miente en cuanto hay un wrap).
  let cojas = 0, unos = 0, alturas = 0;
  for (const g of document.querySelectorAll('[class*="grid"],[class*="rejilla"],[class*="cards"],ul[class*="col"]')) {
    const hijos = [...g.children].filter(e => e.getBoundingClientRect().height > 4);
    if (hijos.length < 1) continue;
    const filas = {};
    hijos.forEach(e => { const t = Math.round(e.getBoundingClientRect().top + scrollY);
                         (filas[t] = filas[t] || []).push(e); });
    const claves = Object.keys(filas);
    // 4-dec-2026: a cell with grid-column: span N fills N tracks. Counting children, a full last row
    // with one span-2 cell read as a hole (10 logos + a «+13 more» cell spanning two = 6 + 6 tracks).
    const pista = e => { const m = /span\s+(\d+)/.exec(getComputedStyle(e).gridColumnStart + " " + getComputedStyle(e).gridColumnEnd); return m ? +m[1] : 1; };
    const ancho = k => filas[k].reduce((n, e) => n + pista(e), 0);
    const cols = Math.max(...claves.map(ancho));
    if (cols >= 2 && claves.length >= 2) {
      const ultima = ancho(claves[claves.length-1]);
      if (ultima < cols) cojas++;
    }
    // «rejilla con 1 elemento»: una rejilla DE COLUMNAS (grid con >=2 pistas, flex en fila o
    // column-count >=2) con un solo hijo. 7-nov-2026: contaba cualquier elemento con «grid» en la
    // clase, y en una portada cogio un <p class="grid__more"> (display: block, 578 px) con su
    // enlace de 250 px dentro: un parrafo no es una rejilla, y el umbral dice «de >=2 columnas».
    const cs = getComputedStyle(g);
    const deColumnas = /grid/.test(cs.display) ? cs.gridTemplateColumns.split(/\s+/).filter(x => x && x !== 'none').length >= 2
                     : /flex/.test(cs.display) ? !/column/.test(cs.flexDirection)
                     : (parseInt(cs.columnCount, 10) || 1) >= 2;
    if (deColumnas && cols === 1 && hijos.length === 1 && g.getBoundingClientRect().width > hijos[0].getBoundingClientRect().width * 1.6) unos++;
    for (const k of claves) {
      const hs = filas[k].map(e => e.getBoundingClientRect().height);
      if (hs.length >= 2 && Math.max(...hs) > Math.min(...hs) * 1.25) { alturas++; break; }
    }
  }
  out.filas_cojas = cojas; out.listas_de_uno = unos; out.alturas_desiguales = alturas;

  // titular huerfano: la ULTIMA LINEA REAL con una sola palabra.
  // Se miden las lineas con Range.getClientRects, no contando caracteres.
  let huerfanos = 0;
  for (const h of document.querySelectorAll('h1,h2,h3')) {
    const n = h.firstChild; if (!n || n.nodeType !== 3) continue;
    const r = document.createRange(); r.selectNodeContents(h);
    const rects = [...r.getClientRects()];
    if (rects.length < 2) continue;
    const palabras = h.innerText.trim().split(/\s+/);
    // aproximacion honesta: si la ultima linea ocupa menos del 25% del ancho
    // del titular y hay mas de una linea, la ultima palabra va sola.
    const ancho = Math.max(...rects.map(x => x.width));
    if (rects[rects.length-1].width < ancho * 0.25 && palabras.length > 2) huerfanos++;
  }
  out.titulares_huerfanos = huerfanos;

  // ── Core Web Vitals de esta carga (PC2) ──────────────────────────────────
  // 🔴 5-nov-2026 · pedir el LCP por tipo (getEntriesByType) sale VACIO en
  //    Chrome: el LCP solo se entrega a un PerformanceObserver. Asi el snippet
  //    devolvia lcp_ms null y REN-11 lo leia como 0 ms: PASA sin medir en todo
  //    recibo hecho con --dom (una web nuestra, 83 paginas). Con buffered:true,
  //    takeRecords() devuelve en el acto lo que ya paso. Medido en el Chrome del
  //    servidor: por tipo 0 entradas; por observador, 388 ms y 764 ms.
  try {
    const po = new PerformanceObserver(() => {});
    po.observe({ type: 'largest-contentful-paint', buffered: true });
    const lcp = po.takeRecords(); po.disconnect();
    out.lcp_ms = lcp.length ? Math.round(lcp[lcp.length-1].startTime) : null;
    // 30-nov-2026 · QUE elemento es el LCP (REN-11b). Copiado de next/image: la
    // imagen de la primera pantalla va con loading="eager" y fetchpriority="high";
    // loading="lazy" la retrasa hasta que el navegador sabe que se ve.
    const el = lcp.length ? lcp[lcp.length-1].element : null;
    out.lcp_elemento = el ? {
      tag: el.tagName, loading: el.getAttribute('loading'),
      fetchpriority: el.getAttribute('fetchpriority'),
      src: (el.currentSrc || el.getAttribute('src') || '').slice(0, 160) } : null;
  } catch (e) { out.lcp_ms = null; }
  // El CLS, igual: los desplazamientos de la carga quedan en el bufer y se suman
  // sin input reciente. Es la SUMA de todos, no la peor ventana: una cota por
  // arriba del CLS de Google, que puede acusar de mas y nunca de menos. Si se
  // pego antes el observador de siempre (window.__cls_qa), manda ese.
  let cls = (typeof window.__cls_qa === 'number') ? window.__cls_qa : null;
  if (cls === null) {
    try {
      const po2 = new PerformanceObserver(() => {});
      po2.observe({ type: 'layout-shift', buffered: true });
      const ls = po2.takeRecords(); po2.disconnect();
      if ((PerformanceObserver.supportedEntryTypes || []).includes('layout-shift'))
        cls = ls.reduce((s, e) => s + (e.hadRecentInput ? 0 : e.value), 0);
    } catch (e) { cls = null; }
  }
  out.cls = (cls === null) ? null : +cls.toFixed(4);
  if (out.cls === null) out.cls_nota = 'CLS sin observador: queda NO VERIFICADO, que no es lo mismo que 0';

  // ── desbordamiento horizontal REAL ───────────────────────────────────────
  // ⚠️ getBoundingClientRect().right > innerWidth NO es desbordamiento: dio 35
  //    falsos positivos (tablas dentro de overflow-x:auto, un glow decorativo y
  //    el honeypot en left:-9999px). Lo real es scrollWidth del documento.
  out.overflow_horizontal = doc.scrollWidth > innerWidth + 1;
  out.doc_scrollWidth = doc.scrollWidth;

  console.log(JSON.stringify(out, null, 2));
  return out;
})();
JS
}

# =============================================================================
#  10 · EJECUCION Y REPORTE
# =============================================================================
lente_seo()         if $LENTE_ON{seo};
lente_rendimiento() if $LENTE_ON{rendimiento};
lente_a11y()        if $LENTE_ON{a11y};
lente_medicion()    if $LENTE_ON{medicion};
lente_estructura()  if $LENTE_ON{estructura};

# =============================================================================
#  10-bis · ACEPTADO  ·  la decision de negocio que ya se tomo
# =============================================================================
#  POR QUE EXISTE
#  --------------
#  El gate no sabia distinguir un defecto NUESTRO de una decision del CLIENTE.
#  Trataba igual «el favicon pesa 320 KB» —que es culpa nuestra y se arregla en
#  diez minutos— que «el cliente no ha decidido el plazo de conservacion de los
#  leads», que no se arregla escribiendo codigo. Consecuencia medida en site-a el
#  11-ago-2026: de sus 8 FALLOS, CERO eran defectos del arbol. Tres eran falsos
#  positivos del propio gate y cinco eran decisiones tomadas por Manuel o por el
#  cliente. Con eso, ninguna web puede estar verde mientras haya una decision
#  pendiente — y siempre las hay. **Un gate que nunca se puede satisfacer es un
#  gate que alguien apaga**, y el dia que lo apaguen tampoco protegera de los
#  defectos de verdad.
#
#  QUE NO ES
#  ---------
#  NO es `--aun-asi`. Ese es para lo que esta SIN MIRAR (NO VERIFICADO) y no
#  toca el rojo: el rojo sigue siendo parada dura. ACEPTADO tampoco borra nada:
#  el hallazgo se mide igual, se cuenta aparte, y sale en el recibo con su
#  nombre, su motivo, quien lo firma y hasta cuando. Nadie va a poder decir que
#  no lo sabia.
#
#  🔴 ESTO ES UN SILENCIADOR. Todo el diseño esta puesto en hacerlo dificil de
#     abusar, porque la version comoda de esto es un `# noqa` global:
#
#   1 · SE DECLARA EN EL REPO, no en la linea de ordenes: <repo>/_deploy/
#       aceptado.conf, versionado y legible. Una bandera se copia y se pega sin
#       pensar; un fichero se revisa en un diff y deja rastro de quien lo puso.
#   2 · CINCO CAMPOS OBLIGATORIOS: CHECK, HALLAZGO, MOTIVO, ACEPTA, FECHA. Si
#       falta uno, la entrada NO VALE y el fallo sigue contando. No se avisa y
#       se aplica igual: se rechaza y se dice por que.
#   3 · SE ACEPTA UN HALLAZGO, NO UN CHECK. Esta es la regla que decide si esto
#       sirve o se convierte en un silenciador global. `CHECK: MED-07` a secas
#       taparia tambien un MED-07 nuevo y distinto en otra pagina. Por eso cada
#       entrada casa contra la EVIDENCIA concreta —la huella de DATO y DONDE—, y
#       si la evidencia cambia deja de estar aceptada y VUELVE A CONTAR. El
#       informe imprime la huella exacta de cada FALLO para que escribirla sea
#       copiar, no adivinar.
#   4 · CADUCA. Una aceptacion sin fecha de fin es un defecto enterrado con
#       papeleo. Por defecto 90 dias, con tope duro de 180 (ver mas abajo).
#       Caducada = FALLO otra vez, sin ceremonia.
#   5 · HAY COSAS QUE NO SE PUEDEN ACEPTAR NUNCA. La lista vive AQUI, en el
#       gate, no en el fichero que el gate vigila: una lista de prohibidos que
#       se puede editar desde el mismo sitio que se quiere silenciar no prohibe
#       nada.
#
#  POR QUE 90 DIAS (y tope de 180)
#  -------------------------------
#  El plazo tiene que doler lo justo. Mas corto que un trimestre y hay que
#  re-decidir cada dos por tres: el fichero se vuelve tramite, y un tramite se
#  firma sin leer —que es exactamente el fallo que esto viene a evitar—. Mas
#  largo y nadie recuerda por que se acepto: la aceptacion «temporal» se hace
#  permanente por abandono, que es como muere un defecto conocido. 90 dias es un
#  trimestre: cae en un limite natural de revision con el cliente, y una
#  decision que lleva un trimestre sin moverse esta de verdad encallada y merece
#  volver a bloquear. El tope de 180 existe porque si no, alguien escribe
#  `HASTA: 2099-01-01` el primer dia y ya no hay caducidad: se rechaza la
#  entrada entera, no se recorta en silencio. Y el recibo avisa a 14 dias vista
#  —una vuelta de correo con el cliente— para que la caducidad no llegue como
#  una sorpresa el dia del despliegue.
# =============================================================================

# ── La huella del hallazgo ──────────────────────────────────────────────────
#  Es la EVIDENCIA, no el check: lo que cambia cuando la situacion cambia. El
#  titulo, el umbral, la procedencia y el «hacer» son texto fijo de la
#  definicion del check; DATO y DONDE son lo que se ha medido hoy.
#  Cuando el check no emite ninguna evidencia —A11Y-10 y MED-09 son asi: son
#  binarios y de sitio entero— la huella es TODO-EL-CHECK, escrito con todas
#  las letras. No es un comodin que se pueda usar a voluntad: si el hallazgo SI
#  trae evidencia, TODO-EL-CHECK no casa y el fallo sigue contando. Asi la
#  unica forma de aceptar un check entero es que el check no tenga instancias.
sub _norm_ev {
    my $s = shift;
    return '' unless defined $s;
    $s =~ s/\s+/ /g;               # DONDE llega multilinea y con sangria
    $s =~ s/^\s+|\s+$//g;
    return $s;
}

# ── 🔴 EL AGUJERO QUE ESTO CIERRA (11-ago-2026) ─────────────────────────────
#  La huella se calculaba sobre lo que se IMPRIME, y varios checks imprimen una
#  lista TRUNCADA («las 4 primeras») mas un contador. Consecuencia medida en
#  site-d con A11Y-08 (DATO=25 de 25 paginas, DONDE=las 4 primeras):
#
#    defecto nuevo en /odontologia — DENTRO de las 4 visibles → vuelve a contar
#    defecto nuevo en /contacto    — FUERA, y ya fallaba      → SIGUE SILENCIADO
#
#  Huella byte a byte identica en el segundo caso: empeorar una pagina que ya
#  fallaba y no esta entre las visibles no movia la huella. Fallaba hacia el
#  lado INSEGURO, que es el unico que no se puede permitir un silenciador.
#
#  Ahora la huella se calcula sobre `ev` —la evidencia COMPLETA— y la pantalla
#  sigue truncando. Cualquier pagina que entre o salga del hallazgo mueve la
#  huella y el fallo vuelve a contar.
#
#  POR QUE UN HASH Y NO LA LISTA ENTERA
#  ------------------------------------
#  Porque la huella se escribe A MANO en aceptado.conf, copiada del informe.
#  Con 25 rutas dentro serian ~3 KB en una linea: el fichero deja de ser
#  revisable en un diff, y ser revisable es la PRIMERA cerradura de este
#  mecanismo —antes que la caducidad y antes que la lista de prohibidos—. Un
#  silenciador que nadie puede leer es un silenciador que nadie audita.
#  Asi que la huella queda en dos piezas:
#      DATO=<el contador, legible>  EV=<8 hex del conjunto entero>
#  El DATO deja ver de un vistazo QUE se acepta; el EV ata la aceptacion al
#  conjunto exacto. 8 hex son 32 bits: para que una aceptacion tapara otro
#  hallazgo harian falta el MISMO check, el MISMO DATO y una colision de 1
#  entre 4.000 millones. El riesgo real de este fichero no son las colisiones,
#  es que nadie lo lea.
#  Para VER la evidencia entera antes de firmar: --evidencia.
use constant EV_HASH_LEN => 8;

# Orden estable + deduplicado. Sin esto, el mismo hallazgo puede dar huellas
# distintas entre corridas (orden de hash, orden de readdir) y una aceptacion
# VALIDA dejaria de casar sola. Eso falla hacia el lado seguro, pero erosiona
# la confianza en el fichero, y un fichero en el que nadie confia se apaga.
sub _ev_lista {
    my ($ev) = @_;
    return [] unless ref $ev eq 'ARRAY';
    my %v;
    for my $x (@$ev) {
        my $s = _norm_ev($x);
        next if $s eq '';
        $v{$s} = 1;
    }
    return [ sort keys %v ];
}
sub ev_hash {
    my ($ev) = @_;
    my $l = _ev_lista($ev);
    return undef unless @$l;
    # 🔴 14-ago-2026 · `md5_hex` NO ACEPTA CARACTERES ANCHOS, y muere con
    #    «Wide character in subroutine entry» -- sin veredicto, sin ID y sin
    #    linea en el recibo, que es el peor final posible para un gate.
    #    Salta en cuanto una evidencia trae texto de la PAGINA con acentos o
    #    comillas españolas, que es lo normal en cuatro de nuestras cinco webs.
    #    Lo destapo el fixture de EST-11 el dia que se escribio; hasta entonces
    #    ninguna evidencia habia llevado texto del contenido, solo URLs.
    #    Se codifica a UTF-8 (bytes) antes de resumir: el hash es estable y
    #    sigue siendo el mismo para la misma evidencia.
    my $txt = join("\n", @$l);
    utf8::encode($txt) if utf8::is_utf8($txt);
    return substr(md5_hex($txt), 0, EV_HASH_LEN);
}

# ── 🔴 6-nov-2026 · LA CLAVE: QUE ES EL HALLAZGO, SIN LO QUE SE MUEVE AL MEDIR ──
#  La huella sale del DATO, y el DATO de algun check lleva numeros que cambian sin que
#  cambie nada de la web. REN-05 es el caso: el mismo sitio, con la misma decision
#  («estos terceros se quedan»), daba tres huellas segun cuantas paginas se midieran
#  («peor de 1 medida» / «peor de 3» / «peor de 40»), cual salia la peor y los KB de un
#  contenedor que varia dos de una corrida a otra. Medido en una web nuestra el 5-nov:
#  231 y 233 KB, y la peor pagina saltando entre dos, con DOS bloques aceptados
#  iguales para tapar una sola decision. Y D-057 compara INSTANCIAS, que sin `ev` son
#  la huella entera: el candidato nunca pesa igual que produccion, asi que un REN-05
#  viejo no contaba nunca como viejo y paraba la puerta.
#  Un check que declara `clave` dice QUE es el hallazgo con lo que no se mueve al
#  medir, y esa es su huella. El DATO se sigue imprimiendo entero; solo deja de ser la
#  identidad. La clave tiene que cambiar cuando cambia la decision: en REN-05 lleva los
#  hosts, la rama del umbral y el peso en tramos de 100 KB (un tercero mas, o crecer de
#  tramo, vuelve a preguntar).
#  ⚠️ Lo firmado antes de esto sigue valiendo: `huella_vieja` es la de siempre, y una
#     aceptacion casa con cualquiera de las dos (ver el bucle de aceptados).
sub huella_hallazgo {
    my ($c) = @_;
    if (defined $c->{clave} && $c->{clave} ne '') {
        # PARCIAL tambien aqui (la regla del 11-ago, abajo): lo que ata es el HECHO de ser
        # parcial, y eso no lo quita una clave.
        return 'CLAVE=' . _norm_ev($c->{clave})
             . ((defined $c->{ev_parcial} && $c->{ev_parcial} ne '') ? ' PARCIAL' : '');
    }
    return huella_vieja($c);
}
sub huella_vieja {
    my ($c) = @_;
    my $d = _norm_ev($c->{dato});
    my $w = _norm_ev($c->{donde});
    # ── evidencia COMPLETA declarada: la huella la cubre entera ─────────────
    if (defined(my $h = ev_hash($c->{ev}))) {
        my @p;
        push @p, "DATO=$d" if $d ne '';
        # 🔴 EVP, no EV, cuando el alcance es PARCIAL. La huella dice en su
        #    propia cara que la aceptacion no puede garantizar todo el sitio.
        #    Y ata la aceptacion a ESE alcance: si manana se mide entero, la
        #    huella cambia y hay que volver a decidir con el dato bueno.
        push @p, ($c->{ev_parcial} ne '' ? "EVP=$h" : "EV=$h");
        return join(' ', @p);
    }
    # Sin `ev`: el DONDE ya es la evidencia entera (o no hay evidencia).
    my @p;
    push @p, "DATO=$d"  if $d ne '';
    push @p, "DONDE=$w" if $w ne '';
    # ── 🔴 EL ALCANCE PARCIAL TAMBIEN CUENTA SIN `ev` (11-ago-2026) ──────────
    #  El marcador EVP vivia dentro de la rama que exige `ev`, asi que un check
    #  sin evidencia enumerable —A11Y-03, la PALETA, que sale de la union de las
    #  hojas DE LAS PAGINAS MIRADAS— tenia la MISMA huella medido sobre 25 de 40
    #  que medido sobre las 40. Es el agujero de EST-09 otra vez: una aceptacion
    #  firmada sobre media medida se presentaba como si cubriera el sitio, y al
    #  ampliar la cobertura no volvia a preguntar.
    #  `PARCIAL` a secas, sin el texto: el texto lleva numeros que cambian con
    #  cada corrida (25 de 40, 26 de 41) y eso haria caducar aceptaciones validas
    #  por crecer el sitemap. Lo que tiene que atar es el HECHO de ser parcial.
    push @p, 'PARCIAL' if defined $c->{ev_parcial} && $c->{ev_parcial} ne '';
    return @p ? join(' ', @p) : 'TODO-EL-CHECK';
}

# ── 🔴 5-nov-2026 · D-057 · UN HALLAZGO, INSTANCIA A INSTANCIA ──────────────────
#  La puerta compara el candidato con produccion para dejar pasar lo viejo, y no
#  compara la huella entera: un arbol que arregla 3 de las 5 paginas que fallan tiene
#  OTRA huella (otro conjunto) y es justo la subida que hay que dejar pasar. Compara
#  instancias: cada pagina, texto o selector de la evidencia COMPLETA (`ev`), y lo
#  viejo es lo que produccion tambien tiene. Sin `ev`, la instancia es la huella
#  entera (DATO y DONDE): si el DATO cambia, no es lo mismo, y para.
#  Se escriben aqui, en los dos lados, con la misma funcion: dos copias divergen.
#  En ASCII sin perder nada (%XX de los bytes UTF-8), porque van bajo el SELLO.
sub esc_instancia {
    my ($s) = @_;
    $s = '' unless defined $s;
    utf8::encode($s) if utf8::is_utf8($s);
    $s =~ s/([^\x21-\x24\x26-\x7E])/sprintf('%%%02X', ord $1)/ge;
    return $s;
}
sub instancias_hallazgo {
    my ($c) = @_;
    my $l = _ev_lista($c->{ev});
    return map { esc_instancia($_) } (@$l ? @$l : (huella_hallazgo($c)));
}
#  Lo que D-057 no cubre (lo mismo que D-045): la lente de medicion, cookies y
#  consentimiento, y lo que no se acepta nunca (@NO_ACEPTABLE). Se decide aqui, al
#  lado de la regla, y viaja sellado: la puerta no tiene su propia lista.
sub d057_fuera {
    my ($c) = @_;
    return 'medicion' if ($c->{lente} // '') eq 'MEDICION';
    return 'cookies y consentimiento' if ($c->{titulo} // '') =~ /cookie|consent/i;
    my $p = prohibido($c);
    return 'no se acepta nunca' if $p;
    return '';
}
#  Y lo que sale del DOM (EST-05/06/07, REN-11): la puerta vuelve a medir
#  produccion sin --dom (el del candidato es del candidato), asi que alli sale sin
#  medir o no sale. Lo marca cada bloque al acabar —todo lo que ha anadido a @R
#  desde su principio—, sin lista de ids que copiar: un check nuevo del DOM queda
#  marcado por estar dentro. gates/d057.pl le pide a esos el DOM de produccion.
sub d057_del_dom { my ($desde) = @_; $_->{del_dom} = 1 for @R[$desde .. $#R]; return }

# ── Lo que NO se puede aceptar nunca ────────────────────────────────────────
#  Criterio, y es uno solo para que se pueda discutir: el daño cae sobre el
#  VISITANTE, y es INVISIBLE para nosotros. Un favicon de 320 KB nos lo cuenta
#  la siguiente medicion; que un formulario de fisioterapia mande datos de salud
#  a un sitio donde no dice cuanto se guardan no lo cuenta nadie hasta que hay
#  una reclamacion. Lo que se queda FUERA de la lista tambien esta razonado:
#    · MED-10 (el receptor del formulario da 404) duele mucho —los leads se
#      pierden en silencio— y es candidato natural. NO se mete todavia porque
#      contra el CANDIDATO ya no es un FALLO: sale NO VERIFICADO-por-candidato
#      (el servidor de pruebas es estatico y no ejecuta PHP), asi que aqui no
#      protegeria de nada y en produccion prohibiria un id cuyo comportamiento
#      acaba de cambiar. Se mira cuando haya corridas de produccion con el nuevo
#      reparto; prohibir a ciegas es como se fabrica la puerta que nunca se
#      puede abrir que este encargo viene a quitar.
#      ⚠️ Lo mismo vale para MED-12, que SI esta en la lista: contra el
#      candidato tampoco es medible, asi que la prohibicion solo muerde en
#      produccion. Es donde tiene que morder.
#    · A11Y-* no esta: la accesibilidad es un continuo y el gate ya distingue
#      AA de AAA. Prohibir aceptar un nivel de titular seria ruido con galones.
#  Se casa contra el TITULO porque un mismo id cubre gravedades distintas:
#  MED-07 es «la politica no nombra a Google Analytics» (discutible, aceptable)
#  y tambien «hay contenedor y NO hay pagina de cookies» (no hay donde leer que
#  se hace con tus datos). Prohibir por id entero seria o dejar pasar lo grave o
#  bloquear para siempre lo leve.
my @NO_ACEPTABLE = (
    { id=>'MED-02', re=>undef,
      por=>'se ponen cookies de terceros ANTES de que el visitante acepte: no es forma, es fuga' },
    { id=>'MED-06', re=>undef,
      por=>'casilla de analitica/publicidad PREMARCADA: se otorga un consentimiento que nadie eligio' },
    { id=>'MED-07', re=>qr/no hay pagina de cookies/i,
      por=>'se recogen datos y no existe pagina donde leer que se hace con ellos' },
    { id=>'MED-08', re=>undef,
      por=>'una politica legal marcada como borrador EN VIVO: el sitio confiesa que no responde de su propio texto' },
    { id=>'MED-12', re=>undef,
      por=>'ruta interna servida por web (_leads, _secrets): ahi dentro hay nombres, telefonos e IPs' },
);
sub prohibido {
    my ($c) = @_;
    for my $p (@NO_ACEPTABLE) {
        next unless $c->{id} eq $p->{id};
        next if $p->{re} && ($c->{titulo} // '') !~ $p->{re};
        return $p->{por};
    }
    return undef;
}

# ── Fechas: ISO a epoch, en UTC y a mediodia ────────────────────────────────
#  A mediodia para que ningun cambio de hora convierta un «hoy» en un «ayer».
sub _iso_a_epoch {
    my ($s) = @_;
    return undef unless defined $s && $s =~ /^(\d{4})-(\d{2})-(\d{2})$/;
    my ($y,$m,$d) = ($1,$2,$3);
    return undef if $m < 1 || $m > 12 || $d < 1 || $d > 31;
    require Time::Local;
    my $t = eval { Time::Local::timegm(0,0,12,$d,$m-1,$y) };
    return $t;
}
sub _epoch_a_iso { my $t = shift; my @g = gmtime($t); return sprintf('%04d-%02d-%02d', $g[5]+1900, $g[4]+1, $g[3]) }

use constant DIA          => 86400;
use constant ACEPT_DIAS   => 90;    # por defecto
use constant ACEPT_TOPE   => 180;   # tope duro: mas alla, la entrada no vale
use constant ACEPT_AVISO  => 14;    # a partir de aqui el recibo avisa

# ── El lector del fichero ───────────────────────────────────────────────────
#  Formato de bloques. Se eligio en vez de una linea por entrada porque el
#  MOTIVO es prosa y una linea con cinco campos separados por `|` se vuelve
#  ilegible justo en el campo que hay que leer.
#      [ACEPTADO]
#      CHECK:    MED-09
#      HALLAZGO: TODO-EL-CHECK
#      MOTIVO:   ...
#      ACEPTA:   Nombre Apellido
#      FECHA:    2026-08-11
#      HASTA:    2026-11-09        (opcional; por defecto FECHA + 90 dias)
# 🔴 28-oct-2026 · LOS CAMPOS EN INGLES. config/accepted.conf.example (publico)
#    escribe [ACCEPTED], FINDING, REASON, ACCEPTS, DATE y UNTIL, y aqui solo se
#    leian los nombres en castellano: quien seguia el ejemplo firmaba una entrada
#    que salia rechazada por «faltan campos», y el FALLO seguia contando. Es la
#    misma enfermedad que el nombre del fichero (26-sep), un nivel mas abajo.
#    Vale tambien para measured.conf (10-ter).
# En BEGIN (19-nov-2026): `--aceptados` llama a lee_aceptados nada mas leer las opciones, mucho antes de esta
# linea, y con una asignacion normal el mapa estaria vacio a esa hora (los campos en ingles saldrian «faltan campos»).
my %CAMPO_EN;
BEGIN { %CAMPO_EN = (FINDING => 'HALLAZGO', REASON => 'MOTIVO', ACCEPTS => 'ACEPTA', DATE => 'FECHA',
                     UNTIL => 'HASTA', RESULT => 'RESULTADO', HOW => 'COMO', 'MEASURED-BY' => 'MIDE',
                     DATA => 'DATO') }
sub lee_aceptados {
    my ($repo) = @_;
    my $f = "$repo/_deploy/aceptado.conf";
    # 26-sep-2026 · La documentacion publica (en ingles) manda escribir
    # `_deploy/accepted.conf`, y hasta hoy solo se leia el nombre en castellano:
    # la aceptacion firmada no surtia efecto y el FALLO seguia contando.
    $f = "$repo/_deploy/accepted.conf" if !-f $f && -f "$repo/_deploy/accepted.conf";
    return ([], [], $f, 0) unless -f $f;
    open my $fh, '<:encoding(UTF-8)', $f or return ([], [], $f, 0);
    my (@buenas, @malas, %cur);
    my $linea_ini = 0;
    my $n = 0;
    my $cierra = sub {
        return unless %cur;
        my %e = %cur; %cur = ();
        $e{_linea} = $linea_ini;
        # ── los CINCO campos. Sin uno, la entrada NO VALE ────────────────────
        my @faltan = grep { !defined $e{$_} || $e{$_} =~ /^\s*$/ }
                     qw(CHECK HALLAZGO MOTIVO ACEPTA FECHA);
        if (@faltan) {
            $e{_mal} = 'faltan campos obligatorios: ' . join(', ', @faltan);
            push @malas, \%e; return;
        }
        my $ini = _iso_a_epoch($e{FECHA});
        unless (defined $ini) { $e{_mal} = "FECHA no es una fecha ISO (AAAA-MM-DD): $e{FECHA}"; push @malas, \%e; return }
        my $fin;
        if (defined $e{HASTA} && $e{HASTA} !~ /^\s*$/) {
            $fin = _iso_a_epoch($e{HASTA});
            unless (defined $fin) { $e{_mal} = "HASTA no es una fecha ISO (AAAA-MM-DD): $e{HASTA}"; push @malas, \%e; return }
            if ($fin < $ini) { $e{_mal} = "HASTA ($e{HASTA}) es anterior a FECHA ($e{FECHA})"; push @malas, \%e; return }
            # 🔴 El tope se RECHAZA, no se recorta. Recortar en silencio deja al
            #    que lo escribio creyendo que tiene dos años cuando tiene medio.
            if ($fin - $ini > ACEPT_TOPE * DIA) {
                $e{_mal} = sprintf('HASTA esta a %d dias de FECHA y el tope duro son %d. Una aceptacion mas larga que eso es un defecto enterrado: partela o arreglalo',
                                   int(($fin-$ini)/DIA), ACEPT_TOPE);
                push @malas, \%e; return;
            }
        } else {
            $fin = $ini + ACEPT_DIAS * DIA;
        }
        $e{_ini} = $ini; $e{_fin} = $fin;
        $e{_hasta_iso} = _epoch_a_iso($fin);
        $e{_dias} = int(($fin - time) / DIA);
        push @buenas, \%e;
    };
    while (my $l = <$fh>) {
        $n++;
        $l =~ s/^\x{FEFF}//;                 # BOM si lo puso un editor
        $l =~ s/\r?\n$//;
        next if $l =~ /^\s*#/;               # comentario
        if ($l =~ /^\s*\[(ACEPTADO|ACCEPTED)\]\s*$/i) { $cierra->(); $linea_ini = $n; %cur = (_abierto=>1); next }
        next if $l =~ /^\s*$/;
        if ($l =~ /^\s*([A-Za-z-]+)\s*:\s*(.*)$/) {
            my ($k, $v) = (uc $1, $2);
            $k = $CAMPO_EN{$k} if exists $CAMPO_EN{$k};
            $v =~ s/\s+$//;
            if (!$cur{_abierto}) { %cur = (_abierto=>1); $linea_ini = $n }
            $cur{$k} = $v;
        }
    }
    close $fh;
    $cierra->();
    return (\@buenas, \@malas, $f, 1);
}

# =============================================================================
#  10-ter · MEDIDO A MANO  ·  lo que ningun script puede medir, firmado y con fecha
# =============================================================================
#  POR QUE EXISTE (28-oct-2026, ticket de la mesa t-20261028-nv7q3k)
#  -----------------------------------------------------------------
#  Siete comprobaciones salian NO VERIFICADO SIEMPRE, con o sin la web medida:
#  SEO-17, A11Y-13, A11Y-14, MED-13, MED-14, EST-08 y EST-12f (esta, si hay
#  ancla de autoria). Medido en los recibos de 9 webs del 20 al 28-oct: las 6
#  primeras en SIN-MIRAR en las 9, EST-12f en 6. Y `deploy.sh` para ante
#  cualquier NO VERIFICADO real sin `--aun-asi`, asi que TODA subida de TODA web
#  llevaba `--aun-asi`. Es el fallo que el comentario de `nv_cand` ya describia:
#  un `--aun-asi` que hace falta en cada despliegue deja de significar nada en
#  una semana, y entonces tampoco protege a los huecos de verdad.
#  Ninguna de las siete la puede contestar este programa: teclado y lector de
#  pantalla, texto sobre foto, que una conversion LLEGUE a Ads, la rama de
#  Rechazar, el grafo (lo mide otro gate, con su propia corrida), la decision de
#  idiomas y el ancla comparada con las OTRAS webs. Las mide una persona o un
#  agente, una vez, y hasta hoy esa medida no tenia donde quedarse.
#
#  QUE ES
#  ------
#  <repo>/_deploy/measured.conf (o medido.conf). Cada bloque declara que UNA de
#  esas siete se midio, con que resultado, como, quien y cuando:
#      [MEDIDO]
#      CHECK:      A11Y-14
#      RESULTADO:  PASA            (PASA | AVISO | FALLO)
#      COMO:       _seo/NO-VERIF-2026-10-28.md · measure-contrast-on-photo.py
#      MIDE:       Nombre o agente
#      FECHA:      2026-10-28
#      DATO:       ...             (SOLO si el check trae dato: el que imprime hoy)
#  El hallazgo pasa a la casilla declarada y sale en el informe y en el recibo
#  con su firma. Un FALLO declarado es un FALLO: bloquea igual, y si es una
#  decision del cliente va despues a accepted.conf como cualquier otro.
#
#  LAS CERRADURAS, mismas ideas que ACEPTADO y por los mismos motivos
#  ------------------------------------------------------------------
#   1 · SOLO ESTAS NUEVE (siete hasta el 5-nov, mas A11Y-03b; EST-04 desde el 14-nov). La lista vive AQUI, no en el fichero: un check que el
#       gate SI mide no se puede «declarar medido» para callarlo.
#   2 · CINCO CAMPOS (seis con DATO). Si falta uno, la entrada no vale, se dice,
#       y el check sigue NO VERIFICADO.
#   3 · CADUCA A LOS 90 DIAS, sin HASTA que lo estire: una web cambia, y una
#       medida de teclado de hace medio año habla de otra web. Caducada =
#       NO VERIFICADO otra vez, que es lo que es.
#   4 · ATADA AL DATO cuando el check lo trae (SEO-17: si hay hreflang; EST-12f:
#       el ancla). Si lo medido hoy no es lo que se firmo, la firma no vale: la
#       decision de idiomas se tomo sobre otra web, el ancla comparada era otra.
#   5 · Una FECHA futura no vale: se mide antes de firmar, no despues.
#  NO es `--aun-asi` (eso sigue siendo para lo que nadie ha mirado) y NO es
#  ACEPTADO (eso es para un FALLO medido que es decision de otro).
# =============================================================================
#  🔴 5-nov-2026 · Y LA OCTAVA, A11Y-03b: el contraste en hover, en focus y
#     sobre un degradado. Este programa lee la hoja, no la pinta, y el snippet no
#     pasa el raton por encima: salia NO VERIFICADO en cada recibo (una web nuestra)
#     sin forma de cerrarlo. Va atada a su DATO («N reglas»): si cambian las
#     reglas, la firma ya no vale.
#  🔴 14-nov-2026 · Y LA NOVENA, EST-04, SOLO SIN URL DE GRACIAS: una confirmacion en la misma pantalla (una tienda WooCommerce) o la
#     gracias del checkout de la plataforma (Shopify) no tienen ruta que pasar a --gracias, y EST-04 salia NO
#     VERIFICADO en cada recibo sin forma de cerrarlo. Va atada a su DATO («sin URL de gracias»), que el check solo trae
#     cuando no se le pasa --gracias: con una ruta lo mide el gate, y una firma no lo puede callar (cerradura 1).
my %MEDIBLE_A_MANO = map { $_ => 1 } qw(SEO-17 A11Y-13 A11Y-14 MED-13 MED-14 EST-08 EST-12f A11Y-03b EST-04);
use constant MEDIDO_DIAS => 90;

sub lee_medidos {
    my ($repo) = @_;
    my $f = "$repo/_deploy/measured.conf";
    $f = "$repo/_deploy/medido.conf" if !-f $f && -f "$repo/_deploy/medido.conf";
    return ([], [], $f, 0) unless -f $f;
    open my $fh, '<:encoding(UTF-8)', $f or return ([], [], $f, 0);
    my (@buenas, @malas, %cur);
    my ($n, $linea_ini) = (0, 0);
    my $cierra = sub {
        return unless %cur;
        my %e = %cur; %cur = ();
        $e{_linea} = $linea_ini;
        my @faltan = grep { !defined $e{$_} || $e{$_} =~ /^\s*$/ } qw(CHECK RESULTADO COMO MIDE FECHA);
        if (@faltan) { $e{_mal} = 'faltan campos obligatorios: ' . join(', ', @faltan); push @malas, \%e; return }
        unless ($MEDIBLE_A_MANO{$e{CHECK}}) {
            $e{_mal} = "$e{CHECK} no se puede declarar medido a mano: o lo mide el gate, o no es de los nueve ("
                     . join(' ', sort keys %MEDIBLE_A_MANO) . ')';
            push @malas, \%e; return;
        }
        $e{RESULTADO} = uc $e{RESULTADO};
        $e{RESULTADO} = { PASS => 'PASA', WARN => 'AVISO', FAIL => 'FALLO' }->{$e{RESULTADO}} // $e{RESULTADO};
        unless ($e{RESULTADO} =~ /^(PASA|AVISO|FALLO)$/) {
            $e{_mal} = "RESULTADO tiene que ser PASA, AVISO o FALLO, no «$e{RESULTADO}»"; push @malas, \%e; return;
        }
        my $ini = _iso_a_epoch($e{FECHA});
        unless (defined $ini) { $e{_mal} = "FECHA no es una fecha ISO (AAAA-MM-DD): $e{FECHA}"; push @malas, \%e; return }
        if ($ini > time + DIA) { $e{_mal} = "FECHA $e{FECHA} es futura: se mide antes de firmar"; push @malas, \%e; return }
        if (defined $e{HASTA}) { $e{_mal} = 'HASTA no vale aqui: una medida caduca sola a los ' . MEDIDO_DIAS . ' dias'; push @malas, \%e; return }
        $e{_fin} = $ini + MEDIDO_DIAS * DIA;
        $e{_hasta_iso} = _epoch_a_iso($e{_fin});
        $e{_dias} = int(($e{_fin} - time) / DIA);
        push @buenas, \%e;
    };
    while (my $l = <$fh>) {
        $n++;
        $l =~ s/^\x{FEFF}//;
        $l =~ s/\r?\n$//;
        next if $l =~ /^\s*#/;
        if ($l =~ /^\s*\[(MEDIDO|MEASURED)\]\s*$/i) { $cierra->(); $linea_ini = $n; %cur = (_abierto=>1); next }
        next if $l =~ /^\s*$/;
        if ($l =~ /^\s*([A-Za-z-]+)\s*:\s*(.*)$/) {
            my ($k, $v) = (uc $1, $2);
            $k = $CAMPO_EN{$k} if exists $CAMPO_EN{$k};
            $v =~ s/\s+$//;
            if (!$cur{_abierto}) { %cur = (_abierto=>1); $linea_ini = $n }
            $cur{$k} = $v;
        }
    }
    close $fh;
    $cierra->();
    return (\@buenas, \@malas, $f, 1);
}

# Se aplica ANTES que ACEPTADO: un FALLO declarado a mano tiene que poder ir a
# accepted.conf si es decision del cliente, igual que uno medido por el gate.
my @MEDIDOS;            # los NV que han pasado a la casilla declarada
my @MED_RECHAZADAS;     # entradas que no valen, y por que
my @MED_SOBRAN;         # validas que no casan con ningun NV de hoy
my $MED_FICHERO = '';
my $MED_CONF_MD5 = '';
if ($opt{repo} ne '' && -d $opt{repo}) {
    my ($buenas, $malas, $ruta, $hay) = lee_medidos($opt{repo});
    $MED_FICHERO = $ruta;
    if ($hay && open(my $cf, '<:raw', $ruta)) { local $/; $MED_CONF_MD5 = md5_hex(<$cf> // ''); close $cf }
    push @MED_RECHAZADAS, { %$_, _por => $_->{_mal} } for @$malas;
    my %usada;
    for my $c (@R) {
        next unless $c->{estado} eq 'NV' && $MEDIBLE_A_MANO{$c->{id}};
        # La mas reciente gana: si hay dos para el mismo check, vale la ultima medida.
        my @mias = sort { $b->{_fin} <=> $a->{_fin} } grep { $_->{CHECK} eq $c->{id} } @$buenas;
        next unless @mias;
        my $e = $mias[0];
        $usada{"$_"} = 1 for @mias;
        my $dato_hoy = _norm_ev($c->{dato});
        my $dato_fir = _norm_ev($e->{DATO} // '');
        if ($dato_hoy ne '' && $dato_fir ne $dato_hoy) {
            push @MED_RECHAZADAS, { %$e, _por => "DATO distinto: hoy se mide «$dato_hoy» y se firmo sobre «"
                                    . ($e->{DATO} // '(sin DATO)') . '». Hay que volver a medir' };
            next;
        }
        # 6-nov-2026 · D-063 · Y AL REVES: una firma hecha SOBRE un DATO no vale para un check que hoy no
        #    trae ninguno. Lo firmado era otra situacion: MED-13 medido en GA4 con SIN_ADS no vale el dia
        #    que se quita SIN_ADS y vuelve a pedirse la conversion en Ads. Medido en todos los
        #    measured.conf de las webs ese dia: solo SEO-17, EST-12f y A11Y-03b llevan DATO, y los tres lo
        #    traen siempre, asi que no cae ninguna firma de hoy.
        if ($dato_hoy eq '' && $dato_fir ne '') {
            push @MED_RECHAZADAS, { %$e, _por => "DATO de otra situacion: se firmo sobre «$e->{DATO}» y hoy $c->{id} no trae DATO. Hay que volver a medir" };
            next;
        }
        if (time > $e->{_fin}) {
            push @MED_RECHAZADAS, { %$e, _por => sprintf('CADUCADA el %s (medida del %s): vuelve a NO VERIFICADO',
                                                         $e->{_hasta_iso}, $e->{FECHA}) };
            next;
        }
        $c->{estado} = $e->{RESULTADO} eq 'PASA' ? 'PASA' : $e->{RESULTADO} eq 'AVISO' ? 'AVISO' : 'FALLO';
        $c->{_medido} = $e;
        $c->{dato} = ($c->{dato} // '') ne '' ? "$c->{dato} · medido a mano: $e->{COMO}" : "medido a mano: $e->{COMO}";
        push @MEDIDOS, $c;
    }
    push @MED_SOBRAN, $_ for grep { !$usada{"$_"} } @$buenas;
}

# ── Aplicarlo ───────────────────────────────────────────────────────────────
#  Se hace DESPUES de correr las cinco lentes y ANTES de contar: el hallazgo se
#  mide igual que siempre —esto no apaga ninguna comprobacion—, solo cambia de
#  casilla al contarlo. Si alguien quita el fichero, el rojo vuelve solo.
my @ACEPTADOS;          # los que han casado
my @ACEPT_RECHAZADAS;   # entradas del fichero que NO valen, y por que
my @ACEPT_SOBRAN;       # entradas validas que no casan con ningun FALLO de hoy
my $ACEPT_FICHERO = '';
my $ACEPT_HAY     = 0;
my $ACEPT_CONF_MD5 = '';
if ($opt{repo} ne '' && -d $opt{repo}) {
    my ($buenas, $malas, $ruta, $hay) = lee_aceptados($opt{repo});
    $ACEPT_FICHERO = $ruta; $ACEPT_HAY = $hay;
    if ($hay && open(my $cf, '<:raw', $ruta)) { local $/; $ACEPT_CONF_MD5 = md5_hex(<$cf> // ''); close $cf }
    push @ACEPT_RECHAZADAS, { %$_, _por => $_->{_mal} } for @$malas;
    my %usada;
    for my $c (@R) {
        next unless $c->{estado} eq 'FALLO';
        my $h = huella_hallazgo($c);
        # Una aceptacion firmada antes de que el check declarara su `clave` lleva la huella
        # vieja (DATO y DONDE): sigue casando con ella, exacta como siempre. Al renovarla se
        # copia la de hoy, que es la que se imprime.
        my $hv = (defined $c->{clave} && $c->{clave} ne '') ? huella_vieja($c) : $h;
        for my $e (@$buenas) {
            next unless ($e->{CHECK} // '') eq $c->{id};
            my $he = _norm_ev($e->{HALLAZGO});
            next unless $he eq $h || $he eq $hv;
            # 1 · lo que no se puede aceptar nunca
            if (my $por = prohibido($c)) {
                push @ACEPT_RECHAZADAS, { %$e, _por => "NO ES ACEPTABLE: $por" };
                $usada{"$e"} = 1;
                last;
            }
            # 2 · caducidad
            if (time > $e->{_fin}) {
                push @ACEPT_RECHAZADAS, { %$e,
                    _por => sprintf('CADUCADA el %s (hace %d dias). Una aceptacion caducada vuelve a ser FALLO',
                                    $e->{_hasta_iso}, int((time - $e->{_fin})/DIA)) };
                $usada{"$e"} = 1;
                last;
            }
            # 3 · casa: cambia de casilla, no desaparece
            $c->{estado}   = 'ACEPTADO';
            $c->{_acept}   = $e;
            $c->{_huella}  = $h;
            push @ACEPTADOS, $c;
            $usada{"$e"} = 1;
            last;
        }
    }
    # Una entrada valida que no casa con nada es informacion, no un error: o el
    # hallazgo ya se arreglo (y sobra), o cambio (y el fallo ha vuelto a contar,
    # que es justo lo que se queria). Se dice, para que no se quede ahi de
    # adorno tapando algo que nadie vuelve a mirar.
    # Las PT-* no son de este programa: las juzga page-type-gate.pl en la puerta (2-septies, 19-nov-2026).
    push @ACEPT_SOBRAN, $_ for grep { !$usada{"$_"} && ($_->{CHECK} // '') !~ /^PT-\d/ } @$buenas;
}

my %ICONO = ('FALLO'=>'FALLO', 'AVISO'=>'AVISO', 'NV'=>'NO VERIF', 'PASA'=>'PASA', 'ACEPTADO'=>'ACEPTADO');
my %N = (FALLO=>0, AVISO=>0, NV=>0, PASA=>0, ACEPTADO=>0);
$N{$_->{estado}}++ for @R;

my $fecha = strftime('%Y-%m-%d %H:%M', localtime);
print "\n";
print "=" x 78, "\n";
print "  QA MAESTRO  ·  $ROOT  ·  $fecha\n";
print "=" x 78, "\n";
print "  INSTRUMENTO  perl $] · curl · SIN navegador"
    . (%DOM ? " · DOM de $opt{dom} (innerWidth=".($DOM{innerWidth}//'?').", innerHeight=".($DOM{innerHeight}//'?').")" : " · sin DOM")
    . "\n";
# 🔴 LA LINEA QUE FALTABA. Un informe que no dice contra QUE se midio se lee
#    como si hablara de la web viva; el recibo que sale de el sella el arbol del
#    repo. Eran dos artefactos distintos con una sola cara.
if ($CAND_ON) {
    print "  MEDIDO       🔴 CANDIDATO · el arbol de $opt{repo}\n";
    print "               servido en http://127.0.0.1:$CAND_PORT · NO es produccion\n";
    print "               Esto responde «¿lo que voy a subir esta bien?».\n";
    print "               Lo que ve el visitante se comprueba DESPUES: deploy.sh REPO --servido (G11)\n";
    printf "               PETICIONES   %d al arbol · %d a fuera (terceros: GTM, gtag, fuentes...)\n",
           $CAND_DENTRO, $CAND_FUERA;
    print  "               ⚠ una URL del sitio en otro host (una variante www., otro subdominio)\n"
         . "                 cae en «a fuera» y se mide contra PRODUCCION sin decirlo. Si ese\n"
         . "                 numero no cuadra con los terceros que declara la web, mirarlo.\n"
        if $CAND_FUERA > 0;
    print "               $CACHE_NOTA\n" if $CACHE_NOTA ne '';
} else {
    # 7-oct-2026: «hoy» solo si no se ha reutilizado nada de otra corrida.
    print "  MEDIDO       PRODUCCION · $ROOT "
        . ($CACHE_USO{reutilizadas} ? "(con descargas de una corrida ANTERIOR: ver CACHE)\n" : "(lo que ve el visitante hoy)\n");
    print "               ⚠ NO dice nada de los cambios sin subir del repo. Para eso: --candidato\n"
        if $opt{repo} ne '';
    # 🔴 7-oct-2026 · DE DONDE SALEN LOS BYTES. Sin esta linea, una medida sobre
    #    una cache vieja se lee exactamente igual que una medida de hoy.
    if ($opt{cache} ne '') {
        printf "  CACHE        %s · %s\n", $opt{cache},
            ($CACHE_MAX_SEG > 0 ? "vale lo bajado hace menos de $cache_horas_num h (--cache-horas)"
                                : 'solo vale lo bajado en esta corrida (--cache-horas 0, el defecto)');
        printf "               pedidas ahora %d · reutilizadas %d%s · viejas %d · sin fecha %d\n",
            $CACHE_USO{pedidas}, $CACHE_USO{reutilizadas},
            ($CACHE_USO{reutilizadas} ? ' (la mas vieja de hace ' . _edad_legible($CACHE_USO{mas_vieja}) . ')' : ''),
            $CACHE_USO{viejas}, $CACHE_USO{sin_fecha};
        print "               ⚠ LO REUTILIZADO NO ES DE HOY: es la pagina de cuando se bajo. Si el sitio\n"
            . "                 ha cambiado desde entonces, esta medida habla del de antes.\n"
            if $CACHE_USO{reutilizadas};
        print "               (las viejas y las sin fecha se han vuelto a bajar: una descarga sin fecha\n"
            . "                es la forma de una cache commiteada, y no se usa como medida)\n"
            if $CACHE_USO{viejas} || $CACHE_USO{sin_fecha};
    }
}
print "  PAGINAS      " . scalar(@PAGES) . " · tipo: " . ($opt{tipo} ne '' ? (@PAGES > 1 ? "$opt{tipo} en las URLs pedidas; el resto, el suyo" : $opt{tipo}) : 'inferido por ruta (uno por pagina)')
    . ($EXPANDIDO ne '' ? "\n               $EXPANDIDO" : '')
    . ($DOCS_NOTA ne '' ? "\n               $DOCS_NOTA" : '') . "\n";
print "  LENTES       " . join(' ', grep { $LENTE_ON{$_} } qw(seo rendimiento a11y medicion estructura)) . "\n";
print "  REPO         " . ($opt{repo} ne '' ? $opt{repo} : 'no dado (MED-05 y EST-09 quedan sin verificar)') . "\n";

# ── ALCANCE · lo que mira cada lente, dicho ─────────────────────────────────
#  🔴 «[PASA] A11Y-08» sacado de 1 de 25 paginas se lee igual que sacado de las
#     25. Esta tabla es la mitad del arreglo 0.3: la otra mitad es que ya no
#     dependa del orden.
#
#  🔴 ARREGLO P5 (10-ago-2026) · EL DENOMINADOR ERA LA LISTA, NO EL SITIO.
#     Decia «SEO 25 de 25 · todas» debajo de una cabecera que en la linea de
#     arriba confesaba «25 del sitemap (40 disponibles, tope --max-urls 25)».
#     Las dos lineas no podian ser verdad a la vez: «todas» era todas LAS DE LA
#     LISTA AUDITADA, y quien lo lea entiende «todas las del sitio». Un informe
#     que se contradice consigo mismo se cree por la linea mas comoda. Ahora el
#     denominador es el SITIO cuando se sabe cuantas paginas tiene, y cuando no
#     se sabe se dice que no se sabe.
my $SITIO_DE = $SITIO_URLS;                 # URLs que tiene el sitio, si consta
if (%ALCANCE) {
    print "  ALCANCE      cuantas paginas ha mirado cada lente\n";
    printf "               denominador: %s\n",
           (defined $SITIO_DE
              ? "el SITIO ($SITIO_DE URLs en el sitemap), no la lista auditada"
              : 'la LISTA auditada · ⚠ no se cuantas paginas tiene el sitio, asi que NO se que porcion es');
    # El recorte, dicho UNA vez y entero, antes de la tabla. La tabla dice
    # cuanto mira cada lente; esta linea dice por que ninguna llega al final.
    printf "               ⚠ %s\n", $LISTA_PARCIAL if $LISTA_PARCIAL ne '';
    for my $l (qw(SEO RENDIMIENTO ACCESIBILIDAD MEDICION ESTRUCTURA)) {
        next unless $ALCANCE{$l};
        my $a  = $ALCANCE{$l};
        my $de = defined $a->{de} ? $a->{de} : (defined $SITIO_DE ? $SITIO_DE : scalar(@PAGES));
        #  🔴 «25 de 40» sin adjetivo se lee de pasada como «25 de 25»: el ojo
        #     coge el primer numero y sigue. PARCIAL es una palabra, no un
        #     cociente, y ademas se puede buscar con grep desde otro script.
        my $todo = ($a->{miradas} >= $de) ? ' · TODAS' : ' · PARCIAL';
        printf "               %-14s %2d de %2d%s%s\n", $l, $a->{miradas}, $de,
               (defined $SITIO_DE ? ' del sitio' : ' de la lista'), $todo;
        printf "               %-14s   (%d de %d de la lista auditada)\n", '', $a->{miradas}, scalar(@PAGES)
            if defined $SITIO_DE && $SITIO_DE != scalar(@PAGES);
        printf "               %-14s   %s\n", '', $a->{nota} if $a->{nota} ne '';
    }
    for my $l (qw(SEO RENDIMIENTO ACCESIBILIDAD MEDICION ESTRUCTURA)) {
        next unless $LENTE_ON{lc $l eq 'accesibilidad' ? 'a11y' : lc $l};
        next if $ALCANCE{$l};
        printf "               %-14s NO HA DECLARADO SU ALCANCE (tratalo como 1 de %d)\n", $l, scalar(@PAGES);
    }
}

my %TITULO = (
    'SEO'           => 'LENTE 1 · SEO / GEO / AEO',
    'RENDIMIENTO'   => 'LENTE 2 · RENDIMIENTO',
    'ACCESIBILIDAD' => 'LENTE 3 · ACCESIBILIDAD',
    'MEDICION'      => 'LENTE 4 · MEDICION Y LEGAL',
    'ESTRUCTURA'    => 'LENTE 5 · ESTRUCTURA Y MAQUETA',
);
for my $l (qw(SEO RENDIMIENTO ACCESIBILIDAD MEDICION ESTRUCTURA)) {
    my @x = grep { $_->{lente} eq $l } @R;
    next unless @x;
    print "\n", "-" x 78, "\n", "  $TITULO{$l}\n", "-" x 78, "\n";
    for my $c (sort { my %o=(FALLO=>0,AVISO=>1,ACEPTADO=>2,NV=>3,PASA=>4); $o{$a->{estado}} <=> $o{$b->{estado}} or $a->{id} cmp $b->{id} } @x) {
        next if $opt{q} && $c->{estado} eq 'PASA';
        printf "  [%-8s] %-9s %s\n", $ICONO{$c->{estado}}, $c->{id}, $c->{titulo};
        next if $c->{estado} eq 'PASA' && !$c->{dato};
        printf "               DATO   %s\n", $c->{dato}   if $c->{dato};
        next if $c->{estado} eq 'PASA';
        printf "               DONDE  %s\n", $c->{donde}  if $c->{donde};
        # 🔴 La huella, impresa en cada FALLO, es lo que hace usable el estado
        #    ACEPTADO sin volverlo un comodin: escribirla es COPIAR, no
        #    adivinar, y si el hallazgo cambia el que la copio ve al instante
        #    que la suya ya no es esta.
        printf "               HUELLA %s\n", huella_hallazgo($c) if $c->{estado} eq 'FALLO';
        # 🔴 QUE CUBRE LA HUELLA. Sin esta linea, alguien lee «DONDE: 4 rutas» y
        #    cree que acepta 4 cosas cuando esta aceptando 25. El numero que
        #    importa es el de la huella, no el de lo que cabe en pantalla.
        if ($c->{estado} eq 'FALLO' || $c->{estado} eq 'ACEPTADO') {
            my $l = _ev_lista($c->{ev});
            # 🔴 EL AVISO DE PARCIAL, FUERA DEL `if (@$l)` (11-ago-2026). Estaba
            #    dentro, asi que un check sin evidencia enumerable —A11Y-03, la
            #    PALETA— se imprimia sin una palabra sobre su alcance aunque lo
            #    tuviera recortado. El que firma una aceptacion lee ESTA pantalla.
            if ($c->{ev_parcial} ne '') {
                printf "               ⚠ PARCIAL %s\n", $c->{ev_parcial};
                printf "               ⚠ La huella lleva %s: esta aceptacion NO puede\n",
                       (@$l ? 'EVP (no EV)' : 'la marca PARCIAL');
                print  "                 garantizar todo el sitio, solo lo que se ha mirado.\n";
            }
            if (@$l) {
                printf "               ALCANCE la huella cubre %d · en pantalla caben menos%s\n",
                       scalar(@$l), ($opt{evidencia} ? '' : ' · --evidencia para verlas todas');
                if ($opt{evidencia}) {
                    print "               EVIDENCIA COMPLETA (la que entra en la huella):\n";
                    printf("                 %s\n", $_) for @$l;
                }
            }
        }
        if ($c->{estado} eq 'ACEPTADO') {
            my $e = $c->{_acept};
            printf "               HUELLA %s\n", $c->{_huella};
            printf "               MOTIVO %s\n", $e->{MOTIVO};
            printf "               FIRMA  %s · aceptado %s · caduca %s (quedan %d dias)\n",
                   $e->{ACEPTA}, $e->{FECHA}, $e->{_hasta_iso}, $e->{_dias};
            print  "               ⚠ NO cuenta para el veredicto, pero SIGUE MEDIDO y sale en el recibo.\n";
            printf "               ⚠ CADUCA EN %d DIAS y volvera a ser FALLO. Decidirlo antes.\n", $e->{_dias}
                if $e->{_dias} <= ACEPT_AVISO;
            print  "\n";
            next;
        }
        printf "               UMBRAL %s\n", $c->{umbral} if $c->{umbral};
        printf "               ORIGEN %s\n", $c->{proc}   if $c->{proc};
        printf "               %s %s\n", ($c->{estado} eq 'NV' ? 'COMO  ' : 'HACER '), $c->{hacer} if $c->{hacer};
        print  "\n";
    }
}

# 🔴 «PASA» A SECAS, NUNCA, SI HAY ACEPTADOS. El veredicto lo lee alguien que
#    no ha visto el informe —un recibo, un historial, otro agente— y «PASA» y
#    «PASA con cinco defectos conocidos que alguien firmo» no son la misma
#    frase. La coletilla viaja pegada al veredicto por todas partes: informe,
#    JSON, recibo e historial.
# 🔴 13-ago-2026 · UNA LENTE QUE NO HA MEDIDO NADA TAMPOCO ES «PASA».
#    Trampa §18, abierta desde el 11-ago con la nota «NO he comprobado si
#    deploy.sh dejaria pasar un recibo asi». MEDIDO hoy, apuntando el gate a
#    un puerto muerto con `--solo seo`:
#        [NO VERIF] SEO-00 la lente entera
#        VEREDICTO: PASA
#        FALLO 0 · AVISO 0 · ACEPTADO 0 · NO VERIFICADO 1 · PASA 0
#        exit 0 — y el recibo escribia «LENTE-SEO: PASA»
#    CERO comprobaciones pasadas y las dos caras -veredicto y recibo- diciendo
#    que si. La coletilla se pega al veredicto por el mismo motivo que la de los
#    aceptados: quien lee «PASA» a secas no ha visto el informe.
my @LENTES_SIN_MEDIR;
{
    my %por_lente;
    push @{ $por_lente{ $_->{lente} } }, $_ for grep { defined $_->{lente} } @R;
    for my $l (sort keys %por_lente) {
        # SIN MEDIR = todas sus comprobaciones en NV. Una sola PASA o AVISO ya
        # dice que la lente miro algo, y entonces no se puede llamar sin medir.
        push @LENTES_SIN_MEDIR, $l unless grep { ($_->{estado} // '') ne 'NV' } @{ $por_lente{$l} };
    }
}
my $veredicto = $N{FALLO} ? 'FALLA' : 'PASA';
$veredicto .= sprintf(' (con %d aceptado%s)', $N{ACEPTADO}, ($N{ACEPTADO}==1?'':'s')) if $N{ACEPTADO};
$veredicto .= sprintf(' · %d lente%s SIN MEDIR: %s',
                      scalar(@LENTES_SIN_MEDIR), (@LENTES_SIN_MEDIR == 1 ? '' : 's'),
                      join(' ', @LENTES_SIN_MEDIR)) if @LENTES_SIN_MEDIR;
print "\n", "=" x 78, "\n";
printf "  VEREDICTO: %s\n", $veredicto;
printf "    FALLO %d  ·  AVISO %d  ·  ACEPTADO %d  ·  NO VERIFICADO %d  ·  PASA %d\n",
       @N{qw(FALLO AVISO ACEPTADO NV PASA)};
print  "=" x 78, "\n";

# ── ACEPTADOS · id por id, con su nombre. Nadie puede decir que no lo sabia ──
if ($N{ACEPTADO}) {
    printf "  ACEPTADOS: %d · decisiones ya tomadas, NO defectos sin arreglar\n", $N{ACEPTADO};
    printf "    declarados en %s\n", $ACEPT_FICHERO;
    for my $c (sort { $a->{id} cmp $b->{id} } @ACEPTADOS) {
        my $e = $c->{_acept};
        printf "    %-9s %s\n", $c->{id}, $c->{titulo};
        printf "              %s\n", $e->{MOTIVO};
        printf "              firma %s · %s -> %s (%d dias)%s\n",
               $e->{ACEPTA}, $e->{FECHA}, $e->{_hasta_iso}, $e->{_dias},
               ($e->{_dias} <= ACEPT_AVISO ? '  🔴 CADUCA PRONTO' : '');
    }
    print  "    Siguen medidos y siguen en el recibo. Cuando caduquen vuelven a ser FALLO.\n";
}
# Entradas que NO valen. Se dicen SIEMPRE y en voz alta: una entrada rota que se
# ignora en silencio se lee como aplicada, y entonces alguien cree tener una
# decision firmada donde no hay nada.
if (@ACEPT_RECHAZADAS) {
    printf "\n  🔴 %d ENTRADA%s DE aceptado.conf NO VALE%s · el fallo SIGUE CONTANDO\n",
           scalar(@ACEPT_RECHAZADAS), (@ACEPT_RECHAZADAS==1?'':'S'), (@ACEPT_RECHAZADAS==1?'':'N');
    for my $e (@ACEPT_RECHAZADAS) {
        printf "    %-9s (linea %s)  %s\n", ($e->{CHECK} // '(sin CHECK)'), ($e->{_linea} // '?'), $e->{_por};
    }
}
# ── MEDIDO A MANO (10-ter) · lo que el gate no puede medir, con su firma ─────
if (@MEDIDOS) {
    printf "\n  MEDIDO A MANO: %d · el gate no los puede medir; los firmo alguien y caducan\n", scalar(@MEDIDOS);
    printf "    declarados en %s\n", $MED_FICHERO;
    for my $c (sort { $a->{id} cmp $b->{id} } @MEDIDOS) {
        my $e = $c->{_medido};
        printf "    %-9s %-5s %s\n", $c->{id}, $e->{RESULTADO}, $c->{titulo};
        printf "              %s · mide %s · %s -> %s (%d dias)\n", $e->{COMO}, $e->{MIDE}, $e->{FECHA},
               $e->{_hasta_iso}, $e->{_dias};
    }
}
if (@MED_RECHAZADAS) {
    printf "\n  🔴 %d ENTRADA%s DE %s NO VALE%s · el check SIGUE SIN VERIFICAR\n",
           scalar(@MED_RECHAZADAS), (@MED_RECHAZADAS==1?'':'S'), ($MED_FICHERO =~ m{([^/\\]+)$})[0],
           (@MED_RECHAZADAS==1?'':'N');
    printf "    %-9s (linea %s)  %s\n", ($_->{CHECK} // '(sin CHECK)'), ($_->{_linea} // '?'), $_->{_por} for @MED_RECHAZADAS;
}
if (@MED_SOBRAN) {
    printf "\n  ⚠ %d medida%s a mano sin ningun NO VERIFICADO de hoy al que aplicarse:\n",
           scalar(@MED_SOBRAN), (@MED_SOBRAN==1?'':'s');
    printf "    %-9s %s\n", $_->{CHECK}, $_->{FECHA} for @MED_SOBRAN;
}
{
    my @a_mano = grep { $_->{estado} eq 'NV' && $MEDIBLE_A_MANO{$_->{id}} } @R;
    if (@a_mano) {
        printf "\n  ESTOS %d NO LOS PUEDE MEDIR NINGUN SCRIPT: %s\n", scalar(@a_mano), join(' ', map { $_->{id} } @a_mano);
        print  "    Se miden a mano (el «hacer» de cada uno dice como) y se firman en\n";
        printf "    %s/_deploy/measured.conf: [MEDIDO] CHECK, RESULTADO, COMO, MIDE, FECHA%s.\n",
               ($opt{repo} ne '' ? $opt{repo} : '<repo>'),
               ((grep { ($_->{dato} // '') ne '' } @a_mano) ? ' (y DATO, copiado de aqui, en los que lo traen)' : '');
        printf "    %-9s DATO: %s\n", $_->{id}, _norm_ev($_->{dato}) for grep { ($_->{dato} // '') ne '' } @a_mano;
        print  "    Caduca a los " . MEDIDO_DIAS . " dias. Hasta entonces, la puerta pide --aun-asi por ellos.\n";
    }
}
if (@ACEPT_SOBRAN) {
    printf "\n  ⚠ %d entrada%s de aceptado.conf no casa%s con ningun FALLO de hoy:\n",
           scalar(@ACEPT_SOBRAN), (@ACEPT_SOBRAN==1?'':'s'), (@ACEPT_SOBRAN==1?'':'n');
    printf "    %-9s %s\n", ($_->{CHECK} // '?'), _norm_ev($_->{HALLAZGO}) for @ACEPT_SOBRAN;
    print  "    O el hallazgo se arreglo —y la entrada sobra, quitala— o CAMBIO, y entonces\n";
    print  "    el fallo ha vuelto a contar arriba, que es exactamente lo que tenia que pasar.\n";
}
if ($N{NV}) {
    print "  ⚠ NO VERIFICADO NO ES UN APROBADO. $N{NV} comprobaciones no las ha mirado\n";
    print "    nadie. Un informe que no dice lo que ha dejado fuera se lee como si lo\n";
    print "    cubriera todo, y eso es lo que hace que un fallo pase el gate.\n";
}
# 🔴 LOS QUE NO SE HAN MEDIDO *POR SER EL CANDIDATO*, UNO A UNO Y CON SU MOTIVO.
#    No van mezclados con los demas huecos a proposito: estos no se arreglan
#    mirando mas, se contestan SUBIENDO y midiendo produccion. Enumerarlos es la
#    unica forma de que quien lee el recibo sepa que le falta por saber.
if (@NV_CAND) {
    print "\n";
    printf "  LO QUE EL CANDIDATO NO PUEDE MEDIR (%d) · no son huecos: son la pregunta de DESPUES\n", scalar(@NV_CAND);
    printf "    %-9s %s\n", $_->{id}, $_->{motivo} for @NV_CAND;
    print  "    Ninguno sale PASA aqui: un PASA que no se ha medido es la enfermedad que\n";
    print  "    este gate existe para curar. Los contesta G11 despues de subir:\n";
    print  "        bash deploy.sh " . ($opt{repo} ne '' ? $opt{repo} : 'REPO') . " --servido\n";
}
if ($N{FALLO}) {
    print "  🔴 EN ROJO NO SE DESPLIEGA (SKILL.md · 06-publicar.md · G14).\n";
    print "     El gate de densidad existe desde el 7-ago y tres dias despues 12 de 15\n";
    print "     paginas seguian en rojo: sin esta regla, un gate es un informe.\n";
    print "     Si alguno de estos NO es un defecto nuestro sino una decision ya tomada\n";
    print "     —del cliente o de Manuel—, se declara con su HUELLA, su motivo, su firma\n";
    print "     y su fecha en " . ($opt{repo} ne '' ? "$opt{repo}/_deploy/aceptado.conf" : '<repo>/_deploy/aceptado.conf') . ".\n";
    print "     Deja de contar para el veredicto y SIGUE saliendo en el recibo, con nombre.\n";
    print "     Lo que NO es: una forma de tapar un defecto nuestro. Caduca, y hay cosas\n";
    print "     que no se pueden aceptar nunca (el gate las rechaza y dice cuales).\n";
}
print "  Faltan los BLOQUES B (mirar) y C (las preguntas) de 08-qa-final.md.\n";
print "  Ningun script encuentra lo que no se le ha escrito.\n";

# D-057 · cada FALLO y cada sin mirar lleva sus instancias y si la puerta puede
# dejarlo pasar por viejo. Al JSON (lo lee gates/d057.pl de la corrida de
# produccion) y al recibo (el candidato), con la misma funcion.
for my $c (grep { $_->{estado} eq 'FALLO' || $_->{estado} eq 'NV' } @R) {
    $c->{instancias} = [ instancias_hallazgo($c) ];
    $c->{d057_fuera} = d057_fuera($c);
}

if ($opt{json} ne '') {
    open my $jf, '>:raw', $opt{json} or die "no puedo escribir $opt{json}: $!\n";
    print $jf JSON::PP->new->utf8->canonical->pretty->encode({
        generado => $fecha, sitio => $ROOT, veredicto => $veredicto,
        # contra QUE se midio: sin esto, dos JSON identicos pueden hablar de dos
        # arboles distintos y no hay forma de saber cual es cual
        medido_contra => ($CAND_ON ? 'CANDIDATO' : 'PRODUCCION'),
        medido_en     => ($CAND_ON ? "http://127.0.0.1:$CAND_PORT" : $ROOT),
        nv_por_candidato => [ map { $_->{id} } @NV_CAND ],
        resumen => { fallo=>$N{FALLO}, aviso=>$N{AVISO}, no_verificado=>$N{NV},
                     pasa=>$N{PASA}, aceptado=>$N{ACEPTADO} },
        # Los aceptados, enteros: quien consuma el JSON tiene que poder ver que
        # se silencio y con que firma sin abrir el conf del repo.
        aceptados => [ map { { id => $_->{id}, titulo => $_->{titulo},
                               huella => $_->{_huella}, motivo => $_->{_acept}{MOTIVO},
                               acepta => $_->{_acept}{ACEPTA}, fecha => $_->{_acept}{FECHA},
                               hasta  => $_->{_acept}{_hasta_iso}, dias => $_->{_acept}{_dias},
                               # Alcance de la aceptacion: vacio = cubre todo lo
                               # que el check mide. Con texto = PARCIAL, y el
                               # recibo tiene que decirlo en su cara.
                               parcial => ($_->{ev_parcial} // ''),
                               cubre   => scalar(@{ _ev_lista($_->{ev}) }) } }
                       sort { $a->{id} cmp $b->{id} } @ACEPTADOS ],
        aceptados_rechazados => [ map { { check => ($_->{CHECK} // ''), linea => ($_->{_linea} // 0),
                                          por => $_->{_por} } } @ACEPT_RECHAZADAS ],
        medidos => [ map { { id => $_->{id}, resultado => $_->{_medido}{RESULTADO}, como => $_->{_medido}{COMO},
                             mide => $_->{_medido}{MIDE}, fecha => $_->{_medido}{FECHA},
                             hasta => $_->{_medido}{_hasta_iso}, dias => $_->{_medido}{_dias} } }
                     sort { $a->{id} cmp $b->{id} } @MEDIDOS ],
        medidos_rechazados => [ map { { check => ($_->{CHECK} // ''), linea => ($_->{_linea} // 0),
                                        por => $_->{_por} } } @MED_RECHAZADAS ],
        instrumento => { perl => "$]", dom => ($opt{dom} ne '' ? $opt{dom} : undef),
                         innerWidth => $DOM{innerWidth}, innerHeight => $DOM{innerHeight},
                         # 7-oct-2026 · de donde salen los bytes (ver «LA CACHE NO
                         # MIDE EL PASADO»). qa-diff.pl lo lee para avisar.
                         cache => (($opt{cache} ne '' && !$CAND_ON)
                                   ? { dir => $opt{cache}, horas => $cache_horas_num + 0,
                                       pedidas => $CACHE_USO{pedidas}, reutilizadas => $CACHE_USO{reutilizadas},
                                       mas_vieja_seg => $CACHE_USO{mas_vieja}, viejas => $CACHE_USO{viejas},
                                       sin_fecha => $CACHE_USO{sin_fecha} }
                                   : undef) },
        # 🔴 ARREGLO P5 · el alcance tambien en el JSON, con la misma forma que
        #    se le pasa a receipt.pl: quien consuma el JSON no tiene que adivinar
        #    sobre cuantas paginas se midio ni cuales.
        alcance => {
            sitio_urls  => $SITIO_URLS,          # lo que tiene el SITIO (sitemap)
            lista_urls  => scalar(@PAGES_URLS),  # lo que se pidio auditar
            documentos  => scalar(@PAGES),       # tras deduplicar por md5 servido
            por_lente   => { map { $_ => { miradas => $ALCANCE{$_}{miradas},
                                           urls    => $ALCANCE{$_}{urls},
                                           nota    => $ALCANCE{$_}{nota} } } keys %ALCANCE },
        },
        comprobaciones => \@R,
    });
    close $jf;
}

# =============================================================================
#  11 · EL RECIBO
# =============================================================================
#  Hasta aqui esto era un INFORME: sale por pantalla, se lee, y desaparece con
#  el scroll. Nada ata lo que dice al arbol que se va a subir, y por eso «he
#  corrido el QA» ha sido siempre una afirmacion de palabra.
#
#  El recibo lo convierte en un hecho comprobable por otro: lleva el md5 del
#  arbol desplegable, asi que solo vale para ESTE arbol; caduca; y dice contra
#  que version del estandar se midio.
#
#  🔴 Se escribe TAMBIEN cuando el veredicto es FALLA. Un recibo rojo no es un
#     recibo que falta: son dos cosas distintas y el que despliega tiene que
#     poder distinguirlas. «No hay recibo» = nadie ha mirado. «Recibo en rojo»
#     = alguien miro y esta mal. Si solo se escribiera en verde, borrar el
#     recibo seria la forma facil de saltarse el gate.
# =============================================================================
# 🔴 5-nov-2026 · UNA MEDIDA DE PRODUCCION NO PISA UN RECIBO DE CANDIDATO. Una web
#    midio su produccion con --repo (para contar lo que ya falla servido) y el
#    recibo de CANDIDATO de su arbol quedo sustituido por uno de PRODUCCION. La
#    puerta acepta uno de PRODUCCION en verde (con aviso, por el flujo de antes),
#    asi que un arbol con un defecto nuevo podia subir con un recibo que no lo
#    habia medido. Ahora, sin --candidato y con un .qa-recibo de CANDIDATO ya
#    escrito, no se escribe: se dice, y --recibo FICHERO lo deja en otro sitio.
my $RECIBO_CAND_PREVIO = '';
if (!$CAND_ON && $opt{repo} ne '' && -d $opt{repo} && !$opt{'sin-recibo'} && $opt{recibo} eq ''
    && open my $rp, '<', "$opt{repo}/.qa-recibo") {
    local $/; my $t = <$rp> // ''; close $rp;
    $RECIBO_CAND_PREVIO = "$opt{repo}/.qa-recibo" if $t =~ /^MEDIDO-CONTRA:\s*CANDIDATO\s*$/m;
}
if ($RECIBO_CAND_PREVIO ne '') {
    print "\n  RECIBO   NO lo escribo: $RECIBO_CAND_PREVIO es de CANDIDATO, y esta medida es de\n";
    print "           PRODUCCION (sin --candidato). Una medida de la web ya subida no sustituye a\n";
    print "           la del arbol que se va a subir: la puerta se quedaria con un recibo que no\n";
    print "           ha medido ese arbol. El veredicto de produccion es el de arriba.\n";
    print "           Para guardarlo aparte: --recibo FICHERO. Para subir: --candidato.\n";
} elsif ($opt{repo} ne '' && -d $opt{repo} && !$opt{'sin-recibo'}) {
    my ($midir) = $0 =~ m{^(.*)[\\/][^\\/]+$};
    $midir = '.' unless defined $midir && $midir ne '';
    my $lib = "$midir/receipt.pl";
    if (-f $lib) {
        my $ok = eval { require $lib; 1 };
        if ($ok) {
            my %lentes;
            my @nv_ids;
            # 🔴 18-ago-2026 · Y LOS QUE FALLAN, TAMBIEN. El recibo guardaba el ID
            #    de lo NO VERIFICADO y del FALLO solo un numero: 727 corridas en
            #    FALLA sobre webs reales y ni una dice QUE check acuso. Sin el
            #    nombre no se puede saber que gate se gana su sitio y cual solo
            #    hace ruido -- que es la pregunta que el instrumento no sabia
            #    contestar de si mismo.
            my @fallo_ids;
            my %MAPA = ('SEO'=>'SEO', 'RENDIMIENTO'=>'RENDIMIENTO',
                        'ACCESIBILIDAD'=>'ACCESIBILIDAD', 'MEDICION'=>'MEDICION',
                        'ESTRUCTURA'=>'ESTRUCTURA');
            for my $l (keys %MAPA) {
                next unless grep { $_->{lente} eq $l } @R;
                my @x = grep { $_->{lente} eq $l } @R;
                # 🔴 TRES estados, no dos (13-ago-2026, §18). Con `? 'FALLA' :
                #    'PASA'` una lente cuyas comprobaciones son TODAS NO
                #    VERIFICADO quedaba sellada «PASA» en el recibo -medido con
                #    el gate apuntando a un puerto muerto-. Y `receipt.pl
                #    --para-desplegar` acepta cualquier lente que diga PASA o
                #    FALLA, asi que la puerta se la tragaba.
                $lentes{$l} = (grep { $_->{estado} eq 'FALLO' } @x) ? 'FALLA'
                            : (grep { ($_->{estado} // '') ne 'NV' } @x) ? 'PASA'
                            : 'NO VERIFICADA';
            }
            push @nv_ids, $_->{id} for grep { $_->{estado} eq 'NV' } @R;
            push @fallo_ids, $_->{id} for grep { $_->{estado} eq 'FALLO' } @R;
            # 🔴 ARREGLO P5 · ESTO ES LO QUE FALTABA. %ALCANCE se imprimia y ahi
            #    moria: no se pasaba, asi que receipt.pl escribia «ALCANCE: NO
            #    DECLARADO» en TODOS los recibos —incluido el que sella los 192
            #    ficheros de climentmedia habiendo medido lo que midio—. Un
            #    recibo que sella un arbol y no dice sobre que se midio miente
            #    por omision sobre su alcance, que es como mienten los informes.
            #    Formato (contrato con receipt.pl::alcance_lineas): hashref
            #    { LENTE => [urls] }, una clave por lente CORRIDA. De ahi salen
            #    ALCANCE-URLS, ALCANCE-<LENTE> y ALCANCE-URL-NNN.
            my %alc = map { $_ => [ @{ $ALCANCE{$_}{urls} } ] }
                      grep { $ALCANCE{$_} && @{ $ALCANCE{$_}{urls} } } keys %ALCANCE;
            my $r = eval {
                main::escribe_recibo(
                    repo   => $opt{repo},
                    sitio  => $ROOT,
                    salida => ($opt{recibo} ne '' ? $opt{recibo} : undef),
                    horas  => $opt{horas},
                    instrumento => "perl $] · curl"
                                 . (%DOM ? " · DOM (innerWidth=".($DOM{innerWidth}//'?').")"
                                         : " · sin DOM"),
                    # 🔴 EL ARREGLO DEL 11-ago-2026, EN UNA LINEA: el recibo dice
                    #    en su cara si el veredicto sale del arbol que sella o de
                    #    una web que ya estaba subida. `sitio` sigue siendo el
                    #    dominio real —lo compara deploy.sh— aunque la medicion
                    #    venga de 127.0.0.1: son cosas distintas y no se mezclan.
                    medido_contra => ($CAND_ON ? 'CANDIDATO' : 'PRODUCCION'),
                    medido_en     => ($CAND_ON ? "http://127.0.0.1:$CAND_PORT" : $ROOT),
                    nv_candidato  => [ map { $_->{id} } @NV_CAND ],
                    # D-057 (5-nov-2026): cada hallazgo con sus instancias, y como
                    # volver a medirlo en produccion. Ver esc_instancia y @QA_REPETIR.
                    hallazgos => [ map { { estado => $_->{estado}, id => $_->{id},
                                           lente => $_->{lente}, fuera => $_->{d057_fuera},
                                           dom => ($_->{del_dom} ? 1 : 0),
                                           instancias => $_->{instancias} } }
                                   grep { $_->{estado} eq 'FALLO' || $_->{estado} eq 'NV' } @R ],
                    qa_repetir => [ map { esc_instancia($_) } @QA_REPETIR ],
                    # y CON QUE regla: los bytes de este programa. La puerta vuelve a
                    # medir produccion con el qa-master de ese momento; si no es este,
                    # la regla no es la misma (y un README nuevo no cambia ninguna).
                    qa_md5 => eval { open my $q, '<:raw', $0 or die; local $/; md5_hex(<$q>) } // '',
                    veredicto => $veredicto,
                    lentes    => \%lentes,
                    fallo => $N{FALLO}, aviso => $N{AVISO},
                    nv    => $N{NV},    pasa  => $N{PASA},
                    nv_ids => \@nv_ids,
                    fallo_ids => \@fallo_ids,
                    # 🔴 Los aceptados van AL RECIBO, no solo al informe. El
                    #    informe se lee y desaparece con el scroll; el recibo es
                    #    lo que queda sellado junto al arbol y lo que mira quien
                    #    despliega. Un silenciador que no aparece en el recibo
                    #    es un silenciador secreto.
                    aceptados => [ map { { id => $_->{id}, titulo => $_->{titulo},
                                           huella => $_->{_huella},
                                           motivo => $_->{_acept}{MOTIVO},
                                           acepta => $_->{_acept}{ACEPTA},
                                           fecha  => $_->{_acept}{FECHA},
                                           hasta  => $_->{_acept}{_hasta_iso},
                                           dias   => $_->{_acept}{_dias},
                                           parcial => ($_->{ev_parcial} // ''),
                                           cubre   => scalar(@{ _ev_lista($_->{ev}) }) } }
                                   sort { $a->{id} cmp $b->{id} } @ACEPTADOS ],
                    aceptados_rechazados => scalar(@ACEPT_RECHAZADAS),
                    aceptados_aviso_dias => ACEPT_AVISO,
                    # 🔴 El md5 del PROPIO conf. `_deploy/` y los `.conf` estan
                    #    fuera del arbol desplegable —y hacen bien: no se suben—,
                    #    asi que ARBOL-HASH NO los cubre. Sin esta linea, un
                    #    recibo dice «5 aceptados» y no hay forma de saber que
                    #    version del fichero los firmo. Con ella, se compara.
                    aceptados_conf => $ACEPT_CONF_MD5,
                    # 10-ter · las medidas a mano, con su firma y bajo el sello
                    medidos => [ map { { id => $_->{id}, resultado => $_->{_medido}{RESULTADO},
                                         como => $_->{_medido}{COMO}, mide => $_->{_medido}{MIDE},
                                         fecha => $_->{_medido}{FECHA}, hasta => $_->{_medido}{_hasta_iso} } }
                                 sort { $a->{id} cmp $b->{id} } @MEDIDOS ],
                    medidos_rechazados => scalar(@MED_RECHAZADAS),
                    medidos_conf => $MED_CONF_MD5,
                    alcance => (%alc ? \%alc : undef),
                    # 🔴 11-ago-2026 · el DENOMINADOR. Sin esto el recibo decia
                    #    «ALCANCE-SEO: 25 URLs» y no habia forma de saber si eran
                    #    25 de 35 o 25 de 200. Los tres numeros salen de aqui
                    #    porque aqui es donde se saben; receipt.pl NO los puede
                    #    deducir del arbol (el sitemap no esta en el repo, y las
                    #    URLs con ?query no son ficheros).
                    alcance_sitio      => $SITIO_URLS,
                    alcance_lista      => scalar(@PAGES_URLS),
                    alcance_documentos => scalar(@PAGES),
                    # D-057 (6-nov): con el alto y la pagina a la que se le
                    # atribuye (la primera de la lista, la de EST-05/06/07), que
                    # d057.pl compara con el DOM de produccion: la huella de EST-06
                    # lleva el ancho y el alto.
                    alcance_dom => ($opt{dom} ne ''
                                    ? "$opt{dom} (innerWidth=".($DOM{innerWidth}//'?')
                                      .", innerHeight=".($DOM{innerHeight}//'?')
                                      .", pagina=".($URLS[0]//'?').")"
                                    : undef),
                );
            };
            if ($r) {
                print "\n  RECIBO   $r->{salida}\n";
                printf "           arbol %s · %d ficheros · estandar %s · caduca en %d h\n",
                       $r->{hash}, $r->{ficheros}, $r->{estandar}, $opt{horas};
                printf "           MEDIDO-CONTRA: %s\n", ($CAND_ON ? 'CANDIDATO (el arbol que sella)' : 'PRODUCCION (la web ya subida)');
                print  ($CAND_ON
                        ? "           Este recibo SI habla del arbol que firma. Vale para subir; despues\n"
                        . "           hace falta G11: bash deploy.sh $opt{repo} --servido\n"
                        : "           ⚠ Este recibo sella el arbol del repo pero su veredicto sale de\n"
                        . "           PRODUCCION: no dice nada de los cambios sin subir. Para eso, --candidato\n");
                print  "           El despliegue lo exige. Si tocas un fichero, el hash cambia\n";
                print  "           y hay que volver a correr esto: es el punto.\n";
            } else {
                print "\n  ⚠ NO he podido escribir el recibo: $@\n";
                print "    Sin recibo el despliegue se niega, y hace bien.\n";
            }
        } else {
            print "\n  ⚠ NO he podido cargar receipt.pl: $@\n";
        }
    } else {
        print "\n  ⚠ falta $lib: no hay recibo, y sin recibo no se despliega.\n";
    }
} elsif (!$opt{'sin-recibo'}) {
    print "\n  ⚠ SIN RECIBO: no me has dado --repo, asi que no se sobre que arbol\n";
    print "    he medido. El despliegue se negara. Vuelve a correr con --repo DIR.\n";
}

# 🔴 14-ago-2026 · REGLA 10 · UNA LENTE QUE CORRIO Y NO MIDIO NADA SALE ≠ 0.
#
# El 13-ago se arreglo la mitad de esto (§18): el veredicto pasa a decir
# «PASA · 1 lente SIN MEDIR: SEO» y el recibo sella la lente como NO VERIFICADA
# en vez de como aprobada. Pero el CODIGO DE SALIDA seguia siendo 0, y medido
# hoy sobre un host que no contesta:
#
#     VEREDICTO: PASA · 1 lente SIN MEDIR: SEO
#     FALLO 0 · AVISO 0 · ACEPTADO 0 · NO VERIFICADO 1 · PASA 0
#     exit 0                                          <- cero medido, exito
#
# La coletilla la lee una persona. El exit lo lee TODO LO DEMAS: un `&&`, un
# script de despliegue, una tarea programada. Arreglar la frase y dejar el
# numero es arreglar la mitad que se ve.
#
# SALE 3, NO 1, y la distincion importa: 1 es «lo he medido y esta mal» y 3 es
# «no lo he medido». Quien reciba un 1 va a buscar el defecto; quien reciba un 3
# tiene que ir a mirar por que la lente no pudo medir -- casi siempre la red o
# una pagina que no responde. Mandar a alguien a buscar un defecto que no existe
# cuesta una tarde, que es la misma razon por la que la puerta distingue
# NO CORRIDA de NO VERIFICADA.
exit(1) if $N{FALLO};
exit(3) if @LENTES_SIN_MEDIR;
exit(0);
