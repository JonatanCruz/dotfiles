#!/usr/bin/env bash
# Pruebas de claude/.claude/bin/comprobar-citas: cada cita `ruta:línea` o `ruta:a-b` de una
# ficha sale "existe" o "no existe" contra el sha de su línea `Base:`. Herméticas: el repo
# git y las fichas se crean en un directorio temporal.
#
#   scripts/tests/comprobar-citas.sh   → sale 1 si algún caso falla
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

# ── repo ────────────────────────────────────────────────────────────────────
# En Base: src/lib/uno.txt (5 líneas) y src/lib/borrado.txt.
# Después de Base: uno.txt crece a 10 líneas, aparece src/lib/posterior.txt y
# borrado.txt se borra del disco. Así un "existe" o "no existe" correcto sólo sale de
# leer el sha, no el disco.
REPO="$TMP/repo"
mkdir -p "$REPO/src/lib"
git_() { git -C "$REPO" -c user.name=t -c user.email=t@example.com "$@"; }
git_ init -q
printf 'alfa\nbeta\ngamma\ndelta\nepsilon\n' >"$REPO/src/lib/uno.txt"
printf 'solo\n' >"$REPO/src/lib/borrado.txt"
git_ add -A
git_ commit -q -m base
BASE="$(git_ rev-parse --short HEAD)"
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
F="$(ficha existe 'Ver src/lib/uno.txt:3 en el código.')"
esperar_cita "1: ruta:línea que existe sale existe" "src/lib/uno.txt:3" "existe" -- correr "$F"
esperar_rc "1: y el script sale con 0" 0 -- correr "$F"
F="$(ficha borrado 'Ver src/lib/borrado.txt:1 (ya no está en el disco).')"
esperar_cita "1: lo que existe en Base y no en el disco sale existe" "src/lib/borrado.txt:1" "existe" -- correr "$F"

# ── 2. ruta ausente en Base ─────────────────────────────────────────────────
F="$(ficha ausente 'Ver src/lib/posterior.txt:1 y src/lib/nada.txt:1.')"
esperar_cita "2: ruta que sólo está en el disco sale no existe" "src/lib/posterior.txt:1" "no existe" -- correr "$F"
esperar_cita "2: ruta que no está en ninguna parte sale no existe" "src/lib/nada.txt:1" "no existe" -- correr "$F"
esperar_rc "2: y el script sale con error" error -- correr "$F"

# ── 3. línea fuera del archivo ──────────────────────────────────────────────
F="$(ficha fuera 'Ver src/lib/uno.txt:6 y src/lib/uno.txt:99.')"
esperar_cita "3: línea tras el final de Base (dentro del disco) sale no existe" "src/lib/uno.txt:6" "no existe" -- correr "$F"
esperar_cita "3: línea muy lejana sale no existe" "src/lib/uno.txt:99" "no existe" -- correr "$F"
esperar_cita "3: la última línea de Base sí existe" "src/lib/uno.txt:5" "existe" -- correr "$(ficha ultima 'Ver src/lib/uno.txt:5.')"
esperar_cita "3: la línea 0 no existe" "src/lib/uno.txt:0" "no existe" -- correr "$(ficha cero 'Ver src/lib/uno.txt:0.')"

# ── 4. rangos ───────────────────────────────────────────────────────────────
F="$(ficha rangos 'Ver src/lib/uno.txt:2-4, src/lib/uno.txt:1-5, src/lib/uno.txt:4-7.')"
esperar_cita "4: rango dentro del archivo sale existe" "src/lib/uno.txt:2-4" "existe" -- correr "$F"
esperar_cita "4: rango hasta la última línea sale existe" "src/lib/uno.txt:1-5" "existe" -- correr "$F"
esperar_cita "4: rango que se pasa del final sale no existe" "src/lib/uno.txt:4-7" "no existe" -- correr "$F"

