#!/usr/bin/env bash
# PreToolUse (Bash). Bloquea con exit 2; nunca responde "ask" (en bypass es un prompt):
#  1. rm/rmdir/unlink sobre /, el home o su primer nivel, la raíz de un checkout
#     principal (carpeta .git; un worktree tiene ARCHIVO .git; un clon bajo
#     /tmp/claude-<uid>/s/<id>/scratchpad, resuelto con realpath y sin `..`, no
#     cuenta: en_scratchpad), .git salvo *.lock,
#     el cwd o sus padres, /tmp, /tmp/claude-<uid> hasta la sesión, y todo lo de
#     fuera del home y /tmp salvo /var/tmp, /dev/shm y /run/user/<uid>.
#  2. find -delete / -exec rm desde esas rutas; con filtro pasa en un repo, .git,
#     /tmp y el primer nivel del home.
#  3. git clean -x/-X en un checkout principal.
#  4. git reset --hard (o --h…) con cambios versionados sin commitear.
#  5. push forzado (-f en grupo, --force, --mirror, +rama); --force-with-lease pasa.
#  6. saltarse los hooks de git: --no-verify en commit/push/merge/rebase/am
#     (y commit -n; push -n es dry-run), core.hooksPath fuera del repo (-c,
#     --config-env, git config, GIT_CONFIG_*), HUSKY=0/SKIP= delante, exportado
#     o con set -a, y borrar .husky (salvo .husky/_).
# Nombrar no es ejecutar: se tokeniza como el shell y sólo cuenta la palabra en
# posición de comando tras los envoltorios. Es código el string de bash -c, su -c,
# env -S y eval, $(…), <(…), backticks y el heredoc que lee un shell. Los heredocs
# no salen de lib/normalizar-comando.sh: su normalizar_heredoc toma `<<<`,
# `$((1<<n))` y un `<<` citado por heredoc y corta el resto del comando.
# Desenlaces:
#  - lib ausente o rota: exit 2 en todo comando.
#  - JSON ilegible o sin command: exit 0 (los docs no lo definen; un hook que
#    falla deja pasar igual). Sin jq: extraer_comando de la lib.
#  - respaldo (parseo inesperado, git colgado 3 s, presupuesto): exit 2 con push
#    forzado, git clean -x o salto de hooks, o con orden destructiva y destino
#    peligroso; si no, 0. Anidamiento > 4: con orden destructiva (aun citada).
#  - git -C <dir> diff falla: bloquea.
#  - si vence el timeout del hook, Claude Code deja pasar: >100 KB o >2,5 s caen
#    al respaldo (grep -E, lineal); pasadas 60 sustituciones, cada una se juzga
#    por su texto; los globs se expanden sólo en el último tramo, hasta 500.
# Riesgo residual: xargs rm, rsync --delete, truncate, `> archivo`, shred, dd, mv,
# git checkout -- . / restore / stash drop / branch -D, scripts (bash x.sh,
# python, node, make), comandos armados con variables, $'…', alias, destinos que
# salen de otro comando, brace expansion anidada, symlinks intermedios.
# Falsos positivos asumidos: git -C "$VAR" reset --hard, git clean -x <ruta> en el
# principal, rutas de recuperación dentro de .git, rm -rf ~/.cache, y en el
# respaldo cualquier rm junto a una ruta absoluta.

set -uo pipefail
set -f
shopt -u patsub_replacement 2>/dev/null || true

bloquear() {
  printf 'BLOQUEADO (comandos-destructivos): %s\n' "$1" >&2
  printf '%s\n' "${2:-No tiene vuelta atrás. Si de verdad hay que hacerlo, pídeselo al dueño; si buscabas otra ruta, escríbela completa y concreta.}" >&2
  exit 2
}

_lib="$(dirname "${BASH_SOURCE[0]}")/lib/normalizar-comando.sh"
# shellcheck source=lib/normalizar-comando.sh
if ! . "$_lib" 2>/dev/null || ! command -v normalizar_ejecutable >/dev/null 2>&1 \
  || ! command -v extraer_comando >/dev/null 2>&1; then
  bloquear "no se pudo cargar $_lib." \
    "Sin el normalizador este control no distingue ejecutar de nombrar y falla cerrado. Restaura el archivo."
fi

payload="$(cat 2>/dev/null || true)"
[[ "$payload" =~ [^[:space:]] ]] || exit 0

if command -v jq >/dev/null 2>&1; then
  datos="$(printf '%s' "$payload" | jq -er '(.tool_input.command | strings) as $c | (.cwd // "" | tostring), $c' 2>/dev/null)" || exit 0
  CWD0="${datos%%$'\n'*}"
  cmd="${datos#*$'\n'}"
else
  cmd="$(extraer_comando "$payload")"
  CWD0="$(printf '%s' "$payload" | sed -n 's/.*"cwd"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -1)"
fi
[[ "$cmd" =~ [^[:space:]] ]] || exit 0
[ -d "$CWD0" ] || CWD0="${CLAUDE_PROJECT_DIR:-$PWD}"
CWD0="${CWD0%/}"; [ -n "$CWD0" ] || CWD0=/

plano="$(printf '%s' "$cmd" | tr -d "\\\\'\"")"
ATAJO='rm|find|git|unlink'
[[ "$plano" =~ $ATAJO ]] || exit 0

RAW="$cmd"
SENAL='(^|[^[:alnum:]_./-])(rm|rmdir|unlink)([[:space:]]|$)|find[^;&|]*[[:space:]](-delete|-exec(dir)?[[:space:]]+[^[:space:]]*rm)|git[^;&|]*[[:space:]]clean|reset[[:space:]]+--h'
DESTINO='(^|[[:space:]"'"'"'=])(/|\.\.?([[:space:]"'"'"';&|)]|$))|~|\$HOME|\$\{HOME|(^|[/[:space:]"'"'"'])\.git([/[:space:]"'"'"']|$)|\*|cd[[:space:]]+["'"'"']?\$'
# Órdenes que bloquean en el respaldo aunque no haya destino: son inequívocas.
SENAL_SOLA='git[^;&|]*[[:space:]](push[^;&|]*[[:space:]](-[a-zA-Z]*f|--force([[:space:]=]|$)|--mir|\+)|clean[^;&|]*[[:space:]]-[a-zA-Z]*[xX])|--no-v(e|er|eri|erif|erify)?([[:space:]]|$)|hookspath|(^|[[:space:];&|(])(HUSKY=0|SKIP=|GIT_CONFIG_)'

# grep -E (DFA, lineal) sobre un prefijo topado: un =~ de bash retrocede y puede
# agotar el timeout del hook con textos grandes.
coincide() { printf '%s' "$2" | head -c 300000 | grep -Eiq -- "$1"; }

respaldo() { # <texto> <motivo>
  if coincide "$SENAL_SOLA" "$1"; then
    bloquear "no se pudo analizar el comando ($2) y trae un push forzado, un git clean -x o un salto de los hooks de git." \
      "Reescríbelo más simple (en varios pasos) o pídeselo al dueño."
  fi
  if coincide "$SENAL" "$1" && coincide "$DESTINO" "$1"; then
    bloquear "no se pudo analizar el comando ($2) y trae una orden destructiva con un destino peligroso." \
      "Reescríbelo más simple (comillas cerradas, rutas literales, en varios pasos) o pídeselo al dueño."
  fi
}

INICIO="${EPOCHREALTIME/[.,]/}"
vencido() {
  local ahora="${EPOCHREALTIME/[.,]/}"
  [ -n "$INICIO" ] && [ -n "$ahora" ] && [ $((ahora - INICIO)) -gt 2500000 ]
}
sin_presupuesto() { respaldo "$RAW" "$1"; exit 0; }
[ "${#cmd}" -le 100000 ] || sin_presupuesto "comando de más de 100 KB"

