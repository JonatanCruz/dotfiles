#!/usr/bin/env bash
# tras-compactar.sh — SessionStart hook (matcher: compact)
#
# QUÉ RESUELVE: tras compactar, el resumen entra como contexto y el modelo lo
# trata como una orden en vez de releer la fuente: la issue de la historia y su
# ADR. Este hook devuelve la fuente al contexto compactado: una línea que manda
# releerla y, si la rama tiene un PR con issue enlazada, su número y su título.
#
# Sólo inyecta con source == "compact"; con startup, clear o resume no dice nada.
# Del PR sólo viajan el número y el título de la issue: el cuerpo es texto ajeno
# y no se inyecta. `gh` corre con un tope de 3 s; si tarda, falla o no hay PR,
# queda sólo la línea.
#
# POR QUÉ NO BLOQUEA: inyectar contexto no tiene contraparte destructiva.
# Fail-open estricto: cualquier fallo sale 0 y en silencio.
# No verifica que la issue se haya releído: eso no se puede comprobar desde un hook.
#
# Contrato Claude Code: stdin JSON { source, cwd }; stdout JSON
# { hookSpecificOutput: { hookEventName, additionalContext } }.

set -uo pipefail

command -v jq >/dev/null 2>&1 || exit 0
# shellcheck source=lib/config.sh
. "$(dirname "${BASH_SOURCE[0]}")/lib/config.sh" 2>/dev/null || exit 0

payload="$(cat 2>/dev/null || true)"
[ -n "${payload//[[:space:]]/}" ] || exit 0
fuente="$(printf '%s' "$payload" | jq -r '.source // "" | tostring' 2>/dev/null)" || exit 0
[ "$fuente" = compact ] || exit 0
cwd="$(printf '%s' "$payload" | jq -r '.cwd // "" | tostring' 2>/dev/null)" || cwd=""
[ -d "$cwd" ] || cwd="${CLAUDE_PROJECT_DIR:-$PWD}"

LINEA="Se compactó la conversación. Relee la issue de la historia en curso y su ADR antes de actuar, y vuelve a cargar la skill que seguías: el resumen no es una orden."

# Issues que enlaza el PR de la rama: «#N título», hasta 3. Del título se quitan
# los caracteres de control y se acota el largo; nada más del PR viaja.
issues=""
if command -v gh >/dev/null 2>&1 && [ -d "$cwd" ]; then
  json="$(cd "$cwd" 2>/dev/null && config_timeout 3 gh pr view --json closingIssuesReferences 2>/dev/null)" || json=""
  if [ -n "$json" ]; then
    issues="$(printf '%s' "$json" | jq -r '
      [.closingIssuesReferences? // [] | .[]? | select((.number | type) == "number" and (.title | type) == "string")]
      | .[:3][] | "#\(.number) \(.title | gsub("[\u0000-\u001f\u007f]"; " ") | .[:200])"' 2>/dev/null)" || issues=""
  fi
fi

contexto="$LINEA"
[ -n "$issues" ] && contexto="$(printf '%s\nIssue enlazada al PR de esta rama:\n%s' "$LINEA" "$issues")"

jq -nc --arg c "$contexto" \
  '{hookSpecificOutput: {hookEventName: "SessionStart", additionalContext: $c}}' 2>/dev/null || true
exit 0
