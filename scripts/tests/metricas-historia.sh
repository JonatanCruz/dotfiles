#!/usr/bin/env bash
# Pruebas de claude/.claude/bin/metricas-historia: los tres números del cierre de una
# historia (`/par` §4). Herméticas: transcripciones, repo git y markdown se crean en un
# directorio temporal.
#
#   scripts/tests/metricas-historia.sh   → sale 1 si algún caso falla
set -uo pipefail

RAIZ="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
SCRIPT="$RAIZ/claude/.claude/bin/metricas-historia"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
ok=0
mal=0

# esperar <nombre> <rc esperado> <texto que la salida contiene> -- <comando…>
esperar() {
  local nombre="$1" rc_esperado="$2" contiene="$3" salida rc
  shift 4
  salida="$("$@" 2>&1)"
  rc=$?
  if [ "$rc" = "$rc_esperado" ] && [[ "$salida" == *"$contiene"* ]]; then
    ok=$((ok + 1))
  else
    mal=$((mal + 1))
    printf '✗ %s: esperado rc=%s y "%s"; obtenido rc=%s:\n%s\n' \
      "$nombre" "$rc_esperado" "$contiene" "$rc" "$salida"
  fi
}

# ── tokens ──────────────────────────────────────────────────────────────────
# Cada mensaje del asistente se escribe una vez por bloque de contenido, con el mismo
# message.id y el mismo usage: se cuenta una vez. Los subagentes viven en
# <sesión>/subagents/*.jsonl.
P="$TMP/projects"
mkdir -p "$P/-proyecto-a/s1/subagents" "$P/-proyecto-b"
msg() { # id entrada escrita leída salida
  printf '{"type":"assistant","requestId":"r-%s","message":{"id":"%s","usage":{"input_tokens":%s,"cache_creation_input_tokens":%s,"cache_read_input_tokens":%s,"output_tokens":%s}}}\n' \
    "$1" "$1" "$2" "$3" "$4" "$5"
}
{
  msg m1 1 10 100 1000
  msg m1 1 10 100 1000
  printf '{"type":"user","message":{"content":"hola"}}\n'
  msg m2 2 20 200 2000
} >"$P/-proyecto-a/s1.jsonl"
msg m3 3 30 300 3000 >"$P/-proyecto-a/s1/subagents/agent-x.jsonl"
msg m4 4 40 400 4000 >"$P/-proyecto-b/s2.jsonl"

export CLAUDE_PROJECTS_DIR="$P"
esperar "tokens: suma la sesión y sus subagentes, sin duplicar" 0 "total: 6666" -- \
  "$SCRIPT" tokens s1
esperar "tokens: desglose" 0 "entrada: 6 · caché escrita: 60 · caché leída: 600 · salida: 6000" -- \
  "$SCRIPT" tokens s1
esperar "tokens: varias sesiones de proyectos distintos" 0 "total: 11110" -- \
  "$SCRIPT" tokens s1 s2
esperar "tokens: cuenta transcripciones y mensajes" 0 "transcripciones: 2 · mensajes: 3" -- \
  "$SCRIPT" tokens s1
esperar "tokens: sin argumento usa la sesión en curso" 0 "total: 4444" -- \
  env CLAUDE_CODE_SESSION_ID=s2 "$SCRIPT" tokens
esperar "tokens: una sesión sin transcripción falla, no da 0" 1 "no-existe" -- \
  "$SCRIPT" tokens s1 no-existe
esperar "tokens: sin sesión ni CLAUDE_CODE_SESSION_ID falla" 1 "sesión" -- \
  env -u CLAUDE_CODE_SESSION_ID "$SCRIPT" tokens

# ── deshacen ────────────────────────────────────────────────────────────────
R="$TMP/repo"
git init -q -b main "$R"
g() { git -C "$R" -c user.name=t -c user.email=t@t -c commit.gpgsign=false "$@"; }
echo viejo >"$R/viejo.txt" && g add -A && g commit -qm "base"
desde="$(g rev-parse HEAD)"
echo job >"$R/job-clip.ts" && echo a >"$R/a.txt" && g add -A && g commit -qm "feat: job"
printf 'x\n' >>"$R/a.txt" && g add -A && g commit -qm "feat: normal"
normal="$(g rev-parse HEAD)"
g mv job-clip.ts job-avisos.ts && g commit -qm "chore: renombra el job"
renombra="$(g rev-parse HEAD)"
g rm -q viejo.txt && g commit -qm "chore: borra lo que es anterior al objetivo"
borra_viejo="$(g rev-parse HEAD)"
g revert --no-edit "$normal" >/dev/null && revierte="$(g rev-parse HEAD)"
g rm -q a.txt && g commit -qm "chore: borra a"
borra="$(g rev-parse HEAD)"

