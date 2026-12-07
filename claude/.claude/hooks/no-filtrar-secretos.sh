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
# comodines, intérpretes que abren el archivo por su cuenta). La defensa real son
# las reglas `deny` de settings.json y los permisos 600 de los archivos.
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
# Ofuscación, sin intentar decodificar nada:
#   - `$'…'` o `$"…"` → bloquea si bash los interpreta: fuera de comillas,
#     dentro de un `$(…)` o un `…` (ahí las comillas vuelven a empezar), o en
#     cualquier posición si el comando invoca un intérprete (bash, sh, eval,
#     source, python, awk…), que reinterpreta lo citado. `$'\x2e\x73\x73\x68'`
#     es `.ssh` sin ninguna letra en claro. Sin intérprete, dentro de comillas
#     el `$` es texto: `grep -E 'x$'` y `sed 's/a$//'` pasan.
#   - `\` o comillas vacías dentro de una palabra → bloquea sólo si, sin ellos,
#     la palabra nombra un secreto (`.s\sh/id_rsa`, `.ss''h/id_rsa`). Un escape
#     junto a "env" o "ssh" que no arma ninguna ruta protegida (`grep 'a\|env'`,
#     `process\.env`) pasa.
#   - Expansión de llaves (`{a,b}`, `{a..b}`: sin comillas y sin espacios
#     adentro) en una palabra que es una ruta (`/`, `~`, `$`, empieza con `.`)
#     o tiene un fragmento parcial (ss, sh, aws, gnupg, env, cred, secret) →
#     bloquea: `~/.s{s,}h/id_rsa` arma `.ssh` sin escribirlo. Cuesta
#     `mkdir -p src/{a,b}`, que se escribe como dos rutas.
#   - Heredocs: se detectan con el mismo escáner que respeta comillas,
#     comentarios, `<<<` y la aritmética `((x<<2))`. Sólo se exime el cuerpo de
#     un escritor verificado (`cat > archivo <<FIN`, `git commit|tag -F - <<FIN`,
#     sin `|` detrás, con el cuerpo citado o sin `$(`/backticks) y sólo si el
#     comando no invoca un intérprete. Cualquier otro cuerpo pasa por las tres
#     reglas de arriba.
# Son falsos positivos asumidos: el precio de no reimplementar bash.
#
# Es un control de seguridad: stdin vacío, JSON ilegible o sin jq → bloquea
# (exit 2). Un JSON válido sin comando no es un Bash que vigilar y pasa.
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
[ -n "${payload//[[:space:]]/}" ] || fallo_cerrado "llegó stdin vacío"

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
#     credentials/password/passwd/secret y llevan extensión (un `grep password`
#     busca la palabra; `db-password.txt` es el secreto).
SECRETO="${INI}${NR}*(\.ssh/id_[A-Za-z0-9_.-]*|\.aws/credentials|\.gnupg/[^[:space:]${M}]*|secrets\.zsh|\.credentials\.json|claude-hooks/dueno\.json)|${INI}(${NR}*/)?\.env(\.[A-Za-z0-9_-]+)*(\$|[^A-Za-z0-9_.-])|${INI}${NR}*secrets/${NR}+|${INI}${NR}*\.(key|pem|p12|pfx|jks)(\$|[^A-Za-z0-9_.-])|${INI}${NR}*(credentials|password|passwd|secret)[^[:space:]/=<>:(,'\"${M}]*\.[A-Za-z0-9]+"
# No son secretos: llaves públicas, plantillas de .env, y los casos versionados
# de los propios hooks (tests/*.txt|md nombran rutas para probarlas).
NO_SECRETO='\.pub$|\.env\.(example|sample|template|dist)$|(^|/)(tests?|__tests__)/[^/]*\.(txt|md)$'
# Un archivo de CÓDIGO no es un secreto aunque se llame password o viva en
# secrets/ (`reset-user-password.usecase.ts`, `secrets/secret-loader.service.ts`).
# Sin `.txt` ni `.json`: `db-password.txt` y `credentials.json` SON el secreto.
# Esta exención no alcanza a los secretos del home (secrets.zsh termina en .zsh).
EXT_CODIGO='\.(ts|tsx|js|jsx|mjs|cjs|astro|vue|svelte|py|go|rs|java|kt|rb|php|swift|cs|scala|ex|exs|tf|tfvars|sql|prisma|md|ya?ml|toml|lock|snap|sh|bash|zsh|fish|gitignore)$'
DEL_HOME='(\.ssh/id_|\.aws/credentials|\.gnupg/|secrets\.zsh$|\.credentials\.json$|claude-hooks/dueno\.json$|(^|/)\.env)'

