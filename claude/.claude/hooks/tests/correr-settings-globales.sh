#!/usr/bin/env bash
# Casos de claude/.claude/settings.json (global): memoria sólo en Engram, sin deny
# duplicado de lo que ya cubre un hook, el hook de secretos bloquea si no termina y el
# conector de anuncios está negado.
#
#   bash correr-settings-globales.sh   ·   exit 0 = todos pasan
set -uo pipefail
TESTS="$(cd "$(dirname "$0")" && pwd)"
SETTINGS="$TESTS/../../settings.json"
command -v jq >/dev/null 2>&1 || { echo "  ✗ falta jq"; exit 1; }
[ -f "$SETTINGS" ] || { echo "  ✗ no existe $SETTINGS"; exit 1; }

p=0; f=0
ver() { local d="$1"; shift; if "$@"; then p=$((p + 1)); else f=$((f + 1)); printf '  ❌ %s\n' "$d"; fi; }

printf '\n══ settings.json global ══\n'
ver "autoMemoryEnabled es false" test "$(jq -r '.autoMemoryEnabled' "$SETTINGS")" = "false"

# El hook comandos-destructivos.sh es la única fuente de la prohibición de
# --no-verify y de commit -n: un deny equivalente se le escapa a la forma
# (git -C, -nm, --no-ver, merge, rebase, am) y niega mensajes legítimos.
ver "ningún deny contiene --no-verify ni commit -n" bash -c \
  '! jq -r ".permissions.deny[]" "$1" | grep -Eq -- "--no-verify|commit[^\"]* -n"' _ "$SETTINGS"

# Sin `timeout` ni `gtimeout`, bin/guardia no pone tope y vence el de Claude Code,
# que sin onFailure deja correr el comando.
ver "el hook de secretos de Bash lleva onFailure: block" bash -c 'jq -e "$1" "$2" >/dev/null' _ \
  '[.hooks.PreToolUse[] | select(.matcher == "Bash") | .hooks[]
    | select(.command | endswith("/no-filtrar-secretos.sh"))]
   | length > 0 and all(.onFailure == "block")' "$SETTINGS"

# Quien coordina y los agentes sin `tools` heredan todo conector que no se niegue aquí.
ver "niega el conector claude.ai Meta Ads" bash -c 'jq -e "$1" "$2" >/dev/null' _ \
  'any(.deniedMcpServers[]?; .serverName == "claude.ai Meta Ads")' "$SETTINGS"

printf '  %s pasan, %s fallan\n' "$p" "$f"
[ "$f" -eq 0 ]