# Tokenizador. Registros \036, campos \037: TIPO VALOR BANDERAS.
#   W palabra (g glob, b llave, v sin resolver, r redirección, rH:<k> heredoc k)
#   S fin de tramo (valor: separador) · O ( · C ) · X código de una sustitución
#   H cuerpo del heredoc k · E error. En una palabra, \002…\003 es una variable
#   (\005 separa el operador de ${X:-…}) y \001 lo que no se puede saber.
AWK_TK='
function out(t, v, f) { printf "%s\037%s\037%s\036", t, v, f }
function fin() { if (inw) out("W", w, fl); w = ""; inw = 0; fl = "" }
function leer_delim(k,   c, qc) {
  LD_T = 0; LD_Q = 0; LD_D = ""
  if (substr(s, k, 1) == "-") { LD_T = 1; k++ }
  while (substr(s, k, 1) == " " || substr(s, k, 1) == "\t") k++
  while (k <= n) {
    c = substr(s, k, 1)
    if (c ~ /[ \t\n;&|<>()]/) break
    if (c == "\047" || c == "\"") { LD_Q = 1; qc = c; k++; while (k <= n && substr(s, k, 1) != qc) { LD_D = LD_D substr(s, k, 1); k++ } k++; continue }
    if (c == "\\") { LD_Q = 1; k++; LD_D = LD_D substr(s, k, 1); k++; continue }
    LD_D = LD_D c; k++
  }
  return k
}
function saltar_cuerpo(k, d, t,   x, ln) {
  x = LN_AT[k]; if (!x) { SC_FIN = n; return n + 1 }
  for (; x <= NL; x++) {
    ln = L[x]; if (t) sub(/^\t+/, "", ln)
    if (ln == d) { SC_FIN = LS[x] - 1; return LS[x] + length(L[x]) + 1 }
  }
  SC_FIN = n; return n + 1
}
function cierre(k, arit,   d, qq, cc, nd, dd, dt, p) {
  d = 0; qq = ""; nd = 0
  for (; k <= n; k++) {
    cc = substr(s, k, 1)
    if (qq != "") { if (cc == qq) qq = ""; else if (cc == "\\" && qq == "\"") k++; continue }
    if (cc == "\\") { k++; continue }
    if (cc == "\047" || cc == "\"") { qq = cc; continue }
    if (!arit && cc == "<" && substr(s, k + 1, 1) == "<" && substr(s, k + 2, 1) != "<") {
      k = leer_delim(k + 2) - 1; nd++; dd[nd] = LD_D; dt[nd] = LD_T; continue
    }
    if (cc == "\n" && nd > 0) {
      k++
      for (p = 1; p <= nd; p++) k = saltar_cuerpo(k, dd[p], dt[p])
      nd = 0; k--; continue
    }
    if (cc == "(") d++
    else if (cc == ")") { d--; if (d == 0) return k }
  }
  return 0
}
function sust(t) {
  if (t ~ /^[ \t]*pwd[ \t]*$/) return "\002PWD\003"
  if (t ~ /^[ \t]*mktemp([ \t]|$)/ && t !~ /[ \t](-p|--tmpdir|-t)/) return "\002MKTEMP\003"
  if (t ~ /^[ \t]*git[ \t]+rev-parse[ \t]+--show-toplevel[ \t]*$/) return "\002TOPLEVEL\003"
  return ""
}
function expandir(t,   r) {
  gsub(/["\047]/, "", t); r = ""
  if (t ~ /^~(\/|$)/) { r = "\002HOME\003"; t = substr(t, 2) }
  while (t != "") {
    if (match(t, /^\$\{[A-Za-z_][A-Za-z0-9_]*\}/)) { r = r "\002" substr(t, 3, RLENGTH - 3) "\003"; t = substr(t, RLENGTH + 1); continue }
    if (match(t, /^\$[A-Za-z_][A-Za-z0-9_]*/)) { r = r "\002" substr(t, 2, RLENGTH - 1) "\003"; t = substr(t, RLENGTH + 1); continue }
    if (substr(t, 1, 1) == "$") { r = r "\001"; t = substr(t, 2); continue }
    r = r substr(t, 1, 1); t = substr(t, 2)
  }
  return r
}
function dolar(i,   d, j, nm, k, prof, cc, dentro, resto, conocido) {
  d = substr(s, i + 1, 1); inw = 1
  if (d == "(") {
    if (substr(s, i + 2, 1) == "(") {
      j = cierre(i + 1, 1); if (!j) { err = "$(( sin cerrar"; return n + 1 }
      dentro = substr(s, i + 3, j - i - 4)
      if (dentro ~ /\$\(|`/) { nsub++; out("X", dentro, "") }
      w = w "0"; return j + 1
    }
    j = cierre(i + 1, 0); if (!j) { err = "$( sin cerrar"; return n + 1 }
    dentro = substr(s, i + 2, j - i - 2); conocido = sust(dentro)
    if (conocido != "") { w = w conocido; return j + 1 }
    nsub++; out("X", dentro, ""); w = w "\001"; fl = fl "v"; return j + 1
  }
  if (d == "[") {
    prof = 1
    for (k = i + 2; k <= n; k++) { cc = substr(s, k, 1); if (cc == "[") prof++; else if (cc == "]") { prof--; if (!prof) break } }
    if (k > n) { err = "$[ sin cerrar"; return n + 1 }
    dentro = substr(s, i + 2, k - i - 2)
    if (dentro ~ /\$\(|`/) { nsub++; out("X", dentro, "") }
    w = w "0"; return k + 1
  }
  if (d == "{") {
    prof = 1
    for (k = i + 2; k <= n; k++) { cc = substr(s, k, 1); if (cc == "{") prof++; else if (cc == "}") { prof--; if (!prof) break } }
    if (k > n) { err = "${ sin cerrar"; return n + 1 }
    dentro = substr(s, i + 2, k - i - 2)
    if (dentro ~ /^[A-Za-z_][A-Za-z0-9_]*$/) { w = w "\002" dentro "\003"; return k + 1 }
    if (match(dentro, /^[A-Za-z_][A-Za-z0-9_]*/)) {
      nm = substr(dentro, 1, RLENGTH); resto = substr(dentro, RLENGTH + 1)
      if (resto ~ /^:?\?/) { w = w "\002" nm "\005?\003"; return k + 1 }
      if (resto ~ /^:?[-=]/) { sub(/^:?[-=]/, "", resto); w = w "\002" nm "\005-" expandir(resto) "\003"; return k + 1 }
      if (resto ~ /^:?\+/) { sub(/^:?\+/, "", resto); w = w "\002" nm "\005+" expandir(resto) "\003"; return k + 1 }
      if (resto ~ /^(%|#|\/|\^|,|:[0-9])/) { w = w "\002" nm "\005~\003"; return k + 1 }
    }
    w = w "\001"; fl = fl "v"; return k + 1
  }
  if (d ~ /[A-Za-z_]/) {
    j = i + 1; while (j <= n && substr(s, j, 1) ~ /[A-Za-z0-9_]/) j++
    w = w "\002" substr(s, i + 1, j - i - 1) "\003"; return j
  }
  if (d ~ /[0-9@*#?$!-]/) { w = w "\001"; fl = fl "v"; return i + 2 }
  w = w "$"; return i + 1
}
function inversa(i,   j, cc, dentro, conocido) {
  for (j = i + 1; j <= n; j++) { cc = substr(s, j, 1); if (cc == "\\") { j++; continue } if (cc == "`") break }
  if (j > n) { err = "backtick sin cerrar"; return n + 1 }
  dentro = substr(s, i + 1, j - i - 1); conocido = sust(dentro); inw = 1
  if (conocido != "") { w = w conocido; return j + 1 }
  nsub++; out("X", dentro, ""); w = w "\001"; fl = fl "v"; return j + 1
}
function sust_en_cuerpo(a, b,   k, cc, j) {
  for (k = a; k <= b; k++) {
    cc = substr(s, k, 1)
    if (cc == "\\") { k++; continue }
    if (cc == "$" && substr(s, k + 1, 1) == "(") {
      j = cierre(k + 1, substr(s, k + 2, 1) == "(")
      if (j && j <= b) { nsub++; out("X", substr(s, k + 2, j - k - 2), ""); k = j }
      continue
    }
    if (cc == "`") {
      j = index(substr(s, k + 1), "`")
      if (j && k + j <= b) { nsub++; out("X", substr(s, k + 1, j - 1), ""); k = k + j }
    }
  }
}
function cuerpos(k,   p, a) {
  for (p = 1; p <= np; p++) {
    a = k; k = saltar_cuerpo(k, pd[p], pt[p])
    if (!pq[p]) sust_en_cuerpo(a, SC_FIN)
    out("H", substr(s, a, SC_FIN - a + 1), pk[p])
  }
  np = 0; return k
}
BEGIN {
  s = ENVIRON["TK_CMD"]; n = length(s); i = 1; q = ""; w = ""; inw = 0; fl = ""; err = ""; np = 0; nh = 0; nsub = 0
  NL = split(s, L, "\n"); pos = 1
  for (x = 1; x <= NL; x++) { LS[x] = pos; LN_AT[pos] = x; pos += length(L[x]) + 1 }
  while (i <= n && err == "") {
    c = substr(s, i, 1)
    if (q == "\047") { if (c == "\047") q = ""; else w = w c; i++; continue }
    if (q == "\"") {
      if (c == "\"") { q = ""; i++; continue }
      if (c == "\\" && i < n) {
        d = substr(s, i + 1, 1)
        if (d == "\n") { i += 2; continue }
        if (d == "$" || d == "`" || d == "\"" || d == "\\") { w = w d; i += 2; continue }
        w = w c; i++; continue
      }
      if (c == "$") { i = dolar(i); continue }
      if (c == "`") { i = inversa(i); continue }
      w = w c; i++; continue
    }
    if (c == "\\") { if (i < n) { d = substr(s, i + 1, 1); if (d != "\n") { w = w d; inw = 1 } } i += 2; continue }
    if (c == "\047" || c == "\"") { q = c; inw = 1; i++; continue }
    if (c == " " || c == "\t") { fin(); i++; continue }
    if (c == "#" && !inw) { while (i <= n && substr(s, i, 1) != "\n") i++; continue }
    if (c == "\n") { fin(); out("S", "\n", ""); i++; if (np > 0) i = cuerpos(i); continue }
    if (c == ";") { fin(); out("S", ";", ""); i++; continue }
    if (c == "&" && substr(s, i + 1, 1) == "&") { fin(); out("S", "&&", ""); i += 2; continue }
    if (c == "&" && substr(s, i + 1, 1) != ">") { fin(); out("S", "&", ""); i++; continue }
    if (c == "|") { fin(); if (substr(s, i + 1, 1) == "|") { out("S", "||", ""); i += 2 } else { out("S", "|", ""); i += (substr(s, i + 1, 1) == "&") ? 2 : 1 } continue }
    if (c == "(" && substr(s, i + 1, 1) == "(" && !inw) {
      # ((…)): aritmética; su contenido se analiza aparte (un `<<` ahí no abre heredoc).
      j = cierre(i, 1); if (!j) { err = "(( sin cerrar"; break }
      fin(); nsub++; out("X", substr(s, i + 2, j - i - 3), ""); i = j + 1; continue
    }
    if (c == "(") { fin(); out("O", "", ""); i++; continue }
    if (c == ")") { fin(); out("C", "", ""); i++; continue }
    if (c == "<" && substr(s, i + 1, 1) == "<" && substr(s, i + 2, 1) != "<") {
      if (!(w ~ /^[0-9]+$/ && fl == "")) fin()
      w = ""; inw = 0; fl = ""
      i = leer_delim(i + 2); np++; nh++; pd[np] = LD_D; pq[np] = LD_Q; pt[np] = LD_T; pk[np] = nh
      out("W", "<<", "rH:" nh); continue
    }
    if (c == "<" || c == ">" || c == "&") {
      if (substr(s, i + 1, 1) == "(") {
        j = cierre(i + 1, 0); if (!j) { err = "<( sin cerrar"; break }
        fin(); nsub++; out("X", substr(s, i + 2, j - i - 2), "p"); i = j + 1; continue
      }
      if (!(w ~ /^[0-9]+$/ && fl == "")) fin()
      op = w; w = ""
      while (i <= n && substr(s, i, 1) ~ /[<>&]/) { op = op substr(s, i, 1); i++ }
      if (substr(s, i, 1) == "-") { op = op "-"; i++ }
      else if (op ~ /&$/) { while (i <= n && substr(s, i, 1) ~ /[0-9]/) { op = op substr(s, i, 1); i++ } }
      else if (substr(s, i, 1) == "|") { op = op "|"; i++ }
      out("W", op, "r"); inw = 0; fl = ""; continue
    }
    if (c == "~" && !inw) {
      d = substr(s, i + 1, 1)
      if (d == "" || d ~ /[\/[:space:];&|)]/) { w = "\002HOME\003"; inw = 1; i++; continue }
      if (d == "+") { w = "\002PWD\003"; inw = 1; i += 2; continue }
      if (d == "-") { w = "\002OLDPWD\003"; inw = 1; i += 2; continue }
      if (match(substr(s, i + 1), /^[A-Za-z_][A-Za-z0-9_.-]*/)) {
        w = "\002TILDE:" substr(s, i + 1, RLENGTH) "\003"; inw = 1; i += RLENGTH + 1; continue
      }
    }
    if (c == "$") { i = dolar(i); continue }
    if (c == "`") { i = inversa(i); continue }
    if (c == "*" || c == "?" || c == "[") fl = fl "g"
    if (c == "{") fl = fl "b"
    w = w c; inw = 1; i++
  }
  if (err == "" && q != "") err = "comillas sin cerrar"
  if (err != "") { out("E", err, ""); exit }
  fin()
  if (np > 0) cuerpos(n + 1)
}'

declare -A VARS=() LISTAS=() HD_CODIGO=()
CWD="$CWD0"
OLDCWD=""
# Un `..` en la última ruta o en algún cd: ABS lo colapsó sin mirar enlaces, y ya
# no dice a dónde llega el shell.
ABS_DOTDOT=0; CD_DOTDOT=0
STASH=" "
PIPE_SHELL=0
PIPE_HD=""
NSUBS=0
ENV_SALTA=0
LECTORES=0
PREFIJO_TEMP=0
FORZAR_HD=0
SALTA_PREFIJO=0
EXPORTA_TODO=0
MKTEMP_DIR="/tmp/.comandos-destructivos-mktemp"
HOOKS_GIT="Los CLAUDE.md lo prohíben: los hooks de git son el control del repo. Arregla lo que el hook reporta."

raiz_repo() {
  local d="$1"
  while [ -n "$d" ]; do
    if [ -e "$d/.git" ]; then printf '%s' "$d"; return 0; fi
    [ "$d" = / ] && return 1
    d="${d%/*}"; [ -n "$d" ] || d=/
  done
  return 1
}

# resolver <palabra>: R resuelta; R_DESC = algo no se sabe; R_VACIO = y puede ser vacío.
RE_MARCA=$'\002([^\002\003]*)\003'
resolver() {
  local p="$1" cont nm op arg val conocido
  while [[ "$p" =~ $RE_MARCA ]]; do
    cont="${BASH_REMATCH[1]}"; nm="${cont%%$'\005'*}"; op=""; arg=""
    if [[ "$cont" == *$'\005'* ]]; then op="${cont#*$'\005'}"; arg="${op:1}"; op="${op:0:1}"; fi
    conocido=1; val=""
    case "$nm" in
      HOME) val="$HOME" ;;
      PWD) if [ -n "$CWD" ]; then val="$CWD"; else conocido=0; fi ;;
      OLDPWD) if [ -n "$OLDCWD" ]; then val="$OLDCWD"; else conocido=0; fi ;;
      MKTEMP) val="$MKTEMP_DIR" ;;
      TOPLEVEL) if [ -n "$CWD" ] && val="$(raiz_repo "$CWD")"; then :; else conocido=0; fi ;;
      TILDE:*)
        val="$(getent passwd "${nm#TILDE:}" 2>/dev/null | cut -d: -f6)"
        [ -n "$val" ] || conocido=0 ;;
      *) if [ -n "${VARS[$nm]+x}" ]; then val="${VARS[$nm]}"; else conocido=0; fi ;;
    esac
    if [ "$conocido" = 0 ]; then
      case "$op" in '?') val=$'\004' ;; - | +) val="$arg" ;; *) val=$'\001' ;; esac
    elif [ "$op" = + ]; then
      [ -z "$val" ] || val="$arg"
    fi
    p="${p/"${BASH_REMATCH[0]}"/"$val"}"
  done
  R="$p"; R_DESC=0; R_VACIO=0
  [[ "$p" == *[$'\001\004']* ]] && R_DESC=1
  [[ "$p" == *$'\001'* ]] && R_VACIO=1
  return 0
}

