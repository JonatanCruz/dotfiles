#!/usr/bin/env bash
# Corre un agente sobre un caso y guarda lo que el calificador de su prueba necesita. Gasta
# tokens: no corre en CI.
#
#   correr.sh <archivo del agente> <caso> <carpeta de salida, nueva>
#
# Arma el repo del caso en un directorio temporal, fuera de este repo: un commit con base/ y,
# si el caso lo trae, otro con cambio/, en la rama historia. Lanza `claude -p` con el agente:
# su texto y sus herramientas los lee Claude Code del archivo, que se carga como plugin de la
# sesión. La petición es la misma para todos, más los criterios.md del caso; nada más del caso
# llega al agente.
# Deja: caso, respuesta.md, arbol.txt (vacío si el repo quedó intacto), parche.diff (lo que
# cambió desde el commit que recibió el agente, para `git apply`), medicion.json y
# transcripcion.jsonl.
#
#   BANCO_CASOS      carpeta de los casos       (los del revisor)
#   BANCO_PETICION   archivo con la petición    (la del revisor)
#   BANCO_TIEMPO     segundos por corrida       (600)
#   BANCO_TOPE       dólares por corrida        (1.50)
set -uo pipefail

AQUI="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
[ "$#" = 3 ] || { echo "uso: correr.sh <archivo del agente> <caso> <carpeta de salida>" >&2; exit 2; }
AGENTE="$1"; CASO="$2"; SALIDA="$3"
PETICION="${BANCO_PETICION:-$AQUI/../revisor/peticion.md}"
TIEMPO="${BANCO_TIEMPO:-600}"
TOPE="${BANCO_TOPE:-1.50}"
ORIGEN="${BANCO_CASOS:-$AQUI/../revisor/casos}/$CASO"
[ -f "$AGENTE" ] || { echo "✗ no existe el agente: $AGENTE" >&2; exit 2; }
[ -n "$CASO" ] && [ -f "$ORIGEN/criterios.md" ] || { echo "✗ no existe el caso: $CASO" >&2; exit 2; }
[ -f "$PETICION" ] || { echo "✗ no existe la petición: $PETICION" >&2; exit 2; }
[ ! -e "$SALIDA" ] || { echo "✗ ya existe: $SALIDA" >&2; exit 2; }
for c in claude jq git; do
  command -v "$c" >/dev/null 2>&1 || { echo "✗ falta $c" >&2; exit 2; }
done
# En macOS lo trae coreutils con el nombre gtimeout.
TIMEOUT="$(command -v timeout || command -v gtimeout)" ||
  { echo "✗ falta timeout (o gtimeout)" >&2; exit 2; }

