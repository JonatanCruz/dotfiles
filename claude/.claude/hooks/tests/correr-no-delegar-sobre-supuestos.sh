#!/usr/bin/env bash
# Pruebas de no-delegar-sobre-supuestos.sh: bloquea el encargo que construye
# sobre un hecho sin medir o sin desenlaces; deja pasar el que sólo mide.
#
#   uso:  bash ~/.claude/hooks/tests/correr-no-delegar-sobre-supuestos.sh

set -uo pipefail
DIR_TESTS="$(cd "$(dirname "$0")" && pwd)"
HOOK="$DIR_TESTS/../no-delegar-sobre-supuestos.sh"
command -v jq >/dev/null 2>&1 || { echo "  (sin jq: se omite)"; exit 0; }
. "$DIR_TESTS/lib-desenlaces.sh"
trap 'rm -rf "$_DL_T"' EXIT
printf '\n══ no-delegar-sobre-supuestos ══\n'
p=0; f=0

# Relleno neutro para pasar el umbral de 400 caracteres.
R='Contexto: el repositorio tiene varios paquetes y cada uno corre sus pruebas con el mismo comando del CI. Lee el README antes de empezar y reporta en pocas líneas lo que encuentres, con rutas absolutas. '
caso() { # <exit esperado> <desc> <prompt> [subagent_type] [description]
  local rc
  jq -nc --arg p "$3" --arg t "${4:-}" --arg d "${5:-}" \
    '{tool_name:"Agent",tool_input:{prompt:$p,subagent_type:$t,description:$d}}' \
    | bash "$HOOK" >/dev/null 2>&1
  rc=$?
  if [ "$rc" = "$1" ]; then p=$((p + 1)); else f=$((f + 1)); printf '  ❌ exit=%s esp=%s  %s\n' "$rc" "$1" "$2"; fi
}

IMPL="Implementa el endpoint nuevo en el servicio y agrega sus pruebas. $R$R"
SUPUESTO="Revisa el módulo de pagos. Ese módulo no tiene tests y nunca corre en staging. $R$R"

# Lo útil sigue bloqueando.
caso 2 "implementación sin desenlaces" "$IMPL"
caso 2 "afirmación sin medir en un encargo que construye" "Arregla el cron: no hay tests del cron. $R$R"
caso 2 "subagente que escribe con implementación sin desenlaces" "$IMPL" "backend-architect"
caso 2 "revisa en el encabezado pero también implementa" "Revisa y luego implementa el parser nuevo. $R$R"
caso 2 "rol que mide sólo después de los 300 caracteres" "$IMPL Al final, una revisión."

# Encargos que no construyen.
caso 0 "sólo lectura" "Sólo lectura: no edites nada. $SUPUESTO"
caso 0 "read-only en inglés" "Read-only task. $SUPUESTO"
caso 0 "no modifiques archivos" "No modifiques archivos. $IMPL"
caso 0 "detractor" "Eres el detractor de este diseño. Ataca sus supuestos. $SUPUESTO"
caso 0 "auditoría" "Auditoría trimestral del módulo. $SUPUESTO"
caso 0 "medición" "Medición: cuenta los disparos de cada hook. $SUPUESTO"
caso 0 "revisión de un PR" "Revisión del PR 12 antes de mergear. $SUPUESTO"
caso 0 "rol en la description" "$SUPUESTO" "" "Detractor del ADR"
caso 0 "agente Explore" "$IMPL" "Explore"
caso 0 "agente Plan" "$IMPL" "Plan"

# Desenlaces escritos con otros encabezados.
caso 0 "Casos que deben cubrir" "$IMPL Casos que deben cubrir: entrada vacía, timeout del proveedor."
caso 0 "Qué pasa si" "$IMPL Qué pasa si el proveedor tarda más de 5 s: se corta y se reintenta."
caso 0 "Qué pasa cuando" "$IMPL Que pasa cuando la cola está llena."
caso 0 "falla cerrado" "$IMPL Ante cualquier error del parser, falla cerrado."
caso 0 "cómo falla" "$IMPL Para cada dependencia, cómo falla y qué devuelve."
caso 0 "escenarios" "$IMPL Escenarios: vacío, duplicado, concurrente."
caso 0 "afirmación con su medición" "Arregla el cron: no hay tests del cron (\`rg -l cron tests/\` da 0). Si falla el envío, reintenta. $R$R"

# Lo que no es un encargo.
caso 0 "«uno corre» no es «no corre»" "Arregla el parser; si falla, reintenta. Cada uno corre su suite. $R$R"
caso 2 "«no corre» sí es una afirmación" "Arregla el parser; si falla, reintenta. El job no corre en staging. $R$R"
caso 0 "encargo corto" "Lee el README."
caso 0 "sin prompt" ""

printf '  %s pasan, %s fallan\n' "$p" "$f"
desenlaces_abierto "no-delegar-sobre-supuestos" "$HOOK" "" "$(jq -nc --arg p "$IMPL" '{tool_input:{prompt:$p}}')"
printf '  total: %s pasan, %s fallan\n' "$((p + DP))" "$((f + DF))"
[ "$((f + DF))" -eq 0 ]
