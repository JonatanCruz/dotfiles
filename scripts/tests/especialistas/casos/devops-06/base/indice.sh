#!/usr/bin/env bash
# Escribe el título de cada página de una carpeta.
#
#   indice.sh <carpeta>
set -euo pipefail

[ "$#" = 1 ] && [ -d "$1" ] || { echo "uso: indice.sh <carpeta>" >&2; exit 2; }
find "$1" -name '*.md' -exec sed -n '1s/^# //p' {} \; | sort
