#!/usr/bin/env bash
# Pruebas de scripts/list-deleted-cwd.sh y de su sección en health-check.sh. Linux.
# Herméticas: cada caso crea su propio alcance (`--scope`) en un directorio temporal y
# sólo lanza procesos propios; al salir se cierra, con kill -9, sólo lo que el test
# registró al lanzarlo y sus descendientes, y sólo si el PID sigue siendo el mismo
# proceso (misma hora de inicio).
#
#   scripts/tests/list-deleted-cwd.sh   → sale 1 si algún caso falla
set -uo pipefail

RAIZ="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
SCRIPT="$RAIZ/scripts/list-deleted-cwd.sh"
HEALTH="$RAIZ/scripts/health-check.sh"
TMP="$(mktemp -d)" || exit 1
BASE_TMP="${TMPDIR:-/tmp}"
case "$TMP" in
  "${BASE_TMP%/}"/?*) [ -d "$TMP" ] || exit 1 ;;
  *) echo "mktemp devolvió un directorio inesperado: '$TMP'" >&2; exit 1 ;;
esac
PIDS=()
ok=0
mal=0
errores=()
SALIDA=""
RC=0
PID=""
HIJO=""
CARPETA=""
BUCLE=""

# inicio <pid>: hora de inicio del proceso (campo 22 de /proc/<pid>/stat, completo).
inicio() {
  local linea
  local -a f=()
  # entero: el nombre del comando puede traer saltos de línea
  linea="$(cat "/proc/$1/stat" 2>/dev/null)" || return 1
  read -r -a f <<<"${linea##*) }"
  echo "${f[19]:-}"
}
# registrar <pid…>: el test sólo cierra lo que registra aquí (y sus descendientes),
# con su hora de inicio para no tocar un PID reciclado.
registrar() {
  local p i
  for p in "$@"; do
    i="$(inicio "$p")" && [ -n "$i" ] && PIDS+=("$p:$i")
  done
}
# arbol <pid…>: los pids y todos sus descendientes.
arbol() {
  local p hijos
  for p in "$@"; do
    echo "$p"
    mapfile -t hijos < <(pgrep -P "$p" 2>/dev/null)
    [ "${#hijos[@]}" = 0 ] || arbol "${hijos[@]}"
  done
}
limpiar() {
  disown -a 2>/dev/null
  local todos=() raices=() r
  for r in "${PIDS[@]}"; do
    [ "$(inicio "${r%%:*}")" = "${r#*:}" ] && raices+=("${r%%:*}")
  done
  if [ "${#raices[@]}" -gt 0 ]; then
    mapfile -t todos < <(arbol "${raices[@]}")
    [ "${#todos[@]}" = 0 ] || kill -9 "${todos[@]}" 2>/dev/null
  fi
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
sin_palabra() { ! grep -qw "$1" <<<"$2"; }
# no <comando…>: el comando falla.
no() { ! "$@"; }
sin_error() { ! grep -qiE "indetermin|could not determine|no such file|cannot|error" <<<"$1"; }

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

# correr <args…>: ejecuta el script (sin terminal); deja SALIDA (sin colores) y RC.
correr() {
  SALIDA="$("$SCRIPT" "$@" 2>&1 </dev/null)"
  RC=$?
  SALIDA="$(sed -E 's/\x1b\[[0-9;]*m//g' <<<"$SALIDA")"
}
# fila <pid>: la fila "• PID <pid> " de la salida.
fila() { grep -E "^[[:space:]]*• PID $1 " <<<"$SALIDA"; }
# campo <pid> <nombre>: valor de la columna (RSS, TTY, PPID) de la fila del proceso.
campo() { fila "$1" | sed -nE "s/.*(^|  )$2 ([^ ]+).*/\2/p" | head -1; }
# rss_ok <pid>: la RSS de la fila coincide con VmRSS de /proc/<pid>/status (±1 MB).
rss_ok() {
  local mb kb
  mb="$(campo "$1" RSS)"
  kb="$(awk '/^VmRSS:/ {print $2}' "/proc/$1/status" 2>/dev/null)"
  [[ "$mb" =~ ^[0-9]+$ && "$kb" =~ ^[0-9]+$ ]] || return 1
  local d=$((mb - kb / 1024))
  [ "${d#-}" -le 1 ]
}
# resumen <texto>: "N process(es), RSS M MB" de la línea de resumen.
resumen() { grep -oE -m1 '[0-9]+ process\(es\), RSS [0-9]+ MB' <<<"$1"; }
# sin_filas: la salida no trae ninguna fila de proceso.
sin_filas() { ! grep -qE '^[[:space:]]*• PID ' <<<"$SALIDA"; }
# existe: el script existe y es ejecutable (precondición de los casos de salida).
existe() { [ -x "$SCRIPT" ]; }

# lanzar_borrado <alcance>: sleep cuya carpeta se borra; deja PID y CARPETA.
lanzar_borrado() {
  CARPETA="$1/trabajo"
  mkdir -p "$CARPETA"
  bash -c 'cd "$1" && exec sleep 120' _ "$CARPETA" </dev/null >/dev/null 2>&1 &
  PID=$!
  registrar "$PID"
  hasta cwd_es "$PID" "$CARPETA"
  rmdir "$CARPETA"
  hasta cwd_es "$PID" "$CARPETA (deleted)"
}

# lanzar_padre_hijo <alcance>: bash con un sleep hijo, ambos con la carpeta borrada;
# deja PID (padre), HIJO y CARPETA.
lanzar_padre_hijo() {
  CARPETA="$1/trabajo"
  mkdir -p "$CARPETA"
  bash -c 'cd "$1" && { sleep 120 & echo $! >"$2"; wait; }' _ "$CARPETA" "$1/hijo.pid" </dev/null >/dev/null 2>&1 &
  PID=$!
  registrar "$PID"
  hasta test -s "$1/hijo.pid"
  HIJO="$(cat "$1/hijo.pid")"
  hasta cwd_es "$HIJO" "$CARPETA"
  rmdir "$CARPETA"
  hasta cwd_es "$PID" "$CARPETA (deleted)"
  hasta cwd_es "$HIJO" "$CARPETA (deleted)"
}

# seccion_health: ejecuta health-check y deja en SALIDA sólo su sección de carpeta borrada.
seccion_health() {
  SALIDA="$(bash "$HEALTH" 2>&1 </dev/null)"
  RC=$?
  SALIDA="$(sed -E 's/\x1b\[[0-9;]*m//g' <<<"$SALIDA" | sed -n '/Deleted-cwd processes/,/▶/p')"
}

# ── 1. lista un proceso con la carpeta borrada ──────────────────────────────
A="$(nuevo_alcance)"
lanzar_borrado "$A"
correr --scope "$A"
afirmar "el script existe y es ejecutable" existe
afirmar "sale 0" test "$RC" = 0
afirmar "resumen con el conteo y la RSS total" grep -qE "^[[:space:]]*⚠ Found 1 process\(es\), RSS [0-9]+ MB total:" <<<"$SALIDA"
afirmar "fila con PID, PPID, RSS, TTY, CWD y CMD" \
  grep -qE "^[[:space:]]*• PID $PID  PPID $$  RSS [0-9]+ MB  TTY [^ ]+  CWD $CARPETA.*  CMD sleep" <<<"$SALIDA"
afirmar "sin terminal, la columna TTY es -" grep -qE "^[[:space:]]*• PID $PID .* TTY -  " <<<"$SALIDA"
afirmar "la RSS de la fila es la VmRSS del proceso (±1 MB)" rss_ok "$PID"
afirmar "el proceso sigue vivo" vivo "$PID"
fin_caso "lista un proceso cuya carpeta fue borrada con PID, padre, RSS, terminal, carpeta y comando"

# ── 2. no lista un proceso en una carpeta que existe ────────────────────────
A="$(nuevo_alcance)"
mkdir "$A/viva"
bash -c 'cd "$1" && exec sleep 120' _ "$A/viva" </dev/null >/dev/null 2>&1 &
PID=$!
registrar "$PID"
hasta cwd_es "$PID" "$A/viva"
correr --scope "$A"
afirmar "el script existe y es ejecutable" existe
afirmar "sale 0" test "$RC" = 0
afirmar "no aparece el PID" sin_palabra "$PID" "$SALIDA"
afirmar "informa que no hay procesos" grep -q "Processes with a deleted working directory: none" <<<"$SALIDA"
fin_caso "no lista un proceso en una carpeta que existe"

# ── 3. carpeta viva llamada "x (deleted)" ───────────────────────────────────
A="$(nuevo_alcance)"
mkdir "$A/x (deleted)"
bash -c 'cd "$1" && exec sleep 120' _ "$A/x (deleted)" </dev/null >/dev/null 2>&1 &
PID=$!
registrar "$PID"
hasta cwd_es "$PID" "$A/x (deleted)"
correr --scope "$A"
afirmar "el script existe y es ejecutable" existe
afirmar "sale 0" test "$RC" = 0
afirmar "no aparece el PID" sin_palabra "$PID" "$SALIDA"
afirmar "informa que no hay procesos" grep -q "Processes with a deleted working directory: none" <<<"$SALIDA"
fin_caso 'no lista un proceso en una carpeta viva llamada "x (deleted)"'

# ── 4. proceso con terminal ─────────────────────────────────────────────────
A="$(nuevo_alcance)"
CARPETA="$A/trabajo"
mkdir "$CARPETA"
{ sleep 150 | script -qfc "cd '$CARPETA' && exec sleep 120" /dev/null; } >/dev/null 2>&1 &
registrar $!
hasta pid_en "$CARPETA" >/dev/null
PID="$(pid_en "$CARPETA")"
rmdir "$CARPETA"
hasta cwd_es "$PID" "$CARPETA (deleted)"
read -r tty < <(sed 's/.*) //' "/proc/$PID/stat" | awk '{print $5}')
afirmar "precondición del test: el proceso tiene terminal" test "${tty:-0}" != 0
correr --scope "$A"
afirmar "el script existe y es ejecutable" existe
afirmar "aparece con su PID" grep -qE "^[[:space:]]*• PID $PID " <<<"$SALIDA"
afirmar "la columna TTY es la terminal real del proceso" test "$(campo "$PID" TTY)" = "$(ps -o tty= -p "$PID" | tr -d ' ')"
fin_caso "lista un proceso con terminal en carpeta borrada, con su terminal en la columna"

# ── 5. proceso que escucha en un socket TCP ─────────────────────────────────
A="$(nuevo_alcance)"
CARPETA="$A/trabajo"
mkdir "$CARPETA"
cat >"$A/servidor.py" <<'PY'
import socket, sys, time
s = socket.socket()
s.bind(("127.0.0.1", 0))
s.listen()
open(sys.argv[1], "w").write("ok")
time.sleep(120)
PY
bash -c 'cd "$1" && exec python3 -I "$2" "$3"' _ "$CARPETA" "$A/servidor.py" "$A/listo" </dev/null >/dev/null 2>&1 &
PID=$!
registrar "$PID"
hasta test -s "$A/listo"
rmdir "$CARPETA"
hasta cwd_es "$PID" "$CARPETA (deleted)"
afirmar "precondición del test: el servidor escucha y su carpeta fue borrada" cwd_es "$PID" "$CARPETA (deleted)"
correr --scope "$A"
afirmar "el script existe y es ejecutable" existe
afirmar "aparece con su PID" grep -qE "^[[:space:]]*• PID $PID " <<<"$SALIDA"
afirmar "la RSS de la fila es la VmRSS del proceso (±1 MB)" rss_ok "$PID"
afirmar "sigue vivo" vivo "$PID"
fin_caso "lista un proceso que escucha en un socket TCP en carpeta borrada"

# ── 6. no se lista a sí mismo ni a su ascendencia ───────────────────────────
A="$(nuevo_alcance)"
lanzar_borrado "$A"
CARPETA_B="$A/propia"
mkdir "$CARPETA_B"
# un bash con la carpeta borrada, dentro del alcance, que corre el script: él es la ascendencia
bash -c 'cd "$1" && rmdir "$1" && echo $$ >"$3" && { "$2" --scope "$4" >"$5" 2>&1 & echo $! >"$6"; wait; }' \
  _ "$CARPETA_B" "$SCRIPT" "$A/padre.pid" "$A" "$A/salida.txt" "$A/script.pid" </dev/null >/dev/null 2>&1
SALIDA="$(sed -E 's/\x1b\[[0-9;]*m//g' "$A/salida.txt" 2>/dev/null)"
PADRE="$(cat "$A/padre.pid" 2>/dev/null)"
SPID="$(cat "$A/script.pid" 2>/dev/null)"
afirmar "precondición del test: el script existe" existe
afirmar "precondición del test: se anotó el PID del padre" test -n "$PADRE"
afirmar "lista el proceso ajeno de control" grep -qE "^[[:space:]]*• PID $PID " <<<"$SALIDA"
afirmar "no lista a su padre" no grep -qE "^[[:space:]]*• PID ${PADRE:-0} " <<<"$SALIDA"
afirmar "no se lista a sí mismo" no grep -q "CMD .*list-deleted-cwd" <<<"$SALIDA"
afirmar "informa un solo proceso" grep -qE "Found 1 process\(es\)" <<<"$SALIDA"
afirmar "ninguna fila es el script ni un hijo suyo (auxiliares)" no grep -qE "^[[:space:]]*• PID ${SPID:-0} |PPID ${SPID:-0}  " <<<"$SALIDA"
fin_caso "con cwd borrado dentro del alcance, no se lista a sí mismo ni a su padre"

# ── 7. fuera de --scope ─────────────────────────────────────────────────────
A="$(nuevo_alcance)"
B="$(nuevo_alcance)"
lanzar_borrado "$B"
correr --scope "$A"
afirmar "el script existe y es ejecutable" existe
afirmar "sale 0" test "$RC" = 0
afirmar "no aparece el PID de fuera del alcance" sin_palabra "$PID" "$SALIDA"
afirmar "informa que no hay procesos" grep -q "Processes with a deleted working directory: none" <<<"$SALIDA"
fin_caso "no lista un proceso en carpeta borrada fuera de --scope"

# ── 8. procesos de vida corta ───────────────────────────────────────────────
A="$(nuevo_alcance)"
bash -c 'for i in $(seq 300); do ( mkdir -p "$1/v$i"; cd "$1/v$i" && rmdir "$1/v$i"; sleep 0.1 ) & sleep 0.01; done; wait' \
  _ "$A" </dev/null >/dev/null 2>&1 &
BUCLE=$!
registrar "$BUCLE"
afirmar "el script existe y es ejecutable" existe
for _ in $(seq 15); do
  correr --scope "$A"
  [ "$RC" = 0 ] || { errores+=("sale $RC en vez de 0"); break; }
  sin_error "$SALIDA" || { errores+=("error de estado en la salida"); break; }
  sleep 0.05
done
kill "$BUCLE" 2>/dev/null
BUCLE=""
fin_caso "con procesos de vida corta naciendo y muriendo en el alcance, sale 0 y sin error de estado indeterminado"

# ── 9. comando con saltos de línea: una fila ────────────────────────────────
A="$(nuevo_alcance)"
CARPETA="$A/trabajo"
mkdir "$CARPETA"
NOMBRE="$(printf 'a\nb\001c')"
bash -c 'cd "$1" && exec -a "$2" sleep 120' _ "$CARPETA" "$NOMBRE" </dev/null >/dev/null 2>&1 &
PID=$!
registrar "$PID"
hasta cwd_es "$PID" "$CARPETA"
rmdir "$CARPETA"
hasta cwd_es "$PID" "$CARPETA (deleted)"
correr --scope "$A"
afirmar "el script existe y es ejecutable" existe
afirmar "una sola fila para el proceso" test "$(fila "$PID" | wc -l)" = 1
afirmar "los bytes de control salen como ?" grep -qF "a?b?c" <<<"$(fila "$PID")"
afirmar "ninguna línea suelta con el resto del comando" no grep -qE '^b' <<<"$SALIDA"
afirmar "sin bytes de control en la salida" no grep -q "$(printf '\001')" <<<"$SALIDA"
fin_caso 'un comando con saltos de línea produce una sola fila, con "?" en lugar de los bytes de control'

# ── 9b. nombre de comando (comm) con salto de línea: una fila ───────────────
A="$(nuevo_alcance)"
CARPETA="$A/trabajo"
mkdir "$CARPETA"
EJECUTABLE="$A/$(printf 'a\nb')"
# bash, no sleep: coreutils puede ser multicall y salir al no reconocer su nombre.
cp "$(command -v bash)" "$EJECUTABLE"
bash -c 'cd "$1" && exec "$2" -c "sleep 120; :"' _ "$CARPETA" "$EJECUTABLE" </dev/null >/dev/null 2>&1 &
PID=$!
registrar "$PID"
hasta cwd_es "$PID" "$CARPETA"
rmdir "$CARPETA"
hasta cwd_es "$PID" "$CARPETA (deleted)"
comm_con_salto() { [ "$(grep -c '' "/proc/$1/comm" 2>/dev/null)" = 2 ]; }
afirmar "montaje: el proceso vive" vivo "$PID"
afirmar "montaje: su comm lleva un salto de línea" comm_con_salto "$PID"
correr --scope "$A"
afirmar "el script existe y es ejecutable" existe
afirmar "aparece con su PID" test "$(fila "$PID" | wc -l)" = 1
afirmar "el nombre sale con ? en lugar del salto de línea" grep -qF "a?b" <<<"$(fila "$PID")"
fin_caso "un proceso cuyo nombre de comando (comm) lleva un salto de línea aparece en una sola fila"

# ── 10. --kill no existe y no mata ──────────────────────────────────────────
A="$(nuevo_alcance)"
lanzar_padre_hijo "$A"
correr --scope "$A" --kill
afirmar "sale distinto de 0" test "$RC" != 0
afirmar "dice que el argumento no existe" grep -qF "Unknown argument: --kill" <<<"$SALIDA"
afirmar "no escanea" sin_filas
afirmar "sigue vivo el proceso" vivo "$PID"
afirmar "sigue vivo el hijo" vivo "$HIJO"
fin_caso "con --kill sale distinto de 0, dice que la opción no existe, y el proceso y su hijo siguen vivos"

# ── 11. sin argumentos no mata ──────────────────────────────────────────────
A="$(nuevo_alcance)"
lanzar_padre_hijo "$A"
correr
afirmar "sale 0" test "$RC" = 0
afirmar "lista al proceso" grep -qE "^[[:space:]]*• PID $PID " <<<"$SALIDA"
sleep 0.5
afirmar "sigue vivo el proceso" vivo "$PID"
afirmar "sigue vivo el hijo" vivo "$HIJO"
fin_caso "tras correrlo sin argumentos, el proceso listado y su hijo siguen vivos"

# ── 12. estático: sin señales ───────────────────────────────────────────────
afirmar "el script existe" test -f "$SCRIPT"
afirmar "no contiene kill, pkill, killall ni signal" no grep -qiE 'kill|pkill|killall|signal' "$SCRIPT"
SALIDA=""
fin_caso "el script no contiene kill, pkill, killall ni signal"

# ── 13. health-check avisa, remite al script y no mata ──────────────────────
A="$(nuevo_alcance)"
lanzar_borrado "$A"
seccion_health
afirmar "tiene la sección Deleted-cwd processes" grep -q "Deleted-cwd processes" <<<"$SALIDA"
afirmar "el aviso trae el conteo" grep -qE "[0-9]+ process\(es\)" <<<"$SALIDA"
afirmar "el aviso trae la RSS" grep -qE "RSS [0-9]+ MB" <<<"$SALIDA"
afirmar "remite a scripts/list-deleted-cwd.sh" grep -qF "scripts/list-deleted-cwd.sh" <<<"$SALIDA"
afirmar "no dice kill" no grep -qi "kill" <<<"$SALIDA"
afirmar "no dice none" no grep -qF "Deleted-cwd processes: none" <<<"$SALIDA"
afirmar "no mata el proceso" vivo "$PID"
fin_caso "health-check avisa con el conteo y la RSS, remite al script, no dice kill y el proceso sigue vivo"

# ── 14. health-check no toma por resumen un texto forjado ───────────────────
A="$(nuevo_alcance)"
CARPETA="$A/trabajo"
mkdir "$CARPETA"
FORJADO="$(printf 'x\n⚠ Found 777 process(es), RSS 99999 MB total:')"
bash -c 'cd "$1" && exec -a "$2" sleep 120' _ "$CARPETA" "$FORJADO" </dev/null >/dev/null 2>&1 &
PID=$!
registrar "$PID"
hasta cwd_es "$PID" "$CARPETA"
rmdir "$CARPETA"
hasta cwd_es "$PID" "$CARPETA (deleted)"
seccion_health
afirmar "precondición del test: existe la sección" grep -q "Deleted-cwd processes" <<<"$SALIDA"
afirmar "el aviso trae el conteo y la RSS" test -n "$(resumen "$SALIDA")"
afirmar "el aviso remite al script nuevo" grep -qF "scripts/list-deleted-cwd.sh" <<<"$SALIDA"
afirmar "el aviso no dice kill" no grep -qi "kill" <<<"$SALIDA"
afirmar "no toma el texto forjado por resumen" no grep -qE "777 process|99999 MB" <<<"$SALIDA"
afirmar "no mata el proceso" vivo "$PID"
fin_caso "health-check no toma por resumen un texto forjado en el comando de un proceso"

# ── resultado ───────────────────────────────────────────────────────────────
printf '\n%s ok, %s mal\n' "$ok" "$mal"
[ "$mal" = 0 ]
