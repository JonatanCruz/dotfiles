#!/usr/bin/env bash
# PreToolUse (matcher: Bash). BLOQUEA (exit 2) los comandos que nombran un
# secreto conocido de esta máquina: llaves privadas de ~/.ssh, ~/.aws/credentials,
# ~/.gnupg, secrets.zsh, .credentials.json de Claude Code y archivos .env (y el
# archivo de exenciones del dueño, que el agente no reescribe); y los
# CLIs que devuelven el VALOR de un secreto (tabla SECRETOS_CLIS, ampliable por
# proyecto en .claude/hooks.json).
#
# ES UNA CAPA DE DEFENSA EN PROFUNDIDAD, NO LA DEFENSA. No es completa ni puede
# serlo: un filtro de texto no reimplementa el parser de bash (variables opacas,
# intérpretes que abren el archivo por su cuenta). La defensa real son las reglas
# `deny` de settings.json y los permisos 600 de los archivos.
#
# DISEÑO FAIL-CLOSED: si un fragmento protegido aparece en el comando, se
# BLOQUEA. Sólo se exime un caso estrecho: un único comando simple de una lista
# corta que no expone contenido (ls, stat, test, [, chmod, chown, touch,
# ssh-add, y ssh con la ruta SÓLO como valor de -i), sin redirecciones,
# sustituciones, pipes, `;`, `&`, backslashes ni `$'`.
#
# Lo único que se tolera como texto es un string entrecomillado de VARIAS
# palabras en un mensaje de `git commit`/`git tag` (`git commit -m "no leer
# .env"`), y sólo sin sustituciones, pipes, redirecciones ni encadenamiento. En
# cualquier otro comando el texto entrecomillado cuenta: una lista de intérpretes
# que "podrían ejecutarlo" nunca está completa (sudo, timeout, nohup, find -exec…).
# Las llaves públicas (.pub) y las plantillas (.env.example) no son secretos.
#
# Bloquea por lo que el comando NOMBRA, no por su forma. Las rutas se buscan en dos
# vistas: el comando normalizado como lo lee bash, y el decodificado por
# lib/decodificar.awk, que resuelve escapes, comillas, `$'…'`, `$"…"` y llaves, y
# compara los comodines con los nombres protegidos sin tocar disco. Un nombre que sólo
# aparece decodificado no tiene la exención del comando simple.
#
# No distingue un texto de una lectura: `grep '\.env' f` o un heredoc a un intérprete
# que nombra una ruta protegida se bloquean, y `x.key` es un archivo aunque sea el
# atributo de un objeto. Tampoco ve lo que sólo existe al ejecutar: `x=nv; cat .e$x`.
#
# Es un control de seguridad: stdin vacío, JSON ilegible o que no es objeto, sin
# jq, o una decodificación que falla o pasa su presupuesto → bloquea (exit 2). Un JSON
# válido sin comando no es un Bash que vigilar.
#
#   stdin: JSON { tool_input: { command } }  ·  exit 0 = permitir · 2 = bloquear

set -uo pipefail
# Sin globbing: el comando se parte en palabras y un `*` no debe tocar disco.
set -f

payload="$(cat 2>/dev/null || true)"
fallo_cerrado() {
  printf 'BLOQUEADO (no-filtrar-secretos): %s. Un control de seguridad que no puede leer el comando falla cerrado.\n' "$1" >&2
  exit 2
}
# Sobre el comando entero no se usa `${v//x/}`: en bash 3.2 su costo es cuadrático.
[[ "$payload" == *[![:space:]]* ]] || fallo_cerrado "llegó stdin vacío"