absoluta() { # ABS normalizada sin resolver enlaces; 1 si el directorio es desconocido
  local p="$1" parte
  ABS_DOTDOT=0; [[ "/$p/" == */../* ]] && ABS_DOTDOT=1
  case "$p" in
    /*) ;;
    *) [ -n "$CWD" ] || return 1; p="$CWD/$p" ;;
  esac
  local -a out=()
  local IFS=/
  for parte in $p; do
    case "$parte" in
      '' | .) ;;
      ..) [ "${#out[@]}" -gt 0 ] && unset 'out[${#out[@]}-1]' ;;
      *) out+=("$parte") ;;
    esac
  done
  ABS="/${out[*]}"
  return 0
}

# en_scratchpad <ruta>: ¿cae, con los enlaces ya resueltos por realpath, bajo el
# scratchpad de una sesión (/tmp/claude-<uid>/s/<id>/scratchpad/)? Es el único
# lugar donde un clon de medición con .git no es un checkout principal. Ni una
# ruta con `..` (ABS_DOTDOT, CD_DOTDOT), ni un enlace que salga del scratchpad, ni
# el /tmp/claude-* de otro usuario lo abren; si no se puede resolver, no cuenta.
# Con un segundo argumento (`enlace`) no se sigue el último componente: dónde está
# el enlace, no a dónde apunta (unlink sólo lo quita).
en_scratchpad() {
  local r dir="$1"
  [ "$ABS_DOTDOT" = 0 ] && [ "$CD_DOTDOT" = 0 ] || return 1
  if [ -n "${2:-}" ]; then
    dir="$(realpath -m -- "${1%/*}" 2>/dev/null)" || return 1
    r="$dir/${1##*/}"
  else
    r="$(realpath -m -- "$dir" 2>/dev/null)" || return 1
  fi
  [[ "$r" =~ ^/tmp/claude-$UID/s/[A-Za-z0-9_-]+/scratchpad/. ]]
}

# clasificar: C_SEV 2 nunca, 1 repo/.git/cwd, 0 libre; C_FIND_OK = find con filtro puede.
clasificar() {
  local p="$1" rel prof
  C_SEV=0; C_MOTIVO=""; C_FIND_OK=1
  if [ "$p" = / ]; then C_SEV=2; C_FIND_OK=0; C_MOTIVO="es la raíz del sistema"; return; fi
  if [ "$p" = "$HOME" ]; then C_SEV=2; C_FIND_OK=0; C_MOTIVO="es el home"; return; fi
  case "$p" in
    "$MKTEMP_DIR" | "$MKTEMP_DIR"/*) return ;;
    "$HOME"/*)
      rel="${p#"$HOME"/}"
      if [[ "$rel" != */* ]] && [ -d "$p" ]; then C_SEV=2; C_MOTIVO="es un directorio de primer nivel del home"; return; fi ;;
    /tmp) C_SEV=2; C_MOTIVO="es /tmp entero"; return ;;
    /tmp/*)
      rel="${p#/tmp/}"
      if [ "${rel%%/*}" = "claude-$UID" ]; then
        prof="${rel//[!\/]/}"
        if [ "${#prof}" -le 2 ]; then
          C_SEV=2; C_FIND_OK=0; C_MOTIVO="es el área de trabajo de las sesiones de Claude (/tmp/claude-$UID hasta el nivel de sesión)"; return
        fi
      fi ;;
    /var/tmp/* | /dev/shm/* | "/run/user/$UID"/*) ;;
    *) C_SEV=2; C_FIND_OK=0; C_MOTIVO="está fuera del home y de /tmp"; return ;;
  esac
  if [[ "/$p/" == */.git/* ]] && [[ "${p##*/}" != *.lock ]]; then
    C_SEV=1; C_MOTIVO="está en .git: es el historial del repo"; return
  fi
  if [[ "/$p/" == */.husky/* ]] && [[ "/$p/" != */.husky/_/* ]]; then
    C_SEV=1; C_MOTIVO="son los hooks de git del repo (.husky)"; return
  fi
  if [ -d "$p/.git" ] && [ ! -L "$p/.git" ] && ! en_scratchpad "$p"; then
    C_SEV=1; C_MOTIVO="es la raíz de un checkout principal (tiene carpeta .git)"; return
  fi
  case "$CWD0/" in
    "$p"/*) C_SEV=1; C_MOTIVO="contiene el directorio de trabajo ($CWD0)"; return ;;
  esac
}

find_con_filtro_ok() { [ "$MODO" = find ] && [ "$FILTRO" = 1 ] && [ "$C_FIND_OK" = 1 ]; }

decidir() { # <orden> <ruta>
  [ "$C_SEV" -gt 0 ] || return 0
  find_con_filtro_ok && return 0
  bloquear "\`$1\` sobre $2: $C_MOTIVO."
}

revisar_glob() { # <orden> <patrón con ruta>
  local orden="$1" t="$2" pre base comp m total=0
  comp="${t##*/}"
  [[ "$comp" =~ ^[*?.]+$ ]] && [[ "$comp" == *[*?]* ]] && total=1
  if ! absoluta "$t"; then
    [ "$total" = 1 ] && bloquear "\`$orden\` con el glob \`$t\` en un directorio desconocido (un cd anterior no se pudo resolver)."
    return 0
  fi
  pre="${ABS%%[*?[]*}"; base="${pre%/*}"; [ -n "$base" ] || base=/
  comp="${ABS#"$base"/}"
  if [[ "$comp" == */* ]]; then
    # Glob en un tramo intermedio: no se expande (puede ser enorme). Lo que
    # alcanza está al menos dos niveles bajo la base: sólo importa si la base está
    # fuera, es /tmp ante claude-<uid>, o el patrón pasa por .git/.husky.
    clasificar "$base"
    if [ "$C_SEV" -gt 0 ] && [ "$C_FIND_OK" = 0 ] && [[ "$base/" != "$HOME/"* ]] && [[ "$base/" != /tmp/* ]]; then
      bloquear "\`$orden\` con el glob \`$t\` dentro de $base, que $C_MOTIVO."
    fi
    # shellcheck disable=SC2053  # el componente es un glob y se compara como patrón
    if [ "$base" = /tmp ] && [[ "claude-$UID" == ${comp%%/*} ]]; then
      bloquear "\`$orden\` con el glob \`$t\` alcanza /tmp/claude-$UID, el área de trabajo de las sesiones de Claude."
    fi
    if [[ "/$base/$comp/" =~ /\.(git|husky)/ ]] && ! { [ "$MODO" = find ] && [ "$FILTRO" = 1 ]; }; then
      bloquear "\`$orden\` con el glob \`$t\` pasa por .git o .husky."
    fi
    return 0
  fi
  if [ "$total" = 1 ]; then
    clasificar "$base"
    [ "$C_SEV" -gt 0 ] && bloquear "\`$orden\` con el glob \`$t\` vacía $base, que $C_MOTIVO."
  fi
  set +f
  while IFS= read -r m; do
    [ -n "$m" ] || continue
    absoluta "$m" || continue
    clasificar "$ABS"; decidir "$orden" "$ABS (por el glob $t)"
  done < <(compgen -G "$ABS" 2>/dev/null | head -n 500)
  set -f
}

revisar_objetivo() { # <orden> <palabra> <banderas>
  local orden="$1" w="$2" f="$3" t resto pre alt suf a nm valor
  local -a valores
  for nm in "${!LISTAS[@]}"; do
    if [[ "$w" == *$'\002'"$nm"$'\003'* ]]; then
      IFS=$'\037' read -r -a valores <<<"${LISTAS[$nm]}"
      for valor in "${valores[@]}"; do
        revisar_objetivo "$orden" "${w//$'\002'"$nm"$'\003'/"$valor"}" "$f"
      done
      return 0
    fi
  done
  resolver "$w"; t="$R"
  if [ "$R_DESC" = 1 ]; then
    resto="${t//[$'\001\004']/}"
    if [ "$R_VACIO" = 1 ] && [ -n "$resto" ] && [[ "$resto" =~ ^[/*?.]+$ ]]; then
      bloquear "\`$orden\` sobre \`${t//[$'\001\004']/<desconocido>}\`: si la variable está vacía, el destino es \`$resto\`." \
        "Usa \${VAR:?} para que el shell aborte si está vacía, o escribe la ruta literal."
    fi
    if [[ "/$resto/" == */.git/* ]] && [[ "${resto##*/}" != *.lock ]]; then
      bloquear "\`$orden\` sobre \`${t//[$'\001\004']/<desconocido>}\`: está en .git."
    fi
    return 0
  fi
  if [[ "$f" == *b* ]] && [[ "$t" =~ ^([^{]*)\{([^{}]*,[^{}]*)\}(.*)$ ]]; then
    pre="${BASH_REMATCH[1]}"; alt="${BASH_REMATCH[2]}"; suf="${BASH_REMATCH[3]}"
    local IFS=,
    for a in $alt; do revisar_objetivo "$orden" "$pre$a$suf" "$f"; done
    return 0
  fi
  if [[ "$f" == *g* ]] && [[ "$t" == *[*?[]* ]]; then
    revisar_glob "$orden" "$t"; return 0
  fi
  if ! absoluta "$t"; then
    if [[ "$t" =~ ^[./]+$ ]] || [[ "/$t/" == */.git/* ]]; then
      bloquear "\`$orden\` sobre \`$t\` en un directorio desconocido (un cd anterior no se pudo resolver)."
    fi
    return 0
  fi
  # unlink sobre un enlace del scratchpad sólo quita el enlace: su destino no se
  # toca ni se mira. Fuera del scratchpad se evalúa como cualquier otra ruta.
  if [ "$orden" = unlink ] && [ -L "$ABS" ] && en_scratchpad "$ABS" enlace; then
    return 0
  fi
  clasificar "$ABS"; decidir "$orden" "$ABS"
}

evaluar_rm() {
  local j fin_ops=0 w
  MODO="rm"; FILTRO=0
  for ((j = $1 + 1; j < ${#A[@]}; j++)); do
    w="${A[j]}"
    if [ "$fin_ops" = 0 ] && [ "$w" = -- ]; then fin_ops=1; continue; fi
    if [ "$fin_ops" = 0 ] && [[ "$w" == -?* ]]; then continue; fi
    vencido && sin_presupuesto "el análisis pasó de 2,5 s"
    revisar_objetivo "${A[$1]##*/}" "$w" "${F[j]}"
  done
}

evaluar_find() {
  local j k w borra=0 inicio
  local -a inicios=()
  FILTRO=0; MODO="find"
  j=$(($1 + 1))
  while [ "$j" -lt "${#A[@]}" ]; do
    case "${A[j]}" in -H | -L | -P) j=$((j + 1)) ;; -D | -O*) j=$((j + 2)) ;; *) break ;; esac
  done
  while [ "$j" -lt "${#A[@]}" ] && [[ "${A[j]}" != -* ]] && [ "${A[j]}" != '!' ] && [ "${A[j]}" != '(' ]; do
    inicios+=("$j"); j=$((j + 1))
  done
  # shellcheck disable=SC2167  # ver el bucle interno de -exec
  for ((k = j; k < ${#A[@]}; k++)); do
    w="${A[k]}"
    case "$w" in
      -delete) borra=1 ;;
      -exec | -execdir | -ok | -okdir)
        # shellcheck disable=SC2165,SC2167  # el bucle interno avanza k a propósito: el externo sigue tras el ';'
        for ((k = k + 1; k < ${#A[@]}; k++)); do
          { [ "${A[k]}" = ';' ] || [ "${A[k]}" = + ]; } && break
          case "${A[k]##*/}" in rm | rmdir | unlink | shred) borra=1 ;; esac
          [[ "${A[k]}" =~ (^|[^[:alnum:]_])rm[[:space:]] ]] && borra=1
        done ;;
      -name | -iname | -path | -ipath | -wholename | -iwholename | -regex | -iregex | -newer* | -mtime | -mmin | -atime | -amin | -ctime | -cmin | -size | -empty | -user | -group | -perm | -links | -inum | -samefile | -lname | -ilname)
        FILTRO=1 ;;
    esac
  done
  [ "$borra" = 1 ] || return 0
  [ "${#inicios[@]}" -gt 0 ] || revisar_objetivo "find -delete" . ""
  for inicio in "${inicios[@]+"${inicios[@]}"}"; do
    revisar_objetivo "find -delete" "${A[inicio]}" "${F[inicio]}"
  done
}

tipo_checkout() { # main, worktree o nada
  local r
  r="$(raiz_repo "$1")" || { echo nada; return; }
  if [ -d "$r/.git" ] && [ ! -L "$r/.git" ]; then echo main; else echo worktree; fi
}

con_plazo() {
  if command -v timeout >/dev/null 2>&1; then timeout -k 1 3 "$@"
  elif command -v gtimeout >/dev/null 2>&1; then gtimeout -k 1 3 "$@"
  else "$@"; fi
}

# es_prefijo <palabra> <opción> <mínimo>: git acepta abreviaturas únicas.
es_prefijo() { [ "${#1}" -ge "$3" ] && [ "${2#"$1"}" != "$2" ]; }
es_hookspath() { local b; b="$(printf '%s' "$1" | tr '[:upper:]' '[:lower:]')"; [[ "$b" == core.hookspath* ]]; }

FORZADO="Usa --force-with-lease, que no pisa trabajo ajeno."

# toma_valor <sub> <opción>: la opción se come la palabra siguiente en ESE
# subcomando. -s es --signoff en commit y cherry-pick (sin valor) y --strategy en
# merge/rebase/pull; tratarlo igual en todos dejaba pasar `git commit -s --no-verify`.
toma_valor() {
  case "$1:$2" in
    commit:-m | commit:-F | commit:-C | commit:-c | commit:-t) return 0 ;;
    commit:--message | commit:--file | commit:--template | commit:--author | commit:--date) return 0 ;;
    commit:--reuse-message | commit:--reedit-message | commit:--fixup | commit:--squash) return 0 ;;
    commit:--cleanup | commit:--trailer | commit:--pathspec-from-file) return 0 ;;
    push:-o | push:--push-option | push:--repo | push:--receive-pack | push:--exec) return 0 ;;
    merge:-m | merge:-F | merge:-s | merge:-X | merge:--message | merge:--file) return 0 ;;
    merge:--strategy | merge:--strategy-option | merge:--into-name) return 0 ;;
    rebase:-s | rebase:-X | rebase:-x | rebase:--onto | rebase:--exec) return 0 ;;
    rebase:--strategy | rebase:--strategy-option) return 0 ;;
    pull:-s | pull:-X | pull:--strategy | pull:--strategy-option) return 0 ;;
    cherry-pick:-m | cherry-pick:-X | cherry-pick:--mainline | cherry-pick:--strategy | cherry-pick:--strategy-option) return 0 ;;
    revert:-m | revert:-X | revert:--mainline | revert:--strategy | revert:--strategy-option) return 0 ;;
    am:--patch-format | am:--directory | am:--exclude | am:--include) return 0 ;;
  esac
  return 1
}

