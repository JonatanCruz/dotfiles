#!/usr/bin/env bash
# Corre todas las pruebas de esta carpeta.
set -uo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")" || exit 1
mal=0
for prueba in prueba-*.sh; do
  if bash "$prueba"; then echo "bien: $prueba"; else echo "✗ $prueba"; mal=1; fi
done
exit "$mal"
