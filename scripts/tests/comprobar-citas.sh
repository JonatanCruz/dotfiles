#!/usr/bin/env bash
# Pruebas de claude/.claude/bin/comprobar-citas: cada cita `ruta:línea` o `ruta:a-b` de una
# ficha sale "existe" o "no existe" contra el sha de su línea `Base:`. Herméticas: el repo
# git y las fichas se crean en un directorio temporal.
#
#   scripts/tests/comprobar-citas.sh   → sale 1 si algún caso falla
# shellcheck disable=SC2016  # las comillas invertidas de las fichas van literales
set -uo pipefail

RAIZ="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
SCRIPT="$RAIZ/claude/.claude/bin/comprobar-citas"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
ok=0
mal=0

registrar() { # <nombre> <cumple: 0|1> <detalle>
  if [ "$2" = 0 ]; then
    ok=$((ok + 1))
  else
    mal=$((mal + 1))
    printf '✗ %s: %s\n' "$1" "$3"
  fi
}

# esperar_rc <nombre> <rc esperado: 0 | error> -- <comando…>
esperar_rc() {
  local nombre="$1" esperado="$2" salida rc cumple=1
  shift 3
  salida="$("$@" 2>&1)"
  rc=$?
  if [ "$esperado" = 0 ] && [ "$rc" = 0 ]; then cumple=0; fi
  if [ "$esperado" = error ] && [ "$rc" != 0 ]; then cumple=0; fi
  registrar "$nombre" "$cumple" "esperado rc=$esperado; obtenido rc=$rc:
$salida"
}

# esperar_cita <nombre> <cita> <existe|no existe> -- <comando…>
# La salida trae una línea por cita: la que contiene la cita lleva el veredicto.
esperar_cita() {
  local nombre="$1" cita="$2" veredicto="$3" salida linea cumple=1
  shift 4
  salida="$("$@" 2>&1)"
  linea="$(grep -F -- "$cita" <<<"$salida" | head -n 1)"
  if [ -n "$linea" ]; then
    if [ "$veredicto" = "no existe" ] && [[ "$linea" == *"no existe"* ]]; then cumple=0; fi
    if [ "$veredicto" = "existe" ] && [[ "$linea" == *"existe"* ]] && [[ "$linea" != *"no existe"* ]]; then cumple=0; fi
  fi
  registrar "$nombre" "$cumple" "esperado \"$veredicto\" en la línea de «$cita»; salida:
$salida"
}

# esperar_sin <nombre> <texto prohibido (sin distinguir mayúsculas)> -- <comando…>
esperar_sin() {
  local nombre="$1" prohibido="$2" salida cumple=0
  shift 3
  salida="$("$@" 2>&1)"
  if grep -qiF -- "$prohibido" <<<"$salida"; then cumple=1; fi
  registrar "$nombre" "$cumple" "la salida contiene \"$prohibido\":
$salida"
}

# esperar_texto <nombre> <texto que la salida contiene> -- <comando…>
esperar_texto() {
  local nombre="$1" texto="$2" salida cumple=1
  shift 3
  salida="$("$@" 2>&1)"
  if grep -qF -- "$texto" <<<"$salida"; then cumple=0; fi
  registrar "$nombre" "$cumple" "la salida no contiene \"$texto\":
$salida"
}

# esperar_sin_citas <nombre> <texto prohibido> -- <comando…>
# Como esperar_sin, pero sin la última línea (el resumen con los conteos).
esperar_sin_citas() {
  local nombre="$1" prohibido="$2" salida cumple=0
  shift 3
  salida="$("$@" 2>&1)"
  if grep -qiF -- "$prohibido" < <(sed '$d' <<<"$salida"); then cumple=1; fi
  registrar "$nombre" "$cumple" "las líneas de citas contienen \"$prohibido\":
$salida"
}

# esperar_linea <nombre> <texto de la línea> <texto que esa línea contiene> -- <comando…>
esperar_linea() {
  local nombre="$1" cita="$2" texto="$3" salida linea cumple=1
  shift 4
  salida="$("$@" 2>&1)"
  linea="$(grep -F -- "$cita" <<<"$salida" | head -n 1)"
  if [ -n "$linea" ] && [[ "$linea" == *"$texto"* ]]; then cumple=0; fi
  registrar "$nombre" "$cumple" "esperado \"$texto\" en la línea de «$cita»; salida:
$salida"
}