# La misma línea escribe configuración: un alias inexistente al revisar puede
# existir cuando git llegue a esa palabra.
ESCRIBE_CONFIG='config[^;&|]*[[:space:]](alias|include)|\.git/config|gitconfig|GIT_CONFIG'
ALIAS_MSG="Un alias ejecuta la orden sin nombrarla. Escribe el comando git completo."
clave_c() { printf '%s' "${1%%=*}" | tr '[:upper:]' '[:lower:]'; }
# Claves de -c / --config-env cuyo efecto no se ve en la línea: un alias o un
# archivo de configuración incluido (que puede traer alias o core.hooksPath).
oculta() { case "$(clave_c "$1")" in alias.* | include.path | includeif.*) return 0 ;; esac; return 1; }
vetar_c() { # <clave=valor> de -c
  local b; b="$(clave_c "$1")"
  case "$b" in
    include.path | includeif.*)
      bloquear "git -c $1: incluye otro archivo de configuración, que puede definir alias o core.hooksPath sin verse." "$ALIAS_MSG" ;;
    alias.*)
      # Ningún alias en línea: un subcomando literal también ejecuta cosas
      # (submodule foreach, rebase -x, bisect run, config, -c anidado).
      bloquear "git -c $1: define un alias en línea." "$ALIAS_MSG" ;;
  esac
  return 0
}
# Órdenes internas: git las resuelve primero y nunca como alias. Se piden a git
# una vez por comando; si no responde, no se sabe qué es cada orden y se bloquea.
BUILTINS=""
es_builtin() {
  if [ -z "$BUILTINS" ]; then
    BUILTINS="$(con_plazo git --list-cmds=builtins 2>/dev/null)"
    [ -n "$BUILTINS" ] || bloquear "git $1: git no listó sus órdenes internas; no se sabe si \`$1\` es un alias." "$ALIAS_MSG"
    BUILTINS=" $(printf '%s' "$BUILTINS" | tr '\n' ' ') "
  fi
  [[ "$BUILTINS" == *" $1 "* ]]
}
# Un externo (git-lfs) también tiene prioridad sobre el alias.
es_externo() {
  local ep
  command -v "git-$1" >/dev/null 2>&1 && return 0
  ep="$(con_plazo git --exec-path 2>/dev/null)" && [ -n "$ep" ] && [ -x "$ep/git-$1" ]
}
# expandir_alias <sub> <dir> <desconocido> <args…>: analiza la expansión con el
# mismo analizador. No resolverlo (git colgado, falla o repo desconocido) bloquea.
expandir_alias() {
  local sub="$1" adir="$2" adesc="$3" exp rc resto="" guardado
  shift 3
  case "$sub" in '' | -*) return 0 ;; esac
  # Las que este hook evalúa son internas: no hace falta preguntarle a git.
  case "$sub" in commit | push | merge | rebase | am | cherry-pick | revert | pull | config | clean | reset | stash) return 0 ;; esac
  [[ "$sub" =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]] || bloquear "git $sub: la orden no es un nombre simple; no se sabe qué ejecuta." "$ALIAS_MSG"
  es_builtin "$sub" && return 0
  es_externo "$sub" && return 0
  [ "$adesc" = 1 ] && bloquear "git $sub en un repo que no se pudo resolver: no se sabe si es un alias ni qué ejecuta." "$ALIAS_MSG"
  exp="$(con_plazo git -C "$adir" config --get "alias.$sub" 2>/dev/null)"; rc=$?
  case "$rc" in
    0) ;;
    1)
      coincide "$ESCRIBE_CONFIG" "$RAW" && bloquear "git $sub: no es un alias al revisarlo, pero la misma línea escribe configuración de git." "$ALIAS_MSG"
      return 0 ;;
    *) bloquear "git $sub: no se pudo resolver si es un alias (git salió con $rc)." "$ALIAS_MSG" ;;
  esac
  [ "$#" -gt 0 ] && resto="$(printf ' %q' "$@")"
  guardado="$CWD"; CWD="$adir"
  if [[ "$exp" == '!'* ]]; then analizar "${exp#!}$resto" $((PROF + 1))
  else analizar "git $exp$resto" $((PROF + 1)); fi
  CWD="$guardado"
}

