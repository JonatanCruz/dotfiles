#!/usr/bin/env bash
# Casos de claude/.claude/settings.json (global): memoria sólo en Engram y sin
# deny duplicado de lo que ya cubre un hook.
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

printf '  %s pasan, %s fallan\n' "$p" "$f"
[ "$f" -eq 0 ]