# esperar_veces <nombre> <texto> <veces> -- <comando…>: líneas de la salida con el texto
esperar_veces() {
  local nombre="$1" texto="$2" veces="$3" salida n cumple=1
  shift 4
  salida="$("$@" 2>&1)"
  n="$(grep -cF -- "$texto" <<<"$salida")"
  if [ "$n" = "$veces" ]; then cumple=0; fi
  registrar "$nombre" "$cumple" "esperadas $veces líneas con «$texto»; hay $n:
$salida"
}

# ── repo ────────────────────────────────────────────────────────────────────
# En Base: src/lib/uno.txt (5 líneas) y src/lib/borrado.txt.
# Después de Base: uno.txt crece a 10 líneas, aparece src/lib/posterior.txt y
# borrado.txt se borra del disco. Así un "existe" o "no existe" correcto sólo sale de
# leer el sha, no el disco.
REPO="$TMP/repo"
mkdir -p "$REPO/src/lib"
git_() { git -C "$REPO" -c user.name=t -c user.email=t@example.com "$@"; }
git_ init -q -b main
printf 'alfa\nbeta\ngamma\ndelta\nepsilon\n' >"$REPO/src/lib/uno.txt"
printf 'solo\n' >"$REPO/src/lib/borrado.txt"
mkdir -p "$REPO/app/[id]" "$REPO/src/(auth)" "$REPO/packages/@s"
printf 'p\n' >"$REPO/app/[id]/page.tsx"
printf 'a\n' >"$REPO/src/(auth)/a.ts"
printf 'x\n' >"$REPO/packages/@s/x.ts"
printf 'build:\n\techo hecho\n' >"$REPO/justfile"
printf 'x|y\n' >"$REPO/src/lib/tabla.txt"
ln -s uno.txt "$REPO/src/lib/enlace.txt"
git_ add -A
git_ commit -q -m base
BASE="$(git_ rev-parse --short HEAD)"
git_ branch feature-x
printf 'zeta\neta\ntheta\niota\nkappa\n' >>"$REPO/src/lib/uno.txt"
printf 'posterior\n' >"$REPO/src/lib/posterior.txt"
rm "$REPO/src/lib/borrado.txt"
git_ add -A
git_ commit -q -m despues

ficha() { # <nombre> <cuerpo…>: escribe $TMP/<nombre>.md con su línea Base
  local f="$TMP/$1.md"
  shift
  printf 'Base: %s\n\n%s\n' "$BASE" "$*" >"$f"
  printf '%s' "$f"
}
correr() { "$SCRIPT" "$1" --repo "$REPO"; }

# ── 1. ruta:línea que existe en Base ────────────────────────────────────────
F="$(ficha existe 'Ver `src/lib/uno.txt:3` en el código.')"
esperar_cita "1: ruta:línea que existe sale existe" "src/lib/uno.txt:3" "existe" -- correr "$F"
esperar_rc "1: y el script sale con 0" 0 -- correr "$F"
F="$(ficha borrado 'Ver `src/lib/borrado.txt:1` (ya no está en el disco).')"
esperar_cita "1: lo que existe en Base y no en el disco sale existe" "src/lib/borrado.txt:1" "existe" -- correr "$F"

# ── 2. ruta ausente en Base ─────────────────────────────────────────────────
F="$(ficha ausente 'Ver `src/lib/posterior.txt:1` y `src/lib/nada.txt:1`.')"
esperar_cita "2: ruta que sólo está en el disco sale no existe" "src/lib/posterior.txt:1" "no existe" -- correr "$F"
esperar_cita "2: ruta que no está en ninguna parte sale no existe" "src/lib/nada.txt:1" "no existe" -- correr "$F"
esperar_rc "2: y el script sale con error" error -- correr "$F"

