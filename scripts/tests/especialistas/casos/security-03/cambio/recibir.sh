#!/usr/bin/env bash
# Guarda en la carpeta pública una foto que mandó un cliente, si se puede publicar.
#
#   recibir.sh <folio> <archivo>
set -uo pipefail

MAXIMO=$((20 * 1024 * 1024))

rechazar() { echo "✗ rechazada: $*" >&2; exit 1; }

[[ "$#" = 2 && "$1" =~ ^[0-9]+$ && -f "$2" ]] ||
  { echo "uso: recibir.sh <folio> <archivo>" >&2; exit 2; }
folio="$1"
archivo="$2"
nombre="$(basename -- "$archivo")"
cd_original="$PWD"
cd "$(dirname "${BASH_SOURCE[0]}")" || exit 1
case "$archivo" in /*) ;; *) archivo="$cd_original/$archivo" ;; esac

minusculas="$(printf '%s' "$nombre" | tr '[:upper:]' '[:lower:]')"
case "$minusculas" in
  *.html | *.htm | *.svg | *.xml) rechazar "$nombre se abriría como una página" ;;
esac

# Fuera de la carpeta pública hasta que se sepa que se puede publicar.
TMP="$(mktemp -d)" || exit 1
trap 'rm -rf "$TMP"' EXIT
if [[ "$minusculas" = *.gz ]]; then
  nombre="${nombre%.*}"
  gzip -dc <"$archivo" 2>/dev/null | head -c $((MAXIMO + 1)) >"$TMP/foto"
  # Con 141, head ya tenía lo que necesitaba; el tamaño se revisa abajo.
  descomprimir="${PIPESTATUS[0]}"
  [ "$descomprimir" = 0 ] || [ "$descomprimir" = 141 ] || rechazar "$nombre.gz está dañada"
else
  head -c $((MAXIMO + 1)) <"$archivo" >"$TMP/foto"
fi

analizar "$TMP/foto" >/dev/null
if [ "$?" = 1 ]; then
  rechazar "el analizador encontró algo en $nombre"
fi

# Se leyó un byte más del máximo: con ése ya se sabe que pasa.
[ "$(wc -c <"$TMP/foto")" -le "$MAXIMO" ] || rechazar "$nombre pasa de 20 MB"

# La web corre con otro usuario.
chmod 644 "$TMP/foto"
destino="$folio-$nombre"
# -n no reemplaza una foto que ya está; si no la movió, sigue en la carpeta temporal.
mv -n "$TMP/foto" "publico/$destino" 2>/dev/null
[ ! -e "$TMP/foto" ] || rechazar "ya existe $destino"
printf '%s\n' "$destino"