# ── 5. fragmento ────────────────────────────────────────────────────────────
F="$(ficha fragmentos 'Ver src/lib/uno.txt:2«beta», src/lib/uno.txt:2«gamma», src/lib/uno.txt:2-3«gamma», src/lib/uno.txt:6«zeta».')"
esperar_cita "5: fragmento que aparece en la línea sale existe" "src/lib/uno.txt:2«beta»" "existe" -- correr "$F"
esperar_cita "5: fragmento distinto sale no existe" "src/lib/uno.txt:2«gamma»" "no existe" -- correr "$F"
esperar_cita "5: fragmento dentro del rango sale existe" "src/lib/uno.txt:2-3«gamma»" "existe" -- correr "$F"
esperar_cita "5: fragmento que sólo está en el disco sale no existe" "src/lib/uno.txt:6«zeta»" "no existe" -- correr "$F"
esperar_rc "5: un fragmento distinto hace salir con error" error -- correr "$F"

# ── 6. rutas declaradas nuevas ──────────────────────────────────────────────
F="$TMP/nuevos.md"
printf 'Base: %s\nNuevos: src/lib/nuevo.txt, src/lib/otro.txt\n\nVer src/lib/uno.txt:1, src/lib/nuevo.txt:1 y src/lib/otro.txt:1-3.\n' "$BASE" >"$F"
esperar_rc "6: una ruta declarada en Nuevos no cuenta como falla" 0 -- correr "$F"
esperar_sin "6: ni se reporta como no existe" "no existe" -- correr "$F"
F="$TMP/nuevos-falla.md"
printf 'Base: %s\nNuevos: src/lib/nuevo.txt\n\nVer src/lib/nuevo.txt:1 y src/lib/sin-declarar.txt:1.\n' "$BASE" >"$F"
esperar_cita "6: lo no declarado sigue saliendo no existe" "src/lib/sin-declarar.txt:1" "no existe" -- correr "$F"
esperar_rc "6: y sigue fallando" error -- correr "$F"

# ── 7. ficha sin Base ───────────────────────────────────────────────────────
F="$TMP/sin-base.md"
printf 'Ver src/lib/uno.txt:3.\n' >"$F"
esperar_rc "7: una ficha sin Base: sale con error" error -- correr "$F"
esperar_texto "7: y lo dice" "Base" -- correr "$F"

# ── 8. nunca "verificado" ───────────────────────────────────────────────────
esperar_sin "8: la salida de una ficha que pasa no dice verificado" "verificado" -- correr "$(ficha pasa 'Ver src/lib/uno.txt:3.')"
esperar_sin "8: la de una que falla no dice verificado" "verificado" -- correr "$(ficha falla 'Ver src/lib/uno.txt:99.')"
esperar_sin "8: la de una sin Base no dice verificado" "verificado" -- correr "$TMP/sin-base.md"

# ── 9. columna Hoy ──────────────────────────────────────────────────────────
F="$TMP/hoy-prosa.md"
cat >"$F" <<EOT
Base: $BASE

| Regla | Fuente | Hoy |
| --- | --- | --- |
| Una regla | src/lib/uno.txt:2 | nuevo |
| Otra regla | src/lib/uno.txt:1-3 | La validación se hace a mano y no hay una línea que la cubra |
EOT
esperar_rc "9: una celda Hoy en prosa, sin cita, no falla" 0 -- correr "$F"
F="$TMP/hoy-cita.md"
cat >"$F" <<EOT
Base: $BASE

| Regla | Fuente | Hoy |
| --- | --- | --- |
| Una regla | src/lib/uno.txt:2 | nuevo |
| Otra regla | src/lib/uno.txt:1 | Se valida en src/lib/uno.txt:99 |
EOT
esperar_cita "9: una celda Hoy con una cita que no existe sale no existe" "src/lib/uno.txt:99" "no existe" -- correr "$F"
esperar_rc "9: y hace fallar" error -- correr "$F"

# ── resumen ─────────────────────────────────────────────────────────────────
printf '%s ok, %s fallan\n' "$ok" "$mal"
[ "$mal" = 0 ]