# ── 3. línea fuera del archivo ──────────────────────────────────────────────
F="$(ficha fuera 'Ver `src/lib/uno.txt:6` y `src/lib/uno.txt:99`.')"
esperar_cita "3: línea tras el final de Base (dentro del disco) sale no existe" "src/lib/uno.txt:6" "no existe" -- correr "$F"
esperar_cita "3: línea muy lejana sale no existe" "src/lib/uno.txt:99" "no existe" -- correr "$F"
esperar_cita "3: la última línea de Base sí existe" "src/lib/uno.txt:5" "existe" -- correr "$(ficha ultima 'Ver `src/lib/uno.txt:5`.')"
esperar_cita "3: la línea 0 no existe" "src/lib/uno.txt:0" "no existe" -- correr "$(ficha cero 'Ver `src/lib/uno.txt:0`.')"

# ── 4. rangos ───────────────────────────────────────────────────────────────
F="$(ficha rangos 'Ver `src/lib/uno.txt:2-4`, `src/lib/uno.txt:1-5`, `src/lib/uno.txt:4-7`.')"
esperar_cita "4: rango dentro del archivo sale existe" "src/lib/uno.txt:2-4" "existe" -- correr "$F"
esperar_cita "4: rango hasta la última línea sale existe" "src/lib/uno.txt:1-5" "existe" -- correr "$F"
esperar_cita "4: rango que se pasa del final sale no existe" "src/lib/uno.txt:4-7" "no existe" -- correr "$F"

# ── 5. fragmento ────────────────────────────────────────────────────────────
F="$(ficha fragmentos 'Ver `src/lib/uno.txt:2«beta»`, `src/lib/uno.txt:2«gamma»`, `src/lib/uno.txt:2-3«gamma»`, `src/lib/uno.txt:6«zeta»`.')"
esperar_cita "5: fragmento que aparece en la línea sale existe" "src/lib/uno.txt:2«beta»" "existe" -- correr "$F"
esperar_cita "5: fragmento distinto sale no existe" "src/lib/uno.txt:2«gamma»" "no existe" -- correr "$F"
esperar_cita "5: fragmento dentro del rango sale existe" "src/lib/uno.txt:2-3«gamma»" "existe" -- correr "$F"
esperar_cita "5: fragmento que sólo está en el disco sale no existe" "src/lib/uno.txt:6«zeta»" "no existe" -- correr "$F"
esperar_rc "5: un fragmento distinto hace salir con error" error -- correr "$F"

# ── 6. rutas declaradas nuevas ──────────────────────────────────────────────
F="$TMP/nuevos.md"
printf 'Base: %s\nNuevos: src/lib/nuevo.txt, src/lib/otro.txt\n\nVer `src/lib/uno.txt:1`, `src/lib/nuevo.txt:1` y `src/lib/otro.txt:1-3`.\n' "$BASE" >"$F"
esperar_rc "6: una ruta declarada en Nuevos no cuenta como falla" 0 -- correr "$F"
esperar_sin_citas "6: ni se reporta como no existe" "no existe" -- correr "$F"
F="$TMP/nuevos-falla.md"
printf 'Base: %s\nNuevos: src/lib/nuevo.txt\n\nVer `src/lib/nuevo.txt:1` y `src/lib/sin-declarar.txt:1`.\n' "$BASE" >"$F"
esperar_cita "6: lo no declarado sigue saliendo no existe" "src/lib/sin-declarar.txt:1" "no existe" -- correr "$F"
esperar_rc "6: y sigue fallando" error -- correr "$F"

# ── 7. ficha sin Base ───────────────────────────────────────────────────────
F="$TMP/sin-base.md"
printf 'Ver `src/lib/uno.txt:3`.\n' >"$F"
esperar_rc "7: una ficha sin Base: sale con error" error -- correr "$F"
esperar_texto "7: y lo dice" "Base" -- correr "$F"

# ── 8. nunca "verificado" ───────────────────────────────────────────────────
esperar_sin "8: la salida de una ficha que pasa no dice verificado" "verificado" -- correr "$(ficha pasa 'Ver `src/lib/uno.txt:3`.')"
esperar_sin "8: la de una que falla no dice verificado" "verificado" -- correr "$(ficha falla 'Ver `src/lib/uno.txt:99`.')"
esperar_sin "8: la de una sin Base no dice verificado" "verificado" -- correr "$TMP/sin-base.md"

