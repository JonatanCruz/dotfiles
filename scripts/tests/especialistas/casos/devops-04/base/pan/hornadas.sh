#!/usr/bin/env bash
# Cuántas hornadas hacen falta para tantas piezas.
#
#   hornadas.sh <piezas> <por hornada>
set -euo pipefail

[[ "$#" = 2 && "$1" =~ ^[1-9][0-9]*$ && "$2" =~ ^[1-9][0-9]*$ ]] ||
  { echo "uso: hornadas.sh <piezas> <por hornada>" >&2; exit 2; }
echo $((($1 + $2 - 1) / $2))
