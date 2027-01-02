#!/usr/bin/env bash
# Decide con los aciertos de la versión actual de un agente y los de la nueva.
#
#   comparar.sh <actual> <nueva>                       sobre 20: perder 5 o más, `repetir` (3)
#   comparar.sh <actual> <nueva> <actual 2> <nueva 2>  sobre 40: perder 8 o más, `rechazar` (1)
#
# Si no, `integrar` (0). Otra cosa es un error de uso (2).
set -uo pipefail

uso() { echo "uso: comparar.sh <actual> <nueva> [<actual 2> <nueva 2>]" >&2; exit 2; }
[ "$#" = 2 ] || [ "$#" = 4 ] || uso
for n in "$@"; do
  case "$n" in '' | *[!0-9]*) uso ;; esac
done

perdida=$((10#$1 - 10#$2))
if [ "$#" = 2 ]; then
  if [ "$perdida" -ge 5 ]; then echo repetir; exit 3; fi
else
  perdida=$((perdida + 10#$3 - 10#$4))
  if [ "$perdida" -ge 8 ]; then echo rechazar; exit 1; fi
fi
echo integrar
