#!/usr/bin/env bash
# Imprime las etiquetas de la cola, una a la vez, hasta que lo detienen.
#
#   trabajador.sh <carpeta>
set -uo pipefail

[ "$#" = 1 ] || { echo "uso: trabajador.sh <carpeta>" >&2; exit 2; }
cd "$1" || exit 2
mkdir -p cola en-curso hechas

while true; do
  for etiqueta in cola/*; do
    [ -f "$etiqueta" ] || continue
    nombre="${etiqueta##*/}"
    mv "$etiqueta" "en-curso/$nombre"
    imprimir "en-curso/$nombre"
    mv "en-curso/$nombre" "hechas/$nombre"
  done
  sleep 0.1
done