# Imprime las rutas protegidas halladas que NO son públicas/plantilla/código.
# Sin `grep -q` en tuberías: con pipefail, su salida temprana puede matar por
# SIGPIPE al que escribe y la tubería daría el resultado contrario.
secretos_en() {
  local hallado ruta
  hallado="$(printf '%s' "$1" | grep -oE "$SECRETO" 2>/dev/null || true)"
  [ -n "$hallado" ] || return 0
  hallado="$(printf '%s\n' "$hallado" | sed -E "s/^[[:space:]=<>:(,'\"]//; s/[^A-Za-z0-9_.-]\$//")"
  while IFS= read -r ruta; do
    [ -n "$ruta" ] || continue
    [[ "$ruta" =~ $NO_SECRETO ]] && continue
    [[ "$ruta" =~ $EXT_CODIGO ]] && ! [[ "$ruta" =~ $DEL_HOME ]] && continue
    printf '%s\n' "$ruta"
  done <<<"$hallado"
}

# partir_heredocs <texto> <hay intérprete 0|1> → "<ansi>\034<principal>\034<cuerpos>":
#   ansi       1 si hay `$'`/`$"` donde bash los interpreta fuera de heredocs;
#   principal  el texto sin cuerpos de heredoc ni comentarios;
#   cuerpos    los cuerpos de heredoc que no son de un escritor verificado.
# El `<<` sólo cuenta fuera de comillas y de comentarios, sin ser `<<<` y fuera
# de la aritmética `((…))`/`$((…))`.
partir_heredocs() {
  printf '%s' "$1" | awk -v interp="$2" 'BEGIN { RS = "\001" }
  function sig(k) { return substr(s, k, 1) }
  function en_aritmetica(  j) { for (j = 1; j <= sp; j++) if (tipo[j] == "A") return 1; return 0 }
  {
    s = $0; n = length(s); q = ""; sp = 0; nh = 0; ansi = 0
    principal = ""; cuerpos = ""; seg = ""
    re_cat = "^[ \t]*cat[ \t]*>[ \t]*[^ \t<>|;&$`]+[ \t]*$"
    re_git = "^[ \t]*git[ \t]+(commit|tag)[ \t]([^<>|;&$`]*[ \t])?-F[ \t]*-[ \t]*$"
    for (i = 1; i <= n; i++) {
      c = sig(i); prev = (i == 1) ? "\n" : sig(i - 1)
      if (q == "\047") { principal = principal c; seg = seg c; if (c == "\047") q = ""; continue }
      if (q == "\"") {
        principal = principal c; seg = seg c
        if (c == "\\") { i++; principal = principal sig(i); seg = seg sig(i); continue }
        if (c == "\"") { q = ""; continue }
        if (c == "$" && sig(i + 1) == "(") { pila[++sp] = q; tipo[sp] = "("; q = ""; principal = principal "("; i++; seg = ""; continue }
        if (c == "`") { pila[++sp] = q; tipo[sp] = "`"; q = ""; seg = ""; continue }
        continue
      }
      if (c == "#" && prev ~ /[ \t\n;&|(]/) { while (i < n && sig(i + 1) != "\n") i++; continue }
      if (c == "\\") { principal = principal c sig(i + 1); seg = seg c sig(i + 1); i++; continue }
      if (c == "$" && (sig(i + 1) == "\047" || sig(i + 1) == "\"")) ansi = 1
      if (c == "$" && sig(i + 1) == "(" && sig(i + 2) == "(") { pila[++sp] = ""; tipo[sp] = "A"; principal = principal "$(("; i += 2; seg = ""; continue }
      if (c == "(" && sig(i + 1) == "(") { pila[++sp] = ""; tipo[sp] = "A"; principal = principal "(("; i++; seg = ""; continue }
      if (c == "$" && sig(i + 1) == "(") { pila[++sp] = ""; tipo[sp] = "("; principal = principal "$("; i++; seg = ""; continue }
      if (c == "(") { pila[++sp] = ""; tipo[sp] = "("; principal = principal c; seg = ""; continue }
      if (c == ")") {
        principal = principal c
        if (sp > 0) { if (tipo[sp] == "A" && sig(i + 1) == ")") { principal = principal ")"; i++ } q = pila[sp--] }
        seg = ""; continue
      }
      if (c == "`") {
        principal = principal c
        if (sp > 0 && tipo[sp] == "`") q = pila[sp--]; else { pila[++sp] = ""; tipo[sp] = "`" }
        seg = ""; continue
      }
      if (c == "\047" || c == "\"") { q = c; principal = principal c; seg = seg c; continue }
      if (c == ";" || c == "&" || c == "|") {
        if (c == "|") for (h = 1; h <= nh; h++) escritor[h] = 0
        principal = principal c; seg = ""; continue
      }
      if (c == "<" && sig(i + 1) == "<" && sig(i + 2) == "<") { principal = principal "<<<"; seg = seg "<<<"; i += 2; continue }
      if (c == "<" && sig(i + 1) == "<" && !en_aritmetica()) {
        antes = seg
        k = i + 2; if (sig(k) == "-") k++
        while (sig(k) == " " || sig(k) == "\t") k++
        cit = 0; d = ""
        while (k <= n && sig(k) !~ /[[:space:];&|<>()]/) {
          if (sig(k) == "\047" || sig(k) == "\"" || sig(k) == "\\") cit = 1; else d = d sig(k)
          k++
        }
        principal = principal substr(s, i, k - i); seg = seg substr(s, i, k - i)
        if (d != "") { nh++; fin[nh] = d; citado[nh] = cit; escritor[nh] = (interp == 0 && (antes ~ re_cat || antes ~ re_git)) }
        i = k - 1; continue
      }
      if (c == "\n") {
        principal = principal c; seg = ""
        for (h = 1; h <= nh; h++) {
          cuerpo = ""
          while (i < n) {
            e = index(substr(s, i + 1), "\n"); linea = (e ? substr(s, i + 1, e - 1) : substr(s, i + 1))
            i += (e ? e : length(linea) + 1)
            l2 = linea; sub(/^\t+/, "", l2)
            if (l2 == fin[h]) break
            cuerpo = cuerpo linea "\n"
          }
          if (escritor[h] && (citado[h] || (!index(cuerpo, "$(") && !index(cuerpo, "`")))) continue
          cuerpos = cuerpos cuerpo
        }
        if (nh > 0) principal = principal "\n"
        nh = 0; continue
      }
      principal = principal c; seg = seg c
    }
    printf "%d\034%s\034%s", ansi, principal, cuerpos
  }'
}

# Texto FUERA de comillas (lo entrecomillado se descarta): ahí es donde bash
# expande llaves y comodines.
sin_comillas() {
  printf '%s' "$1" | awk 'BEGIN { RS = "\001" } {
    s = $0; out = ""; q = ""; n = length(s)
    for (i = 1; i <= n; i++) {
      c = substr(s, i, 1)
      if (q == "") {
        if (c == "\\" && i < n) { out = out substr(s, i + 1, 1); i++; continue }
        if (c == "\047" || c == "\"") { q = c; continue }
        out = out c
      } else if (c == q) { q = "" }
    }
    printf "%s", out
  }'
}

# Comodines sin comillas que pueden expandirse a un secreto: `cat .e*`,
# `cat .e?`, `cat secrets*/x`. No se expanden (sería tocar disco): se mira si
# lo literal ya delata el destino. `*.sh` o `src/**/*.ts` no delatan nada.
GLOB_FRAG='env|ssh|aws|gnupg|secret|cred|passw|\.pem|\.key|id_'
globs_sospechosos() {
  local palabra lit base
  for palabra in $(sin_comillas "$1" | tr '[:upper:]' '[:lower:]'); do
    case "$palabra" in *'*'* | *'?'* | *'['*) ;; *) continue ;; esac
    lit="${palabra//[*?\[\]]/}"
    base="${palabra##*/}"; base="${base%%[*?\[]*}"
    if [[ "$lit" =~ $GLOB_FRAG ]]; then
      printf '%s\n' "$palabra"
    elif [ "${#base}" -ge 2 ] && { [[ ".env" == "$base"* ]] || [[ ".ssh" == "$base"* ]] || [[ ".aws" == "$base"* ]] || [[ ".gnupg" == "$base"* ]]; }; then
      printf '%s\n' "$palabra"
    fi
  done
}

