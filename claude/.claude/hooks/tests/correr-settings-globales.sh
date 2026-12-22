#!/usr/bin/env bash
# Casos de claude/.claude/settings.json (global): memoria sólo en Engram y
# `--no-verify` / `-n` negados por el permiso.
#
# Los patrones `Bash(...)` de permissions.deny usan `*` como comodín de
# cualquier secuencia de caracteres. El matcher real es del harness y no se
# puede invocar desde un test: aquí se emula esa sola regla (`*` = `.*`, el
# resto literal, el comando completo) y se prueba cada comando contra los
# patrones del archivo. Lo que se mide es la forma de los patrones, no el
# harness.
#
#   bash correr-settings-globales.sh   ·   exit 0 = todos pasan
set -uo pipefail
TESTS="$(cd "$(dirname "$0")" && pwd)"
SETTINGS="$TESTS/../../settings.json"
command -v jq >/dev/null 2>&1 || { echo "  ✗ falta jq"; exit 1; }
[ -f "$SETTINGS" ] || { echo "  ✗ no existe $SETTINGS"; exit 1; }

p=0; f=0
ver() { local d="$1"; shift; if "$@"; then p=$((p + 1)); else f=$((f + 1)); printf '  ❌ %s\n' "$d"; fi; }

printf '\n══ settings.json global ══\n'
ver "autoMemoryEnabled es false" test "$(jq -r '.autoMemoryEnabled' "$SETTINGS")" = "false"

# niega <comando>: 0 si algún Bash(<patrón>) de deny lo cubre.
niega() {
  local cmd="$1" pat re
  while IFS= read -r pat; do
    re="$(printf '%s' "$pat" | sed -e 's/[][\.^$+?(){}|]/\\&/g' -e 's/\*/.*/g')"
    [[ "$cmd" =~ ^${re}$ ]] && return 0
  done < <(jq -r '.permissions.deny[] | select(startswith("Bash(") and endswith(")")) | .[5:-1]' "$SETTINGS")
  return 1
}
nopasa() { niega "$1"; }
pasa() { ! niega "$1"; }

for c in 'git commit -m x --no-verify' 'git commit --no-verify -m x' \
         'git commit -n -m x' 'git commit -m x -n' 'git commit -n' \
         'git push origin x --no-verify' 'git push --no-verify'; do
  ver "niega: $c" nopasa "$c"
done
ver "control del emulador: niega un patrón que ya existe" nopasa 'git push --force origin x'
for c in 'git commit -m x' 'git commit --amend' 'git push origin x' 'git push'; do
  ver "no niega: $c" pasa "$c"
done

printf '  %s pasan, %s fallan\n' "$p" "$f"
[ "$f" -eq 0 ]
