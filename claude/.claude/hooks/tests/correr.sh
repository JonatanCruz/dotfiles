#!/usr/bin/env bash
# Corre los casos versionados de los hooks.
#
#   uso:  bash ~/.claude/hooks/tests/correr.sh [nombre-del-hook]
#
# Cada `casos-<hook>.txt` se aparea con `../<hook>.sh`.
# Formato de línea:  <exit esperado> <TAB> <descripción> <TAB> <comando>
# `@MEM@` se sustituye por el directorio de memoria del proyecto actual, y
# `@REPO@` por el repo de casos (el cwd de cada caso, un checkout principal).
#
# Los casos se versionan porque una batería reescrita de memoria detecta lo que
# el autor recordó, no regresiones.

set -uo pipefail

# Sin CLAUDE_MEMORY_DIR se deriva como lo arma el harness: el cwd con `/` y `.`
# convertidos en `-`, bajo ~/.claude/projects. Los casos sólo necesitan la FORMA
# de la ruta; nada se escribe ahí (el hook recibe el comando como texto).
MEM="${CLAUDE_MEMORY_DIR:-$HOME/.claude/projects/$(printf '%s' "$PWD" | tr '/.' '--')/memory}"
cd "$(dirname "$0")" || exit 1
filtro="${1:-}"
total_p=0; total_f=0
# Con jq y no con `date +%N`, que no existe en todos los BSD.
ahora_ms() { jq -n 'now * 1000 | floor'; }

# Los casos corren DENTRO de un repo de git hecho con fixtures/repo-casos: el
# gate de búsqueda mide si un directorio contiene código, así que las rutas de
# los casos tienen que existir. Y la suite es hermética: ni el hooks.json del
# proyecto desde el que se corre ni $CLAUDE_HOOKS_CONFIG cambian el resultado.
REPO_CASOS="$(mktemp -d)"
trap 'rm -rf "$REPO_CASOS"' EXIT
cp -R fixtures/repo-casos/. "$REPO_CASOS/"
git -C "$REPO_CASOS" init -q && git -C "$REPO_CASOS" add -A \
  && git -C "$REPO_CASOS" -c user.name=t -c user.email=t@t commit -qm casos \
  || { echo "❌ no se pudo armar el repo de casos"; exit 1; }
export CLAUDE_HOOKS_CONFIG="$REPO_CASOS/.sin-config.json"

# Un home propio con los directorios que nombran los casos: el resultado no
# depende de la máquina (en CI no existen ~/dotfiles ni ~/DESARROLLO).
HOME_CASOS="$REPO_CASOS.home"
mkdir -p "$HOME_CASOS"/{dotfiles,DESARROLLO,.ssh,.claude}

# El hook de secretos lee las exenciones del dueño de /etc/claude-hooks/
# dueno.json, que tiene que ser de root. Sus casos corren con una copia del hook
# cuyo lib/config.sh lee fixtures/dueno.json (un proyecto inventado) y acepta al
# usuario como dueño: ni el archivo real ni su ausencia cambian el resultado.
# scripts/tests/hook-secretos.sh prueba que el hook real rechaza lo demás.
HOOKS_PRUEBA="$REPO_CASOS.hooks"
trap 'rm -rf "$REPO_CASOS" "$HOOKS_PRUEBA" "$HOME_CASOS"' EXIT
mkdir -p "$HOOKS_PRUEBA/etc/claude-hooks"
chmod 755 "$HOOKS_PRUEBA" "$HOOKS_PRUEBA/etc" "$HOOKS_PRUEBA/etc/claude-hooks"
cp fixtures/dueno.json "$HOOKS_PRUEBA/etc/claude-hooks/dueno.json"
chmod 644 "$HOOKS_PRUEBA/etc/claude-hooks/dueno.json"
cp -R ../no-filtrar-secretos.sh ../lib "$HOOKS_PRUEBA/"
sed -i.bak -e "s/^_CFG_DUENO_UID=.*/_CFG_DUENO_UID=$(id -u)/" \
  -e "s#^_CFG_DUENO_ARCHIVO=.*#_CFG_DUENO_ARCHIVO=$HOOKS_PRUEBA/etc/claude-hooks/dueno.json#" \
  "$HOOKS_PRUEBA/lib/config.sh"