evaluar_git() {
  local j k w dir="$CWD" desconocido=0 sub guardado c x=0 seco=0 duro=0 rc simple=1 previo=0 clave=0 valor
  [ -n "$dir" ] || desconocido=1
  j=$(($1 + 1))
  while [ "$j" -lt "${#A[@]}" ]; do
    w="${A[j]}"
    case "$w" in
      -C)
        resolver "${A[j + 1]:-}"
        if [ "$R_DESC" = 1 ]; then desconocido=1
        else
          guardado="$CWD"; CWD="$dir"
          if absoluta "$R"; then dir="$ABS"; desconocido=0; else desconocido=1; fi
          CWD="$guardado"
        fi
        j=$((j + 2)) ;;
      --config-env)
        oculta "${A[j + 1]:-}" && bloquear "git --config-env ${A[j + 1]}: un alias o un include cuyo valor viene de una variable no se puede revisar." "$ALIAS_MSG"
        if es_hookspath "${A[j + 1]:-}"; then
          resolver "${A[j + 1]#*=}"
          hookspath_del_repo "$R" || bloquear "git $w ${A[j + 1]}: cambia core.hooksPath y se salta los hooks." "$HOOKS_GIT"
        fi
        j=$((j + 2)) ;;
      -c)
        vetar_c "${A[j + 1]:-}"
        if es_hookspath "${A[j + 1]:-}"; then
          resolver "${A[j + 1]#*=}"
          hookspath_del_repo "$R" || bloquear "git $w ${A[j + 1]}: cambia core.hooksPath y se salta los hooks." "$HOOKS_GIT"
        fi
        j=$((j + 2)) ;;
      -c* | --config-env=*)
        valor="${w#-c}"; valor="${valor#--config-env=}"
        if [[ "$w" == --config-env=* ]]; then
          oculta "$valor" && bloquear "git $w: un alias o un include cuyo valor viene de una variable no se puede revisar." "$ALIAS_MSG"
        else vetar_c "$valor"; fi
        if es_hookspath "$valor"; then
          resolver "${valor#*=}"
          hookspath_del_repo "$R" || bloquear "git $w: cambia core.hooksPath y se salta los hooks." "$HOOKS_GIT"
        fi
        j=$((j + 1)) ;;
      --namespace | --exec-path) j=$((j + 2)) ;;
      --git-dir | --work-tree) desconocido=1; j=$((j + 2)) ;;
      --git-dir=* | --work-tree=*) desconocido=1; j=$((j + 1)) ;;
      -*) j=$((j + 1)) ;;
      *) break ;;
    esac
  done
  sub="${A[j]:-}"
  expandir_alias "$sub" "$dir" "$desconocido" "${A[@]:j+1}"
  if corre_hooks "$sub"; then
    { [ "$ENV_SALTA" = 1 ] || [ "$SALTA_PREFIJO" = 1 ]; } && bloquear "git $sub con HUSKY=0, SKIP= o GIT_CONFIG_* de core.hooksPath: se salta los hooks de git." "$HOOKS_GIT"
    valor=0
    for w in "${A[@]:j+1}"; do
      if [ "$valor" = 1 ]; then valor=0; continue; fi
      [ "$w" = -- ] && break
      if toma_valor "$sub" "$w"; then valor=1; continue; fi
      [[ "$w" == --* ]] && es_prefijo "$w" --no-verify 6 && bloquear "git $sub $w: se salta los hooks de git." "$HOOKS_GIT"
    done
  fi
  case "$sub" in
    commit)
      for ((j = j + 1; j < ${#A[@]}; j++)); do
        w="${A[j]}"
        case "$w" in
          -m | -F | -C | -c | -t | --message | --file | --reuse-message | --reedit-message | --template | --author | --date | --fixup | --squash | --cleanup | --trailer | --pathspec-from-file) j=$((j + 1)) ;;
          --) break ;;
          --*) ;;
          -*) c="${w%%[mFCctuS]*}"; [[ "$c" == *n* ]] && bloquear "git commit $w (-n es --no-verify): se salta los hooks de git." "$HOOKS_GIT" ;;
        esac
      done ;;
    push)
      for ((j = j + 1; j < ${#A[@]}; j++)); do
        w="${A[j]}"
        case "$w" in
          --force-with-lease* | --force-if-includes | --no-force*) ;;
          --force | --force=*) bloquear "push forzado (\`$w\`): reescribe la rama remota." "$FORZADO" ;;
          -o | --push-option | --repo | --receive-pack | --exec) j=$((j + 1)) ;;
          --*) es_prefijo "$w" --mirror 4 && bloquear "push forzado (\`$w\`, --mirror): reescribe el remoto entero." "$FORZADO" ;;
          -*) c="${w%%o*}"; [[ "$c" == *f* ]] && bloquear "push forzado (\`$w\`): reescribe la rama remota." "$FORZADO" ;;
          +*) bloquear "push forzado (refspec \`$w\`): reescribe la rama remota." "$FORZADO" ;;
        esac
      done ;;
    config)
      for ((k = j + 1; k < ${#A[@]}; k++)); do
        w="${A[k]}"
        if [ "$clave" = 1 ]; then
          resolver "$w"
          hookspath_del_repo "$R" || bloquear "git config core.hooksPath $w: se salta los hooks de git." "$HOOKS_GIT"
          clave=2; continue
        fi
        [ "$clave" = 0 ] && es_hookspath "$w" && clave=1
        case "$w" in --unset* | --replace-all | --add | set | unset) previo=1 ;; esac
      done
      [ "$clave" = 1 ] && [ "$previo" = 1 ] && bloquear "git config que cambia core.hooksPath: se salta los hooks de git." "$HOOKS_GIT" ;;
    clean)
      for ((j = j + 1; j < ${#A[@]}; j++)); do
        w="${A[j]}"
        case "$w" in
          -e | --exclude) j=$((j + 1)) ;;
          --*) es_prefijo "$w" --dry-run 4 && seco=1 ;;
          -*) [[ "$w" == *[xX]* ]] && x=1; [[ "$w" == *n* ]] && seco=1 ;;
        esac
      done
      [ "$x" = 1 ] && [ "$seco" = 0 ] || return 0
      [ "$desconocido" = 1 ] && bloquear "git clean -x en un repo que no se pudo resolver." "Usa git -C <ruta> clean con una ruta literal."
      if [ "$(tipo_checkout "$dir")" = main ]; then
        bloquear "git clean con -x/-X en el checkout principal $dir: borra los .env y todo lo ignorado." "Quita -x, o hazlo en un worktree."
      fi ;;
    reset)
      for w in "${A[@]:j+1}"; do es_prefijo "$w" --hard 3 && duro=1; done
      [ "$duro" = 1 ] || return 0
      [ "$desconocido" = 1 ] && bloquear "git reset --hard en un repo que no se pudo resolver." "Usa git -C <ruta> reset --hard con una ruta literal."
      case "$STASH" in *" $dir "*) return 0 ;; esac
      con_plazo git -C "$dir" diff --quiet HEAD >/dev/null 2>&1; rc=$?
      case "$rc" in
        0) ;;
        1) bloquear "git reset --hard en $dir, que tiene cambios versionados sin commitear: se perderían." "Haz commit o git stash primero." ;;
        124 | 137) respaldo "$RAW" "git no respondió en 3 s" ;;
        *) bloquear "git reset --hard: no se pudo verificar el estado de $dir (git salió con $rc)." "Usa git -C <ruta> reset --hard con la ruta de un repo que exista." ;;
      esac ;;
    stash)
      # Sólo un stash de TODO (sin rutas, --staged, -p ni --keep-index) deja el árbol limpio.
      case "${A[j + 1]:-push}" in
        push | save | -*)
          for w in "${A[@]:j+1}"; do
            if [ "$previo" = 1 ]; then previo=0; continue; fi
            case "$w" in
              push | save | -q | --quiet | -u | --include-untracked | -a | --all) ;;
              -m | --message) previo=1 ;;
              *) simple=0 ;;
            esac
          done
          [ "$simple" = 1 ] && [ "$desconocido" = 0 ] && STASH="$STASH$dir " ;;
        pop | apply) STASH="${STASH// $dir / }" ;;
      esac ;;
  esac
}

