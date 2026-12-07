#!/usr/bin/env bash
# PreToolUse hook (matcher: Bash). BLOQUEA (exit 2) crear o mover un worktree
# fuera de <repo>/.claude/worktrees/ en los repos que ya usan esa carpeta.
#
# Indicación del dueño: los worktrees no se crean junto al repo
# (p.ej. ../<repo>-algo). Fuera del repo cada comando pide aprobación y ensucia
# la carpeta padre. Una indicación que sólo vive en una conversación se pierde:
# este hook la vuelve estructura.
#
# A qué repo aplica: se deriva del comando, no de una ruta escrita aquí. El
# comando se recorre tramo a tramo como lo haría el shell, sin ejecutar nada:
#   · `cd`/`pushd` mueven el directorio actual (`cd ~/dotfiles && git worktree
#     add …` rige con el repo de dotfiles, no con el del cwd de la sesión);
#   · `VAR=valor`, `export VAR=valor` y la variable de un `for` quedan
#     registradas, y `$VAR`, `${VAR}`, `~` y `$HOME` se sustituyen;
#   · `git -C <dir>` (uno o varios, relativos entre sí) da el directorio base.
# El repo es el PRINCIPAL de ese directorio (`--git-common-dir`). La regla sólo
# rige si ese repo ya tiene `.claude/worktrees/`: es la señal de que adoptó la
# convención.
#
# Lo que no se puede resolver (`$(…)`, una variable desconocida) se evalúa por su
# prefijo literal: `.claude/worktrees/$(…)` está adentro y pasa; `/tmp/$X`
# está afuera y bloquea; sin prefijo, no se sabe y pasa.
#
# Falla ABIERTO (exit 0) sin jq, con JSON ilegible o fuera de un repo de git: es
# una convención de orden, no un control de seguridad.
#
# Contrato Claude Code: stdin JSON { tool_input: { command }, cwd }; exit 2 bloquea.

set -uo pipefail
set -f

payload="$(cat 2>/dev/null || true)"
command -v jq >/dev/null 2>&1 || exit 0
crudo="$(printf '%s' "$payload" | jq -r '.tool_input.command // empty' 2>/dev/null || true)"
cwd="$(printf '%s' "$payload" | jq -r '.cwd // empty' 2>/dev/null || true)"
[ -n "$crudo" ] || exit 0
case "$crudo" in *worktree*) ;; *) exit 0 ;; esac
[ -n "$cwd" ] || cwd="$PWD"

ESP=$'\037'   # espacio dentro de comillas
SEPQ=$'\036'  # separador dentro de comillas
NOSE=$'\035'  # lo que no se puede resolver: $(…), `…`, una variable desconocida

# Comillas: el CONTENIDO se conserva, pero sus espacios y separadores pasan a
# marcadores, para que un texto de varias palabras (un mensaje de commit que
# menciona `git worktree add`) no forme el patrón. `$(…)` y `…` se reemplazan por
# NOSE: su salida no se conoce sin ejecutarlos.
cmd="$(printf '%s' "$crudo" | awk 'BEGIN { RS = "\001" } {
  s = $0; out = ""; q = ""; n = length(s)
  for (i = 1; i <= n; i++) {
    c = substr(s, i, 1)
    if (q != "\047" && c == "$" && substr(s, i + 1, 1) == "(") {
      d = 0
      for (; i <= n; i++) { x = substr(s, i, 1); if (x == "(") d++; else if (x == ")") { d--; if (d == 0) break } }
      out = out "\035"; continue
    }
    if (q != "\047" && c == "`") {
      for (i++; i <= n && substr(s, i, 1) != "`"; i++) ;
      out = out "\035"; continue
    }
    if (q == "") {
      if (c == "\\" && i < n) { out = out c substr(s, i + 1, 1); i++; continue }
      if (c == "\047" || c == "\"") { q = c; continue }
      out = out c
    } else if (c == q) {
      q = ""
    } else {
      if (q == "\"" && c == "\\" && i < n) { i++; c = substr(s, i, 1) }
      if (c == " " || c == "\t" || c == "\n") c = "\037"
      else if (c == ";" || c == "&" || c == "|") c = "\036"
      out = out c
    }
  }
  printf "%s", out
}')"

declare -A VARS=()

# expandir <texto> → con ~, $HOME, $PWD y las variables conocidas sustituidas;
# una variable desconocida queda como NOSE.
expandir() {
  local t="$1" nombre valor
  t="${t//$ESP/ }"; t="${t//$SEPQ/;}"
  # shellcheck disable=SC2088  # se compara la tilde literal del comando, no se expande
  case "$t" in "~" | "~/"*) t="$HOME${t#\~}" ;; esac
  while [[ "$t" =~ \$\{?([A-Za-z_][A-Za-z0-9_]*)\}? ]]; do
    nombre="${BASH_REMATCH[1]}"
    if [ -n "${VARS[$nombre]+x}" ]; then valor="${VARS[$nombre]}"
    elif [ "$nombre" = HOME ]; then valor="$HOME"
    elif [ "$nombre" = PWD ]; then valor="$actual"
    else valor="$NOSE"; fi
    t="${t/"${BASH_REMATCH[0]}"/$valor}"
  done
  printf '%s' "$t"
}