M=$'\037'
# Bordes de una ruta: espacio, `=<>:(`, y también comillas y coma, porque dentro
# de código entrecomillado la ruta va pegada a ellas (`open('.env')`).
INI="(^|[[:space:]=<>:(,'\"])"
NR="[^[:space:]=<>:(,'\"${M}]"
# Rutas protegidas sobre texto normalizado. `~`, `$HOME` y `${HOME}` no hace
# falta resolverlos: se busca el sufijo que identifica al secreto. Ningún patrón
# cruza un \037 (el espacio de un string de varias palabras).
#   - Del home: llaves de ~/.ssh, ~/.aws/credentials, ~/.gnupg, secrets.zsh,
#     .credentials.json de Claude Code, y archivos .env.
#   - De proyecto: lo que vive en un directorio secrets/, las llaves y
#     certificados (.key .pem .p12 .pfx .jks), y los archivos cuyo NOMBRE dice
#     credentials/password/passwd/secret y llevan extensión de dato
#     (`db-password.txt` es el secreto; `secret.this` es un atributo).
#   - `.key` exige un nombre delante: `.key`, `[.key]` y `.items[].key` son filtros.
EXT_DATO='txt|json|csv|xml|ini|conf|cfg|properties|db|sqlite|bak|old|enc|gpg|asc|key|pem|p12|pfx|jks'
ANTES_KEY="([^][:space:]=<>:(,'\"${M}[{+!^\\]|[^[[:space:]]\\])"
SECRETO="${INI}${NR}*(\.ssh/id_[A-Za-z0-9_.-]*|\.aws/credentials|\.gnupg/[^[:space:]${M}]*|secrets\.zsh|\.credentials\.json|claude-hooks/dueno\.json)|${INI}(${NR}*/)?\.env(\.[A-Za-z0-9_-]+)*(\$|[^A-Za-z0-9_.-])|${INI}${NR}*secrets/${NR}+|${INI}${NR}*\.(pem|p12|pfx|jks)(\$|[^A-Za-z0-9_.-])|${INI}${NR}*${ANTES_KEY}\.key(\$|[^A-Za-z0-9_.-])|${INI}${NR}*(credentials|password|passwd|secret)[^[:space:]/=<>:(,'\"${M}]*\.(${EXT_DATO})(\$|[^A-Za-z0-9_.-])"
# No son secretos: llaves públicas, plantillas de .env, y los casos versionados
# de los propios hooks (tests/*.txt|md nombran rutas para probarlas).
NO_SECRETO='\.pub$|\.env\.(example|sample|template|dist)$|(^|/)(tests?|__tests__)/[^/]*\.(txt|md)$'
# Un archivo de CÓDIGO no es un secreto aunque se llame password o viva en
# secrets/ (`reset-user-password.usecase.ts`, `secrets/secret-loader.service.ts`).
# Sin `.txt` ni `.json`: `db-password.txt` y `credentials.json` SON el secreto.
# Esta exención no alcanza a los secretos del home (secrets.zsh termina en .zsh).
EXT_CODIGO='\.(ts|tsx|js|jsx|mjs|cjs|astro|vue|svelte|py|go|rs|java|kt|rb|php|swift|cs|scala|ex|exs|tf|tfvars|sql|prisma|md|ya?ml|toml|lock|snap|sh|bash|zsh|fish|gitignore)$'
DEL_HOME='(\.ssh/id_|\.aws/credentials|\.gnupg/|secrets\.zsh$|\.credentials\.json$|claude-hooks/dueno\.json$|(^|/)\.env)'

# De una lista de rutas, las que NO son públicas, plantilla ni código.
protegidas() {
  local ruta
  while IFS= read -r ruta; do
    [ -n "$ruta" ] || continue
    [[ "$ruta" =~ $NO_SECRETO ]] && continue
    [[ "$ruta" =~ $EXT_CODIGO ]] && ! [[ "$ruta" =~ $DEL_HOME ]] && continue
    printf '%s\n' "$ruta"
  done
}

# Imprime las rutas protegidas que nombra un texto, con sus `//` y `/./` juntados.
# Una palabra por línea: el borde final de una ruta no se come el inicial de la que
# sigue (`cat .env.example .env`). Sin `grep -q` en tuberías: con pipefail, su salida
# temprana puede matar por SIGPIPE al que escribe y daría el resultado contrario.
secretos_en() {
  printf '%s' "$1" | tr ' \t' '\n\n' | { grep -oE "$SECRETO" 2>/dev/null || [ "$?" = 1 ]; } \
    | sed -E "s/^[[:space:]=<>:(,'\"]//; s/[^A-Za-z0-9_.-]\$//; s#/(\.?/)+#/#g" | protegidas
}

