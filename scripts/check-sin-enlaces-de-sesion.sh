#!/usr/bin/env bash
# Falla si el texto público de un cambio enlaza una sesión de Claude Code: el
# título y la descripción del PR (que el squash copia al commit de main) o el
# mensaje de alguno de sus commits. El repo es público; la sesión, no.
#
#   PR_TEXTO="<título y descripción>" scripts/check-sin-enlaces-de-sesion.sh <rango>
#
# <rango> es un rango de git (base..head). Sale 1 con lo que encontró, 0 si nada.
set -euo pipefail

# Con el identificador: nombrar el texto al explicarlo (`session_…`) no es un enlace.
PATRON='claude\.ai/code/session_[A-Za-z0-9]'
rango="${1:?uso: check-sin-enlaces-de-sesion.sh <rango de commits>}"
fallo=0

if [[ "${PR_TEXTO:-}" =~ $PATRON ]]; then
  echo "✗ El título o la descripción del PR enlazan una sesión de Claude Code: quítalo antes de integrar."
  fallo=1
fi

commits="$(git log --format='%h %s' -E --grep="$PATRON" "$rango")"
if [ -n "$commits" ]; then
  echo "✗ Commits cuyo mensaje enlaza una sesión de Claude Code:"
  printf '%s\n' "$commits"
  fallo=1
fi

[ "$fallo" = 0 ] && echo "✓ Sin enlaces a sesiones de Claude Code."
exit "$fallo"
