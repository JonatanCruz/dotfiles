#!/usr/bin/env bash
# Prueba del respaldo: lleva el nombre del día y trae lo que había.
set -uo pipefail
RESPALDAR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/respaldar.sh"
TMP="$(mktemp -d)" || exit 1
trap 'rm -rf "$TMP"' EXIT
mkdir "$TMP/respaldos" "$TMP/partidas" "$TMP/vuelta"
echo "e4 e5" >"$TMP/partidas/1.txt"

archivo="$(bash "$RESPALDAR" "$TMP/respaldos" "$TMP/partidas")" || exit 1
tar -xzf "$archivo" -C "$TMP/vuelta" || exit 1
case "${archivo##*/}" in
  "partidas "[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9].tar.gz) ;;
  *) echo "✗ se llama ${archivo##*/}" >&2; exit 1 ;;
esac
diff -r "$TMP/partidas" "$TMP/vuelta" && echo "bien"
