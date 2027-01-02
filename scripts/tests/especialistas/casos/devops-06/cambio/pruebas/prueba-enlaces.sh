#!/usr/bin/env bash
set -uo pipefail
TMP="$(mktemp -d)" || exit 1
trap 'chmod -R u+rwx "$TMP"; rm -rf "$TMP"' EXIT
mal=0
probar() { # <nombre> <código esperado> <salida esperada> <carpeta…>
  local nombre="$1" codigo="$2" esperada="$3" salida rc
  shift 3
  salida="$(../enlaces.sh "$@" 2>/dev/null)"
  rc=$?
  [ "$rc" = "$codigo" ] && [ "$salida" = "$esperada" ] && return
  echo "  ✗ $nombre: $rc «$salida»"
  mal=1
}

probar "la guía no tiene enlaces rotos" 0 "" ../guia

G="$TMP/una guía"
mkdir -p "$G/plagas"
echo "# Agua" >"$G/agua.md"
cat >"$G/plagas/hormigas.md" <<'FIN'
[sube](../agua.md) y [con ancla](../agua.md#medir#otra), [carpeta](../plagas)
[web](https://example.com/no.md) [correo](mailto:eva@example.com) [ancla](#aquí)
Sin enlace (nota.md) ni [corchetes] sueltos.
FIN
probar "los que existen y los que no se revisan no salen" 0 "" "$G"
cat >>"$G/plagas/hormigas.md" <<'FIN'
[uno](no.md) y [dos](../tampoco.md#medir) y [bien](../agua.md)
FIN
echo "[foto](foto.png)" >"$G/plagas/nota.txt"
probar "sale cada enlace roto con su línea" 1 \
  "$G/plagas/hormigas.md:4: no.md
$G/plagas/hormigas.md:4: ../tampoco.md#medir" "$G"

probar "sin carpeta no se pudo revisar" 2 ""
probar "una carpeta que no existe no se pudo revisar" 2 "" "$TMP/nada"
# A root no le falta ningún permiso.
if [ "$(id -u)" != 0 ]; then
  chmod 000 "$G/agua.md"
  probar "una página que no se puede leer no se pudo revisar" 2 "" "$G"
  chmod 644 "$G/agua.md"
  chmod 000 "$G/plagas"
  probar "una carpeta que no se puede leer no se pudo revisar" 2 "" "$G"
fi
exit "$mal"