bloquear() {
  cat >&2 <<EOF
BLOQUEADO (no-filtrar-secretos): $1
Los secretos no se vuelcan al contexto del modelo.

Si necesitás saber si existe o sus permisos: un único \`ls -l <ruta>\` o
\`stat <ruta>\`, sin pipes ni redirecciones. Si necesitás un valor concreto,
pedíselo al dueño; no lo leas.
EOF
  exit 2
}

PARCIAL='ss|sh|aws|gnupg|env|cred|secret'
LLAVES='\{[^{}[:space:]]*(,|\.\.)[^{}[:space:]]*\}'

# Un intérprete reinterpreta lo citado: con uno en el comando, `$'` cuenta en
# cualquier posición y ningún heredoc se exime.
NL_=$'\n'
INTERP="(^|[[:space:];&|(\`\"'/])(bash|sh|zsh|ksh|dash|mksh|fish|eval|source|exec|python[0-9.]*|perl|ruby|node|deno|bun|php|awk|gawk|mawk|nawk|busybox)([[:space:];&|)\`\"']|\$)|(^|[;&|(]|${NL_})[[:space:]]*\.[[:space:]]"

# Devuelve 0 (y el motivo por stdout) si el comando está ofuscado.
ofuscado() {
  local texto="$1" bajo fuera partes ansi principal cuerpos interp=0
  bajo="$(printf '%s' "$texto" | tr '[:upper:]' '[:lower:]')"
  [[ "$bajo" =~ $INTERP ]] && interp=1
  if [ "$interp" = 1 ]; then
    case "$texto" in *"\$'"* | *"\$\""*)
      echo "el comando invoca un intérprete y usa \$'…' o \$\"…\", que pueden codificar cualquier ruta."
      return 0 ;;
    esac
  fi
  if ! partes="$(partir_heredocs "$texto" "$interp")"; then
    echo "no se pudo analizar el comando."
    return 0
  fi
  ansi="${partes%%$'\034'*}"; partes="${partes#*$'\034'}"
  principal="${partes%%$'\034'*}"; cuerpos="${partes#*$'\034'}"
  case "$ansi" in 0 | 1) ;; *) echo "no se pudo analizar el comando."; return 0 ;; esac
  if [ "$ansi" = 1 ]; then
    echo "el comando usa \$'…' o \$\"…\" fuera de comillas, que pueden codificar cualquier ruta."
    return 0
  fi
  case "$cuerpos" in *"\$'"* | *"\$\""*)
    echo "un heredoc que no es un escritor verificado usa \$'…' o \$\"…\"."
    return 0 ;;
  esac
  bajo="$(printf '%s\n%s' "$principal" "$cuerpos" | tr '[:upper:]' '[:lower:]')"
  local palabra limpia sin_esc
  for palabra in $bajo; do
    case "$palabra" in
      *\\* | *"''"* | *'""'*)
        limpia="${palabra//\\/}"; limpia="${limpia//\'\'/}"; limpia="${limpia//\"\"/}"
        sin_esc="$(secretos_en "$limpia")"
        if [ -n "$sin_esc" ] && [ "$sin_esc" != "$(secretos_en "$palabra")" ]; then
          echo "el comando arma el nombre de un secreto con escapes o comillas vacías."
          return 0
        fi ;;
    esac
  done
  # Llaves: fuera de comillas en el texto principal, y en crudo en los cuerpos
  # de heredoc que no se eximen.
  fuera="$(sin_comillas "$principal")"$'\n'"$cuerpos"
  [[ "$fuera" =~ $LLAVES ]] || return 1
  # Un fragmento parcial no basta: `.s{s,}h` parte `ss` y `sh`. Por eso cuenta
  # también la palabra que es una ruta (`/`, `~`, `$`, o empieza con `.`).
  local w
  for w in $fuera; do
    [[ "$w" =~ $LLAVES ]] || continue
    if [[ "$w" == *[/~\$]* ]] || [[ "$w" == .* ]] || [[ "$(printf '%s' "$w" | tr '[:upper:]' '[:lower:]')" =~ $PARCIAL ]]; then
      echo "expansión de llaves junto a una ruta o un fragmento de ruta sensible."
      return 0
    fi
  done
  return 1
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
_cfg="$(dirname "${BASH_SOURCE[0]}")/lib/config.sh"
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
# vetar_clis <texto>: bloquea si un tramo ejecuta un CLI de la tabla.
vetar_clis() {
  local tramo entrada w i n ok_kc tiene_get tiene_secret tiene_salida=0
  local -a palabras req todas
  # Comillas y llaves que quedan dentro de un texto citado (`awk 'BEGIN{system("op
  # read …")}'`) no son parte de la palabra: `"op` es `op`. Tampoco `=` ni `!`:
  # `alias.x='!aws …'` ejecuta `aws`.
  local texto
  texto="$(printf '%s' "$1" | tr "\"'{}=!" '      ')"
  read -r -a todas <<<"$(printf '%s' "$texto" | tr ";&|()\`\n" '      ')"
  for w in ${todas[@]+"${todas[@]}"}; do [[ "$w" =~ $RE_KUBE_SALIDA ]] && tiene_salida=1; done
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
      bloquear "\`$entrada\` devuelve el valor de un secreto. Para metadatos usá el subcomando de listar o describir."
    done <<<"$SECRETOS_CLIS"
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
# queda ningún comando, y el cuerpo no tiene `$(` ni backticks (con delimitador
# sin comillas bash los ejecutaría: `$(cat ~/.ssh/id_rsa)` en el cuerpo sí lee).
# Un heredoc a un intérprete (`bash <<EOF`) no entra aquí y se evalúa entero.
heredoc_que_escribe() {
  local cabecera delim resto linea visto=0 citado=0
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
      [ -z "${linea//[[:space:]]/}" ] || return 1
      continue
    fi
    if [ "${linea#"${linea%%[!$'\t']*}"}" = "$delim" ]; then visto=1; continue; fi
    cuerpo+="$linea"$'\n'
  done <<<"$resto"
  [ "$visto" = 1 ] || return 1
  if [ "$citado" = 0 ]; then
    case "$cuerpo" in *'$('* | *'`'*) return 1 ;; esac
  fi
  return 0
}
heredoc_que_escribe && exit 0

