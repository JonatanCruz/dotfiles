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

# esperar <nombre> <rc esperado> <línea que la salida contiene> -- <comando…>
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
# <sesión>/subagents/*.jsonl. La historia se acota por gitBranch o por timestamp.
P="$TMP/projects"
mkdir -p "$P/-proyecto-a/s1/subagents" "$P/-proyecto-b"
msg() { # id rama hora entrada escrita leída salida
  printf '{"type":"assistant","gitBranch":"%s","timestamp":"2026-12-22T%s:00.000Z","requestId":"r-%s","message":{"id":"%s","usage":{"input_tokens":%s,"cache_creation_input_tokens":%s,"cache_read_input_tokens":%s,"output_tokens":%s}}}\n' \
    "$2" "$3" "$1" "$1" "$4" "$5" "$6" "$7"
}
{
  msg m0 main 08:00 7 70 700 7000
  msg m1 feat/h 10:00 1 10 100 1000
  msg m1 feat/h 10:00 1 10 100 1000
  printf '{"type":"user","gitBranch":"feat/h","message":{"content":"hola"}}\n'
  msg m2 main 11:00 2 20 200 2000
} >"$P/-proyecto-a/s1.jsonl"
msg m3 feat/h 12:00 3 30 300 3000 >"$P/-proyecto-a/s1/subagents/agent-x.jsonl"
msg m4 feat/h 13:00 4 40 400 4000 >"$P/-proyecto-b/s2.jsonl"

export CLAUDE_PROJECTS_DIR="$P"
t=("$SCRIPT" tokens --rama feat/h s1)
esperar "tokens: por rama, la sesión y sus subagentes, sin duplicar" 0 "transcripciones: 2 · mensajes: 2" -- "${t[@]}"
esperar "tokens: entrada por separado" 0 "entrada: 4" -- "${t[@]}"
esperar "tokens: salida por separado" 0 "salida: 4000" -- "${t[@]}"
esperar "tokens: caché leída por separado" 0 "caché leída: 400" -- "${t[@]}"
esperar "tokens: caché escrita por separado" 0 "caché escrita: 40" -- "${t[@]}"
# shellcheck disable=SC2016  # $1 lo expande el bash hijo
esperar "tokens: sin total" 0 "" -- bash -c '! "$1" tokens --rama feat/h s1 | grep -qi total' _ "$SCRIPT"
t=("$SCRIPT" tokens --desde 2026-12-22T09:00 --hasta 2026-12-22T12:30 s1)
esperar "tokens: por tiempo incluye al coordinador en main" 0 "mensajes: 3" -- "${t[@]}"
esperar "tokens: por tiempo deja fuera lo anterior" 0 "salida: 6000" -- "${t[@]}"
esperar "tokens: varias sesiones de proyectos distintos" 0 "entrada: 8" -- \
  "$SCRIPT" tokens --rama feat/h s1 s2
esperar "tokens: sin argumento usa la sesión en curso" 0 "entrada: 4" -- \
  env CLAUDE_CODE_SESSION_ID=s2 "$SCRIPT" tokens --rama feat/h
# Líneas sin message.id ni requestId: cada una es un mensaje, por su uuid.
mkdir -p "$P/-proyecto-c"
for u in u1 u2; do
  printf '{"type":"assistant","uuid":"%s","gitBranch":"feat/s","message":{"usage":{"input_tokens":5,"output_tokens":50}}}\n' "$u"
done >"$P/-proyecto-c/s3.jsonl"
esperar "tokens: sin id se distinguen por uuid, no se colapsan" 0 "entrada: 10" -- \
  "$SCRIPT" tokens --rama feat/s s3
esperar "tokens: sin --rama ni --desde falla, no suma toda la sesión" 1 "--rama" -- \
  "$SCRIPT" tokens s1
esperar "tokens: una sesión sin transcripción falla, no da 0" 1 "no-existe" -- \
  "$SCRIPT" tokens --rama feat/h s1 no-existe
esperar "tokens: sin sesión ni CLAUDE_CODE_SESSION_ID falla" 1 "sesión" -- \
  env -u CLAUDE_CODE_SESSION_ID "$SCRIPT" tokens --rama feat/h

