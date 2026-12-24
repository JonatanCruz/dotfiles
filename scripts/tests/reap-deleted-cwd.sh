#!/usr/bin/env bash
# Pruebas de scripts/reap-deleted-cwd.sh y de su sección en health-check.sh. Linux.
# Herméticas: cada caso crea su propio alcance (`--scope`) en un directorio temporal y
# sólo actúa sobre los procesos que él mismo lanzó; al salir se cierra todo lo que
# quede con su carpeta bajo el directorio temporal.
#
#   scripts/tests/reap-deleted-cwd.sh   → sale 1 si algún caso falla
set -uo pipefail

RAIZ="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
SCRIPT="$RAIZ/scripts/reap-deleted-cwd.sh"
HEALTH="$RAIZ/scripts/health-check.sh"
TMP="$(mktemp -d)"
ok=0
mal=0
errores=()
SALIDA=""
RC=0
PID=""
HIJO=""
CARPETA=""

limpiar() {
  disown -a 2>/dev/null
  local d c
  for d in /proc/[0-9]*; do
    c="$(readlink "$d/cwd" 2>/dev/null)" || continue
    case "$c" in "$TMP"/*) kill -9 "${d#/proc/}" 2>/dev/null ;; esac
  done
  rm -rf "$TMP"
}
trap limpiar EXIT

# ── ayudas ──────────────────────────────────────────────────────────────────
# hasta <comando…>: sondea hasta 5 s a que el comando salga 0.
hasta() {
  for _ in $(seq 100); do
    "$@" && return 0
    sleep 0.05
  done
  return 1
}
vivo() {
  local estado
  estado="$(sed 's/.*) //' "/proc/$1/stat" 2>/dev/null | cut -c1)"
  [ -n "$estado" ] && [ "$estado" != "Z" ]
}
muerto() { ! vivo "$1"; }
cwd_es() { [ "$(readlink "/proc/$1/cwd" 2>/dev/null)" = "$2" ]; }
# pid del proceso cuya carpeta es $1
pid_en() {
  local d c
  for d in /proc/[0-9]*; do
    c="$(readlink "$d/cwd" 2>/dev/null)" || continue
    if [ "$c" = "$1" ]; then
      echo "${d#/proc/}"
      return 0
    fi
  done
  return 1
}
nuevo_alcance() { mktemp -d "$TMP/alcance.XXXXXX"; }
# sin_palabra <palabra> <texto>: la palabra no aparece en el texto.
sin_palabra() { ! grep -qw "$1" <<<"$2"; }
con_palabra() { grep -qw "$1" <<<"$2"; }

# afirmar <descripción> <comando…>
afirmar() {
  local desc="$1"
  shift
  "$@" || errores+=("$desc")
}
fin_caso() {
  local e
  if [ "${#errores[@]}" = 0 ]; then
    ok=$((ok + 1))
  else
    mal=$((mal + 1))
    printf '✗ %s\n' "$1"
    for e in "${errores[@]}"; do printf '    - %s\n' "$e"; done
    [ -n "$SALIDA" ] && printf '    salida (rc=%s):\n%s\n' "$RC" "$SALIDA"
  fi
  errores=()
  SALIDA=""
  RC=0
}

# correr <entrada> <args…>: ejecuta el script; deja SALIDA y RC.
correr() {
  local entrada="$1"
  shift
  if [ -n "$entrada" ]; then
    SALIDA="$(printf '%s\n' "$entrada" | "$SCRIPT" "$@" 2>&1)"
  else
    SALIDA="$("$SCRIPT" "$@" 2>&1 </dev/null)"
  fi
  RC=$?
}

# lanzar_borrado <alcance>: sleep cuya carpeta se borra; deja PID y CARPETA.
lanzar_borrado() {
  CARPETA="$1/trabajo"
  mkdir -p "$CARPETA"
  bash -c 'cd "$1" && exec sleep 120' _ "$CARPETA" </dev/null >/dev/null 2>&1 &
  PID=$!
  hasta cwd_es "$PID" "$CARPETA"
  rmdir "$CARPETA"
  hasta cwd_es "$PID" "$CARPETA (deleted)"
}

# lanzar_padre_hijo <alcance>: bash con un sleep hijo, ambos con la carpeta borrada;
# deja PID (padre), HIJO y CARPETA.
lanzar_padre_hijo() {
  CARPETA="$1/trabajo"
  mkdir -p "$CARPETA"
  bash -c 'cd "$1" && sleep 120 & echo $! >"$2"; wait' _ "$CARPETA" "$1/hijo.pid" </dev/null >/dev/null 2>&1 &
  PID=$!
  hasta test -s "$1/hijo.pid"
  HIJO="$(cat "$1/hijo.pid")"
  hasta cwd_es "$HIJO" "$CARPETA"
  rmdir "$CARPETA"
  hasta cwd_es "$PID" "$CARPETA (deleted)"
  hasta cwd_es "$HIJO" "$CARPETA (deleted)"
}

# ── 1. lista un proceso con la carpeta borrada y no lo mata ─────────────────
A="$(nuevo_alcance)"
lanzar_borrado "$A"
correr "" --scope "$A"
afirmar "sale 0" test "$RC" = 0
afirmar "muestra el PID" con_palabra "$PID" "$SALIDA"
afirmar "muestra el PID del padre" con_palabra "$$" "$SALIDA"
afirmar "muestra el comando" grep -q "sleep" <<<"$SALIDA"
afirmar "muestra el RSS" grep -qiE 'rss[^0-9]*[0-9]' <<<"$SALIDA"
afirmar "muestra la carpeta borrada" grep -qF "$CARPETA" <<<"$SALIDA"
afirmar "no lo mata" vivo "$PID"
fin_caso "lista un proceso cuya carpeta fue borrada (PID, padre, comando, RSS, carpeta) y no lo mata"

# ── 2. carpeta que existe ───────────────────────────────────────────────────
A="$(nuevo_alcance)"
mkdir "$A/viva"
(cd "$A/viva" && exec sleep 120) </dev/null >/dev/null 2>&1 &
PID=$!
hasta cwd_es "$PID" "$A/viva"
correr "" --scope "$A"
afirmar "sale 0" test "$RC" = 0
afirmar "no lo lista" sin_palabra "$PID" "$SALIDA"
afirmar "dice none" grep -q "none" <<<"$SALIDA"
afirmar "sigue vivo" vivo "$PID"
fin_caso "no lista un proceso en una carpeta que existe"

# ── 3. carpeta viva llamada "x (deleted)" ───────────────────────────────────
A="$(nuevo_alcance)"
mkdir "$A/x (deleted)"
(cd "$A/x (deleted)" && exec sleep 120) </dev/null >/dev/null 2>&1 &
PID=$!
hasta cwd_es "$PID" "$A/x (deleted)"
correr "" --scope "$A"
afirmar "sale 0" test "$RC" = 0
afirmar "no lo lista" sin_palabra "$PID" "$SALIDA"
afirmar "dice none" grep -q "none" <<<"$SALIDA"
afirmar "sigue vivo" vivo "$PID"
fin_caso 'no lista un proceso en una carpeta viva llamada "x (deleted)"'

# ── 4. --kill con "y": mueren el proceso y su hijo ──────────────────────────
A="$(nuevo_alcance)"
lanzar_padre_hijo "$A"
correr y --scope "$A" --kill
afirmar "sale 0" test "$RC" = 0
afirmar "muere el proceso" hasta muerto "$PID"
afirmar "muere el hijo" hasta muerto "$HIJO"
fin_caso 'con --kill y "y", mueren el proceso y su hijo'

# ── 5. --kill con "n": no muere nada ────────────────────────────────────────
A="$(nuevo_alcance)"
lanzar_padre_hijo "$A"
correr n --scope "$A" --kill
afirmar "sale 0" test "$RC" = 0
sleep 0.5
afirmar "sigue vivo el proceso" vivo "$PID"
afirmar "sigue vivo el hijo" vivo "$HIJO"
fin_caso 'con --kill y "n", no muere nada'

# ── 6. líder de grupo con terminal viva: omitido y vivo ─────────────────────
A="$(nuevo_alcance)"
CARPETA="$A/trabajo"
mkdir "$CARPETA"
{ sleep 150 | script -qfc "cd '$CARPETA' && exec sleep 120" /dev/null; } >/dev/null 2>&1 &
hasta pid_en "$CARPETA"
PID="$(pid_en "$CARPETA")"
rmdir "$CARPETA"
hasta cwd_es "$PID" "$CARPETA (deleted)"
# precondición: líder de su grupo (pgrp = pid) y con terminal (tty_nr != 0)
read -r pgrp tty < <(sed 's/.*) //' "/proc/$PID/stat" | awk '{print $3, $5}')
afirmar "precondición del test: el proceso es líder de grupo con terminal" \
  test "$pgrp" = "$PID" -a "${tty:-0}" != 0
correr y --scope "$A" --kill
afirmar "sale 0" test "$RC" = 0
afirmar "aparece (como omitido) con su PID" con_palabra "$PID" "$SALIDA"
sleep 0.5
afirmar "sigue vivo tras --kill" vivo "$PID"
fin_caso "un líder de grupo con terminal viva en carpeta borrada aparece como omitido y sigue vivo tras --kill"

# ── 7. hijo en carpeta viva sobrevive a su padre ────────────────────────────
A="$(nuevo_alcance)"
mkdir "$A/trabajo" "$A/viva"
bash -c 'cd "$1" && { (cd "$2" && exec sleep 120) </dev/null >/dev/null 2>&1 & echo $! >"$3"; wait; }' \
  _ "$A/trabajo" "$A/viva" "$A/hijo.pid" </dev/null >/dev/null 2>&1 &
PID=$!
hasta test -s "$A/hijo.pid"
HIJO="$(cat "$A/hijo.pid")"
hasta cwd_es "$HIJO" "$A/viva"
rmdir "$A/trabajo"
hasta cwd_es "$PID" "$A/trabajo (deleted)"
correr y --scope "$A" --kill
afirmar "sale 0" test "$RC" = 0
afirmar "muere el padre de la carpeta borrada" hasta muerto "$PID"
sleep 0.5
afirmar "el hijo en carpeta viva sigue vivo" vivo "$HIJO"
fin_caso "un hijo con la carpeta viva sigue vivo aunque se cierre su padre de la carpeta borrada"

# ── 8. el script no se lista ni mata a sí mismo ni a su padre ───────────────
A="$(nuevo_alcance)"
lanzar_borrado "$A"
VICTIMA="$PID"
mkdir "$A/propia"
SALIDA="$(printf 'y\n' | bash -c '
  cd "$1" && rmdir "$1"
  echo "padre=$$"
  "$2" --scope "$3" --kill 2>&1
  echo "rc=$?"
  echo "padre-vivo"
' _ "$A/propia" "$SCRIPT" "$A" 2>&1)"
RC=$?
PADRE="$(sed -n 's/^padre=//p' <<<"$SALIDA")"
afirmar "el padre sigue ejecutándose tras el script" grep -qx "padre-vivo" <<<"$SALIDA"
afirmar "el script sale 0" grep -qx "rc=0" <<<"$SALIDA"
afirmar "el script sí actúa sobre el proceso ajeno" hasta muerto "$VICTIMA"
afirmar "no se lista al padre" sin_palabra "$PADRE" "$(grep -v '^padre=' <<<"$SALIDA")"
fin_caso "corriendo con cwd en carpeta borrada dentro del scope, no se lista ni mata a sí mismo ni a su padre"

# ── 9. procesos de vida corta durante el recorrido ──────────────────────────
A="$(nuevo_alcance)"
mkdir "$A/trabajo"
bash -c 'cd "$1" && while :; do /bin/sleep 0.01; done' _ "$A/trabajo" </dev/null >/dev/null 2>&1 &
PID=$!
hasta cwd_es "$PID" "$A/trabajo"
rmdir "$A/trabajo"
hasta cwd_es "$PID" "$A/trabajo (deleted)"
sin_error() { ! grep -qiE "indetermin|could not determine|no such file|cannot|error|unknown" <<<"$1"; }
for _ in $(seq 15); do
  correr "" --scope "$A"
  afirmar "sale 0" test "$RC" = 0
  afirmar "sin error de estado indeterminado" sin_error "$SALIDA"
  [ "${#errores[@]}" = 0 ] || break
done
if [ "${#errores[@]}" = 0 ]; then
  correr n --scope "$A" --kill
  afirmar 'con --kill y "n" también sale 0' test "$RC" = 0
  afirmar 'con --kill y "n" sin error de estado' sin_error "$SALIDA"
fi
fin_caso "con procesos de vida corta naciendo y muriendo en el scope, sale 0 y sin error de estado indeterminado"

# ── 10. health-check: sección con aviso y PID; nunca mata ───────────────────
A="$(nuevo_alcance)"
lanzar_borrado "$A"
SALIDA="$(bash "$HEALTH" 2>&1 </dev/null)"
RC=$?
seccion="$(sed -n '/Deleted-cwd processes/,/▶/p' <<<"$SALIDA")"
afirmar "tiene la sección Deleted-cwd processes" grep -q "Deleted-cwd processes" <<<"$SALIDA"
afirmar "la sección incluye el PID del proceso" con_palabra "$PID" "$seccion"
afirmar "el health-check no mata el proceso" vivo "$PID"
SALIDA="$seccion"
fin_caso "health-check muestra la sección con un aviso con el PID y no mata"

printf '\n%s ok, %s mal\n' "$ok" "$mal"
[ "$mal" = 0 ]