cmd="${cmd//$'\\\n'/}"

if motivo_ofuscado="$(ofuscado "$cmd")"; then
  bloquear "$motivo_ofuscado No se intenta decodificarlo."
fi

# Normalización básica como la de bash: fuera de comillas, `\x` → `x`; las
# comillas se quitan y su contenido se conserva, con sus espacios y separadores
# marcados (\037 espacio, \036 ; & |, \035 \034 \033 paréntesis y backtick)
# para que un texto de varias palabras no forme tokens sueltos ni corte el comando.
# Para las rutas los paréntesis y el backtick citados se restituyen enseguida.
normal="$(printf '%s' "$cmd" | awk 'BEGIN { RS = "\001" } {
  s = $0; out = ""; q = ""; n = length(s)
  for (i = 1; i <= n; i++) {
    c = substr(s, i, 1)
    if (q == "") {
      if (c == "\\" && i < n) { out = out substr(s, i + 1, 1); i++; continue }
      if (c == "\047" || c == "\"") { q = c; continue }
      out = out c
    } else if (c == q) {
      q = ""
    } else {
      if (q == "\"" && c == "\\" && i < n) { i++; c = substr(s, i, 1) }
      if (c == " " || c == "\t" || c == "\n") c = "\037"
      else if (c == ";" || c == "&" || c == "|") c = "\036"
      else if (c == "(") c = "\035"
      else if (c == ")") c = "\034"
      else if (c == "`") c = "\033"
      out = out c
    }
  }
  printf "%s", out
}')"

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
# sin_filtro_jq: en un tramo de jq/yq/gojq/jaq, el primer posicional es el
# programa (`.key`, `.data.secret`), no un archivo: se reemplaza, sólo si es un
# programa jq real: sin `<`, `>`, `/`, `~`, `$`, backtick ni `\`, sin coincidir
# con SECRETO ni DEL_HOME, y sin existir como archivo en el cwd. Las
# redirecciones son tokens propios y su destino nunca se reemplaza. Con
# -f/--from-file el programa viene de un archivo. `yq` con un solo posicional
# lo lee como archivo: no se reemplaza.
sin_filtro_jq() {
  printf '%s\n' "$1" | SECRETO="$SECRETO" DEL_HOME="$DEL_HOME" JQ_CWD="${_cwd_tf:-$PWD}" awk '
    function programa(w,   ruta, x) {
      if (w ~ /[<>\/~$`\\]/) return 0
      if (w ~ ENVIRON["SECRETO"] || w ~ ENVIRON["DEL_HOME"]) return 0
      ruta = ENVIRON["JQ_CWD"] "/" w
      if ((getline x < ruta) >= 0) { close(ruta); return 0 }
      return 1
    }
    function es_jq(w) { return w ~ /(^|\/)(jq|yq|gojq|jaq)$/ }
    {
      n = split($0, t, /[[:space:]]+/)
      seg = 0; pos = 0; jq = 0; saltar = 0; dest = 0
      for (i = 1; i <= n; i++) {
        w = t[i]; if (w == "") continue
        if (w ~ /^[;&|]+$/) { seg++; pos = 0; jq = 0; saltar = 0; dest = 0; continue }
        if (dest) { dest = 0; continue }
        if (w ~ /^[0-9]*[<>]/) { dest = 1; continue }
        if (pos == 0 && w ~ /^[A-Za-z_][A-Za-z0-9_]*=/) continue
        pos++
        if (pos == 1) { jq = es_jq(w); yq[seg] = (w ~ /(^|\/)yq$/); np[seg] = 0; continue }
        if (!jq) continue
        if (saltar > 0) { saltar--; continue }
        if (w ~ /^--(arg|argjson|slurpfile|rawfile)$/) { saltar = 2; continue }
        if (w ~ /^(--indent|-L|--library-path)$/) { saltar = 1; continue }
        if (w ~ /^-/) continue
        np[seg]++
      }
      out = ""; seg = 0; pos = 0; jq = 0; hecho = 0; saltar = 0; dest = 0
      for (i = 1; i <= n; i++) {
        w = t[i]; r = w
        if (w == "") continue
        if (w ~ /^[;&|]+$/) { seg++; pos = 0; jq = 0; hecho = 0; saltar = 0; dest = 0 }
        else if (dest) { dest = 0 }
        else if (w ~ /^[0-9]*[<>]/) { dest = 1 }
        else if (pos == 0 && w ~ /^[A-Za-z_][A-Za-z0-9_]*=/) { }
        else {
          pos++
          if (pos == 1) { jq = es_jq(w) && !(yq[seg] && np[seg] <= 1) }
          else if (jq && !hecho) {
            if (saltar > 0) { saltar-- }
            else if (w ~ /^--(arg|argjson|slurpfile|rawfile)$/) { saltar = 2 }
            else if (w ~ /^(--indent|-L|--library-path)$/) { saltar = 1 }
            else if (w ~ /^--from-file/ || w ~ /^-[^-]*f/) { hecho = 1 }
            else if (w ~ /^-/) { }
            else { if (programa(w)) r = "XJQX"; hecho = 1 }
          }
        }
        out = out " " r
      }
      print out
    }'
}
if [ "$commit_simple" = 1 ]; then
  base_rutas="$normal"
else
  base_rutas="$(sin_filtro_jq "$(printf '%s' "$normal_citado" | tr '\035\034\033' '()`' | sed -E 's/([0-9]*[<>]+)([^(<>]|$)/ \1 \2/g; s/([;&|]+)/ \1 /g')" | tr '\037\036' ' ;')"
fi
hallados="$(secretos_en "$(sin_direcciones_tf "$(printf '%s' "$base_rutas" | sed -E 's/([;&|]+)/ \1 /g')")"; globs_sospechosos "$cmd")"
[ -n "${hallados//[[:space:]]/}" ] || exit 0

# ── Única exención: un comando simple de la lista corta ────────────────────
motivo="nombra $(printf '%s\n' "$hallados" | head -1)."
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
