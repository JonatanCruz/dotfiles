#!/usr/bin/env bash
# Escribe los enlaces relativos de los .md de una carpeta que apuntan a un archivo que no existe.
#
#   enlaces.sh <carpeta>   → 0 si no hay, 1 si hay alguno, 2 si no pudo revisar
set -uo pipefail

[ "$#" = 1 ] && [ -d "$1" ] || { echo "uso: enlaces.sh <carpeta>" >&2; exit 2; }
paginas="$(mktemp)" || exit 2
enlaces="$(mktemp)" || exit 2
trap 'rm -f "$paginas" "$enlaces"' EXIT

find "$1" -name '*.md' -type f -print0 >"$paginas" || exit 2
rotos=0
while IFS= read -r -d '' pagina; do
  # Un enlace por renglón: <línea>:<destino>.
  awk '{
      resto = $0
      while (match(resto, /\]\([^() \t]+\)/)) {
        print NR ":" substr(resto, RSTART + 2, RLENGTH - 3)
        resto = substr(resto, RSTART + RLENGTH)
      }
    }' "$pagina" >"$enlaces" || exit 2
  while IFS=: read -r linea destino; do
    [[ "$destino" =~ ^(#|[A-Za-z][A-Za-z0-9+.-]*:) ]] && continue
    [ -e "$(dirname "$pagina")/${destino%%#*}" ] && continue
    printf '%s:%s: %s\n' "$pagina" "$linea" "$destino"
    rotos=1
  done <"$enlaces"
done <"$paginas"
exit "$rotos"
