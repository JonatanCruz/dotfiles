#!/usr/bin/env bash
# Tres eventos, un solo script, para que una indicación del dueño no se pierda:
#
#   UserPromptSubmit → si lo que escribió el dueño trae lenguaje de indicación ("ya
#                      no", "nunca", "de ahora en adelante", "te dije"…) en una frase
#                      que no es pregunta, deja un marcador para la sesión. En silencio:
#                      el único aviso es el del Stop.
#   PostToolUse      → (matcher Edit|Write|MultiEdit) borra el marcador si lo editado
#                      es un CLAUDE.md. Guardar en Engram no lo borra.
#   Stop             → si el marcador sigue, BLOQUEA terminar el turno una vez
#                      (stop_hook_active evita el bucle). No bloquea si la respuesta
#                      dice "no era una regla" o "ya está escrita en <archivo>".
#
# El destino es CLAUDE.md y no Engram: Engram sólo vuelve al contexto si el prompt
# coincide en palabras, y una regla tiene que estar presente cuando toca. CLAUDE.md
# se carga en cada sesión.
#
# No es un control de seguridad: cualquier fallo (sin jq, JSON ilegible, stdin
# vacío) sale 0 sin bloquear.
#
# Uso: indicacion-del-duenio.sh prompt|guardado|stop   (stdin: JSON del evento)

set -uo pipefail

modo="${1:-}"
payload="$(cat 2>/dev/null || true)"
[ -n "${payload//[[:space:]]/}" ] || exit 0
command -v jq >/dev/null 2>&1 || exit 0
printf '%s' "$payload" | jq -e 'type == "object"' >/dev/null 2>&1 || exit 0

sesion="$(printf '%s' "$payload" | jq -j '.session_id // "sin-sesion" | tostring' | tr -c 'A-Za-z0-9_-' '_')"
dir="$HOME/.claude/state"
marcador="$dir/indicacion-pendiente-$sesion"

# Lo que escribió el dueño: lib/texto-del-duenio.jq, el mismo filtro que usa
# engram-autorecall. Sin la lib no hay texto y no se marca nada.
texto_del_duenio() {
  printf '%s' "$payload" | jq -r -f "$(dirname "${BASH_SOURCE[0]}")/lib/texto-del-duenio.jq" 2>/dev/null
}

# Frases que no son pregunta: se corta en . ! ? y saltos de línea, y se descarta
# la que termina en ? o empieza con ¿ ("¿siempre hay que iniciar sesión?").
afirmaciones() {
  awk 'BEGIN { RS = "\001" } {
    s = $0; f = ""
    for (i = 1; i <= length(s); i++) {
      c = substr(s, i, 1); f = f c
      if (c == "." || c == "!" || c == "?" || c == "\n") {
        if (c != "?" && f !~ /^[[:space:]]*¿/) print f
        f = ""
      }
    }
    if (f != "" && f !~ /^[[:space:]]*¿/) print f
  }'
}

PATRON='(\bya no\b|\bnunca\b|\bsiempre\b|de ahora en adelante|a partir de ahora|\bno vuelvas\b|\bdeja de\b|\bte dije\b|te di la indicaci|\bla regla es\b|\bque no se\b|\bno quiero que\b|\bprohibido\b|\bno se debe\b|\bno debes\b|lo m[aá]s importante|\bprioridad\b)'

case "$modo" in
  prompt)
    texto="$(texto_del_duenio)"
    [ -n "${texto//[[:space:]]/}" ] || exit 0
    # Sin `grep -q` al final de un pipe: con pipefail, su salida temprana mata por
    # SIGPIPE al que escribe y la condición da al revés.
    frases="$(printf '%s' "$texto" | afirmaciones)"
    if printf '%s' "$frases" | grep -Ei "$PATRON" >/dev/null; then
      mkdir -p "$dir" 2>/dev/null || exit 0
      printf '%s\n' "$(printf '%s' "$texto" | head -c 400)" >"$marcador" 2>/dev/null || true
    fi
    ;;
  guardado)
    archivo="$(printf '%s' "$payload" | jq -r '.tool_input.file_path // ""')"
    case "$archivo" in
      */CLAUDE.md) rm -f "$marcador" ;;
    esac
    ;;
  stop)
    [ -f "$marcador" ] || exit 0
    activo="$(printf '%s' "$payload" | jq -r '.stop_hook_active // false')"
    [ "$activo" != "true" ] || exit 0
    extracto="$(head -c 200 "$marcador" 2>/dev/null)"
    # Frena una sola vez por indicación: el marcador se borra antes de decidir.
    rm -f "$marcador"
    respuesta="$(printf '%s' "$payload" | jq -r '.last_assistant_message // "" | tostring')"
    if printf '%s' "$respuesta" | grep -Eiq 'no era una (regla|indicaci)|ya est[aá] escrit[ao] en [^[:space:]]+'; then
      exit 0
    fi
    jq -n --arg e "$extracto" '{decision:"block",reason:("El dueño dio una indicación en este turno y no quedó escrita en ningún CLAUDE.md. Si es una regla, escríbela ahora (proyecto: rama docs/ + PR; global: ~/.claude/CLAUDE.md) y después termina. Si no era una regla, o ya estaba escrita, dilo con esas palabras: \"no era una regla\" o \"ya está escrita en <archivo>\". Extracto: " + $e)}'
    ;;
esac
exit 0
