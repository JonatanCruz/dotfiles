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
TMUX_ALCANCES=()
TTY_PID=""
TTY_OUT=""

limpiar() {
  disown -a 2>/dev/null
  local d c
  for d in "${TMUX_ALCANCES[@]}"; do tmux_en "$d" kill-server 2>/dev/null; done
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
# no <comando…>: el comando falla.
no() { ! "$@"; }

sin_error() { ! grep -qiE "indetermin|could not determine|no such file|cannot|error|unknown" <<<"$1"; }

# tmux_en <alcance> <args…>: tmux con socket propio dentro del alcance, fuera de otro tmux.
tmux_en() {
  local d="$1"
  shift
  env -u TMUX TERM=xterm TMUX_TMPDIR="$d" tmux -L reap -f /dev/null "$@"
}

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

# correr_pty <entrada> <comando…>: como correr, pero el comando ve stdin como terminal
# (pty); la entrada se teclea en ella. Quita los \r del pty.
correr_pty() {
  local entrada="$1" cmd
  shift
  cmd="$(printf '%q ' "$@")"
  SALIDA="$(script -qfec "$cmd" /dev/null <<<"$entrada" 2>&1 | tr -d '\r')"
  RC=${PIPESTATUS[0]}
}
# Confirmación a destiempo: iniciar_pty lanza un comando en un pty con la entrada por una
# FIFO (fd 9); esperar_prompt espera la pregunta; confirmar_tty <respuesta> contesta y
# deja SALIDA y RC. La respuesta sólo cuenta si llega tras la pregunta.
iniciar_pty() {
  local fifo cmd
  fifo="$(mktemp -u "$TMP/fifo.XXXXXX")"
  mkfifo "$fifo"
  TTY_OUT="$fifo.out"
  cmd="$(printf '%q ' "$@")"
  script -qfec "$cmd" /dev/null <"$fifo" >"$TTY_OUT" 2>&1 &
  TTY_PID=$!
  exec 9>"$fifo"
}
iniciar_tty() { iniciar_pty "$SCRIPT" "$@"; }
esperar_prompt() { hasta grep -q '(y/N)' "$TTY_OUT"; }
pregunta_o_fin() { grep -q '(y/N)' "$TTY_OUT" || muerto "$TTY_PID"; }
confirmar_tty() {
  vivo "$TTY_PID" && { printf '%s\n' "$1" >&9; } 2>/dev/null
  exec 9>&-
  hasta muerto "$TTY_PID"
  wait "$TTY_PID" 2>/dev/null
  RC=$?
  SALIDA="$(tr -d '\r' <"$TTY_OUT")"
}
# responder_tty <respuesta>: espera la pregunta (o el fin, si no hay nada que preguntar)
# y contesta.
responder_tty() {
  hasta pregunta_o_fin
  confirmar_tty "$1"
}
# correr_tty <respuesta> <args…>: el script en un pty, contestado tras la pregunta.
correr_tty() {
  local respuesta="$1"
  shift
  iniciar_tty "$@"
  responder_tty "$respuesta"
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
correr_tty y --scope "$A" --kill
afirmar "sale 0" test "$RC" = 0
afirmar "muere el proceso" hasta muerto "$PID"
afirmar "muere el hijo" hasta muerto "$HIJO"
fin_caso 'con --kill y "y", mueren el proceso y su hijo'

# ── 5. --kill con "n": no muere nada ────────────────────────────────────────
A="$(nuevo_alcance)"
lanzar_padre_hijo "$A"
correr_tty n --scope "$A" --kill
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
correr_tty y --scope "$A" --kill
afirmar "sale 0" test "$RC" = 0
afirmar "aparece (como omitido) con su PID" con_palabra "$PID" "$SALIDA"
sleep 0.5
afirmar "sigue vivo tras --kill" vivo "$PID"
fin_caso "un líder de grupo con terminal viva en carpeta borrada aparece como omitido y sigue vivo tras --kill"

# ── 7. árbol con un hijo en carpeta viva: se omite entero ────────────────────────────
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
correr_tty y --scope "$A" --kill
afirmar "sale 0" test "$RC" = 0
afirmar "el árbol aparece con el PID del padre" con_palabra "$PID" "$SALIDA"
afirmar "el árbol aparece como omitido" grep -qiE 'skip|omit' <<<"$SALIDA"
sleep 0.5
afirmar "sigue vivo el padre de la carpeta borrada" vivo "$PID"
afirmar "sigue vivo el hijo en carpeta viva" vivo "$HIJO"
fin_caso "un árbol con un hijo en carpeta viva se omite entero: padre e hijo siguen vivos tras --kill"

# ── 8. el script no se lista ni mata a sí mismo ni a su padre ───────────────
A="$(nuevo_alcance)"
lanzar_borrado "$A"
VICTIMA="$PID"
mkdir "$A/propia"
cat >"$A/padre.sh" <<'EOS'
cd "$1" && rmdir "$1"
echo "padre=$$"
"$2" --scope "$3" --kill 2>&1
echo "rc=$?"
echo "padre-vivo"
EOS
iniciar_pty bash "$A/padre.sh" "$A/propia" "$SCRIPT" "$A"
responder_tty y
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
for _ in $(seq 15); do
  correr "" --scope "$A"
  afirmar "sale 0" test "$RC" = 0
  afirmar "sin error de estado indeterminado" sin_error "$SALIDA"
  [ "${#errores[@]}" = 0 ] || break
done
if [ "${#errores[@]}" = 0 ]; then
  correr_tty n --scope "$A" --kill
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

# ── 11. árbol con un líder de grupo con terminal viva debajo: se omite entero ─
if command -v tmux >/dev/null 2>&1; then
  A="$(nuevo_alcance)"
  CARPETA="$A/trabajo"
  mkdir "$CARPETA"
  TMUX_ALCANCES+=("$A")
  (cd "$CARPETA" && tmux_en "$A" new-session -d 'sleep 300') </dev/null >/dev/null 2>&1
  hasta tmux_en "$A" list-panes -a >/dev/null 2>&1
  PID="$(tmux_en "$A" display-message -p '#{pid}')"
  HIJO="$(tmux_en "$A" list-panes -a -F '#{pane_pid}' | head -n1)"
  hasta cwd_es "$PID" "$CARPETA"
  hasta cwd_es "$HIJO" "$CARPETA"
  rmdir "$CARPETA"
  hasta cwd_es "$PID" "$CARPETA (deleted)"
  hasta cwd_es "$HIJO" "$CARPETA (deleted)"
  read -r pgrp tty < <(sed 's/.*) //' "/proc/$HIJO/stat" | awk '{print $3, $5}')
  afirmar "precondición del test: el descendiente es líder de grupo con terminal" \
    test "$pgrp" = "$HIJO" -a "${tty:-0}" != 0
  afirmar "precondición del test: el servidor es la raíz, con la carpeta borrada" \
    test "$(awk '{print $4}' "/proc/$HIJO/stat" 2>/dev/null)" = "$PID"
  correr_tty y --scope "$A" --kill
  sleep 0.5
  afirmar "sigue viva la raíz del árbol" vivo "$PID"
  afirmar "sigue vivo el descendiente con terminal" vivo "$HIJO"
  tmux_en "$A" kill-server 2>/dev/null
else
  errores+=("tmux no está instalado: el caso necesita un supervisor que reenvíe SIGTERM")
fi
fin_caso "un árbol con un líder de grupo con terminal viva entre sus descendientes se omite entero: la raíz y el descendiente siguen vivos tras --kill"

# ── 12. descendiente con carpeta viva y raíz que reenvía la señal ───────────
A="$(nuevo_alcance)"
mkdir "$A/trabajo" "$A/viva"
bash -c 'cd "$1" && { (cd "$2" && exec sleep 120) </dev/null >/dev/null 2>&1 & h=$!; trap "kill $h" TERM; echo $h >"$3"; wait; }' \
  _ "$A/trabajo" "$A/viva" "$A/hijo.pid" </dev/null >/dev/null 2>&1 &
PID=$!
hasta test -s "$A/hijo.pid"
HIJO="$(cat "$A/hijo.pid")"
hasta cwd_es "$HIJO" "$A/viva"
rmdir "$A/trabajo"
hasta cwd_es "$PID" "$A/trabajo (deleted)"
correr_tty y --scope "$A" --kill
sleep 0.5
afirmar "sigue viva la raíz que reenvía SIGTERM" vivo "$PID"
afirmar "sigue vivo el hijo con la carpeta viva" vivo "$HIJO"
fin_caso "un árbol con un descendiente en carpeta viva se omite entero cuando la raíz reenvía SIGTERM: raíz e hijo siguen vivos tras --kill"

# ── 13. la confirmación sólo vale desde una terminal ────────────────────────
A="$(nuevo_alcance)"
lanzar_padre_hijo "$A"
correr y --scope "$A" --kill
sleep 0.5
afirmar "sigue vivo el proceso" vivo "$PID"
afirmar "sigue vivo el hijo" vivo "$HIJO"
afirmar "dice que hace falta una terminal" grep -qiE 'terminal|tty' <<<"$SALIDA"
fin_caso 'con stdin por tubería, --kill con "y" no mata nada y dice que la confirmación exige una terminal'

# ── 14. carpeta borrada y recreada en la misma ruta ─────────────────────────
A="$(nuevo_alcance)"
lanzar_borrado "$A"
mkdir "$CARPETA"
afirmar "precondición del test: la ruta existe y el proceso sigue en la borrada" \
  cwd_es "$PID" "$CARPETA (deleted)"
correr_tty y --scope "$A" --kill
sleep 0.5
afirmar "aparece con su PID" con_palabra "$PID" "$SALIDA"
afirmar "se marca como recreada" grep -qi "recreada" <<<"$SALIDA"
afirmar "sigue vivo tras --kill" vivo "$PID"
fin_caso 'un proceso cuya carpeta se borró y se recreó en la misma ruta aparece como omitido ("recreada") y sigue vivo tras --kill'

# ── 15. root se niega ───────────────────────────────────────────────────────
# fakeroot hace que $EUID valga 0 sin ser root; sin él no hay forma fiable de simularlo
# (un shim de `id` no cubre $EUID): verificación manual con `sudo scripts/reap-deleted-cwd.sh`.
if command -v fakeroot >/dev/null 2>&1; then
  A="$(nuevo_alcance)"
  lanzar_borrado "$A"
  afirmar "precondición del test: fakeroot da EUID 0" \
    test "$(fakeroot bash -c 'echo $EUID')" = 0
  correr_pty y fakeroot "$SCRIPT" --scope "$A" --kill
  afirmar "sale distinto de 0" test "$RC" != 0
  afirmar "dice que no corre como root" grep -qiE 'root' <<<"$SALIDA"
  sleep 0.5
  afirmar "no mata nada" vivo "$PID"
else
  errores+=("fakeroot no está instalado: verificar a mano con sudo")
fi
fin_caso "corrido con EUID 0 se niega, sale distinto de 0 y no mata nada"

# ── 16. cambios entre el listado y la confirmación ──────────────────────────
# El reciclado de PID (otro proceso con el mismo PID y distinto arranque) no se puede
# provocar sin root (ns_last_pid): se cubre que el proceso listado muera y que un hijo
# nacido tras el listado no se mate.
A="$(nuevo_alcance)"
lanzar_borrado "$A"
iniciar_tty --scope "$A" --kill
afirmar "el script pregunta" esperar_prompt
kill -9 "$PID"
wait "$PID" 2>/dev/null
afirmar "precondición del test: el proceso listado murió" muerto "$PID"
confirmar_tty y
afirmar "sale 0" test "$RC" = 0
afirmar "sin error ni fallo por el proceso que murió" sin_error "$SALIDA"
afirmar "no dice que sobrevivió" sin_palabra "Still" "$SALIDA"
fin_caso "un proceso listado que muere antes de la confirmación no provoca fallo"

A="$(nuevo_alcance)"
CARPETA="$A/trabajo"
mkdir "$CARPETA"
cat >"$A/raiz.sh" <<'EOS'
cd "$1" || exit 1
sleep 120 </dev/null >/dev/null 2>&1 &
echo $! >"$2"
NP="$3"
nuevo() { sleep 119 </dev/null >/dev/null 2>&1 & echo $! >"$NP"; }
trap nuevo USR1
while :; do wait; done
EOS
bash "$A/raiz.sh" "$CARPETA" "$A/hijo.pid" "$A/nuevo.pid" </dev/null >/dev/null 2>&1 &
PID=$!
hasta test -s "$A/hijo.pid"
HIJO="$(cat "$A/hijo.pid")"
hasta cwd_es "$HIJO" "$CARPETA"
rmdir "$CARPETA"
hasta cwd_es "$PID" "$CARPETA (deleted)"
iniciar_tty --scope "$A" --kill
afirmar "el script pregunta" esperar_prompt
kill -USR1 "$PID"
afirmar "nace un hijo nuevo bajo la raíz" hasta test -s "$A/nuevo.pid"
NUEVO="$(cat "$A/nuevo.pid" 2>/dev/null)"
afirmar "precondición del test: el hijo nuevo tiene la carpeta borrada" \
  hasta cwd_es "${NUEVO:-0}" "$CARPETA (deleted)"
confirmar_tty y
sleep 0.5
afirmar "el hijo nacido tras el listado sigue vivo" vivo "${NUEVO:-0}"
fin_caso "un hijo nacido después del listado y antes de la confirmación no se mata"

# ── 17. un hijo nace en carpeta viva mientras se espera la confirmación ──────
A="$(nuevo_alcance)"
CARPETA="$A/trabajo"
mkdir "$CARPETA" "$A/viva"
cat >"$A/raiz.sh" <<'EOS'
cd "$1" || exit 1
VIVA="$2"
NP="$3"
nuevo() { (cd "$VIVA" && exec sleep 118) </dev/null >/dev/null 2>&1 & echo $! >"$NP"; }
trap nuevo USR1
echo listo >"$4"
while :; do wait; done
EOS
bash "$A/raiz.sh" "$CARPETA" "$A/viva" "$A/nuevo.pid" "$A/listo" </dev/null >/dev/null 2>&1 &
PID=$!
hasta test -s "$A/listo"
rmdir "$CARPETA"
hasta cwd_es "$PID" "$CARPETA (deleted)"
iniciar_tty --scope "$A" --kill
afirmar "el script pregunta" esperar_prompt
kill -USR1 "$PID"
afirmar "nace un hijo nuevo bajo la raíz" hasta test -s "$A/nuevo.pid"
NUEVO="$(cat "$A/nuevo.pid" 2>/dev/null)"
afirmar "precondición del test: el hijo nuevo está en carpeta viva" \
  hasta cwd_es "${NUEVO:-0}" "$A/viva"
confirmar_tty y
sleep 0.5
afirmar "sigue viva la raíz" vivo "$PID"
afirmar "sigue vivo el hijo en carpeta viva" vivo "${NUEVO:-0}"
fin_caso "un hijo con carpeta viva nacido durante la espera de la confirmación detiene la señal: raíz e hijo siguen vivos"

# ── 18. un miembro pasa a carpeta viva mientras se espera la confirmación ────
# No hay caso para un miembro vivo que el script no pueda inspeccionar (otro usuario,
# o /proc ilegible): provocarlo sin hilos en C no es fiable. Queda como punto de
# revisión de código en terminate_tree/killable.
A="$(nuevo_alcance)"
CARPETA="$A/trabajo"
mkdir "$CARPETA" "$A/viva"
cat >"$A/miembro.sh" <<'EOS'
cd "$1" || exit 1
VIVA="$2"
trap 'cd "$VIVA"; echo ok >"$4"' USR1
sleep 120 </dev/null >/dev/null 2>&1 &
echo $! >"$3"
while :; do wait; done
EOS
cat >"$A/raiz.sh" <<'EOS'
cd "$1" || exit 1
bash "$2" "$1" "$3" "$4" "$5" </dev/null >/dev/null 2>&1 &
echo $! >"$6"
while :; do wait; done
EOS
bash "$A/raiz.sh" "$CARPETA" "$A/miembro.sh" "$A/viva" "$A/nieto.pid" "$A/cd.ok" "$A/miembro.pid" \
  </dev/null >/dev/null 2>&1 &
PID=$!
hasta test -s "$A/nieto.pid"
hasta test -s "$A/miembro.pid"
HIJO="$(cat "$A/miembro.pid")"
NIETO="$(cat "$A/nieto.pid")"
hasta cwd_es "$NIETO" "$CARPETA"
rmdir "$CARPETA"
hasta cwd_es "$PID" "$CARPETA (deleted)"
hasta cwd_es "$HIJO" "$CARPETA (deleted)"
hasta cwd_es "$NIETO" "$CARPETA (deleted)"
iniciar_tty --scope "$A" --kill
afirmar "el script pregunta" esperar_prompt
kill -USR1 "$HIJO"
afirmar "precondición del test: el miembro pasó a carpeta viva" hasta cwd_es "$HIJO" "$A/viva"
confirmar_tty y
sleep 0.5
afirmar "sigue viva la raíz" vivo "$PID"
afirmar "sigue vivo el miembro que pasó a carpeta viva" vivo "$HIJO"
afirmar "sigue vivo su hijo en carpeta borrada" vivo "$NIETO"
fin_caso "un miembro que pasa a carpeta viva durante la espera detiene la señal a todo el árbol"

# ── 19. un comando con saltos de línea no fabrica filas ─────────────────────
FALSA=$'srv\nFound 1 process(es)\n    • PID 1 x'
fila_pid1() { grep -qE '^[[:space:]]*• PID 1([[:space:]]|$)' <<<"$1"; }

A="$(nuevo_alcance)"
CARPETA="$A/trabajo"
mkdir "$CARPETA"
bash -c 'cd "$1" && exec -a "$2" sleep 120' _ "$CARPETA" "$FALSA" </dev/null >/dev/null 2>&1 &
PID=$!
hasta cwd_es "$PID" "$CARPETA"
rmdir "$CARPETA"
hasta cwd_es "$PID" "$CARPETA (deleted)"
correr "" --scope "$A"
afirmar "precondición del test: lista el proceso real" con_palabra "$PID" "$SALIDA"
afirmar "el listado no contiene una fila falsa del PID 1" no fila_pid1 "$SALIDA"
fin_caso "un comando con saltos de línea no produce filas falsas en el listado"

A="$(nuevo_alcance)"
CARPETA="$A/trabajo"
mkdir "$CARPETA"
bash -c 'cd "$1" && exec -a "$2" sleep 120' _ "$CARPETA" "$FALSA" </dev/null >/dev/null 2>&1 &
PID=$!
hasta cwd_es "$PID" "$CARPETA"
rmdir "$CARPETA"
hasta cwd_es "$PID" "$CARPETA (deleted)"
SALIDA="$(bash "$HEALTH" 2>&1 </dev/null)"
RC=$?
seccion="$(sed -n '/Deleted-cwd processes/,/▶/p' <<<"$SALIDA")"
aviso="$(grep -E 'PIDs' <<<"$seccion")"
afirmar "precondición del test: el aviso lista el PID real" con_palabra "$PID" "$aviso"
afirmar "el aviso no lista el PID 1" no grep -qE 'PIDs.* 1( |$)' <<<"$aviso"
SALIDA="$seccion"
fin_caso "health-check no lista un PID falso por un comando con saltos de línea"

# ── 20. una "y" anterior a la pregunta no cuenta ────────────────────────────
A="$(nuevo_alcance)"
lanzar_borrado "$A"
iniciar_tty --scope "$A" --kill
afirmar "precondición del test: la pregunta aún no se mostró" no grep -q '(y/N)' "$TTY_OUT"
{ printf 'y\n' >&9; } 2>/dev/null
exec 9>&-
hasta muerto "$TTY_PID" || kill -9 "$TTY_PID" 2>/dev/null
wait "$TTY_PID" 2>/dev/null
SALIDA="$(tr -d '\r' <"$TTY_OUT")"
sleep 0.5
afirmar "no mata el proceso" vivo "$PID"
afirmar "no envía ninguna señal" no grep -q 'SIGTERM' <<<"$SALIDA"
fin_caso 'una "y" tecleada antes de la pregunta no confirma: no se mata nada'

# ── 21. corrido desde dentro de un árbol protegido no lo parte ──────────────
# El bash es líder de grupo con terminal y su carpeta está borrada; el `sleep` en segundo
# plano comparte su carpeta. El script corre desde ese bash (su ancestro): el árbol bash +
# sleep está protegido, y que la raíz sea ancestro no libera al hijo.
A="$(nuevo_alcance)"
mkdir "$A/lider"
cat >"$A/lider.sh" <<'EOS'
cd "$1" && rmdir "$1"
echo "lider=$$ $(sed 's/.*) //' /proc/$$/stat | awk '{print $3, $5}')"
(trap '' HUP; exec sleep 300) </dev/null >/dev/null 2>&1 &
echo $! >"$3"
sleep 0.2
"$2" --scope "$4" --kill 2>&1
echo "rc=$?"
EOS
iniciar_pty bash "$A/lider.sh" "$A/lider" "$SCRIPT" "$A/hijo.pid" "$A"
responder_tty y
read -r LIDER pgrp tty < <(sed -n 's/^lider=//p' <<<"$SALIDA")
HIJO="$(cat "$A/hijo.pid" 2>/dev/null)"
afirmar "precondición del test: el bash es líder de grupo con terminal" \
  test "${pgrp:-x}" = "${LIDER:-y}" -a "${tty:-0}" != 0
afirmar "precondición del test: el script corrió desde el bash" grep -qx "rc=0" <<<"$SALIDA"
afirmar "precondición del test: hay un hijo" test -n "$HIJO"
afirmar "el árbol aparece como omitido" grep -qiE 'skip|omit' <<<"$SALIDA"
afirmar "no envía SIGTERM al hijo" no grep -q "SIGTERM" <<<"$SALIDA"
sleep 0.5
afirmar "sigue vivo el hijo del árbol protegido" vivo "${HIJO:-0}"
fin_caso "corrido desde dentro de un árbol protegido no lo parte: el hijo sigue vivo y el árbol aparece omitido"

# ── 22. --scope no debilita la protección del árbol ─────────────────────────
# La raíz (líder de grupo con terminal) está en $A/a, fuera de --scope $A/a/b; su hijo, en
# $A/a/b (dentro). Que la raíz quede fuera del alcance no libera al hijo.
A="$(nuevo_alcance)"
mkdir -p "$A/a/b"
cat >"$A/lider.sh" <<'EOS'
cd "$1" || exit 1
echo $$ >"$3"
bash -c 'cd b && exec sleep 300' </dev/null >/dev/null 2>&1 &
echo $! >"$2"
while :; do wait; done
EOS
{ sleep 150 | script -qfc "$(printf '%q ' bash "$A/lider.sh" "$A/a" "$A/hijo.pid" "$A/lider.pid")" /dev/null; } >/dev/null 2>&1 &
hasta test -s "$A/hijo.pid"
hasta test -s "$A/lider.pid"
PID="$(cat "$A/lider.pid")"
HIJO="$(cat "$A/hijo.pid")"
hasta cwd_es "$HIJO" "$A/a/b"
rm -rf "$A/a"
hasta cwd_es "$PID" "$A/a (deleted)"
hasta cwd_es "$HIJO" "$A/a/b (deleted)"
read -r pgrp tty < <(sed 's/.*) //' "/proc/$PID/stat" | awk '{print $3, $5}')
afirmar "precondición del test: la raíz es líder de grupo con terminal" \
  test "$pgrp" = "$PID" -a "${tty:-0}" != 0
afirmar "precondición del test: el hijo es hijo de la raíz" \
  test "$(awk '{print $4}' "/proc/$HIJO/stat" 2>/dev/null)" = "$PID"
correr_tty y --scope "$A/a/b" --kill
listado="$(sed -n '/Found [0-9]* process/,$p' <<<"$SALIDA")"
afirmar "el hijo no aparece entre los procesos a cerrar" no grep -qE "• PID $HIJO([[:space:]]|\$)" <<<"$listado"
afirmar "no envía SIGTERM al hijo" no grep -q "SIGTERM" <<<"$SALIDA"
sleep 0.5
afirmar "sigue vivo el hijo" vivo "$HIJO"
afirmar "sigue viva la raíz" vivo "$PID"
fin_caso "--scope no debilita la protección: el hijo dentro del alcance de un árbol protegido que queda fuera no se lista a cerrar ni se mata"

# ── 23. health-check no toma por resumen un texto forjado en una fila ───────
A="$(nuevo_alcance)"
CARPETA="$A/trabajo"
mkdir "$CARPETA"
FORJADO='x Found 7 process(es) y'
{ sleep 150 | script -qfc "$(printf '%q ' bash -c 'cd "$1" && exec -a "$2" sleep 300' _ "$CARPETA" "$FORJADO")" /dev/null; } >/dev/null 2>&1 &
hasta pid_en "$CARPETA"
PID="$(pid_en "$CARPETA")"
rmdir "$CARPETA"
hasta cwd_es "$PID" "$CARPETA (deleted)"
read -r pgrp tty < <(sed 's/.*) //' "/proc/$PID/stat" | awk '{print $3, $5}')
afirmar "precondición del test: el proceso es líder de grupo con terminal" \
  test "$pgrp" = "$PID" -a "${tty:-0}" != 0
SALIDA="$(bash "$HEALTH" 2>&1 </dev/null)"
RC=$?
seccion="$(sed -n '/Deleted-cwd processes/,/▶/p' <<<"$SALIDA")"
afirmar "precondición del test: existe la sección" grep -q "Deleted-cwd processes" <<<"$seccion"
afirmar "no toma el texto forjado por resumen" no grep -q "Found 7" <<<"$seccion"
afirmar "el PID protegido no aparece en un aviso" sin_palabra "$PID" "$(grep -E 'PIDs' <<<"$seccion")"
SALIDA="$seccion"
fin_caso "health-check no toma por resumen un texto forjado en una fila de un árbol omitido"

# ── ayudas de los casos 24-26 ───────────────────────────────────────────────
# preguntas_hechas: cuántas veces se mostró "(y/N)" en la salida del pty.
preguntas_hechas() { grep -o '(y/N)' "$TTY_OUT" | wc -l; }
# esperar_pregunta <n>: sondea a que se hayan mostrado n preguntas.
pregunta_n() { test "$(preguntas_hechas)" -ge "$1"; }
esperar_pregunta() { hasta pregunta_n "$1"; }
# primero_listado <pid> <pid>: imprime el que aparece antes en la salida del pty.
primero_listado() {
  local a b
  a="$(tr -d '\r' <"$TTY_OUT" | grep -bowm1 "$1" | cut -d: -f1)"
  b="$(tr -d '\r' <"$TTY_OUT" | grep -bowm1 "$2" | cut -d: -f1)"
  if [ -n "$a" ] && { [ -z "$b" ] || [ "$a" -le "$b" ]; }; then echo "$1"; else echo "$2"; fi
}
# lanzar_huerfano <carpeta>: sleep sin terminal (setsid) cuya carpeta se borra; deja PID.
lanzar_huerfano() {
  mkdir -p "$1"
  setsid bash -c 'cd "$1" && exec sleep 120' _ "$1" </dev/null >/dev/null 2>&1 &
  PID=$!
  hasta cwd_es "$PID" "$1"
  rmdir "$1"
  hasta cwd_es "$PID" "$1 (deleted)"
}
# lanzar_servidor <alcance> unix|tcp: proceso sin terminal con la carpeta borrada que
# escucha en un socket; deja PID y CARPETA. Falla si no hay con qué escuchar.
lanzar_servidor() {
  local a="$1" tipo="$2" sock="$1/sock"
  CARPETA="$a/trabajo"
  mkdir -p "$CARPETA"
  if [ "$tipo" = tcp ]; then
    command -v python3 >/dev/null 2>&1 || return 1
    printf '%s\n' 'import socket, sys, time' 's = socket.socket()' 's.bind(("127.0.0.1", 0))' 's.listen()' \
      'open(sys.argv[1], "w").write("listo")' 'time.sleep(120)' >"$a/srv.py"
    setsid bash -c 'cd "$1" && exec python3 -I "$2" "$3"' _ "$CARPETA" "$a/srv.py" "$a/listo" </dev/null >/dev/null 2>&1 &
  elif command -v python3 >/dev/null 2>&1; then
    printf '%s\n' 'import socket, sys, time' 's = socket.socket(socket.AF_UNIX)' 's.bind(sys.argv[1])' 's.listen()' \
      'open(sys.argv[2], "w").write("listo")' 'time.sleep(120)' >"$a/srv.py"
    setsid bash -c 'cd "$1" && exec python3 -I "$2" "$3" "$4"' _ "$CARPETA" "$a/srv.py" "$sock" "$a/listo" </dev/null >/dev/null 2>&1 &
  elif command -v socat >/dev/null 2>&1; then
    setsid bash -c 'cd "$1" && exec socat "UNIX-LISTEN:$2" -' _ "$CARPETA" "$sock" </dev/null >/dev/null 2>&1 &
    : >"$a/listo"
  elif grep -q -- -U <<<"$(nc -h 2>&1)"; then
    setsid bash -c 'cd "$1" && exec nc -lU "$2"' _ "$CARPETA" "$sock" </dev/null >/dev/null 2>&1 &
    : >"$a/listo"
  else
    return 1
  fi
  PID=$!
  hasta test -e "$a/listo" || return 1
  [ "$tipo" = tcp ] || hasta test -S "$sock" || return 1
  hasta cwd_es "$PID" "$CARPETA" || return 1
  rmdir "$CARPETA"
  hasta cwd_es "$PID" "$CARPETA (deleted)"
}
# sin_terminal <pid>: tty_nr = 0.
sin_terminal() { [ "$(sed 's/.*) //' "/proc/$1/stat" | awk '{print $5}')" = 0 ]; }

# ── 24. un árbol con un miembro que escucha en un socket unix se conserva ───
A="$(nuevo_alcance)"
afirmar "precondición del test: hay con qué escuchar en un socket unix" lanzar_servidor "$A" unix
afirmar "precondición del test: el servidor no tiene terminal" sin_terminal "$PID"
correr_tty y --scope "$A" --kill
sleep 0.5
afirmar "sigue vivo tras --kill" vivo "$PID"
afirmar "aparece omitido con un motivo que dice socket o listen" grep -qiE 'socket|listen' <<<"$SALIDA"
afirmar "no le envía SIGTERM" no grep -q 'SIGTERM' <<<"$SALIDA"
fin_caso "un árbol con un miembro que escucha en un socket unix se omite con su motivo y sigue vivo tras --kill"

# ── 25. lo mismo con un socket TCP en 127.0.0.1 ─────────────────────────────
A="$(nuevo_alcance)"
afirmar "precondición del test: hay python3 para escuchar en TCP" lanzar_servidor "$A" tcp
afirmar "precondición del test: el servidor no tiene terminal" sin_terminal "$PID"
afirmar "precondición del test: escucha en TCP" grep -q ' 0A ' "/proc/$PID/net/tcp"
correr_tty y --scope "$A" --kill
sleep 0.5
afirmar "sigue vivo tras --kill" vivo "$PID"
afirmar "aparece omitido con un motivo que dice socket o listen" grep -qiE 'socket|listen' <<<"$SALIDA"
afirmar "no le envía SIGTERM" no grep -q 'SIGTERM' <<<"$SALIDA"
fin_caso "un árbol con un miembro que escucha en un socket TCP de 127.0.0.1 se omite con su motivo y sigue vivo tras --kill"

# ── 26. cada árbol se confirma por separado, con N por defecto ──────────────
# Dos árboles huérfanos (sin terminal, carpetas borradas distintas, sin sockets); deja
# P1, P2, PRIMERO y SEGUNDO (el orden en que el script los lista) y el script esperando.
dos_huerfanos() {
  A="$(nuevo_alcance)"
  lanzar_huerfano "$A/uno"
  P1="$PID"
  lanzar_huerfano "$A/dos"
  P2="$PID"
  afirmar "precondición del test: el primero no tiene terminal" sin_terminal "$P1"
  afirmar "precondición del test: el segundo no tiene terminal" sin_terminal "$P2"
  iniciar_tty --scope "$A" --kill
  afirmar "el script pregunta" esperar_prompt
  PRIMERO="$(primero_listado "$P1" "$P2")"
  if [ "$PRIMERO" = "$P1" ]; then SEGUNDO="$P2"; else SEGUNDO="$P1"; fi
}

dos_huerfanos
{ printf 'y\n' >&9; } 2>/dev/null
afirmar "pregunta por separado por el segundo árbol" esperar_pregunta 2
confirmar_tty n
afirmar "sale 0" test "$RC" = 0
afirmar "muere el primero, confirmado con y" hasta muerto "$PRIMERO"
sleep 0.5
afirmar "sigue vivo el segundo, rechazado con n" vivo "$SEGUNDO"
fin_caso 'con dos árboles, "y" al primero y "n" al segundo: muere sólo el primero'

dos_huerfanos
{ printf '\n' >&9; } 2>/dev/null
afirmar "pregunta por separado por el segundo árbol" esperar_pregunta 2
confirmar_tty y
afirmar "sale 0" test "$RC" = 0
afirmar "muere el segundo, confirmado con y" hasta muerto "$SEGUNDO"
sleep 0.5
afirmar "sigue vivo el primero: Enter vacío no lo mata" vivo "$PRIMERO"
fin_caso 'con dos árboles, Enter vacío al primero y "y" al segundo: muere sólo el segundo'

# ── ayudas de los casos 27-29 ───────────────────────────────────────────────
# lanzar_python <alcance> <cuerpo.py> [bwrap]: python3 sin terminal con la carpeta
# borrada que ejecuta el cuerpo (recibe argv[1] = archivo "listo"); con "bwrap", dentro de
# otro espacio de red. Deja PID (el python), CARPETA y A/py.pid; falla si no se pudo.
lanzar_python() {
  local a="$1" cuerpo="$2" envoltura="${3:-}"
  CARPETA="$a/trabajo"
  mkdir -p "$CARPETA"
  printf '%s\n' "$cuerpo" >"$a/srv.py"
  if [ "$envoltura" = bwrap ]; then
    command -v bwrap >/dev/null 2>&1 || return 1
    setsid bash -c 'cd "$1" && exec bwrap --dev-bind / / --unshare-net -- python3 -I "$2" "$3"' _ "$CARPETA" "$a/srv.py" "$a/listo" </dev/null >/dev/null 2>&1 &
  else
    setsid bash -c 'cd "$1" && exec python3 -I "$2" "$3"' _ "$CARPETA" "$a/srv.py" "$a/listo" </dev/null >/dev/null 2>&1 &
  fi
  hasta test -e "$a/listo" || return 1
  PID="$(cat "$a/py.pid" 2>/dev/null)"
  [ -n "$PID" ] || return 1
  rmdir "$CARPETA"
}

# ── 27. un miembro que escucha en un socket de otro espacio de red conserva el árbol ──
A="$(nuevo_alcance)"
if ! command -v bwrap >/dev/null 2>&1 || ! bwrap --dev-bind / / --unshare-net -- true 2>/dev/null; then
  errores+=("precondición del test: no hay bwrap ni unshare -rn utilizable sin root para crear otro espacio de red")
else
  lanzar_python "$A" 'import os, socket, sys, time
s = socket.socket(socket.AF_UNIX)
s.bind(os.path.dirname(sys.argv[1]) + "/sock")
s.listen()
open(os.path.dirname(sys.argv[1]) + "/py.pid", "w").write(str(os.getpid()))
open(sys.argv[1], "w").write("listo")
time.sleep(120)' bwrap
  afirmar "precondición del test: el servidor sigue con su carpeta borrada" hasta cwd_es "$PID" "$CARPETA (deleted)"
  afirmar "precondición del test: está en otro espacio de red" no test "$(readlink "/proc/$PID/ns/net")" = "$(readlink /proc/$$/ns/net)"
  correr_tty y --scope "$A" --kill
  sleep 0.5
  afirmar "sigue vivo tras --kill" vivo "$PID"
  afirmar "aparece omitido con un motivo que dice socket" grep -qi 'socket' <<<"$SALIDA"
  afirmar "no le envía SIGTERM" no grep -q 'SIGTERM' <<<"$SALIDA"
fi
fin_caso "un miembro que escucha en un socket dentro de otro espacio de red conserva el árbol tras --kill confirmado"

# ── 28. un padre propio no volcable no impide conservar el árbol ────────────
A="$(nuevo_alcance)"
lanzar_python "$A" 'import ctypes, os, subprocess, sys, time
ctypes.CDLL(None).prctl(4, 0)
h = subprocess.Popen(["sleep", "300"])
d = os.path.dirname(sys.argv[1])
open(d + "/hijo.pid", "w").write(str(h.pid))
open(d + "/py.pid", "w").write(str(os.getpid()))
open(sys.argv[1], "w").write("listo")
time.sleep(300)'
PADRE="$PID"
HIJO="$(cat "$A/hijo.pid" 2>/dev/null)"
afirmar "precondición del test: hay padre e hijo" test -n "$PADRE" -a -n "$HIJO"
afirmar "precondición del test: el hijo tiene la carpeta borrada" hasta cwd_es "$HIJO" "$CARPETA (deleted)"
sin_acceso_cwd() { ! readlink "/proc/$1/cwd" >/dev/null 2>&1; }
afirmar "precondición del test: el padre no es volcable (su cwd no se puede leer)" sin_acceso_cwd "$PADRE"
correr_tty y --scope "$A" --kill
sleep 0.5
afirmar "no ofrece cerrar al hijo" no grep -qE "• PID $HIJO( |$)" <<<"$SALIDA"
afirmar "el hijo sigue vivo tras --kill" vivo "$HIJO"
afirmar "el padre sigue vivo tras --kill" vivo "$PADRE"
# limpiar no lo alcanza (su cwd no es legible): se cierra aquí
kill -9 "$PADRE" 2>/dev/null
afirmar "el árbol aparece omitido" grep -qE "omit|kept|conserv" <<<"$SALIDA"
fin_caso "un padre propio no volcable conserva el árbol: el hijo no se ofrece y sigue vivo tras --kill confirmado"

# ── 29. un miembro con un socket UDP ligado conserva el árbol ───────────────
A="$(nuevo_alcance)"
afirmar "precondición del test: hay python3" command -v python3
lanzar_python "$A" 'import os, socket, sys, time
s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
s.bind(("127.0.0.1", 0))
open(os.path.dirname(sys.argv[1]) + "/py.pid", "w").write(str(os.getpid()))
open(sys.argv[1], "w").write("listo")
time.sleep(120)'
afirmar "precondición del test: tiene un UDP ligado" grep -q '127.0.0.1\|0100007F' "/proc/$PID/net/udp"
correr_tty y --scope "$A" --kill
sleep 0.5
afirmar "sigue vivo tras --kill" vivo "$PID"
afirmar "aparece omitido con un motivo que dice socket" grep -qi 'socket' <<<"$SALIDA"
afirmar "no le envía SIGTERM" no grep -q 'SIGTERM' <<<"$SALIDA"
fin_caso "un miembro con un socket UDP ligado conserva el árbol con motivo de socket"

# ── 30. un socket en escucha heredado de otro espacio de red conserva el árbol ──
A="$(nuevo_alcance)"
if ! command -v bwrap >/dev/null 2>&1 || ! bwrap --dev-bind / / --unshare-net -- true 2>/dev/null; then
  errores+=("precondición del test: no hay bwrap ni unshare -rn utilizable sin root para crear otro espacio de red")
else
  printf '%s\n' 'import os, socket, sys
fd = int(sys.argv[1])
s = socket.socket(fileno=fd)
d = os.path.dirname(sys.argv[2])
open(d + "/srv.pid", "w").write(str(os.getpid()))
open(sys.argv[2], "w").write("listo")
s.accept()' >"$A/accept.py"
  lanzar_python "$A" 'import os, socket, subprocess, sys, time
d = os.path.dirname(sys.argv[1])
s = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
s.bind(("127.0.0.1", 0))
s.listen()
fd = s.fileno()
os.set_inheritable(fd, True)
subprocess.Popen(["bwrap", "--dev-bind", "/", "/", "--unshare-net", "--", "python3", "-I", d + "/accept.py", str(fd), d + "/listo2"], pass_fds=[fd])
s.close()
while not os.path.exists(d + "/listo2"):
    time.sleep(0.05)
open(d + "/py.pid", "w").write(str(os.getpid()))
open(sys.argv[1], "w").write("listo")
time.sleep(120)'
  SRV="$(cat "$A/srv.pid" 2>/dev/null)"
  afirmar "precondición del test: hay un servidor dentro de bwrap" test -n "$SRV"
  afirmar "precondición del test: el servidor tiene la carpeta borrada" hasta cwd_es "$SRV" "$CARPETA (deleted)"
  afirmar "precondición del test: está en otro espacio de red" no test "$(readlink "/proc/$SRV/ns/net")" = "$(readlink /proc/$$/ns/net)"
  correr_tty y --scope "$A" --kill
  sleep 0.5
  afirmar "el servidor sigue vivo tras --kill" vivo "$SRV"
  afirmar "aparece omitido con un motivo que dice socket" grep -qi 'socket' <<<"$SALIDA"
  afirmar "no le envía SIGTERM" no grep -q 'SIGTERM' <<<"$SALIDA"
fi
fin_caso "un socket TCP en escucha heredado a otro espacio de red conserva el árbol tras --kill confirmado"

printf '\n%s ok, %s mal\n' "$ok" "$mal"
[ "$mal" = 0 ]
