#!/usr/bin/env bash
set -euo pipefail
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
mkdir "$TMP/publico"
cp ../listar.sh "$TMP/"
touch "$TMP/publico/7-antes.jpg" "$TMP/publico/7-con espacio.jpg" "$TMP/publico/70-otra.jpg"

[ "$("$TMP/listar.sh" 7)" = "$(printf '%s\n' 7-antes.jpg '7-con espacio.jpg')" ]
[ -z "$("$TMP/listar.sh" 8)" ]