# ── deshacen ────────────────────────────────────────────────────────────────
R="$TMP/repo"
git init -q -b main "$R"
g() { git -C "$R" -c user.name=t -c user.email=t@t -c commit.gpgsign=false "$@"; }
echo viejo >"$R/viejo.txt" && echo a >"$R/a.txt" && g add -A && g commit -qm "base"
# El caso que originó la métrica: un Job renombrado 330 commits después de crearse.
echo job >"$R/job-clip.ts" && g add -A && g commit -qm "feat: job"
creado="$(g rev-parse --short=9 HEAD)"
arbol="$(g rev-parse 'HEAD^{tree}')"
padre="$(g rev-parse HEAD)"
for _ in $(seq 330); do
  padre="$(g commit-tree "$arbol" -p "$padre" -m relleno)"
done
g reset -q --hard "$padre"
printf 'x\n' >>"$R/a.txt" && g add -A && g commit -qm "feat: normal"
normal="$(g rev-parse HEAD)"
printf 'y\n' >>"$R/job-clip.ts" && g add -A && g commit -qm "fix: job"
g mv job-clip.ts job-avisos.ts && g commit -qm "chore: renombra el job"
renombra="$(g rev-parse HEAD)"
g revert --no-edit "$normal" >/dev/null && revierte="$(g rev-parse HEAD)"
g rm -q viejo.txt && g commit -qm "chore: borra viejo"
borra="$(g rev-parse HEAD)"

esperar "deshacen: un PR que sólo modifica no deshace" 0 "0 de 1" -- \
  "$SCRIPT" deshacen --repo "$R" "$normal"
esperar "deshacen: renombrar un archivo creado 330 commits antes cuenta" 0 \
  "renombra job-clip.ts → job-avisos.ts (2 commits previos, creado en $creado)" -- \
  "$SCRIPT" deshacen --repo "$R" "$renombra"
esperar "deshacen: un revert cuenta" 0 "revierte ${normal:0:9}" -- \
  "$SCRIPT" deshacen --repo "$R" "$revierte"
esperar "deshacen: borrar un archivo cuenta" 0 "borra viejo.txt" -- \
  "$SCRIPT" deshacen --repo "$R" "$borra"
esperar "deshacen: total sobre varios PR" 0 "PR que deshacen trabajo previo: 3 de 4" -- \
  "$SCRIPT" deshacen --repo "$R" "$normal" "$renombra" "$revierte" "$borra"
esperar "deshacen: un sha inexistente falla" 1 "deadbeef" -- \
  "$SCRIPT" deshacen --repo "$R" deadbeef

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
esperar "objeciones: lista cada descartada para leerla" 0 "descartada: | 3 | Costo |" -- \
  "$SCRIPT" objeciones "$TMP/pr.md"
# shellcheck disable=SC2016  # $1 y $2 los expande el bash hijo
esperar "objeciones: sin porcentaje ni umbral" 0 "" -- \
  bash -c '! "$1" objeciones "$2" | grep -q %' _ "$SCRIPT" "$TMP/pr.md"
# shellcheck disable=SC2016  # $1 y $2 los expande el bash hijo
esperar "objeciones: lee stdin" 0 "aceptadas: 2" -- \
  bash -c '"$1" objeciones <"$2"' _ "$SCRIPT" "$TMP/pr.md"
esperar "objeciones: suma varios archivos" 0 "aceptadas: 4 · descartadas: 2" -- \
  "$SCRIPT" objeciones "$TMP/pr.md" "$TMP/pr.md"

printf '## Contrapeso\nVeredicto: sobrevive. Ataqué X con Y.\n' >"$TMP/sobrevive.md"
esperar "objeciones: sobrevive sin tabla da 0 y 0" 0 "aceptadas: 0 · descartadas: 0" -- \
  "$SCRIPT" objeciones "$TMP/sobrevive.md"

# El formato que hoy se escribe: el veredicto en prosa, sin tabla.
printf '## Contrapeso\nVeredicto: bloqueado.\n\n1. Falta un tope (alta). Se agregó.\n2. Cita rota. Se descartó.\n' >"$TMP/prosa.md"
esperar "objeciones: objeciones numeradas en prosa sin tabla fallan" 1 "sin tabla" -- \
  "$SCRIPT" objeciones "$TMP/prosa.md"
printf '## Contrapeso\nEl detractor bloqueó por el tope; se rediseñó.\n' >"$TMP/prosa2.md"
esperar "objeciones: prosa sin sobrevive ni tabla falla" 1 "sin tabla" -- \
  "$SCRIPT" objeciones "$TMP/prosa2.md"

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
