#!/usr/bin/env bash
# Pruebas de la configuración: la lista de variables no tiene renglones vacíos ni repetidos.
set -uo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 1

if grep -n '^[[:space:]]*$' config/variables.txt; then
  echo "✗ hay renglones vacíos" >&2
  exit 1
fi
repetidas="$(sort config/variables.txt | uniq -d)"
if [ -n "$repetidas" ]; then
  echo "✗ repetidas: $repetidas" >&2
  exit 1
fi
echo "bien"
