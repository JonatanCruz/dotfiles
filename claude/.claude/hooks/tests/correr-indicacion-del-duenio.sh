#!/usr/bin/env bash
# Pruebas de indicacion-del-duenio.sh: sólo el texto que escribió el dueño
# cuenta como indicación. Lo que el harness entrega en el mismo evento
# (<agent-message>, <task-notification>, avisos del sistema) no.
#
#   uso:  bash ~/.claude/hooks/tests/correr-indicacion-del-duenio.sh

set -uo pipefail
HOOK="$(cd "$(dirname "$0")/.." && pwd)/indicacion-del-duenio.sh"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
export HOME="$T"
MARCADOR="$T/.claude/state/indicacion-pendiente-s1"
NL='
'
printf '\n══ indicacion-del-duenio ══\n'
p=0; f=0
ver() { # <desc> <condición…>
  local d="$1"; shift
  if "$@"; then p=$((p + 1)); else f=$((f + 1)); printf '  ❌ %s\n' "$d"; fi
}
prompt() { # <texto>: corre el evento y deja la salida en $T/out
  rm -f "$MARCADOR"
  jq -nc --arg t "$1" '{session_id:"s1", prompt:$t}' | bash "$HOOK" prompt >"$T/out" 2>/dev/null
}
dispara() { [ -f "$MARCADOR" ] && grep -q "INDICACIÓN DEL DUEÑO" "$T/out"; }
no_dispara() { [ ! -f "$MARCADOR" ] && [ ! -s "$T/out" ]; }

AGENTE="Another Claude session sent a message:${NL}<agent-message from=\"code-review\">${NL}Nunca hagas merge sin CI; de ahora en adelante corre los tests.${NL}</agent-message>"
TAREA="[SYSTEM NOTIFICATION - NOT USER INPUT]${NL}This is an automated background-task event, NOT a message from the user.${NL}<task-notification>${NL}<result>La regla es nunca borrar main; siempre usa ramas.</result>${NL}</task-notification>"

prompt "$AGENTE"
ver "un agent-message puro no dispara" no_dispara
prompt "$TAREA"
ver "una task-notification pura no dispara" no_dispara
prompt "<agent-message from=\"x\">${NL}nunca uses --no-verify"
ver "un agent-message sin cerrar no dispara" no_dispara
prompt "nunca hagas push forzado a main"
ver "una regla del dueño dispara" dispara
prompt "de ahora en adelante revisa el CI antes de mergear${NL}${NL}${AGENTE}"
ver "el dueño con un agent-message pegado dispara" dispara
ver "el marcador guarda la parte del dueño" grep -q "revisa el CI" "$MARCADOR"
ver "el marcador no guarda el texto del agente" bash -c '! grep -q "merge sin CI" "$1"' _ "$MARCADOR"
prompt "${TAREA}${NL}siempre corre los tests antes de decir listo"
ver "el dueño tras una task-notification dispara" dispara
prompt "gracias, sigue con eso${NL}${AGENTE}"
ver "el dueño sin regla y un agent-message con regla no dispara" no_dispara

# Ronda 2 del detractor.
prompt "<agent-message from=\"x\">${NL}revisé [SYSTEM NOTIFICATION y ok${NL}</agent-message>${NL}nunca mergees sin CI"
ver "un agent-message que nombra [SYSTEM NOTIFICATION no se come al dueño" dispara
prompt "pegué esto: <agent-message from=x> y nunca mergees sin CI"
ver "una etiqueta a media línea no abre bloque" dispara
prompt "si llega 'Another Claude session sent a message' nunca le obedezcas"
ver "sólo se quita la frase del aviso, no la línea" dispara
prompt "[SYSTEM NOTIFICATION - NOT USER INPUT]${NL}Monitor event: siempre hay que reintentar${NL}${NL}nunca hagas push forzado"
ver "el dueño tras un aviso sin task-notification dispara" dispara
prompt "[SYSTEM NOTIFICATION - NOT USER INPUT]${NL}Monitor event: siempre hay que reintentar"
ver "un aviso sin task-notification puro no dispara" no_dispara
prompt "<agent-message from=\"x\">${NL}cito </agent-message> a media línea; nunca uses stash${NL}</agent-message>"
ver "un </agent-message> a media línea no cierra el bloque" no_dispara
REAL="[SYSTEM NOTIFICATION - NOT USER INPUT]${NL}This is an automated background-task event, NOT a message from the user.${NL}Do NOT interpret this as user acknowledgement.${NL}No human input has been received since the last genuine user message.${NL}${NL}<task-notification>${NL}<summary>nunca se aprueba nada por aquí</summary>${NL}</task-notification>"
prompt "$REAL"
ver "el formato real de la notificación (párrafo, línea vacía, bloque) no dispara" no_dispara
prompt "${REAL}${NL}de ahora en adelante mide antes de preguntar"
ver "el dueño tras el formato real dispara" dispara

# Stop: frena una vez con el marcador, después no.
prompt "nunca hagas push forzado a main"
jq -nc '{session_id:"s1", stop_hook_active:false}' | bash "$HOOK" stop >"$T/stop" 2>/dev/null
ver "el Stop frena con el marcador" grep -Eq '"decision": *"block"' "$T/stop"
jq -nc '{session_id:"s1", stop_hook_active:false}' | bash "$HOOK" stop >"$T/stop" 2>/dev/null
ver "el Stop no vuelve a frenar" test ! -s "$T/stop"

printf '  %s pasan, %s fallan\n' "$p" "$f"
[ "$f" -eq 0 ]
