#!/usr/bin/env bash
# PreToolUse (matcher: Write|Edit|MultiEdit). BLOQUEA (exit 2) una fecha
# AAAA-MM-DD en un comentario: git ya sabe cuándo cambió cada línea.
#
# No cuenta la fecha que es un ejemplo o un dato y no una crónica: la que va
# sola entre backticks o entre comillas dobles (`2026-02-31`, "2026-12-31").
#
# Sólo AVISA (exit 0, additionalContext) cuando un solo cambio trae más de 60
# líneas de comentario, y cuando se crea un hook completo (checklist de ataque).
# ADRs, tests, documentación y archivos de trabajo fuera de un repo quedan
# exentos: ahí la fecha es el contenido. La lista es cerrada; sin override.
#
#   stdin: JSON { tool_input: { file_path, content|new_string } }
#   exit 2 bloquea (stderr vuelve al modelo)  ·  stdout: JSON additionalContext

set -uo pipefail

payload="$(cat 2>/dev/null || true)"
command -v jq >/dev/null 2>&1 || exit 0

ruta="$(printf '%s' "$payload" | jq -r '.tool_input.file_path // empty' 2>/dev/null || true)"
texto="$(printf '%s' "$payload" | jq -r '
  (.tool_input.content // "") + "\n" +
  (.tool_input.new_string // "") + "\n" +
  ((.tool_input.edits // []) | map(.new_string // "") | join("\n"))' 2>/dev/null || true)"
[ -z "${texto//[[:space:]]/}" ] && exit 0

# EXENCIONES (lista cerrada): donde la fecha o la historia es el contenido del
# archivo. Este hook y sus casos, la documentación (`.md`, incluidos los ADR),
# los tests y los archivos de trabajo fuera de un repo. Se ganan por SER eso, no
# por estar cerca (no hay un patrón amplio tipo `*/docs/*`).
case "$ruta" in
  */no-afirmar-sin-medir.sh|*/no-afirmar-sin-medir*.bats|*/casos-no-afirmar-sin-medir*) exit 0 ;;
  # ADRs y demás documentación en Markdown.
  *.md|*.mdx|*.markdown) exit 0 ;;
  # Tests: por directorio (`test/`, `tests/`, `__tests__/`, `spec/`) y por sufijo
  # de archivo (`*.test.ts`, `*.spec.js`, `test_*.py`, `*_test.go`, `*.bats`).
  */test/*|*/tests/*|*/__tests__/*|*/spec/*|*/testdata/*) exit 0 ;;
  *.test.*|*.spec.*|*_test.*|*-test.*|*/test_*|*.bats) exit 0 ;;
  # Los archivos de casos de los gates de este sistema citan texto prohibido.
  */casos-*.txt) exit 0 ;;
  # Archivos de trabajo, fuera de cualquier repo.
  /tmp/* | /var/tmp/*) exit 0 ;;
esac

comentarios="$(printf '%s' "$texto" | grep -E '^[[:space:]]*(#|//|\*|<!--)' || true)"
[ -z "${comentarios//[[:space:]]/}" ] && exit 0
n_com="$(printf '%s' "$comentarios" | grep -c . || true)"

# Se quita sólo la fecha exacta que va sola entre backticks o comillas dobles,
# no la frase que la rodea.
sin_citas="$(printf '%s' "$comentarios" | sed -E 's/`20[0-9]{2}-[0-9]{2}-[0-9]{2}`//g; s/"20[0-9]{2}-[0-9]{2}-[0-9]{2}"//g')"
fecha=0
printf '%s' "$sin_citas" | grep -qE '20[0-9]{2}-[0-9]{2}-[0-9]{2}' && fecha=1

# HOOK NUEVO: el autor no es buen auditor de su propio diseño.
#     Cada hook de este sistema pasó sus casos y una auditoría independiente
#     le encontró evasiones después: el que los escribe prueba lo que imaginó,
#     no lo que no imaginó. El ataque va ANTES de darlo por bueno.
#     Se exige que el contenido sea un ARCHIVO COMPLETO (shebang + lógica), no
#     un fragmento: un Edit de dos líneas sobre un hook inexistente es una
#     prueba o un retoque, no un gate nuevo que auditar.
es_hook_nuevo=0
case "$ruta" in
  */.claude/hooks/*.sh)
    if [ ! -f "$ruta" ] \
       && printf '%s' "$texto" | grep -qE '^#!.*(bash|sh)' \
       && [ "$(printf '%s' "$texto" | grep -c .)" -gt 15 ]; then
      es_hook_nuevo=1
    fi
    ;;
esac

if [ "$es_hook_nuevo" = "1" ]; then
  jq -nc --arg m "🔨 HOOK NUEVO — atácalo ANTES de darlo por bueno.

Cada gate de este sistema pasó sus propios casos y una auditoría independiente
le encontró evasiones después. El que escribe el gate prueba lo que imaginó;
las evasiones viven en lo que no imaginó.

Antes de registrarlo:
  1. DECOY — agrega un token inocente al comando (\`cat .env README.md\`).
     ¿Lo desarma? Las exenciones se evalúan por TOKEN, no por comando.
  2. INDIRECCIÓN — \$(…), backticks, variable, glob, comillas parciales,
     ruta absoluta, ../, symlink, heredoc, pipe hacia otro proceso.
  3. VERBO NO PREVISTO — el que falte en tu lista. Si enumeras lo que hay que
     bloquear, la lista es ABIERTA: enumera lo permitido y bloquea el resto.
  4. FALSO POSITIVO — córrelo contra tu propio historial de comandos reales.
     Un gate que muerde trabajo legítimo se rodea y deja de existir.
  5. Y recién entonces: casos versionados + auditor independiente.

Los 1-4 los puedes hacer tú en dos minutos. El paso 5 encuentra lo que quede." \
    '{hookSpecificOutput: {hookEventName: "PreToolUse", additionalContext: $m}}'
  exit 0
fi

if [ "$fecha" = "1" ]; then
  cat >&2 <<'EOF'
BLOQUEADO (no-afirmar-sin-medir): una FECHA en un comentario.

git registra cuándo cambió cada línea, con más precisión y sin desincronizarse.
Si la fecha importa para el invariante, deja el hecho ("la API externa cambió el
formato"), no cuándo pasó; la fecha va en el mensaje del commit.
Un ejemplo de formato entre backticks o comillas no cuenta.
Sin override.
EOF
  exit 2
fi

if [ "$n_com" -gt 60 ]; then
  jq -nc --arg m "VOLUMEN: ${n_com} líneas de comentario en un solo cambio. Un comentario dice sólo el contrato y el porqué de lo no obvio; la historia va en el commit."     '{hookSpecificOutput: {hookEventName: "PreToolUse", additionalContext: $m}}'
fi
exit 0
