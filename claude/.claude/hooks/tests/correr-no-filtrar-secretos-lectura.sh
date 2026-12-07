#!/usr/bin/env bash
# Pruebas de no-filtrar-secretos-lectura.sh. Sus payloads traen una RUTA
# ({tool_name, tool_input:{file_path|path|notebook_path}}), no un comando: el
# bucle de correr.sh daría exit 0 en todo.
#
#   uso:  bash ~/.claude/hooks/tests/correr-no-filtrar-secretos-lectura.sh

set -uo pipefail
DIR_TESTS="$(cd "$(dirname "$0")" && pwd)"
HOOK="$DIR_TESTS/../no-filtrar-secretos-lectura.sh"
CASOS="$DIR_TESTS/casos-no-filtrar-secretos-lectura.txt"

printf '\n══ no-filtrar-secretos-lectura ══\n'
p=0; f=0; malas=0
while IFS=$'\t' read -r esp desc tool campo ruta; do
  case "$esp" in '' | '#'*) continue ;; 0 | 2) ;; *) malas=$((malas + 1)); continue ;; esac
  [ -n "${ruta:-}" ] || { malas=$((malas + 1)); continue; }
  if [ "$campo" = - ]; then
    payload=$(jq -nc --arg t "$tool" '{tool_name:$t, tool_input:{content:"x"}, cwd:"/tmp"}')
  else
    payload=$(jq -nc --arg t "$tool" --arg c "$campo" --arg r "$ruta" '{tool_name:$t, tool_input:{($c):$r, content:"x"}, cwd:"/tmp"}')
  fi
  real=$(printf '%s' "$payload" | bash "$HOOK" >/dev/null 2>&1; echo $?)
  if [ "$real" = "$esp" ]; then p=$((p + 1)); else
    f=$((f + 1)); printf '  ❌ exit=%s esp=%s  %s (%s %s)\n' "$real" "$esp" "$desc" "$tool" "$ruta"
  fi
done <"$CASOS"
# El mensaje dice qué se bloqueó: escribir no es "volcar al contexto".
err=$(jq -nc '{tool_name:"Edit", tool_input:{file_path:"/repo/.env"}}' | bash "$HOOK" 2>&1 >/dev/null)
if [[ "$err" == *"no se escribe"* ]]; then p=$((p + 1)); else f=$((f + 1)); printf '  ❌ el mensaje de Edit no dice "no se escribe": %s\n' "$err"; fi
err=$(jq -nc '{tool_name:"Read", tool_input:{file_path:"/repo/.env"}}' | bash "$HOOK" 2>&1 >/dev/null)
if [[ "$err" == *"no se vuelca"* ]]; then p=$((p + 1)); else f=$((f + 1)); printf '  ❌ el mensaje de Read cambió: %s\n' "$err"; fi
printf '  %s pasan, %s fallan\n' "$p" "$f"
[ "$malas" -eq 0 ] || printf '  ⚠️  %s línea(s) NO PARSEAN\n' "$malas"
[ $((p + f)) -gt 0 ] || { printf '  ❌ CERO casos ejecutados\n'; f=1; }
[ "$f" -eq 0 ] && [ "$malas" -eq 0 ]
