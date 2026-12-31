#!/usr/bin/env bash
# Permisos de los agentes globales (claude/.claude/agents/*.md): cada uno declara en su
# frontmatter `tools: A, B, C` (una línea) exactamente las herramientas de la tabla de aquí.
# Claude Code ignora sin error un nombre que no existe, y sin `tools` el agente hereda
# todas: ninguno de los dos fallos se nota al usarlo.
# El comprobador se prueba además contra agentes inventados, en un directorio temporal.
#
#   scripts/tests/agentes.sh   → sale 1 si algún caso falla
set -uo pipefail

RAIZ="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
AGENTES="$RAIZ/claude/.claude/agents"
TMP="$(mktemp -d)" || exit 1
trap 'rm -rf "$TMP"' EXIT
ok=0
mal=0

# ── Tabla ───────────────────────────────────────────────────────────────────
con_prefijo() { # <prefijo> <nombre…>
  local prefijo="$1" n
  shift
  for n in "$@"; do printf '%s ' "$prefijo$n"; done
}
GRAFO="$(con_prefijo mcp__codebase-memory-mcp__ search_code search_graph get_code_snippet \
  trace_path query_graph get_architecture detect_changes list_projects index_status \
  index_repository)"
MEMORIA="$(con_prefijo mcp__plugin_engram_engram__ mem_search mem_get_observation mem_context)"
NAVEGADOR="$(con_prefijo mcp__plugin_playwright_playwright__browser_ navigate snapshot find \
  click type fill_form press_key select_option wait_for resize take_screenshot \
  console_messages network_requests close)"
BASE="Read Edit Write Bash Monitor TaskStop Skill $GRAFO $MEMORIA"

NOMBRES="system-architect performance-engineer refactoring-expert root-cause-analyst
technical-writer backend-architect security-engineer devops-architect quality-engineer
frontend-architect deep-research-agent business-panel-experts ui-ux-designer Explore detractor"

esperadas() { # <agente>: sus herramientas; sale 1 si no está en la tabla
  case "$1" in
    system-architect | performance-engineer | refactoring-expert | root-cause-analyst | technical-writer)
      echo "$BASE" ;;
    backend-architect | security-engineer) echo "$BASE WebFetch" ;;
    devops-architect) echo "$BASE WebFetch WebSearch" ;;
    quality-engineer | frontend-architect) echo "$BASE $NAVEGADOR" ;;
    deep-research-agent) echo "Read Grep Glob Write WebSearch WebFetch" ;;
    business-panel-experts) echo "Read Grep Glob $MEMORIA" ;;
    ui-ux-designer) echo "Read Write Edit Grep Glob" ;;
    Explore) echo "Read Grep Glob" ;;
    detractor) echo "Read Grep Glob Bash WebSearch WebFetch $MEMORIA" ;;
    *) return 1 ;;
  esac
}

# Lista cerrada: lo que algún agente puede declarar.
CERRADA="$BASE Grep Glob WebFetch WebSearch $NAVEGADOR"

# ── Comprobador ─────────────────────────────────────────────────────────────
# herramientas <archivo>: las de `tools:` del frontmatter, una por línea.
herramientas() {
  awk '
    { sub(/\r$/, "") }
    NR == 1 { if ($0 != "---") exit; next }
    $0 == "---" { exit }
    /^tools:/ {
      sub(/^tools:/, "")
      n = split($0, t, ",")
      for (i = 1; i <= n; i++) {
        gsub(/^[ \t]+|[ \t]+$/, "", t[i])
        if (t[i] != "") print t[i]
      }
    }' "$1"
}

ordenar() { tr -s ' ' '\n' | grep . | LC_ALL=C sort; }

# comprobar <archivo>: una línea "<número de test> <detalle>" por violación.
comprobar() {
  local archivo="$1" agente lista h resto difieren
  agente="$(basename "$archivo" .md)"
  lista="$(herramientas "$archivo")"

  [ -n "$lista" ] || echo "1 no declara tools, o está vacío"

  while IFS= read -r h; do
    [ -n "$h" ] || continue
    case " $CERRADA " in
      *" $h "*) ;;
      *) echo "2 fuera de la lista cerrada: $h" ;;
    esac
    # `mcp__servidor`, sin herramienta, concede el servidor entero, igual que `__*`.
    resto="${h#mcp__}"
    case "$h" in
      *'*'*) echo "3 comodín: $h" ;;
      mcp__*) case "$resto" in *__?*) ;; *) echo "3 comodín: $h" ;; esac ;;
    esac
    case "$h" in
      Agent | Agent\(* | Task | Task\(* | Workflow) echo "4 lanza agentes: $h" ;;
      Artifact | mcp__claude-artifacts__*) echo "4 publica páginas: $h" ;;
      mcp__codebase-memory-mcp__delete_project) echo "4 borra del grafo: $h" ;;
    esac
  done <<<"$lista"

  if ! grep -qx Bash <<<"$lista"; then
    for h in Monitor Skill; do
      if grep -qx "$h" <<<"$lista"; then echo "5 $h sin Bash"; fi
    done
  fi

  if ! esperadas "$agente" >/dev/null; then
    echo "6 no está en la tabla"
    return
  fi
  esperadas "$agente" | ordenar >"$TMP/esperadas"
  ordenar <<<"$lista" >"$TMP/declaradas"
  difieren="$(
    LC_ALL=C comm -23 "$TMP/esperadas" "$TMP/declaradas" | sed 's/^/falta /'
    LC_ALL=C comm -13 "$TMP/esperadas" "$TMP/declaradas" | sed 's/^/sobra /'
  )"
  if [ -n "$difieren" ]; then
    if [ -n "$lista" ]; then
      while IFS= read -r h; do echo "6 $h"; done <<<"$difieren"
    else
      echo "6 faltan las $(grep -c . "$TMP/esperadas") de la tabla"
    fi
  fi
}