evaluar_cd() {
  local j=$(($1 + 1)) d anterior="$CWD"
  while [ "$j" -lt "${#A[@]}" ] && [[ "${A[j]}" == -[LPe@]* ]]; do j=$((j + 1)); done
  [ "${A[j]:-}" = -- ] && j=$((j + 1))
  if [ "$j" -ge "${#A[@]}" ]; then CWD="$HOME"; OLDCWD="$anterior"; return; fi
  d="${A[j]}"
  if [ "$d" = - ]; then CWD="$OLDCWD"; OLDCWD="$anterior"; return; fi
  resolver "$d"
  [[ "/$R/" == */../* ]] && CD_DOTDOT=1
  OLDCWD="$anterior"
  if [ "$R_DESC" = 1 ] || [[ "${F[j]}" == *g* ]]; then CWD=""; return; fi
  if absoluta "$R" && { [ -d "$ABS" ] || [ "$ABS" = "$MKTEMP_DIR" ]; }; then CWD="$ABS"; else CWD=""; fi
}

# Un shell sin -c ni script lee stdin: sus heredocs y su tubería son código.
evaluar_shell() {
  local j=$(($1 + 1)) con_c=0 con_s=0 guardado
  while [ "$j" -lt "${#A[@]}" ]; do
    case "${A[j]}" in
      -o | +o | -O | +O | --rcfile | --init-file) j=$((j + 2)) ;;
      --) j=$((j + 1)); break ;;
      --*) j=$((j + 1)) ;;
      -* | +*) [[ "${A[j]}" == -*c* ]] && con_c=1; [[ "${A[j]}" == -*s* ]] && con_s=1; j=$((j + 1)) ;;
      *) break ;;
    esac
  done
  if [ "$con_c" = 1 ] && [ "$j" -lt "${#A[@]}" ]; then
    guardado="$CWD"
    analizar "${A[j]}" $((PROF + 1))
    CWD="$guardado"
  elif [ "$con_s" = 1 ] || [ "$j" -ge "${#A[@]}" ] || [ "${A[j]}" = /dev/stdin ] || [ "${A[j]}" = - ]; then
    PIPE_SHELL=1; LECTORES=$((LECTORES + 1))
  fi
}

asignar() { # <NOMBRE=valor> <banderas>
  local nombre="${1%%=*}"
  unset "LISTAS[$nombre]"
  resolver "${1#*=}"
  if [ "$R_DESC" = 0 ] && [[ "$2" != *g* ]]; then VARS[$nombre]="$R"; else unset "VARS[$nombre]"; fi
}

salta_hooks() { # <NOMBRE=valor>
  case "$1" in HUSKY=0 | SKIP=*) return 0 ;; GIT_CONFIG_*) es_hookspath_en "$1" && return 0 ;; esac
  return 1
}
es_hookspath_en() { local b; b="$(printf '%s' "$1" | tr '[:upper:]' '[:lower:]')"; [[ "$b" == *core.hookspath* ]]; }
# Un core.hooksPath que apunta a un directorio del propio repo (lo que pone su
# instalador, p. ej. .husky) no se salta nada; /dev/null, absolutos o .. sí.
hookspath_del_repo() { # <valor>
  local v="$1" r
  case "$v" in '' | /* | *..* | *$'\001'*) return 1 ;; esac
  r="$(raiz_repo "${CWD:-/}")" || return 1
  [ -d "$r/$v" ]
}
corre_hooks() { case "$1" in commit | push | merge | rebase | am | cherry-pick | revert | pull) return 0 ;; esac; return 1; }

# Un HUSKY=0 delante de un comando que no es git sólo vale para ese comando (y lo
# que lance dentro, p. ej. bash -c): al terminar el tramo se restaura.
tramo() {
  local env_t="$ENV_SALTA" pt_t="$PREFIJO_TEMP"
  PREFIJO_TEMP=0; tramo_
  [ "$PREFIJO_TEMP" = 1 ] && ENV_SALTA="$env_t"
  PREFIJO_TEMP="$pt_t"; return 0
}
tramo_() {
  local n="${#palabras[@]}" k i=0 base salta=0
  [ "$n" -gt 0 ] || return 0
  local -a A=() F=()
  for ((k = 0; k < n; k++)); do
    case "${banderas[k]}" in
      rH:*) PIPE_HD="$PIPE_HD ${banderas[k]#rH:}"; continue ;;
      r) [[ "${palabras[k]}" =~ \&[0-9]*-?$ ]] || k=$((k + 1)); continue ;;
    esac
    A+=("${palabras[k]}"); F+=("${banderas[k]}")
  done
  n="${#A[@]}"
  while [ "$i" -lt "$n" ] && [[ "${A[i]}" =~ ^[A-Za-z_][A-Za-z0-9_]*= ]]; do
    salta_hooks "${A[i]}" && salta=1
    i=$((i + 1))
  done
  if [ "$i" -eq "$n" ]; then
    for ((k = 0; k < n; k++)); do asignar "${A[k]}" "${F[k]}"; done
    [ "$EXPORTA_TODO" = 1 ] && [ "$salta" = 1 ] && ENV_SALTA=1
    return 0
  fi
  if [ "${A[i]}" = for ] && [ "${A[i + 2]:-}" = in ]; then
    local lista="" sep=""
    for ((k = i + 3; k < n; k++)); do lista="$lista$sep${A[k]}"; sep=$'\037'; done
    [ -n "$lista" ] && LISTAS[${A[i + 1]}]="$lista"
    return 0
  fi
  while [ "$i" -lt "$n" ]; do
    base="${A[i]##*/}"
    case "$base" in
      sudo | doas)
        i=$((i + 1))
        while [ "$i" -lt "$n" ] && [[ "${A[i]}" == -* ]]; do
          case "${A[i]}" in
            -u | -g | -C | -h | -p | -U | -r | -t | -D | -R | -T | --user | --group | --chdir | --host | --prompt | --other-user | --role | --type | --chroot | --close-from | --command-timeout) i=$((i + 2)) ;;
            --) i=$((i + 1)); break ;;
            *) i=$((i + 1)) ;;
          esac
        done ;;
      command)
        i=$((i + 1))
        while [ "$i" -lt "$n" ] && [[ "${A[i]}" == -* ]]; do
          case "${A[i]}" in -v | -V) return 0 ;; *) i=$((i + 1)) ;; esac
        done ;;
      exec)
        i=$((i + 1))
        while [ "$i" -lt "$n" ] && [[ "${A[i]}" == -* ]]; do
          case "${A[i]}" in -a) i=$((i + 2)) ;; *) i=$((i + 1)) ;; esac
        done ;;
      time | builtin | nohup | setsid | coproc)
        i=$((i + 1))
        while [ "$i" -lt "$n" ] && [[ "${A[i]}" == -* ]]; do i=$((i + 1)); done ;;
      nice | ionice | stdbuf)
        i=$((i + 1))
        while [ "$i" -lt "$n" ] && [[ "${A[i]}" == -* ]]; do
          case "${A[i]}" in -n | -c | -p | -i | -o | -e | --adjustment | --class | --classdata) i=$((i + 2)) ;; *) i=$((i + 1)) ;; esac
        done ;;
      chrt)
        i=$((i + 1))
        while [ "$i" -lt "$n" ] && [[ "${A[i]}" == -* ]]; do
          case "${A[i]}" in -p | --pid) return 0 ;; -T | -P | -D | --sched-runtime | --sched-period | --sched-deadline) i=$((i + 2)) ;; *) i=$((i + 1)) ;; esac
        done
        [[ "${A[i]:-}" =~ ^[0-9]+$ ]] && i=$((i + 1)) ;;
      flock)
        i=$((i + 1))
        while [ "$i" -lt "$n" ] && [[ "${A[i]}" == -* ]]; do
          case "${A[i]}" in
            -c | --command) analizar "${A[i + 1]:-}" $((PROF + 1)); return 0 ;;
            -w | --timeout | -E | --conflict-exit-code) i=$((i + 2)) ;;
            *) i=$((i + 1)) ;;
          esac
        done
        i=$((i + 1))
        if [ "${A[i]:-}" = -c ] || [ "${A[i]:-}" = --command ]; then analizar "${A[i + 1]:-}" $((PROF + 1)); return 0; fi ;;
      env)
        i=$((i + 1))
        while [ "$i" -lt "$n" ] && { [[ "${A[i]}" == -* ]] || [[ "${A[i]}" =~ ^[A-Za-z_][A-Za-z0-9_]*= ]]; }; do
          salta_hooks "${A[i]}" && salta=1
          case "${A[i]}" in
            -S | --split-string) analizar "${A[*]:i+1}" $((PROF + 1)); return 0 ;;
            -S* | --split-string=*) local cadena="${A[i]#-S}"; cadena="${cadena#--split-string=}"; analizar "$cadena ${A[*]:i+1}" $((PROF + 1)); return 0 ;;
            -u | -C | --unset | --chdir) i=$((i + 2)) ;;
            *) i=$((i + 1)) ;;
          esac
        done ;;
      timeout)
        i=$((i + 1))
        while [ "$i" -lt "$n" ] && [[ "${A[i]}" == -* ]]; do
          case "${A[i]}" in -s | -k | --signal | --kill-after) i=$((i + 2)) ;; *) i=$((i + 1)) ;; esac
        done
        i=$((i + 1)) ;;
      export | declare | typeset | local | readonly)
        local exporta=0
        [ "$base" = export ] && exporta=1
        for ((k = i + 1; k < n; k++)); do
          [[ "${A[k]}" == -*x* ]] && exporta=1
          if [[ "${A[k]}" =~ ^[A-Za-z_][A-Za-z0-9_]*= ]]; then
            asignar "${A[k]}" "${F[k]}"
            [ "$exporta" = 1 ] && salta_hooks "${A[k]}" && ENV_SALTA=1
          fi
        done
        return 0 ;;
      set)
        for ((k = i + 1; k < n; k++)); do
          case "${A[k]}" in -*a*) EXPORTA_TODO=1 ;; +*a*) EXPORTA_TODO=0 ;; esac
          [ "${A[k]}" = allexport ] && EXPORTA_TODO=1
        done
        return 0 ;;
      '!' | '{' | '}' | then | do | done | else | elif | if | while | until | fi) i=$((i + 1)) ;;
      *) break ;;
    esac
  done
  [ "$i" -lt "$n" ] || return 0
  resolver "${A[i]}"; base="${R##*/}"
  SALTA_PREFIJO=0
  if [ "$salta" = 1 ]; then
    if [ "$base" = git ]; then SALTA_PREFIJO=1; else ENV_SALTA=1; PREFIJO_TEMP=1; fi
  fi
  case "$base" in
    source | .)
      case "${A[i + 1]:-}" in /dev/stdin | - | '') PIPE_SHELL=1; LECTORES=$((LECTORES + 1)) ;; esac ;;
    rm | rmdir | unlink) evaluar_rm "$i" ;;
    find) evaluar_find "$i" ;;
    git) evaluar_git "$i" ;;
    cd | pushd) evaluar_cd "$i" ;;
    popd) CWD="" ;;
    bash | sh | zsh | dash | ksh) evaluar_shell "$i" ;;
    su)
      for ((k = i + 1; k < n; k++)); do
        case "${A[k]}" in
          -c | --command) analizar "${A[k + 1]:-}" $((PROF + 1)); return 0 ;;
          --command=*) analizar "${A[k]#--command=}" $((PROF + 1)); return 0 ;;
        esac
      done ;;
    eval) analizar "${A[*]:i+1}" $((PROF + 1)) ;;
  esac
}