for casos in casos-*.txt; do
  [ -e "$casos" ] || continue
  hook_name="${casos#casos-}"; hook_name="${hook_name%.txt}"
  [ -n "$filtro" ] && [ "$hook_name" != "$filtro" ] && continue

  # Un archivo con runner PROPIO no lo corre éste. Los hooks de Write/Edit
  # reciben `{tool_input:{file_path,content}}`, no `{command}`: pasarles el
  # payload de Bash daría exit 0 en todo y reportaría verde sobre nada medido.
  # ...pero tampoco se SALTA en silencio: se delega y su resultado cuenta en el
  # total. Saltarlo sería la otra cara del mismo defecto — un archivo de casos
  # que nadie ejecuta mientras el total dice "0 fallan".
  # El runner propio puede pedir que éste corra su archivo de casos
  # (CORRER_SOLO_CASOS=1) para no copiar este bucle.
  if [ -f "correr-${hook_name}.sh" ] && [ -z "${CORRER_SOLO_CASOS:-}" ]; then
    if bash "correr-${hook_name}.sh"; then
      total_p=$((total_p+1))
    else
      total_f=$((total_f+1))
    fi
    continue
  fi

  hook="../${hook_name}.sh"
  if [ ! -f "$hook" ]; then
    printf '⚠️  %s: no existe %s — ¿se renombró o se retiró el hook?\n' "$casos" "$hook"
    continue
  fi

  printf '\n══ %s ══\n' "$hook_name"
  p=0; f=0; saltadas=0
  [ "$hook_name" = no-filtrar-secretos ] && hook="$HOOKS_PRUEBA/no-filtrar-secretos.sh"
  while IFS=$'\t' read -r esperado desc cmd; do
    case "$esperado" in ''|'#'*) continue ;; esac
    # Una línea que NO parsea se CUENTA como falla, no se ignora: un archivo en
    # otro formato daría "0 pasan, 0 fallan" —verde sobre nada ejecutado—.
    case "$esperado" in
      0|2) ;;
      *) saltadas=$((saltadas+1)); continue ;;
    esac
    [ -z "${cmd:-}" ] && { saltadas=$((saltadas+1)); continue; }
    cmd="${cmd//@MEM@/$MEM}"
    cmd="${cmd//@REPO@/$REPO_CASOS}"
    cmd="${cmd//@UID@/$UID}"
    payload_caso=$(jq -nc --arg c "$cmd" --arg d "$REPO_CASOS" '{tool_input:{command:$c},cwd:$d}')
    [ -z "${CORRER_TIEMPOS:-}" ] || t0="$(ahora_ms)"
    real=$(printf '%s' "$payload_caso" \
      | HOME="$HOME_CASOS" CLAUDE_PROJECT_DIR="$REPO_CASOS" bash "$hook" >/dev/null 2>&1; echo $?)
    # CORRER_TIEMPOS=<archivo>: anota los ms que tardó el hook en cada caso.
    [ -n "${CORRER_TIEMPOS:-}" ] && echo $(($(ahora_ms) - t0)) >>"$CORRER_TIEMPOS"
    if [ "$real" = "$esperado" ]; then
      p=$((p+1))
    else
      f=$((f+1))
      printf '  ❌ exit=%s esp=%s  %s\n     %s\n' "$real" "$esperado" "$desc" "$cmd"
    fi
  done < "$casos"
  printf '  %s pasan, %s fallan\n' "$p" "$f"
  if [ "$saltadas" -gt 0 ]; then
    printf '  ⚠️  %s línea(s) NO PARSEAN (formato esperado: <0|2><TAB>desc<TAB>cmd)\n' "$saltadas"
    total_f=$((total_f+saltadas))
  fi
  # Un archivo de casos que no ejecuta NADA es un control apagado, no un éxito.
  if [ $((p+f)) -eq 0 ]; then
    printf '  ❌ CERO casos ejecutados — este archivo no está probando nada.\n'
    total_f=$((total_f+1))
  fi
  total_p=$((total_p+p)); total_f=$((total_f+f))
done

# Un filtro que no corresponde a ningún archivo de casos tampoco es un éxito.
if [ $((total_p+total_f)) -eq 0 ]; then
  printf '  ❌ CERO casos para «%s»\n' "$filtro"
  total_f=1
fi

printf '\n──────────────\nTOTAL: %s pasan, %s fallan\n' "$total_p" "$total_f"

# ── PARIDAD zsh/bash ───────────────────────────────────────────────────────
# El shebang de los hooks es `bash`, así que el harness los corre con bash sin
# importar el shell del usuario. Pero `${v//x/}`, `[[ ]]` y `<<<` son sintaxis
# de bash, y un hook que zsh no parsea moriría antes de decidir — un control
# que no puede arrancar deja pasar todo.
if command -v zsh >/dev/null 2>&1; then
  rotos=""
  for h in ../*.sh; do
    [ -f "$h" ] || continue
    zsh -n "$h" 2>/dev/null || rotos="${rotos}   · $(basename "$h")\n"
  done
  if [ -n "$rotos" ]; then
    printf '\n⚠️  zsh NO parsea estos hooks:\n'; printf "$rotos"
    total_f=$((total_f+1))
  fi
fi

[ "$total_f" -eq 0 ]