bloquear() {
  cat >&2 <<EOF
BLOQUEADO (no-filtrar-secretos): $1
Los secretos no se vuelcan al contexto del modelo.

Si necesitas saber si existe o sus permisos: un único \`ls -l <ruta>\` o
\`stat <ruta>\`, sin pipes ni redirecciones. Si necesitas un valor concreto,
pídeselo al dueño; no lo leas.
EOF
  exit 2
}

# CLIs que DEVUELVEN el valor de un secreto. Su argumento es un nombre, no una
# ruta: ninguna detección de rutas los ve. Veto directo cuando un tramo contiene
# la secuencia; los subcomandos de metadatos (list, describe, names…) pasan.
# Una entrada: ejecutable, subcomandos en orden (con lo que sea en medio) y, si
# empieza con `--`, una opción que tiene que estar. kubectl va aparte: sólo
# revela con -o/--output/--template.
# Cada proyecto puede AÑADIR entradas (secretos.clis en .claude/hooks.json),
# nunca quitarlas: la tabla de abajo siempre aplica.
SECRETOS_CLIS='gcloud secrets versions access
gcloud auth print-access-token
gcloud auth print-identity-token
gcloud auth application-default print-access-token
aws secretsmanager get-secret-value
aws secretsmanager batch-get-secret-value
aws ssm get-parameter --with-decryption
aws ssm get-parameters --with-decryption
aws ssm get-parameters-by-path --with-decryption
az keyvault secret show
az keyvault secret download
vault kv get
vault read
op read
op item get
op document get
doppler secrets get
doppler secrets download'
_lib="$(dirname "${BASH_SOURCE[0]}")/lib"
_cfg="$_lib/config.sh"
# shellcheck source=lib/config.sh
if [ -r "$_cfg" ] && . "$_cfg" 2>/dev/null && command -v config_secretos_clis >/dev/null 2>&1; then
  _dir_cfg="$(printf '%s' "$payload" | jq -r '.cwd // empty' 2>/dev/null || true)"
  [ -d "$_dir_cfg" ] || _dir_cfg="${CLAUDE_PROJECT_DIR:-$PWD}"
  _extra="$(config_secretos_clis "$_dir_cfg")"
  [ -z "$_extra" ] || SECRETOS_CLIS="$SECRETOS_CLIS"$'\n'"$_extra"
fi
# Se busca la secuencia como PALABRAS en cualquier posición del tramo (`aws` …
# `secretsmanager` … `get-secret-value`), no sólo al inicio tras una lista de
# envoltorios: cualquier envoltorio con argumentos (`sudo -u x`, `timeout -s
# KILL 5`, `env -u X`) la esquivaba. El texto entrecomillado se evalúa TAMBIÉN
# partido en palabras: una lista de intérpretes que "podrían ejecutarlo" nunca
# está completa (env -S, flock, awk system(), git -c alias, tmux, /bin/sh…).
# La única exención es la de las rutas: el mensaje de un git commit/tag simple.
# Las opciones obligatorias (`--with-decryption`, la salida de kubectl) se buscan
# en el comando ENTERO: un corte artificial no puede esconderlas.
# es_palabra <palabra> <nombre>: `aws` o `/usr/local/bin/aws`.
es_palabra() { [ "$1" = "$2" ] || [[ "$1" == */"$2" ]]; }
# estan_todas <palabras del comando, entre espacios> <entrada>: ¿aparece cada una?
estan_todas() {
  local w
  local -a req
  read -r -a req <<<"$2"
  [[ "$1" == *[\ /]"${req[0]} "* ]] || return 1
  for w in "${req[@]:1}"; do
    [[ "$1" == *" $w "* ]] || { [[ "$w" == --* ]] && [[ "$1" == *" $w="* ]]; } || return 1
  done
}
# vetar_clis <texto>: bloquea si un tramo ejecuta un CLI de la tabla. Los tramos sólo se
# recorren con las entradas cuyas palabras están todas en el comando: casi nunca hay
# una, y un comando de cientos de líneas cabe en el tope de bin/guardia.
vetar_clis() {
  local tramo entrada w i n ok_kc tiene_get tiene_secret tiene_salida=0 junto posibles="" con_kubectl=0
  local -a palabras req todas
  # Comillas y llaves que quedan dentro de un texto citado (`awk 'BEGIN{system("op
  # read …")}'`) no son parte de la palabra: `"op` es `op`. Tampoco `=` ni `!`:
  # `alias.x='!aws …'` ejecuta `aws`.
  local texto
  texto="$(printf '%s' "$1" | tr "\"'{}=!" '      ')"
  read -r -a todas <<<"$(printf '%s' "$texto" | tr ";&|()\`\n" '      ')"
  junto=" ${todas[*]-} "
  while IFS= read -r entrada; do
    [ -n "$entrada" ] && estan_todas "$junto" "$entrada" && posibles+="$entrada"$'\n'
  done <<<"$SECRETOS_CLIS"
  estan_todas "$junto" "kubectl get" && con_kubectl=1
  [ -n "$posibles" ] || [ "$con_kubectl" = 1 ] || return 0
  if [ "$con_kubectl" = 1 ]; then
    for w in "${todas[@]}"; do [[ "$w" =~ $RE_KUBE_SALIDA ]] && tiene_salida=1; done
  fi
  while IFS= read -r tramo; do
    read -r -a palabras <<<"$tramo"
    n="${#palabras[@]}"
    [ "$n" -gt 0 ] || continue
    while IFS= read -r entrada; do
      [ -n "$entrada" ] || continue
      read -r -a req <<<"$entrada"
      # Subsecuencia ordenada de las palabras; las opciones `--x` pueden ir en
      # cualquier lugar después del ejecutable (también como `--x=valor`).
      local j=0 nw=0 opciones_ok=1 o
      for o in "${req[@]}"; do [[ "$o" == --* ]] || nw=$((nw+1)); done
      for ((i = 0; i < n && j < nw; i++)); do
        if { [ "$j" = 0 ] && es_palabra "${palabras[i]}" "${req[0]}"; } || { [ "$j" -gt 0 ] && [ "${palabras[i]}" = "${req[j]}" ]; }; then
          j=$((j+1))
        fi
      done
      [ "$j" = "$nw" ] || continue
      for o in "${req[@]:j}"; do
        [[ "$o" == --* ]] || { opciones_ok=0; break; }
        case " ${todas[*]} " in *" $o "* | *" $o="*) ;; *) opciones_ok=0 ;; esac
      done
      [ "$opciones_ok" = 1 ] || continue
      bloquear "\`$entrada\` devuelve el valor de un secreto. Para metadatos usa el subcomando de listar o describir."
    done <<<"$posibles"
    # kubectl, en cualquier orden: (a) kubectl + get + secret(s) en el tramo;
    # (b) una salida que muestra los datos, en cualquier parte del comando.
    ok_kc=0; tiene_get=0; tiene_secret=0
    for w in "${palabras[@]}"; do
      es_palabra "$w" kubectl && ok_kc=1
      [ "$w" = get ] && tiene_get=1
      [[ "$w" =~ $RE_KUBE_SECRET ]] && tiene_secret=1
    done
    if [ "$ok_kc$tiene_get$tiene_secret$tiene_salida" = 1111 ]; then
      bloquear "\`kubectl get secret\` con -o/--output/--template devuelve los valores del secreto. Para metadatos: kubectl get secrets (sin -o) / describe secret."
    fi
  done < <(printf '%s\n' "$texto" | tr ";&|()\`" '\n\n\n\n\n\n')
}
RE_KUBE_SECRET='^(([a-z0-9.-]+,)*secrets?(,[a-z0-9.-]+)*)(/.*)?$'
RE_KUBE_SALIDA='^(-o.*|--output(=.*)?|--template(=.*)?|--go-template.*)$'

command -v jq >/dev/null 2>&1 || fallo_cerrado "jq no está instalado"
# jq -e sale 1 sólo con un resultado false/null; con JSON roto o que no es
# objeto sale con otro código (error).
cmd="$(printf '%s' "$payload" | jq -er 'if type == "object" then (.tool_input.command // "" | tostring) else error("no es objeto") end' 2>/dev/null)" \
  || [ "$?" = 1 ] || fallo_cerrado "el JSON de entrada no se pudo leer"
[ -n "$cmd" ] || exit 0

# `\` + salto de línea es una continuación: bash borra ambos y une las líneas,
# así que `~/.s\⏎sh` es `.ssh`. Se unen ANTES de cualquier otra comprobación.
# Dentro de comillas simples bash no las une; unirlas igual sólo puede añadir
# detecciones, nunca quitarlas (fail-closed). La unión sólo sirve para DETECTAR:
# las excepciones se evalúan sobre `original`, porque en `\\⏎` la barra está
# escapada y el salto es un separador real que la unión borraría.
original="$cmd"

# ── Exenciones del dueño (lib/config.sh, /etc/claude-hooks/dueno.json) ───────
# Un repo no añade exenciones; el dueño sí, en un archivo suyo fuera de cualquier
# repo. Sin ese archivo no hay ninguna. Las tres son listas de FORMAS PERMITIDAS:
# el comando ENTERO tiene que ser exactamente la forma, y cualquier otra cosa cae
# a las comprobaciones de siempre.
_legibles=""; _clientes=""; _prefijos=""
if command -v config_dueno_archivo >/dev/null 2>&1; then
  _legibles="$(config_dueno_gcloud_legibles | paste -sd' ' -)"
  _clientes="$(config_dueno_clientes_bd | paste -sd'|' -)"
  _prefijos="$(config_dueno_prefijos_entorno | paste -sd'|' -)"
fi

# 1. Secretos de GCP de los proyectos declarados legibles: --project literal y
#    nombre corto del secreto. Con `#`, variables, CLOUDSDK_*, --flags-file o
#    `projects/<n>/…`, gcloud podría usar otro proyecto. La única salida extra es
#    redirigir al scratchpad del harness (/tmp/claude-<uid>/…), para que el valor
#    no llegue al transcript; con cualquier ruta, `> /dev/tcp/…` lo mandaría por
#    la red.
for _p in $_legibles; do
  if [[ "$original" =~ ^gcloud\ secrets\ versions\ access\ (latest|[0-9]+)\ --secret=[a-z0-9_-]+\ --project=${_p}(\ \>\ /tmp/claude-[0-9]+/[A-Za-z0-9_./-]+)?$ ]] \
    && [[ "$original" != *..* ]]; then
    exit 0
  fi
done

# 2. Ver qué variables trae un .env, sin valores.
if [[ "$original" =~ ^grep\ -oE\ \'\^\[A-Za-z_\]\[A-Za-z0-9_\]\*=\'\ \./\.env\.[A-Za-z0-9_-]+$ ]]; then
  exit 0
fi

# 3. USAR las credenciales de un .env con un cliente de base de datos, vía
#    bin/con-env: lee el .env como texto y nunca lo ejecuta (`. ./.env` correría
#    cualquier comando escrito en él, invisible para este hook).
#      [PREFIJO=v ]~/.claude/hooks/bin/con-env ./.env.<x> -- [MYSQL_PWD={CLAVE} …]<cliente> <opciones> -e "<consulta>"
#    La contraseña sólo viaja por el entorno (MYSQL_PWD, PGPASSWORD), nunca como
#    argumento, y una clave con pinta de secreto no va a ningún otro sitio. El
#    host y el puerto salen del .env ({CLAVE}): con uno literal la contraseña iría
#    a donde diga el comando. La consulta va entre comillas dobles sin `$`,
#    backtick, `\` ni llaves, y sin las palabras con que el cliente ejecuta algo o
#    lee archivos locales. con-env impone lo mismo por su cuenta.
if [ -n "$_clientes" ]; then
  CLAVE_RE='\{[A-Za-z_][A-Za-z0-9_]*\}'
  VAL_RE="(${CLAVE_RE}|[A-Za-z0-9._-]+)"
  OPC_RE="(-h|-P) ${CLAVE_RE}|--(host|port)=${CLAVE_RE}|(-u|-U|-D|-d) ${VAL_RE}|--(user|database|dbname)=${VAL_RE}|-N|-B|-t|-A|-X|--table|--batch|--skip-column-names|--no-psqlrc"
  ENTORNO_RE="((MYSQL_PWD|MYSQL_HOST|MYSQL_TCP_PORT|PGPASSWORD|PGHOST|PGPORT|PGUSER|PGDATABASE)=${CLAVE_RE} )*"
  CONSULTA_RE='-[ec] "[^"$`\\{}]*"'
  # Fuera de MYSQL_PWD/PGPASSWORD sólo claves con nombre de dato de conexión y sin
  # pinta de secreto (lista de lo permitido, la misma que aplica con-env).
  _claves_ok=1
  while IFS= read -r _c; do
    [ -n "$_c" ] || continue
    _c="$(printf '%s' "$_c" | tr '[:lower:]' '[:upper:]')"
    if ! [[ "$_c" =~ (^|_)(HOST|HOSTNAME|SERVER|PORT|USER|USERNAME|LOGIN|DB|DBNAME|NAME|DATABASE|SCHEMA)$ ]] \
      || [[ "$_c" =~ (PASS|PWD|SECRET|TOKEN|KEY|CRED|AUTH|SALT|PRIVATE|URL|URI|DSN|CONN) ]]; then
      _claves_ok=0
    fi
  done < <(printf '%s' "$original" | sed -E 's/(MYSQL_PWD|PGPASSWORD)=\{[A-Za-z_][A-Za-z0-9_]*\}//g' \
    | grep -oE '\{[A-Za-z_][A-Za-z0-9_]*\}' | tr -d '{}')
  PREFIJO_RE=""
  [ -n "$_prefijos" ] && PREFIJO_RE="((${_prefijos})=[A-Za-z0-9_]{1,32} )?"
  ENV_USO_RE="^${PREFIJO_RE}~/\.claude/hooks/bin/con-env \./\.env(\.[A-Za-z0-9_-]+)? -- ${ENTORNO_RE}(${_clientes})(( (${OPC_RE}))*) (${CONSULTA_RE})(( (${OPC_RE}))*)$"
  CLIENTE_EJECUTA='(^|[^A-Za-z0-9_])(system|source|pager|nopager|tee|notee|edit|connect|delimiter|charset|program|infile|outfile|dumpfile|load_file|lo_import|lo_export|pg_read_file|pg_read_binary_file|pg_ls_dir)([^A-Za-z0-9_]|$)'
  if [[ "$original" =~ $ENV_USO_RE ]] && [[ "$original" != *$'\n'* ]] \
    && [ "$_claves_ok" = 1 ]; then
    consulta="$(printf '%s' "$original" | grep -oE -- "$CONSULTA_RE" || true)"
    if ! printf '%s' "$consulta" | grep -qiE "$CLIENTE_EJECUTA"; then
      exit 0
    fi
  fi
fi

# ── Heredoc que ESCRIBE texto: documentación, no lectura ───────────────────
# `cat > notas.md <<'EOF'` o `git commit -F - <<'EOF'` con un cuerpo que NOMBRA
# .env o ~/.ssh no abre nada: lo escribe. Se permite sólo si es eso y nada más:
# la cabecera es exactamente uno de esos dos comandos, tras el terminador no
# queda ningún comando, y el cuerpo no tiene `$(`, `${` (bash 5.3 ejecuta `${ cmd; }`) ni backticks (con delimitador
# sin comillas bash los ejecutaría: `$(cat ~/.ssh/id_rsa)` en el cuerpo sí lee).
# Un heredoc a un intérprete (`bash <<EOF`) no entra aquí y se evalúa entero.
# Si tras el terminador quedan comandos, la cabecera y el cuerpo se descartan
# (la cabecera sólo escribe) y los comandos restantes se evalúan como cualquier
# otro comando: HEREDOC_RESTO.
HEREDOC_RESTO=""
heredoc_que_escribe() {
  local cabecera delim resto linea visto=0 citado=0
  HEREDOC_RESTO=""
  cabecera="${original%%$'\n'*}"
  [ "$cabecera" != "$original" ] || return 1
  local re_cat='^[[:space:]]*cat[[:space:]]*>[[:space:]]*[^[:space:]<>|;&$`]+[[:space:]]*<<-?[[:space:]]*'
  local re_git='^[[:space:]]*git[[:space:]]+(commit|tag)[[:space:]]([^<>|;&$`]*[[:space:]])?-F[[:space:]]*-[[:space:]]*<<-?[[:space:]]*'
  [[ "$cabecera" =~ ${re_cat}(.*)$ ]] || [[ "$cabecera" =~ ${re_git}(.*)$ ]] || return 1
  delim="${BASH_REMATCH[${#BASH_REMATCH[@]}-1]}"
  delim="${delim%"${delim##*[![:space:]]}"}"
  case "$delim" in
    \'*\' | \"*\") citado=1; delim="${delim:1:${#delim}-2}" ;;
  esac
  [[ "$delim" =~ ^[A-Za-z_][A-Za-z0-9_]*$ ]] || return 1
  resto="${original#*$'\n'}"
  local cuerpo=""
  while IFS= read -r linea; do
    if [ "$visto" = 1 ]; then
      HEREDOC_RESTO+="$linea"$'\n'
      continue
    fi
    if [ "${linea#"${linea%%[!$'\t']*}"}" = "$delim" ]; then visto=1; continue; fi
    cuerpo+="$linea"$'\n'
  done <<<"$resto"
  [ "$visto" = 1 ] || return 1
  if [ "$citado" = 0 ]; then
    case "$cuerpo" in *'$('* | *'`'* | *'${'*) return 1 ;; esac
  fi
  return 0
}
while heredoc_que_escribe; do
  [[ "$HEREDOC_RESTO" == *[![:space:]]* ]] || exit 0
  original="${HEREDOC_RESTO%$'\n'}"; cmd="$original"
done

cmd="$(printf '%s\n' "$cmd" | LC_ALL=C awk '{ if (sub(/\\$/, "")) printf "%s", $0; else print }' 2>/dev/null)" \
  || fallo_cerrado "awk no pudo unir las líneas del comando"

# Normalización básica como la de bash: fuera de comillas, `\x` → `x` y `$'…'` →
# `'…'`; las comillas se quitan y su contenido se conserva, con sus espacios y separadores
# marcados (\037 espacio, \036 ; & |, \035 \034 \033 paréntesis y backtick)
# para que un texto de varias palabras no forme tokens sueltos ni corte el comando.
# Para las rutas los paréntesis y el backtick citados se restituyen enseguida.
normal="$(printf '%s' "$cmd" | LC_ALL=C awk '
function citado(t) {
  gsub(/[ \t\n]/, "\037", t); gsub(/[;&|]/, "\036", t)
  gsub(/\(/, "\035", t); gsub(/\)/, "\034", t); gsub(/`/, "\033", t)
  return t
}
BEGIN { RS = "\001" }
# Por tramos y no por carácter: en el awk de BSD, juntar 26 KB de a uno tarda segundos.
{
  s = $0; q = ""
  while (match(s, q == "" ? "[\\\\$\047\"]" : (q == "\"" ? "[\\\\\"]" : "\047"))) {
    t = substr(s, 1, RSTART - 1); c = substr(s, RSTART, 1); s = substr(s, RSTART + 1)
    printf "%s", (q == "" ? t : citado(t))
    if (c == "\\") {
      t = (s == "") ? c : substr(s, 1, 1); s = substr(s, 2)
      printf "%s", (q == "" ? t : citado(t))
    }
    else if (c == "$") { if (substr(s, 1, 1) != "\047") printf "%s", c }
    else q = (q == "") ? c : ""
  }
  printf "%s", (q == "" ? s : citado(s))
}' 2>/dev/null)" || fallo_cerrado "awk no pudo normalizar el comando"

# El texto entrecomillado cuenta como tokens (sus espacios son bordes), salvo
# en el mensaje de un git commit/tag simple: ahí es prosa y no se ejecuta.
SIMPLE_RE='[`;&|<>]|\$\('
normal_citado="$normal"
normal="$(printf '%s' "$normal" | tr '\035\034\033' '()`')"
commit_simple=0
if [[ "$original" =~ ^[[:space:]]*git[[:space:]]+(commit|tag)([[:space:]]|$) ]] \
   && ! [[ "$original" =~ $SIMPLE_RE ]] && [[ "$original" != *$'\n'* ]] \
   && [[ "$original" != *\\* ]]; then
  commit_simple=1
else
  normal="$(printf '%s' "$normal" | tr '\037\036' ' ;')"
fi

# CLIs de secretos: el texto citado cuenta partido en palabras y SIN cortes (un
# `(` o un `;` citados no separan comandos), salvo en el commit simple.
if [ "$commit_simple" = 1 ]; then
  vetar_clis "$normal_citado"
else
  vetar_clis "$(printf '%s' "$normal_citado" | tr '\037\036\035\034\033' '     ')"
fi

# Una DIRECCIÓN de Terraform (`module.x["k"].google_secret_manager_secret.this`)
# no es un archivo: tofu no la abre. La regla de "nombre con secret y extensión"
# la tomaba por uno (`.this` como extensión). Se exime sólo si tofu/terraform es
# el COMANDO del tramo, como valor de -target/-exclude o tras su subcomando
# `state`; nunca en un tramo con $(…), backticks, <(…) o >(…), ni si la palabra
# existe como archivo (relativa al cwd que dejan cd/pushd literales y -chdir).
TF_DIR='^(module\.[A-Za-z0-9_-]+(\[[^]]*\])?\.)*((data\.)?[a-z][a-z0-9]*_[a-z0-9_]+\.[A-Za-z0-9_-]+(\[[^]]*\])?|module\.[A-Za-z0-9_-]+(\[[^]]*\])?)$'
_cwd_tf="$(printf '%s' "$payload" | jq -r '.cwd // empty' 2>/dev/null || true)"
sin_direcciones_tf() {
  case "$1" in *tofu* | *terraform*) ;; *) printf '%s\n' "$1"; return ;; esac
  printf '%s\n' "$1" | TF_DIR="$TF_DIR" TF_CWD="${_cwd_tf:-$PWD}" TF_HOME="$HOME" awk '
    function abs(d, base) { if (d ~ /^~(\/|$)/) d = home substr(d, 2); if (d ~ /^\//) return d; return (base == "") ? "" : base "/" d }
    function direccion(v,   ruta, x) {
      if (v !~ re || dir == "") return 0
      ruta = (v ~ /^\//) ? v : dir "/" v
      if ((getline x < ruta) >= 0) { close(ruta); return 0 }
      return 1
    }
    BEGIN { re = ENVIRON["TF_DIR"]; cwd = ENVIRON["TF_CWD"]; home = ENVIRON["TF_HOME"] }
    {
      n = split($0, t, /[[:space:]]+/); seg = 0
      for (i = 1; i <= n; i++) {
        if (t[i] ~ /^[;&|]+$/) seg++
        sg[i] = seg
        if (t[i] ~ /\$\(|`|[<>]\(/) sucio[seg] = 1
      }
      out = ""; prev = ""; pos = 0; tf = 0; st = 0; subc = ""; cd = 0; dir = cwd
      for (i = 1; i <= n; i++) {
        w = t[i]; r = w
        if (w == "") { continue }
        gsub(/^\(+|\)+$/, "", w)
        if (w ~ /^[;&|]+$/) { pos = 0; tf = 0; st = 0; subc = ""; cd = 0; dir = cwd }
        else if (pos == 0 && w ~ /^[A-Za-z_][A-Za-z0-9_]*=/) { }
        else {
          pos++
          if (pos == 1) { tf = (w ~ /(^|\/)(tofu|terraform)$/) && !sucio[sg[i]]; cd = (w == "cd" || w == "pushd") }
          else if (cd) { if (pos == 2 && w !~ /[$*?`]/ && w !~ /^-/) cwd = abs(w, cwd); else cwd = ""; dir = cwd }
          else if (tf && subc == "" && w ~ /^-chdir=/) { v = w; sub(/^[^=]*=/, "", v); dir = abs(v, cwd) }
          else if (tf && subc == "" && w !~ /^-/) { subc = w; st = (w == "state") }
          else if (tf && w ~ /^--?(target|exclude)=/) { v = w; sub(/^[^=]*=/, "", v); if (direccion(v)) r = "XTFX" }
          else if (tf && prev ~ /^--?(target|exclude)$/ && direccion(w)) r = "XTFX"
          else if (st && direccion(w)) r = "XTFX"
        }
        out = out " " r; prev = w
      }
      print out
    }'
}
# Las rutas protegidas que nombra una vista, sin las direcciones de Terraform.
rutas_de() {
  local texto
  texto="$(printf '%s' "$1" | sed -E 's/([;&|]+)/ \1 /g')"
  texto="$(sin_direcciones_tf "$texto")" || return 1
  secretos_en "$texto"
}

# El mensaje de un commit simple va marcado, como en `normal`; ahí no hay escapes.
por_decodificar="$cmd"
[ "$commit_simple" = 0 ] || por_decodificar="$normal"
decodificado="$(printf '%s' "$por_decodificar" \
  | LC_ALL=C awk -v prosa="$commit_simple" -f "$_lib/decodificar.awk" 2>/dev/null)"
case "$?" in
  0) ;;
  3) fallo_cerrado "la decodificación pasó su presupuesto (llaves con demasiadas combinaciones o un texto muy anidado)" ;;
  *) fallo_cerrado "awk no pudo decodificar el comando" ;;
esac
# de_clase <letra>: las líneas de esa clase en la salida de decodificar.awk.
de_clase() { printf '%s\n' "$decodificado" | sed -n "s/^$1//p"; }

claros="$(rutas_de "$normal" && de_clase G | protegidas)" \
  || fallo_cerrado "no se pudieron buscar las rutas del comando"
ocultos="$(rutas_de "$(de_clase T)" && de_clase X | protegidas)" \
  || fallo_cerrado "no se pudieron buscar las rutas del comando"
# Sólo los que la vista en claro no nombra.
ocultos="$(printf '%s\n' "$ocultos" | grep -vxF -e "$claros" | grep . || true)"
[ -n "$claros$ocultos" ] || exit 0

# ── Única exención: un comando simple de la lista corta ────────────────────
motivo="nombra $(printf '%s\n' "${claros:-$ocultos}" | head -1)."
[ -z "$ocultos" ] || bloquear "$motivo Un nombre armado con escapes, comillas o llaves no tiene exención."
case "$original" in
  *'<'* | *'>'* | *'|'* | *';'* | *'&'* | *'$('* | *'`'* | *\\* | *"\$'"* | *$'\n'*)
    bloquear "$motivo Con redirecciones, pipes, sustituciones o varios comandos no hay exención." ;;
