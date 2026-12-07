#!/usr/bin/env bash
# Desenlaces de entrada de los hooks de Bash que no tienen runner propio y se
# prueban con casos-*.txt: el de búsqueda (abierto) y el de secretos (cerrado).
#
#   uso:  bash ~/.claude/hooks/tests/correr-desenlaces-bash.sh

set -uo pipefail
DIR_TESTS="$(cd "$(dirname "$0")" && pwd)"
. "$DIR_TESTS/lib-desenlaces.sh"
trap 'rm -rf "$_DL_T"' EXIT
printf '\n══ desenlaces de hooks de Bash ══\n'
export CLAUDE_HOOKS_CONFIG="$_DL_T/.sin-config.json"
LS='{"tool_name":"Bash","tool_input":{"command":"ls"},"cwd":"/"}'
desenlaces_abierto "redirect-code-search-to-mcp" "$DIR_TESTS/../redirect-code-search-to-mcp.sh" "" "$LS"
desenlaces_cerrado "no-filtrar-secretos" "$DIR_TESTS/../no-filtrar-secretos.sh" "" "$LS"
printf '  %s pasan, %s fallan\n' "$DP" "$DF"
[ "$DF" -eq 0 ]