# absoluta <ruta> <base> → la ruta resuelta (sin seguir lo que no existe).
absoluta() {
  case "$1" in
    /*) realpath -m -- "$1" ;;
    *) realpath -m -- "$2/$1" ;;
  esac
}

bloquear() {
  cat >&2 <<EOF
BLOQUEADO (worktree-dentro-del-repo): en este repo los worktrees van en
  $1<nombre>
nunca junto al repo ni en otra carpeta. Ruta pedida: $2

Ejemplo: git worktree add $1<nombre> -b <rama> origin/main
EOF
  exit 2
}

# evaluar_worktree <tokens…>: los argumentos tras `git`.
evaluar_worktree() {
  local base="$actual" t d sub="" accion="" ruta="" saltar=0
  local -a pos=()
  while [ "$#" -gt 0 ]; do
    t="$1"; shift
    case "$t" in
      -C) d="$(expandir "${1:-}")"; shift
          [[ "$d" == *"$NOSE"* || "$base" == *"$NOSE"* ]] && return 0
          base="$(absoluta "$d" "$base")" ;;
      -c | --git-dir | --work-tree | --namespace) shift ;;
      -*) ;;
      *) sub="$t"; break ;;
    esac
  done
  [ "$sub" = worktree ] || return 0
  accion="${1:-}"; shift || true
  case "$accion" in add | move) ;; *) return 0 ;; esac
  [[ "$base" == *"$NOSE"* ]] && return 0
  for t in "$@"; do
    if [ "$saltar" = 1 ]; then saltar=0; continue; fi
    case "$t" in
      -b | -B | --reason) saltar=1 ;;
      -*) ;;
      *) pos+=("$t") ;;
    esac
  done
  case "$accion" in
    add) ruta="${pos[0]:-}" ;;
    move) ruta="${pos[1]:-}" ;;
  esac
  [ -n "$ruta" ] || return 0

  local comun repo destino final prefijo
  comun="$(timeout 3 git -C "$base" rev-parse --path-format=absolute --git-common-dir 2>/dev/null || true)"
  case "$comun" in
    */.git) repo="${comun%/.git}" ;;
    *) return 0 ;;   # fuera de un repo, o repo bare: no hay convención que aplicar
  esac
  destino="$repo/.claude/worktrees/"
  [ -d "$destino" ] || return 0

  ruta="$(expandir "$ruta")"
  if [[ "$ruta" == *"$NOSE"* ]]; then
    prefijo="${ruta%%"$NOSE"*}"
    [ -n "$prefijo" ] || return 0
    final="$(absoluta "$prefijo" "$base")"
    # El prefijo ya está dentro (`.claude/worktrees/$(…)`), o es la carpeta misma.
    case "$final/" in "$destino"*) return 0 ;; esac
    # Un prefijo que todavía puede terminar adentro (`.cla$X`): no se sabe, pasa.
    case "$destino" in "$final"*) [[ "$prefijo" == */ ]] || return 0 ;; esac
    bloquear "$destino" "${final}…"
  fi
  final="$(absoluta "$ruta" "$base")"
  case "$final/" in "$destino"*) return 0 ;; esac
  bloquear "$destino" "$final"
}

actual="$cwd"
# Tramos: los separadores FUERA de comillas (los de adentro ya son marcadores).
tramos="$(printf '%s' "$cmd" | sed -E 's/(&&|\|\||[;&|])/\n/g')"
while IFS= read -r tramo; do
  read -r -a tok <<<"$tramo" || true
  [ "${#tok[@]}" -gt 0 ] || continue
  # Palabras de control y agrupación al principio.
  while [ "${#tok[@]}" -gt 0 ]; do
    case "${tok[0]}" in
      do | then | else | elif | '{' | '!' | time) tok=("${tok[@]:1}") ;;
      '('*) tok[0]="${tok[0]#(}"; [ -n "${tok[0]}" ] || tok=("${tok[@]:1}") ;;
      *) break ;;
    esac
  done
  [ "${#tok[@]}" -gt 0 ] || continue
  tok=("${tok[@]%)}")
  case "${tok[0]}" in
    for) [ -n "${tok[1]:-}" ] && VARS["${tok[1]}"]="$NOSE"; continue ;;
    export | declare | local | readonly | typeset) tok=("${tok[@]:1}") ;;
  esac
  # Asignaciones sueltas: quedan registradas. Delante de un comando, son su entorno.
  i=0
  while [ "$i" -lt "${#tok[@]}" ] && [[ "${tok[$i]}" =~ ^([A-Za-z_][A-Za-z0-9_]*)=(.*)$ ]]; do
    i=$((i + 1))
  done
  if [ "$i" = "${#tok[@]}" ]; then
    for a in "${tok[@]}"; do
      [[ "$a" =~ ^([A-Za-z_][A-Za-z0-9_]*)=(.*)$ ]] || continue
      VARS["${BASH_REMATCH[1]}"]="$(expandir "${BASH_REMATCH[2]}")"
    done
    continue
  fi
  tok=("${tok[@]:$i}")
  case "${tok[0]}" in
    sudo | env | command | exec | nice) tok=("${tok[@]:1}") ;;
  esac
  [ "${#tok[@]}" -gt 0 ] || continue
  case "${tok[0]}" in
    cd | pushd)
      dest=""
      for t in "${tok[@]:1}"; do case "$t" in -*) ;; *) dest="$t"; break ;; esac; done
      if [ -z "$dest" ]; then actual="$HOME"; continue; fi
      dest="$(expandir "$dest")"
      if [[ "$dest" == *"$NOSE"* ]] || [ "$dest" = - ]; then actual="$NOSE"
      elif [[ "$dest" == /* ]]; then actual="$(realpath -m -- "$dest")"
      elif [[ "$actual" != *"$NOSE"* ]]; then actual="$(realpath -m -- "$actual/$dest")"
      fi ;;
    git) evaluar_worktree "${tok[@]:1}" ;;
  esac
done <<<"$tramos"
exit 0
