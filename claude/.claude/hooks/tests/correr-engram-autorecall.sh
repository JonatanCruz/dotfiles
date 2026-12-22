#!/usr/bin/env bash
# Pruebas de engram-autorecall.sh: recall sólo sobre lo que escribió el dueño,
# sin memorias viejas salvo decisiones y preferencias, y nada bajo el umbral.
#
#   uso:  bash ~/.claude/hooks/tests/correr-engram-autorecall.sh

set -uo pipefail
DIR_TESTS="$(cd "$(dirname "$0")" && pwd)"
HOOK="$DIR_TESTS/../engram-autorecall.sh"
command -v sqlite3 >/dev/null 2>&1 && command -v jq >/dev/null 2>&1 \
  || { echo "  (sin sqlite3 o jq: se omite)"; exit 0; }
. "$DIR_TESTS/lib-desenlaces.sh"
T="$(mktemp -d)"; trap 'rm -rf "$T" "$_DL_T"' EXIT
export HOME="$T/home"; mkdir -p "$HOME/.engram"
DB="$HOME/.engram/engram.db"
NL='
'
printf '\n══ engram-autorecall ══\n'
p=0; f=0
ver() { local d="$1"; shift; if "$@"; then p=$((p + 1)); else f=$((f + 1)); printf '  ❌ %s\n' "$d"; fi; }

git init -q "$T/alfa"
sqlite3 "$DB" "CREATE TABLE observations(id INTEGER PRIMARY KEY, type TEXT, title TEXT, content TEXT,
  created_at TEXT, project TEXT, deleted_at TEXT);
CREATE VIRTUAL TABLE observations_fts USING fts5(title, content, content='observations', content_rowid='id');
CREATE TABLE sessions(id TEXT PRIMARY KEY, project TEXT, directory TEXT);"
mem() { # <tipo> <marca> <días atrás>
  sqlite3 "$DB" "INSERT INTO observations(type,title,content,created_at,project)
    VALUES('$1','$2 rotacion credenciales despliegue','rotacion credenciales despliegue canario',datetime('now','-$3 days'),'alfa');"
}
mem discovery MARCA-descubrimiento-viejo 60
mem discovery MARCA-descubrimiento-reciente 3
mem decision MARCA-decision-vieja 90
mem preference MARCA-preferencia-vieja 90
mem bugfix MARCA-bugfix-viejo 45
for i in $(seq 1 120); do
  printf "INSERT INTO observations(type,title,content,created_at,project) VALUES('discovery','relleno %s','texto comun numero %s',datetime('now','-1 days'),'alfa');\n" "$i" "$i"
done | sqlite3 "$DB"
sqlite3 "$DB" "INSERT INTO observations_fts(rowid,title,content) SELECT id,title,content FROM observations;"

recall() { jq -nc --arg p "$1" --arg c "$T/alfa" '{prompt:$p,cwd:$c,session_id:"s"}' | bash "$HOOK" 2>/dev/null; }
PROMPT='necesito revisar la rotacion de credenciales del despliegue canario'

out="$(recall "$PROMPT")"
ver "trae la decisión vieja" grep -q MARCA-decision-vieja <<<"$out"
ver "trae la preferencia vieja" grep -q MARCA-preferencia-vieja <<<"$out"
ver "trae el descubrimiento reciente" grep -q MARCA-descubrimiento-reciente <<<"$out"
ver "no trae un descubrimiento de más de 30 días" bash -c '! grep -q MARCA-descubrimiento-viejo <<<"$1"' _ "$out"
ver "no trae un bugfix de más de 30 días" bash -c '! grep -q MARCA-bugfix-viejo <<<"$1"' _ "$out"
out="$(ENGRAM_RECALL_MAX_DIAS=365 bash -c 'jq -nc --arg p "$1" --arg c "$2" "{prompt:\$p,cwd:\$c}" | bash "$3"' _ "$PROMPT" "$T/alfa" "$HOOK" 2>/dev/null)"
ver "ENGRAM_RECALL_MAX_DIAS amplía la ventana" grep -q MARCA-descubrimiento-viejo <<<"$out"

AGENTE="<agent-message from=\"x\">${NL}${PROMPT}${NL}</agent-message>"
TAREA="[SYSTEM NOTIFICATION - NOT USER INPUT]${NL}This is an automated background-task event.${NL}${NL}<task-notification>${NL}<summary>${PROMPT}</summary>${NL}</task-notification>"
ver "un agent-message no dispara recall" test -z "$(recall "$AGENTE")"
ver "una task-notification no dispara recall" test -z "$(recall "$TAREA")"
ver "un resumen de otra conversación no dispara recall" test -z "$(recall "This session is being continued from a previous conversation. $PROMPT")"
out="$(recall "${TAREA}${NL}${PROMPT}")"
ver "el dueño tras una notificación sí dispara" grep -q MARCA-decision-vieja <<<"$out"
out="$(recall "gracias, sigue con eso${NL}${AGENTE}")"
ver "el texto del agente no suma palabras al del dueño" test -z "$out"
ver "bajo el umbral no inyecta nada" test -z "$(recall 'revisa el texto comun numero de la tabla por favor')"
ver "un prompt corto no inyecta nada" test -z "$(recall 'ok sigue')"

# El encabezado (lo que precede a la primera memoria "- [fecha·tipo]") es una sola
# línea de 100 caracteres o menos: cada inyección cuesta contexto en cada prompt.
out="$(recall "$PROMPT")"
encabezado="$(printf '%s\n' "$out" | LC_ALL=C.UTF-8 awk '/^- \[/ { exit } { print }')"
ver "el encabezado es una sola línea" test "$(printf '%s\n' "$encabezado" | wc -l)" -eq 1
ver "el encabezado mide 100 caracteres o menos" bash -c '[ "$(printf %s "$1" | LC_ALL=C.UTF-8 wc -m)" -le 100 ]' _ "$encabezado"
ver "el encabezado dice que las memorias no son reglas" grep -Eqi 'no reglas|no son reglas' <<<"$encabezado"
ver "tras el encabezado vienen las memorias" grep -q '^- \[' <<<"$out"

desenlaces_abierto "engram-autorecall" "$HOOK" "" "$(jq -nc --arg p "$PROMPT" --arg c "$T/alfa" '{prompt:$p,cwd:$c}')"

printf '  %s pasan, %s fallan\n' "$((p + DP))" "$((f + DF))"
[ "$((f + DF))" -eq 0 ]