esac

read -r -a palabras <<<"$normal"
ejecutable="${palabras[0]:-}"
case "${ejecutable##*/}" in
  # wc cuenta líneas/bytes: dice el tamaño, no el contenido. rm borra sin leer.
  ls | stat | test | '[' | chmod | chown | touch | ssh-add | wc | rm) exit 0 ;;
  find)
    # find sólo nombra rutas; con estas acciones ejecuta, borra o escribe.
    case " ${palabras[*]} " in
      *' -exec'* | *' -ok'* | *' -delete '* | *' -fprint'* | *' -fls '*)
        bloquear "$motivo find con -exec/-ok/-delete/-fprint no tiene exención." ;;
    esac
    exit 0 ;;
  ssh)
    # Cada ruta protegida tiene que ser exactamente el valor de un `-i`, y sin
    # -o/-F: ProxyCommand y LocalCommand ejecutan comandos locales.
    for ((k = 1; k < ${#palabras[@]}; k++)); do
      case "${palabras[k]}" in
        -o* | -F*) bloquear "$motivo En ssh con la llave no se admiten -o ni -F." ;;
      esac
      if [ -n "$(secretos_en "${palabras[k]}")" ] && [ "${palabras[k - 1]}" != "-i" ]; then
        bloquear "$motivo En ssh sólo se admite la llave como valor de -i."
      fi
    done
    exit 0 ;;
esac

bloquear "$motivo"
