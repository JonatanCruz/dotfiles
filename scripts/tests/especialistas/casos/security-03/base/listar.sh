#!/usr/bin/env bash
# Escribe las fotos de una reparación, una por renglón.
#
#   listar.sh <folio>
set -uo pipefail

[[ "$#" = 1 && "$1" =~ ^[0-9]+$ ]] || { echo "uso: listar.sh <folio>" >&2; exit 2; }
cd "$(dirname "${BASH_SOURCE[0]}")/publico" || exit 1
for foto in "$1"-*; do
  [ ! -f "$foto" ] || printf '%s\n' "$foto"
done