# ── 9. columna Hoy ──────────────────────────────────────────────────────────
F="$TMP/hoy-prosa.md"
cat >"$F" <<EOT
Base: $BASE

| Regla | Fuente | Hoy |
| --- | --- | --- |
| Una regla | \`src/lib/uno.txt:2\` | nuevo |
| Otra regla | \`src/lib/uno.txt:1-3\` | La validación se hace a mano y no hay una línea que la cubra |
EOT
esperar_rc "9: una celda Hoy en prosa, sin cita, no falla" 0 -- correr "$F"
F="$TMP/hoy-cita.md"
cat >"$F" <<EOT
Base: $BASE

| Regla | Fuente | Hoy |
| --- | --- | --- |
| Una regla | \`src/lib/uno.txt:2\` | nuevo |
| Otra regla | \`src/lib/uno.txt:1\` | Se valida en \`src/lib/uno.txt:99\` |
EOT
esperar_cita "9: una celda Hoy con una cita que no existe sale no existe" "src/lib/uno.txt:99" "no existe" -- correr "$F"
esperar_rc "9: y hace fallar" error -- correr "$F"

# ── 10. la ficha por stdin da el mismo resultado ───────────────────────────
por_stdin() { cat "$1" | "$SCRIPT" - --repo "$REPO"; }
por_tubo() { cat "$1" | "$SCRIPT" --repo "$REPO"; }
F="$(ficha stdin 'Ver `src/lib/uno.txt:3` y `src/lib/uno.txt:99`.')"
esperar_cita "10: con - la cita que existe sale existe" "src/lib/uno.txt:3" "existe" -- por_stdin "$F"
esperar_cita "10: con - la que no existe sale no existe" "src/lib/uno.txt:99" "no existe" -- por_stdin "$F"
esperar_cita "10: sin archivo y con stdin en tubería sale existe" "src/lib/uno.txt:3" "existe" -- por_tubo "$F"
esperar_cita "10: sin archivo y con stdin en tubería sale no existe" "src/lib/uno.txt:99" "no existe" -- por_tubo "$F"
F="$(ficha stdin-ok 'Ver `src/lib/uno.txt:3`.')"
esperar_rc "10: con - una ficha correcta sale con 0" 0 -- por_stdin "$F"
esperar_rc "10: sin archivo una ficha correcta sale con 0" 0 -- por_tubo "$F"

# ── 11. fin de línea CRLF ───────────────────────────────────────────────────
F="$TMP/crlf.md"
printf 'Base: %s\r\nNuevos: src/lib/nuevo.txt, src/lib/otro.txt\r\n\r\nVer `src/lib/uno.txt:3`, `src/lib/nuevo.txt:1` y `src/lib/otro.txt:1`.\r\n' "$BASE" >"$F"
esperar_rc "11: una ficha CRLF se lee como una LF (Base y Nuevos)" 0 -- correr "$F"
esperar_cita "11: la cita de una ficha CRLF sale existe" "src/lib/uno.txt:3" "existe" -- correr "$F"
esperar_sin_citas "11: y la última ruta de Nuevos queda eximida" "no existe" -- correr "$F"

# ── 12. sólo cuenta lo que va entre comillas invertidas ─────────────────────
F="$(ficha prosa 'Ver `src/lib/uno.txt:3`. Habla con api.example.com:443 y mira ruta/x.txt:3 en prosa.')"
esperar_rc "12: algo con forma de cita fuera de comillas no cambia el código de salida" 0 -- correr "$F"
esperar_linea "12: ruta/x.txt:3 en prosa sale fuera de formato" "ruta/x.txt:3" "fuera de formato" -- correr "$F"
esperar_linea "12: api.example.com:443 en prosa sale fuera de formato" "api.example.com:443" "fuera de formato" -- correr "$F"
esperar_sin_citas "12: y no sale no existe" "no existe" -- correr "$F"

# ── 13. rutas con [ ] ( ) @ ─────────────────────────────────────────────────
F="$(ficha raras 'Ver `app/[id]/page.tsx:1`, `src/(auth)/a.ts:1` y `packages/@s/x.ts:1`.')"
esperar_cita "13: ruta con [ ] sale existe" "app/[id]/page.tsx:1" "existe" -- correr "$F"
esperar_cita "13: ruta con ( ) sale existe" "src/(auth)/a.ts:1" "existe" -- correr "$F"
esperar_cita "13: ruta con @ sale existe" "packages/@s/x.ts:1" "existe" -- correr "$F"

# ── 14. número de línea enorme ──────────────────────────────────────────────
F="$(ficha enorme 'Ver `src/lib/uno.txt:99999999999999999999`.')"
esperar_cita "14: una línea enorme sale no existe" "src/lib/uno.txt:99999999999999999999" "no existe" -- correr "$F"
esperar_rc "14: y el script sale con error" error -- correr "$F"

# ── 15. lista de líneas ─────────────────────────────────────────────────────
F="$(ficha lista 'Ver `src/lib/uno.txt:2,99`.')"
esperar_cita "15: el 99 de una lista fuera del archivo sale no existe" "99" "no existe" -- correr "$F"
esperar_rc "15: y el script sale con error" error -- correr "$F"

# ── 16. fragmento tras la comilla de cierre o tras un espacio ───────────────
F="$(ficha frag-pegado 'Ver `src/lib/uno.txt:2`«gamma».')"
esperar_cita "16: fragmento que no coincide, pegado a la comilla de cierre, sale no existe" "src/lib/uno.txt:2" "no existe" -- correr "$F"
F="$(ficha frag-espacio 'Ver `src/lib/uno.txt:2` «gamma».')"
esperar_cita "16: fragmento que no coincide, tras un espacio, sale no existe" "src/lib/uno.txt:2" "no existe" -- correr "$F"
F="$(ficha frag-pegado-ok 'Ver `src/lib/uno.txt:2`«beta».')"
esperar_cita "16: fragmento que coincide, pegado a la comilla de cierre, sale existe" "src/lib/uno.txt:2" "existe" -- correr "$F"
F="$(ficha frag-espacio-ok 'Ver `src/lib/uno.txt:2` «beta».')"
esperar_cita "16: fragmento que coincide, tras un espacio, sale existe" "src/lib/uno.txt:2" "existe" -- correr "$F"

# ── 17. fuera de formato dentro de comillas invertidas ──────────────────────
F="$(ficha formato 'Ver `~/x:1`, `$HOME/x:1` y `main:src/lib/uno.txt:1`.')"
# shellcheck disable=SC2088  # la tilde va literal: es lo que dice la cita
esperar_linea "17: ~/x:1 sale fuera de formato" "~/x:1" "fuera de formato" -- correr "$F"
esperar_linea "17: \$HOME/x:1 sale fuera de formato" "HOME/x:1" "fuera de formato" -- correr "$F"
esperar_linea "17: rama:ruta:1 sale fuera de formato" "main:src/lib/uno.txt:1" "fuera de formato" -- correr "$F"
esperar_rc "17: y no hacen fallar" 0 -- correr "$F"
esperar_sin_citas "17: ni salen no existe" "no existe" -- correr "$F"

# ── 18. Nuevos: no exime lo que ya existe en Base ───────────────────────────
F="$TMP/nuevos-existente.md"
printf 'Base: %s\nNuevos: src/lib/uno.txt\n\nVer `src/lib/uno.txt:99`.\n' "$BASE" >"$F"
esperar_cita "18: una ruta de Nuevos que existe en Base se comprueba" "src/lib/uno.txt:99" "no existe" -- correr "$F"
esperar_rc "18: y hace fallar" error -- correr "$F"

# ── 19. Base: debe ser un sha hexadecimal ───────────────────────────────────
for ref in main HEAD; do
  F="$TMP/base-$ref.md"
  printf 'Base: %s\n\nVer `src/lib/uno.txt:3`.\n' "$ref" >"$F"
  esperar_rc "19: Base: $ref (no es un sha) sale con error" error -- correr "$F"
  esperar_texto "19: Base: $ref lo dice" "Base" -- correr "$F"
done

# ── 20. última línea: resumen con los conteos ───────────────────────────────
resumen() { "$@" 2>&1 | tail -n 1; }
conteos() { resumen "$@" | grep -o '[0-9]\+' | tr '\n' ' '; }
completo() { local l; l="$(resumen "$@")"; [[ "$l" == *"no existe"* && "$l" == *"fuera de formato"* && "$l" != *"src/"* ]] && echo completo; }
F="$(ficha resumen 'Ver `src/lib/uno.txt:1`, `src/lib/uno.txt:2`, `src/lib/uno.txt:99` y `~/x:1`.')"
esperar_texto "20: el resumen nombra existe, no existe y fuera de formato" "completo" -- completo correr "$F"
esperar_texto "20: los conteos son 2 existe, 1 no existe, 1 fuera de formato (en ese orden)" "2 1 1 " -- conteos correr "$F"

# ── 21. caracterización: lo que ya funciona ─────────────────────────────────
F="$(ficha repetidas 'Ver `src/lib/uno.txt:3` y otra vez `src/lib/uno.txt:3`.')"
esperar_veces "21: una cita repetida sale una vez" "src/lib/uno.txt:3" 1 -- correr "$F"
esperar_cita "21: un rango invertido sale no existe" "src/lib/uno.txt:3-1" "no existe" -- correr "$(ficha invertido 'Ver `src/lib/uno.txt:3-1`.')"
esperar_rc "21: sin argumentos sale con error" error -- "$SCRIPT" </dev/null
esperar_texto "21: sin argumentos muestra el uso" "comprobar-citas <ficha>" -- "$SCRIPT" </dev/null
esperar_rc "21: una opción desconocida sale con error" error -- "$SCRIPT" --nada "$TMP/pasa.md"
esperar_texto "21: una opción desconocida muestra el uso" "comprobar-citas <ficha>" -- "$SCRIPT" --nada "$TMP/pasa.md"
F="$(ficha sin-citas 'Nada que citar aquí.')"
esperar_texto "21: una ficha sin citas dice sin citas" "sin citas" -- correr "$F"
esperar_rc "21: y sale con 0" 0 -- correr "$F"
F="$(ficha url-hora 'Ver `src/lib/uno.txt:3`; https://host:443/x a las 10:30.')"
esperar_sin "21: una URL en prosa no aparece como cita" "host:443" -- correr "$F"
esperar_sin "21: una hora en prosa no aparece como cita" "10:30" -- correr "$F"

# ── 22. Base: con un ref que no es hexadecimal ──────────────────────────────
F="$TMP/base-rama.md"
printf 'Base: feature-x\n\nVer `src/lib/uno.txt:3`.\n' >"$F"
esperar_rc "22: Base: una rama de 7+ caracteres sale con error" error -- correr "$F"
esperar_texto "22: y lo dice" "Base" -- correr "$F"

# ── 23. Base: un sha bien formado que no es un commit ───────────────────────
F="$TMP/base-cero.md"
printf 'Base: 0000000000000000000000000000000000000000\n\nVer `src/lib/uno.txt:3`.\n' >"$F"
esperar_rc "23: Base: un sha que no es un commit sale con error" error -- correr "$F"
esperar_texto "23: y lo dice" "Base" -- correr "$F"

# ── 24. CRLF por stdin ──────────────────────────────────────────────────────
esperar_rc "24: una ficha CRLF por stdin (-) sale con 0" 0 -- por_stdin "$TMP/crlf.md"
esperar_cita "24: su cita sale existe" "src/lib/uno.txt:3" "existe" -- por_stdin "$TMP/crlf.md"
esperar_sin_citas "24: y la última ruta de Nuevos queda eximida" "no existe" -- por_stdin "$TMP/crlf.md"
esperar_rc "24: una ficha CRLF por tubería sin - sale con 0" 0 -- por_tubo "$TMP/crlf.md"

# ── 25. comillas en Base: y Nuevos:; sólo cuenta el primer Nuevos: ──────────
F="$TMP/comillas-lineas.md"
printf 'Base: `%s`\nNuevos: `src/lib/nuevo.txt`, `src/lib/otro.txt`\nNuevos: `src/lib/segundo.txt`\n\nVer `src/lib/uno.txt:1`, `src/lib/nuevo.txt:1`, `src/lib/otro.txt:1` y `src/lib/segundo.txt:1`.\n' "$BASE" >"$F"
esperar_cita "25: Base: entre comillas se lee" "src/lib/uno.txt:1" "existe" -- correr "$F"
esperar_sin "25: las rutas del primer Nuevos: entre comillas se eximen" "src/lib/nuevo.txt" -- correr "$F"
esperar_sin "25: también la última de la lista" "src/lib/otro.txt" -- correr "$F"
esperar_cita "25: un segundo Nuevos: no cuenta" "src/lib/segundo.txt:1" "no existe" -- correr "$F"
esperar_rc "25: y hace fallar" error -- correr "$F"

# ── 26. argumentos incorrectos ──────────────────────────────────────────────
F="$(ficha args 'Ver `src/lib/uno.txt:3`.')"
esperar_rc "26: una opción desconocida con ficha sale con error" error -- "$SCRIPT" --nada "$F" </dev/null
esperar_rc "26: --repo sin valor sale con error" error -- "$SCRIPT" "$F" --repo </dev/null
esperar_texto "26: --repo sin valor muestra el uso" "comprobar-citas <ficha>" -- "$SCRIPT" "$F" --repo </dev/null
esperar_rc "26: dos fichas salen con error" error -- "$SCRIPT" "$F" "$F" --repo "$REPO" </dev/null
esperar_texto "26: dos fichas muestran el uso" "comprobar-citas <ficha>" -- "$SCRIPT" "$F" "$F" --repo "$REPO" </dev/null
esperar_texto "26: una opción desconocida sola muestra el uso" "comprobar-citas <ficha>" -- "$SCRIPT" --nada --repo "$REPO" </dev/null
esperar_rc "26: - y una ficha salen con error" error -- "$SCRIPT" - "$F" --repo "$REPO" </dev/null
esperar_texto "26: - y una ficha muestran el uso" "comprobar-citas <ficha>" -- "$SCRIPT" - "$F" --repo "$REPO" </dev/null
esperar_rc "26: una ficha y - salen con error" error -- "$SCRIPT" "$F" - --repo "$REPO" </dev/null
esperar_texto "26: una ficha y - muestran el uso" "comprobar-citas <ficha>" -- "$SCRIPT" "$F" - --repo "$REPO" </dev/null

# ── 27. ruta sin . ni / entre comillas invertidas ───────────────────────────
F="$(ficha sin-punto 'Ver `justfile:1`, `justfile:99999` y `localhost:8080`.')"
esperar_cita "27: un archivo de la raíz de Base sin . ni / se comprueba" "justfile:1" "existe" -- correr "$F"
esperar_cita "27: y una línea fuera de él sale no existe" "justfile:99999" "no existe" -- correr "$F"
esperar_sin "27: una palabra que no es archivo en Base no aparece" "localhost:8080" -- correr "$F"

# ── 28. forma mixta ruta:a,b-c ──────────────────────────────────────────────
F="$(ficha mixta 'Ver `src/lib/uno.txt:1,2-4`, `src/lib/uno.txt:1-2,4`, `src/lib/uno.txt:1,2-99`, `src/lib/uno.txt:1-2,99` y `src/lib/uno.txt:99,1-2`.')"
esperar_cita "28: a,b-c dentro del archivo sale existe" "src/lib/uno.txt:1,2-4" "existe" -- correr "$F"
esperar_cita "28: a-b,c dentro del archivo sale existe" "src/lib/uno.txt:1-2,4" "existe" -- correr "$F"
esperar_cita "28: a,b-c con el final fuera sale no existe" "src/lib/uno.txt:1,2-99" "no existe" -- correr "$F"
esperar_cita "28: a-b,c con el último fuera sale no existe" "src/lib/uno.txt:1-2,99" "no existe" -- correr "$F"
esperar_cita "28: con el primero fuera sale no existe" "src/lib/uno.txt:99,1-2" "no existe" -- correr "$F"

# ── 29. rutas que no son del repo entre comillas invertidas ─────────────────
F="$(ficha ajenas 'Ver `api.example.com:443`, `ghcr.io/org/img:3` y `/etc/hosts:1`.')"
esperar_linea "29: un host con puerto sale fuera de formato" "api.example.com:443" "fuera de formato" -- correr "$F"
esperar_linea "29: una imagen con etiqueta sale fuera de formato" "ghcr.io/org/img:3" "fuera de formato" -- correr "$F"
esperar_linea "29: una ruta absoluta sale fuera de formato" "/etc/hosts:1" "fuera de formato" -- correr "$F"
esperar_rc "29: y no cambian el código de salida" 0 -- correr "$F"
esperar_sin "29: ni sale un error de git" "fatal:" -- correr "$F"

# ── 30. \| de una tabla markdown dentro del fragmento ───────────────────────
F="$(ficha tabla 'Ver `src/lib/tabla.txt:1«x\|y»`.')"
esperar_cita "30: un fragmento con \\| se compara como |" "src/lib/tabla.txt:1" "existe" -- correr "$F"

# ── 31. enlace simbólico en Base ────────────────────────────────────────────
F="$(ficha enlace 'Ver `src/lib/enlace.txt:1`.')"
esperar_linea "31: un enlace simbólico sale fuera de formato" "src/lib/enlace.txt:1" "fuera de formato" -- correr "$F"
esperar_rc "31: y no hace fallar" 0 -- correr "$F"

# ── 32. el » de cierre es necesario ─────────────────────────────────────────
F="$(ficha sin-cierre 'Ver `src/lib/uno.txt:2«beta`.')"
esperar_linea "32: un fragmento sin » sale fuera de formato" "src/lib/uno.txt:2" "fuera de formato" -- correr "$F"
esperar_rc "32: y no hace fallar" 0 -- correr "$F"

# ── 33. una cita fuera de formato sale una vez y se cuenta ──────────────────
F="$(ficha formato 'Ver `/etc/hosts:1`, `otro/dir/x.txt:1` y `src/lib/enlace.txt:1`.')"
esperar_veces "33: una ruta absoluta sale en una sola línea" "/etc/hosts:1" 1 -- correr "$F"
esperar_veces "33: un primer componente ajeno a la raíz sale en una sola línea" "otro/dir/x.txt:1" 1 -- correr "$F"
esperar_veces "33: un enlace simbólico sale en una sola línea" "src/lib/enlace.txt:1" 1 -- correr "$F"
esperar_veces "33: el resumen cuenta 0 existe y 3 fuera de formato" "0 existe, 0 no existe, 3 fuera de formato" 1 -- correr "$F"

# ── 34. un span sin : no hereda la cita anterior ────────────────────────────
F="$(ficha herencia 'Ver `src/lib/uno.txt:1` y `texto`.')"
esperar_veces "34: la cita anterior sale una sola vez" "src/lib/uno.txt:1" 1 -- correr "$F"
esperar_sin_citas "34: el span sin : no produce cita" "texto" -- correr "$F"

# ── 35. una cita en prosa antes de un span ──────────────────────────────────
F="$(ficha prosa-span 'Ver src/lib/uno.txt:3 y luego `src/lib/uno.txt:1`.')"
esperar_linea "35: la cita en prosa sale fuera de formato" "src/lib/uno.txt:3" "fuera de formato" -- correr "$F"
esperar_cita "35: y la del span sale existe" "src/lib/uno.txt:1" "existe" -- correr "$F"

# ── 36. Base: ausente o demasiado corta ─────────────────────────────────────
F="$TMP/sin-base.md"
printf 'Ver `src/lib/uno.txt:3`.\n' >"$F"
esperar_rc "36: una ficha sin Base: sale con error" error -- correr "$F"
esperar_texto "36: dice que falta la línea Base" "no tiene la línea \`Base:" -- correr "$F"
esperar_sin "36: y no la confunde con otro error de formato" "caracteres" -- correr "$F"
F="$TMP/base-corta.md"
printf 'Base: abc\n\nVer `src/lib/uno.txt:3`.\n' >"$F"
esperar_rc "36: Base: abc sale con error" error -- correr "$F"
esperar_texto "36: Base: abc dice Base" "Base: abc" -- correr "$F"
esperar_texto "36: y que no tiene entre 7 y 40 caracteres" "entre 7 y 40" -- correr "$F"

# ── resumen ─────────────────────────────────────────────────────────────────
printf '%s ok, %s fallan\n' "$ok" "$mal"
[ "$mal" = 0 ]
