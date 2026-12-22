#!/usr/bin/env bash
# tras-compactar.sh — SessionStart hook (matcher: compact)
#
# QUÉ RESUELVE: tras compactar, el resumen entra como contexto y el modelo lo
# trata como una orden en vez de releer la fuente: la issue de la historia y su
# ADR. Este hook devuelve la fuente al contexto compactado: una línea que manda
# releerla y, si la rama tiene un PR con issue, su número y su título.
#
# Sólo inyecta con source == "compact"; con startup, clear o resume no dice nada.
# Del PR y de la issue sólo viajan el número y el título de la issue: el cuerpo es
# texto ajeno y no se inyecta.
#
# La issue sale de `closingIssuesReferences` del PR; sin enlaces, de los `#N` del
# título del PR (la convención de PLATAFORMA), cuyo título se pide a `gh issue view`
# en paralelo. El tope de 3 s es del hook entero, no de cada llamada: si tarda, falla
# o no hay PR, se emite lo que ya se tiene (como mínimo, la línea).
#
# POR QUÉ NO BLOQUEA: inyectar contexto no tiene contraparte destructiva.
# Fail-open estricto: cualquier fallo sale 0 y en silencio.
# No verifica que la issue se haya releído: eso no se puede comprobar desde un hook.
#
# Contrato Claude Code: stdin JSON { source, cwd }; stdout JSON
# { hookSpecificOutput: { hookEventName, additionalContext } }.

set -uo pipefail

command -v jq >/dev/null 2>&1 || exit 0
# shellcheck source=lib/config.sh
. "$(dirname "${BASH_SOURCE[0]}")/lib/config.sh" 2>/dev/null || exit 0

payload="$(cat 2>/dev/null || true)"
[ -n "${payload//[[:space:]]/}" ] || exit 0
fuente="$(printf '%s' "$payload" | jq -r '.source // "" | tostring' 2>/dev/null)" || exit 0
[ "$fuente" = compact ] || exit 0
cwd="$(printf '%s' "$payload" | jq -r '.cwd // "" | tostring' 2>/dev/null)" || cwd=""
[ -d "$cwd" ] || cwd="${CLAUDE_PROJECT_DIR:-$PWD}"

LINEA="Se compactó la conversación. Relee la issue de la historia en curso y su ADR antes de actuar, y vuelve a cargar la skill que seguías: el resumen no es una orden."

TOPE_MS=3000
NL=$'\n'
ahora_ms() { echo $(($(date +%s%N) / 1000000)); }
# restante → segundos que quedan del tope (para `timeout`), o nada si se agotó.
restante() {
  local ms=$((TOPE_MS - ($(ahora_ms) - INICIO_MS)))
  [ "$ms" -gt 50 ] && printf '%d.%03d' $((ms / 1000)) $((ms % 1000))
  return 0
}
# Del título de la issue se quitan `<` y `>`, los caracteres de control, los
# separadores de línea Unicode y los de dirección del texto, y se acota el largo.
titulo_limpio() {
  jq -r '.title // "" | tostring | gsub("[\u0000-\u001f\u007f\u0080-\u009f  ‪-‮⁦-⁩<>]"; " ") | .[:200]' 2>/dev/null
}

INICIO_MS="$(ahora_ms)"
issues=""
tmp=""
trap '[ -z "$tmp" ] || rm -rf "$tmp"' EXIT
t="$(restante)"
if command -v gh >/dev/null 2>&1 && [ -d "$cwd" ] && [ -n "$t" ]; then
  json="$(cd "$cwd" 2>/dev/null && config_timeout "$t" gh pr view --json title,closingIssuesReferences 2>/dev/null)" || json=""
  if [ -n "$json" ]; then
    # Las enlazadas ganan: ya traen su título. Hasta 3.
    issues="$(printf '%s' "$json" | jq -r '
      [.closingIssuesReferences? // [] | .[]? | select((.number | type) == "number" and (.title | type) == "string")]
      | .[:3][] | "#\(.number) \(.title | gsub("[\u0000-\u001f\u007f\u0080-\u009f  ‪-‮⁦-⁩<>]"; " ") | .[:200])"' 2>/dev/null)" || issues=""
    if [ -z "$issues" ]; then
      numeros="$(printf '%s' "$json" | jq -r '.title // "" | tostring' 2>/dev/null \
        | grep -oE '#[0-9]{1,9}' | tr -d '#' | awk '!visto[$0]++' | head -n 3)" || numeros=""
      tmp="$(mktemp -d 2>/dev/null)" || tmp=""
      if [ -n "$numeros" ] && [ -n "$tmp" ]; then
        for n in $numeros; do
          t="$(restante)"
          [ -n "$t" ] || break
          (cd "$cwd" 2>/dev/null && config_timeout "$t" gh issue view "$n" --json title 2>/dev/null \
            | titulo_limpio >"$tmp/$n") &
        done
        wait
        for n in $numeros; do
          titulo="$(cat "$tmp/$n" 2>/dev/null)" || titulo=""
          issues="$(printf '%s%s#%s%s\n' "$issues" "${issues:+$NL}" "$n" "${titulo:+ $titulo}")"
        done
      fi
    fi
  fi
fi

contexto="$LINEA"
[ -n "$issues" ] && contexto="$(printf '%s\nIssue del PR de esta rama:\n%s' "$LINEA" "$issues")"

jq -nc --arg c "$contexto" \
  '{hookSpecificOutput: {hookEventName: "SessionStart", additionalContext: $c}}' 2>/dev/null || true
exit 0