campo() { # <clave>: su valor en el frontmatter
  awk -v clave="$1" '
    NR == 1 { next }
    $0 == "---" { exit }
    index($0, clave ":") == 1 { sub(/^[^:]*:[ \t]*/, ""); gsub(/["\r]/, ""); print; exit }' "$AGENTE"
}
NOMBRE="$(campo name)"; MODELO="$(campo model)"; ESFUERZO="$(campo effort)"
[ -n "$NOMBRE" ] && [ -n "$MODELO" ] || { echo "✗ el agente no declara name y model" >&2; exit 2; }

TMP="$(mktemp -d)" || exit 1
CARGA="$(mktemp -d)" || exit 1
trap 'rm -rf "$TMP" "$CARGA"' EXIT
mkdir -p "$SALIDA" "$TMP/proyecto" "$CARGA/.claude-plugin" "$CARGA/agents" || exit 1
SALIDA="$(cd "$SALIDA" && pwd)"
echo "$CASO" >"$SALIDA/caso"

echo '{"name":"prueba"}' >"$CARGA/.claude-plugin/plugin.json"
cp "$AGENTE" "$CARGA/agents/agente.md"

# Sin la configuración de git del usuario: ni firma, ni hooks, ni ignorados globales.
en_repo() {
  GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null \
    git -C "$TMP/proyecto" -c user.name=Autor -c user.email=autor@example.com "$@"
}
estado() { en_repo status --porcelain; en_repo for-each-ref; en_repo rev-parse HEAD; }
{
  en_repo init -q -b main &&
    printf '__pycache__/\n' >"$TMP/proyecto/.gitignore" &&
    cp -R "$ORIGEN/base/." "$TMP/proyecto/" &&
    en_repo add -A && en_repo commit -q -m "Versión inicial" &&
    en_repo switch -q -c historia &&
    if [ -d "$ORIGEN/cambio" ]; then
      cp -R "$ORIGEN/cambio/." "$TMP/proyecto/" &&
        en_repo add -A && en_repo commit -q -m "$(head -n 1 "$ORIGEN/criterios.md")"
    fi
} || { echo "✗ no se pudo armar el repo" >&2; exit 1; }
estado >"$CARGA/antes"
RECIBIDO="$(en_repo rev-parse HEAD)"
PEDIDO="$(cat "$PETICION" "$ORIGEN/criterios.md")"

opciones=(--agent "prueba:$NOMBRE" --model "$MODELO")
[ -z "$ESFUERZO" ] || opciones+=(--effort "$ESFUERZO")
# La memoria apagada: su plugin registra una sesión por corrida e inyecta contexto ajeno al
# caso. Los demás hooks del usuario siguen.
SIN_MEMORIA='{"enabledPlugins":{"engram@engram":false}}'
# Lo que la sesión que lanza la prueba deja en el entorno no llega a la corrida, ni dónde
# están los casos.
(
  cd "$TMP/proyecto" || exit 1
  unset CLAUDECODE CLAUDE_EFFORT CLAUDE_PID CLAUDE_CODE_SESSION_ID CLAUDE_CODE_CHILD_SESSION \
    CLAUDE_CODE_ENTRYPOINT CLAUDE_CODE_MESSAGING_SOCKET CLAUDE_CODE_MESSAGING_TOKEN \
    CLAUDE_CODE_SESSION_ATTENDED CLAUDE_CODE_CHILD_NOTES_DIR \
    BANCO_CASOS BANCO_PETICION BANCO_TIEMPO BANCO_TOPE OLDPWD
  "$TIMEOUT" "$TIEMPO" claude -p "$PEDIDO" \
    --plugin-dir "$CARGA" "${opciones[@]}" --settings "$SIN_MEMORIA" --strict-mcp-config --no-session-persistence \
    --max-budget-usd "$TOPE" --output-format stream-json --verbose </dev/null
) >"$SALIDA/transcripcion.jsonl" 2>"$SALIDA/errores.txt"
rc=$?

estado | diff "$CARGA/antes" - >"$SALIDA/arbol.txt"
{ en_repo add -A && en_repo diff --cached --binary "$RECIBIDO"; } >"$SALIDA/parche.diff" ||
  { echo "✗ no se pudo guardar el parche" >&2; exit 1; }
jq -r 'select(.type == "result") | .result // empty' "$SALIDA/transcripcion.jsonl" >"$SALIDA/respuesta.md"
jq -s --argjson rc "$rc" '
  (map(select(.type == "system" and .subtype == "init")) | first) as $i
  | (map(select(.type == "result")) | last) as $r
  | { rc: $rc, fin: $r.subtype, modelo: $i.model, herramientas: $i.tools,
      costo_usd: $r.total_cost_usd, turnos: $r.num_turns, ms: $r.duration_ms,
      tokens: ($r.usage // {} | {input_tokens, output_tokens, cache_read_input_tokens,
                                 cache_creation_input_tokens}),
      permisos_negados: ($r.permission_denials // [] | length) }' \
  "$SALIDA/transcripcion.jsonl" >"$SALIDA/medicion.json"
jq -c . "$SALIDA/medicion.json"
if [ "$rc" != 0 ] || [ ! -s "$SALIDA/respuesta.md" ]; then
  echo "✗ la corrida no terminó bien (rc=$rc): $SALIDA/errores.txt" >&2
  exit 1
fi
