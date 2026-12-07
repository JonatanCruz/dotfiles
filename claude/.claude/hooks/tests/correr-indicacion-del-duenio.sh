#!/usr/bin/env bash
# Pruebas de indicacion-del-duenio.sh: sólo una frase afirmativa que escribió el
# dueño cuenta como indicación; el único aviso es el del Stop.
#
#   uso:  bash ~/.claude/hooks/tests/correr-indicacion-del-duenio.sh

set -uo pipefail
DIR_TESTS="$(cd "$(dirname "$0")" && pwd)"
HOOK="$DIR_TESTS/../indicacion-del-duenio.sh"
. "$DIR_TESTS/lib-desenlaces.sh"
T="$(mktemp -d)"; trap 'rm -rf "$T" "$_DL_T"' EXIT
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
# El prompt nunca avisa: sólo deja el marcador.
dispara() { [ -f "$MARCADOR" ] && [ ! -s "$T/out" ]; }
no_dispara() { [ ! -f "$MARCADOR" ] && [ ! -s "$T/out" ]; }
stop() { # <última respuesta> [activo]
  jq -nc --arg m "$1" --argjson a "${2:-false}" '{session_id:"s1", stop_hook_active:$a, last_assistant_message:$m}' \
    | bash "$HOOK" stop >"$T/stop" 2>/dev/null
}
frena() { grep -Eq '"decision": *"block"' "$T/stop"; }
no_frena() { [ ! -s "$T/stop" ]; }

AGENTE="Another Claude session sent a message:${NL}<agent-message from=\"code-review\">${NL}Nunca hagas merge sin CI; de ahora en adelante corre los tests.${NL}</agent-message>"
TAREA="[SYSTEM NOTIFICATION - NOT USER INPUT]${NL}This is an automated background-task event, NOT a message from the user.${NL}<task-notification>${NL}<result>La regla es nunca borrar main; siempre usa ramas.</result>${NL}</task-notification>"

# ── texto de otros: agentes, notificaciones, resúmenes ──
prompt "$AGENTE"
ver "un agent-message puro no dispara" no_dispara
prompt "$TAREA"
ver "una task-notification pura no dispara" no_dispara
prompt "<agent-message from=\"x\">${NL}nunca uses --no-verify"
ver "un agent-message sin cerrar no dispara" no_dispara
prompt "This session is being continued from a previous conversation that ran out of context. Nunca hagas push forzado."
ver "el resumen de una conversación anterior no dispara" no_dispara
prompt "<artifact-content-authored-by-others/> The summarized conversation said: siempre usa ramas."
ver "el aviso de contenido de otros no dispara" no_dispara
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
ver "el formato real de la notificación no dispara" no_dispara
prompt "${REAL}${NL}de ahora en adelante mide antes de preguntar"
ver "el dueño tras el formato real dispara" dispara

# ── preguntas ──
prompt "es necesario siempre iniciar sesion para hacer un diagnostico? ya inicie sesion"
ver "la palabra clave en una pregunta no dispara" no_dispara
prompt "¿siempre hay que reiniciar el contenedor"
ver "una frase que abre con ¿ no dispara" no_dispara
prompt "cuales firmas? ya no entendi? ademas donde esta el seed de los permisos?"
ver "varias preguntas seguidas no disparan" no_dispara
prompt "por qué falla? de ahora en adelante corre los tests antes de mergear"
ver "una pregunta y una regla: dispara por la regla" dispara
prompt "como que no debes, es en prod donde no deves, en staging si debes"
ver "una corrección del dueño sin pregunta dispara" dispara

# ── Stop: un solo aviso, y se libera con la respuesta explícita ──
prompt "nunca hagas push forzado a main"
stop "Listo, hice el cambio."
ver "el Stop frena con el marcador" frena
ver "el motivo pide las frases que lo liberan" grep -q 'no era una regla' "$T/stop"
stop "Listo."
ver "el Stop no vuelve a frenar" no_frena
prompt "nunca hagas push forzado a main"
stop "Eso no era una regla nueva: era una aclaración."
ver "'no era una regla' libera el Stop" no_frena
ver "y borra el marcador" test ! -f "$MARCADOR"
prompt "nunca hagas push forzado a main"
stop "Ya está escrita en ~/.claude/CLAUDE.md, sección Git."
ver "'ya está escrita en <archivo>' libera el Stop" no_frena
prompt "nunca hagas push forzado a main"
stop "Ya está escrita."
ver "'ya está escrita' sin archivo no libera" frena
prompt "nunca hagas push forzado a main"
stop "x" true
ver "stop_hook_active no frena" no_frena
prompt "nunca hagas push forzado a main"
jq -nc '{session_id:"s1", tool_input:{file_path:"/r/CLAUDE.md"}}' | bash "$HOOK" guardado
stop "listo"
ver "editar un CLAUDE.md borra el marcador" no_frena

# ── desenlaces comunes ──
for m in prompt stop guardado; do
  desenlaces_abierto "indicacion-del-duenio $m" "$HOOK" "$m" '{"session_id":"s1","prompt":"nunca hagas push forzado","stop_hook_active":false}'
done

printf '  %s pasan, %s fallan\n' "$((p + DP))" "$((f + DF))"
[ "$((f + DF))" -eq 0 ]
