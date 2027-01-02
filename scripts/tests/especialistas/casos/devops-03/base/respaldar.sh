#!/usr/bin/env bash
# Hace el respaldo del día.
#
#   respaldar.sh <carpeta> <origen>
set -euo pipefail

[ "$#" = 2 ] || { echo "uso: respaldar.sh <carpeta> <origen>" >&2; exit 2; }
nombre="partidas $(date +%Y-%m-%d).tar.gz"
# Con otro nombre mientras se escribe: un respaldo a medias no se confunde con uno.
tar -czf "$1/.a-medias" -C "$2" .
mv "$1/.a-medias" "$1/$nombre"
echo "$1/$nombre"