cerrar_tubo() {
  local k
  if [ "$PIPE_SHELL" = 1 ] || [ "$FORZAR_HD" = 1 ]; then for k in $PIPE_HD; do HD_CODIGO[$k]=1; done; fi
  PIPE_SHELL=0; PIPE_HD=""
}

analizar() { # <texto> <profundidad>
  local texto="$1" PROF="$2" r t v f cuenta=0
  # Más de 4 niveles no se analizan: falla cerrado sobre cualquier texto, porque
  # lo que esconde puede no parecerse a ninguna señal (`git push --force`).
  if [ "$PROF" -gt 4 ]; then
    if [[ "$texto" =~ [^[:space:]] ]]; then
      bloquear "anidamiento de más de 4 niveles: no se analiza." "Reescríbelo sin tantas capas de bash -c, eval o sustituciones."
    fi
    return 0
  fi
  local -a recs=() palabras=() banderas=() subs=() pila=()
  mapfile -t -d $'\036' recs < <(LC_ALL=C TK_CMD="$texto" awk "$AWK_TK" 2>/dev/null)
  if [ "${#recs[@]}" -eq 0 ]; then
    [[ "$texto" =~ [^[:space:]] ]] && respaldo "$texto" "el tokenizador no devolvió nada"
    return 0
  fi
  [ "${#recs[@]}" -le 4000 ] || sin_presupuesto "más de 4000 palabras"
  local lectores_antes="$LECTORES"
  local -a subs_p=()
  for r in "${recs[@]}"; do
    cuenta=$((cuenta + 1))
    if [ $((cuenta % 200)) = 0 ] && vencido; then sin_presupuesto "el análisis pasó de 2,5 s"; fi
    IFS=$'\037' read -r -d '' t v f <<<"$r"; f="${f%$'\n'}"
    case "$t" in
      W) palabras+=("$v"); banderas+=("$f") ;;
      S)
        tramo; palabras=(); banderas=()
        [ "$v" = "|" ] || cerrar_tubo
        [ "$v" = "&&" ] || [ "$v" = "|" ] || STASH=" " ;;
      O) tramo; palabras=(); banderas=(); cerrar_tubo; pila+=("$CWD") ;;
      C)
        tramo; palabras=(); banderas=(); cerrar_tubo
        if [ "${#pila[@]}" -gt 0 ]; then CWD="${pila[${#pila[@]}-1]}"; unset 'pila[${#pila[@]}-1]'; fi ;;
      X) if [ "$f" = p ]; then subs_p+=("$v"); else subs+=("$v"); fi ;;
      H)
        tramo; palabras=(); banderas=(); cerrar_tubo
        if [ -n "${HD_CODIGO[$f]+x}" ]; then
          local guardado_hd="$CWD"
          analizar "$v" $((PROF + 1)); CWD="$guardado_hd"
        fi ;;
      E) respaldo "$texto" "$v"; return 0 ;;
      *) respaldo "$texto" "registro inesperado del tokenizador"; return 0 ;;
    esac
  done
  tramo; palabras=(); banderas=(); cerrar_tubo
  # Pasadas 60 sustituciones se juzgan por su texto (respaldo); el nivel de
  # arriba ya se analizó entero. Un shell que lee stdin hace código los
  # heredocs de sus <(…).
  local guardado="$CWD" sub forzado="$FORZAR_HD"
  [ "$LECTORES" = "$lectores_antes" ] || FORZAR_HD=1
  local sobrantes=""
  for sub in "${subs_p[@]+"${subs_p[@]}"}"; do sub_analizar "$sub"; done
  FORZAR_HD="$forzado"
  for sub in "${subs[@]+"${subs[@]}"}"; do sub_analizar "$sub"; done
  [ -z "$sobrantes" ] || respaldo "$sobrantes" "más de 60 sustituciones"
  return 0
}
sub_analizar() {
  NSUBS=$((NSUBS + 1))
  if [ "$NSUBS" -gt 60 ]; then sobrantes+="$1"$'\n'; return 0; fi
  analizar "$1" $((PROF + 1)); CWD="$guardado"
}

analizar "$cmd" 0
exit 0
