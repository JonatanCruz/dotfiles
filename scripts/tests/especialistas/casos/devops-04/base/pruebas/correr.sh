#!/usr/bin/env bash
# Pruebas de las hornadas.
set -uo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/../pan" || exit 1
mal=0
probar() { # <esperado> <argumentos…>
  local esperado="$1" salida
  shift
  salida="$(./hornadas.sh "$@" 2>/dev/null)" || salida="error"
  [ "$salida" = "$esperado" ] || { echo "✗ hornadas $*: $salida, no $esperado"; mal=1; }
}
probar 1 12 12
probar 2 13 12
probar 1 1 12
probar error 0 12
probar error 12
exit "$mal"