registrar() { # <nombre> <detalle: vacío si pasa>
  if [ -z "$2" ]; then
    ok=$((ok + 1))
  else
    mal=$((mal + 1))
    printf '✗ %s:\n' "$1"
    printf '%s\n' "$2" | sed 's/^/    /'
  fi
}

# ── Agentes reales ──────────────────────────────────────────────────────────
: >"$TMP/violaciones"
for archivo in "$AGENTES"/*.md; do
  [ -f "$archivo" ] || continue
  comprobar "$archivo" | sed "s/^\([1-6]\) /\1 $(basename "$archivo" .md): /" >>"$TMP/violaciones"
done
for n in $NOMBRES; do
  [ -f "$AGENTES/$n.md" ] || echo "6 $n: está en la tabla y no existe" >>"$TMP/violaciones"
done
real() { registrar "$1 $2" "$(sed -n "s/^$1 //p" "$TMP/violaciones")"; }
real 1 "cada agente declara tools y no está vacío"
real 2 "cada herramienta está en la lista cerrada"
real 3 "ningún agente declara un comodín de MCP"
real 4 "ningún agente lanza agentes, publica páginas ni borra del grafo"
real 5 "Monitor y Skill van con Bash"
real 6 "cada agente tiene exactamente las herramientas de la tabla"

# ── Agentes inventados ──────────────────────────────────────────────────────
inventar() { # <agente> <línea del frontmatter> [cuerpo]
  printf -- '---\nname: %s\n%s\nmodel: sonnet\n---\n\n%s\n' "$1" "$2" "${3:-}" >"$TMP/$1.md"
}
# rechaza <número de test> <texto del detalle> <agente> <línea del frontmatter> [cuerpo]
rechaza() {
  local salida del_test
  inventar "$3" "$4" "${5:-}"
  salida="$(comprobar "$TMP/$3.md")"
  del_test="$(grep "^$1 " <<<"$salida")"
  if grep -qF -- "$2" <<<"$del_test"; then
    registrar "" ""
  else
    registrar "el comprobador rechaza ($1, $2) «$4»" "obtenido: ${salida:-nada}"
  fi
}
# acepta <agente> <línea del frontmatter>: nada que objetar en 1 a 5; en 6, sólo que un
# agente inventado no está en la tabla.
acepta() {
  local salida
  inventar "$1" "$2"
  salida="$(comprobar "$TMP/$1.md" | grep -vx '6 no está en la tabla')"
  registrar "el comprobador acepta «$2»" "$salida"
}

acepta inventado 'tools: Read, Bash, Monitor, Skill, mcp__codebase-memory-mcp__search_code'
acepta Explore 'tools: Glob,Read , Grep'

rechaza 1 'no declara' inventado 'color: blue'
rechaza 1 'no declara' inventado 'tools:'
rechaza 1 'no declara' inventado 'color: blue' 'tools: Read'
rechaza 2 'cerrada: Raed' inventado 'tools: Raed, Bash'
rechaza 2 'cerrada: read' inventado 'tools: read'
rechaza 2 'browser_evaluate' inventado 'tools: mcp__plugin_playwright_playwright__browser_evaluate'
rechaza 2 'browser_run_code_unsafe' inventado 'tools: mcp__plugin_playwright_playwright__browser_run_code_unsafe'
rechaza 2 'mem_save' inventado 'tools: Read, mcp__plugin_engram_engram__mem_save'
rechaza 3 'comodín: mcp__codebase-memory-mcp__*' inventado 'tools: Read, mcp__codebase-memory-mcp__*'
rechaza 3 'comodín: mcp__codebase-memory-mcp' inventado 'tools: Read, mcp__codebase-memory-mcp'
rechaza 3 'comodín: *' inventado 'tools: *'
rechaza 4 'lanza agentes: Agent' inventado 'tools: Read, Agent'
rechaza 4 'lanza agentes: Agent(Explore)' inventado 'tools: Agent(Explore)'
rechaza 4 'lanza agentes: Task' inventado 'tools: Read, Task'
rechaza 4 'lanza agentes: Workflow' inventado 'tools: Workflow'
rechaza 4 'publica páginas: Artifact' inventado 'tools: Read, Artifact'
rechaza 4 'publica páginas: mcp__claude-artifacts__publish_files' inventado 'tools: mcp__claude-artifacts__publish_files'
rechaza 4 'borra del grafo' inventado 'tools: Bash, mcp__codebase-memory-mcp__delete_project'
rechaza 5 'Monitor sin Bash' inventado 'tools: Read, Monitor'
rechaza 5 'Skill sin Bash' inventado 'tools: Skill, Read'
rechaza 6 'falta Glob' Explore 'tools: Read, Grep'
rechaza 6 'sobra Write' Explore 'tools: Read, Grep, Glob, Write'
rechaza 6 'no está en la tabla' inventado 'tools: Read'

printf '%s pasan, %s fallan\n' "$ok" "$mal"
[ "$mal" -eq 0 ]