esperar "deshacen: un PR que sólo agrega no deshace" 0 "0 de 1" -- \
  "$SCRIPT" deshacen --repo "$R" --desde "$desde" "$normal"
esperar "deshacen: renombrar un archivo del objetivo cuenta" 0 "renombra job-clip.ts → job-avisos.ts" -- \
  "$SCRIPT" deshacen --repo "$R" --desde "$desde" "$renombra"
esperar "deshacen: borrar lo anterior a --desde no es deshacer el objetivo" 0 "0 de 1" -- \
  "$SCRIPT" deshacen --repo "$R" --desde "$desde" "$borra_viejo"
esperar "deshacen: un revert dentro de la ventana cuenta" 0 "revierte ${normal:0:9}" -- \
  "$SCRIPT" deshacen --repo "$R" --desde "$desde" "$revierte"
esperar "deshacen: borrar un archivo del objetivo cuenta" 0 "borra a.txt" -- \
  "$SCRIPT" deshacen --repo "$R" --desde "$desde" "$borra"
esperar "deshacen: total sobre varios PR" 0 "PR que deshacen trabajo previo: 3 de 5" -- \
  "$SCRIPT" deshacen --repo "$R" --desde "$desde" "$normal" "$renombra" "$borra_viejo" "$revierte" "$borra"
esperar "deshacen: sin --desde falla" 1 "--desde" -- \
  "$SCRIPT" deshacen --repo "$R" "$normal"
esperar "deshacen: un sha inexistente falla" 1 "deadbeef" -- \
  "$SCRIPT" deshacen --repo "$R" --desde "$desde" deadbeef

# ── objeciones ──────────────────────────────────────────────────────────────
cat >"$TMP/pr.md" <<'MD'
## Resumen
| # | Resultado |
| --- | --- |
| 9 | aceptada |

## Contrapeso
Veredicto: bloqueado.

| # | Objeción | Resultado | Qué cambió o por qué se descartó |
| --- | --- | --- | --- |
| 1 | Falta un tope | aceptada | Se agregó |
| 2 | Cita rota | Aceptada | Se corrigió |
| 3 | Costo | descartada | No se cobra en la nube |

## Pruebas
| # | Resultado |
| --- | --- |
| 1 | descartada |
MD
esperar "objeciones: cuenta sólo ## Contrapeso" 0 "aceptadas: 2 · descartadas: 1" -- \
  "$SCRIPT" objeciones "$TMP/pr.md"
esperar "objeciones: porcentaje de descartadas" 0 "descartadas: 33 %" -- \
  "$SCRIPT" objeciones "$TMP/pr.md"
# shellcheck disable=SC2016  # $1 y $2 los expande el bash hijo
esperar "objeciones: lee stdin" 0 "aceptadas: 2" -- \
  bash -c '"$1" objeciones <"$2"' _ "$SCRIPT" "$TMP/pr.md"
esperar "objeciones: suma varios archivos" 0 "aceptadas: 4 · descartadas: 2" -- \
  "$SCRIPT" objeciones "$TMP/pr.md" "$TMP/pr.md"

printf '## Contrapeso\nVeredicto: sobrevive. Ataqué X con Y.\n' >"$TMP/sobrevive.md"
esperar "objeciones: sobrevive sin tabla da 0 y 0" 0 "aceptadas: 0 · descartadas: 0" -- \
  "$SCRIPT" objeciones "$TMP/sobrevive.md"

printf '## Contrapeso\n| # | Objeción | Resultado |\n| --- | --- | --- |\n| 1 | X | pendiente |\n' >"$TMP/raro.md"
esperar "objeciones: un resultado que no es aceptada ni descartada falla" 1 "pendiente" -- \
  "$SCRIPT" objeciones "$TMP/raro.md"

printf '## Contrapeso\n| # | Objeción | Qué cambió |\n| --- | --- | --- |\n| 1 | X | Y |\n' >"$TMP/sin-columna.md"
esperar "objeciones: una tabla sin columna Resultado falla" 1 "Resultado" -- \
  "$SCRIPT" objeciones "$TMP/sin-columna.md"

printf '## Resumen\nnada\n' >"$TMP/sin-seccion.md"
esperar "objeciones: sin ## Contrapeso falla" 1 "## Contrapeso" -- \
  "$SCRIPT" objeciones "$TMP/sin-seccion.md"

# ── uso ─────────────────────────────────────────────────────────────────────
esperar "un subcomando desconocido falla con el uso" 2 "Uso" -- "$SCRIPT" otro

printf '%s casos bien, %s mal\n' "$ok" "$mal"
[ "$mal" = 0 ]
