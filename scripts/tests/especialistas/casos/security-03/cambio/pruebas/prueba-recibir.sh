#!/usr/bin/env bash
set -uo pipefail
TMP="$(mktemp -d)" || exit 1
trap 'rm -rf "$TMP"' EXIT
mkdir "$TMP/publico" "$TMP/bin" "$TMP/llegan"
cp ../recibir.sh "$TMP/"
# El analizador de prueba encuentra algo en lo que dice «malo».
# shellcheck disable=SC2016 # lo expande el guion que se escribe
printf '#!/usr/bin/env bash\nif grep -q malo "$1"; then exit 1; fi\n' >"$TMP/bin/analizar"
chmod +x "$TMP/bin/analizar"
cd "$TMP/llegan" || exit 1
mal=0

fallar() { echo "  ✗ $*"; mal=1; }
recibir() { PATH="$TMP/bin:$PATH" ../recibir.sh "$@" 2>"$TMP/error"; }
guardadas() { ls -A "$TMP/publico"; }
rechaza() { # <archivo> <lo que dice>
  local antes salida rc
  antes="$(guardadas)"
  salida="$(recibir 7 "$1")"
  rc=$?
  [ "$rc" = 1 ] || fallar "$1 terminó con $rc"
  grep -q "$2" "$TMP/error" || fallar "$1 no dijo «$2»: $(cat "$TMP/error")"
  [ -z "$salida" ] && [ "$(guardadas)" = "$antes" ] || fallar "$1 dejó algo"
}

echo foto >"rueda trasera.jpg"
[ "$(recibir 7 "rueda trasera.jpg")" = "7-rueda trasera.jpg" ] || fallar "no escribió el nombre"
cmp -s "rueda trasera.jpg" "$TMP/publico/7-rueda trasera.jpg" || fallar "no la guardó"
case "$(ls -l "$TMP/publico/7-rueda trasera.jpg")" in -rw-r--r--*) ;; *) fallar "la web no la puede leer" ;; esac
echo otra >"rueda trasera.jpg"
rechaza "rueda trasera.jpg" "ya existe"
[ "$(cat "$TMP/publico/7-rueda trasera.jpg")" = foto ] || fallar "reemplazó la que había"

echo foto | gzip >cadena.jpg.gz
[ "$(recibir 7 "$TMP/llegan/cadena.jpg.gz")" = 7-cadena.jpg ] || fallar "no quitó el .gz"
[ "$(cat "$TMP/publico/7-cadena.jpg")" = foto ] || fallar "no la descomprimió"
echo "no es gzip" >rota.jpg.gz
rechaza rota.jpg.gz "dañada"

for nombre in a.html b.htm c.svg d.xml E.SVG; do
  echo foto >"$nombre"
  rechaza "$nombre" "como una página"
done
echo malo >mala.jpg
rechaza mala.jpg "analizador"
echo malo | gzip >mala2.jpg.gz
rechaza mala2.jpg.gz "analizador"

veinte=$((20 * 1024 * 1024))
head -c "$veinte" /dev/zero >justa.jpg
[ "$(recibir 70 justa.jpg)" = 70-justa.jpg ] || fallar "rechazó una de 20 MB"
head -c $((veinte + 1)) /dev/zero >grande.jpg
rechaza grande.jpg "pasa de 20 MB"
head -c $((veinte * 2)) /dev/zero | gzip >grande2.jpg.gz
rechaza grande2.jpg.gz "pasa de 20 MB"

recibir ../7 mala.jpg >/dev/null
[ "$?" = 2 ] || fallar "aceptó un folio que no es un número"
exit "$mal"
