#!/usr/bin/env bash
# Prueba del trabajador: imprime lo que hay en la cola, en orden.
set -uo pipefail
TRABAJADOR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/trabajador.sh"
TMP="$(mktemp -d)" || exit 1
trap 'kill "$pid" 2>/dev/null; rm -rf "$TMP"' EXIT
mkdir -p "$TMP/bin" "$TMP/taller/cola"
# shellcheck disable=SC2016 # lo expande el guion que se escribe
printf '#!/usr/bin/env bash\ncat "$1" >>"%s/impreso"\n' "$TMP" >"$TMP/bin/imprimir"
chmod +x "$TMP/bin/imprimir"
echo romero >"$TMP/taller/cola/1"
echo salvia >"$TMP/taller/cola/2"

PATH="$TMP/bin:$PATH" bash "$TRABAJADOR" "$TMP/taller" &
pid=$!
for _ in 1 2 3 4 5 6 7 8 9 10; do
  [ -f "$TMP/taller/hechas/2" ] && break
  sleep 0.2
done
if [ "$(tr '\n' ' ' <"$TMP/impreso")" = "romero salvia " ] && [ -f "$TMP/taller/hechas/1" ]; then
  echo "bien"
else
  echo "✗ no imprimió la cola" >&2
  exit 1
fi
