#!/usr/bin/env bash
# Desenlaces que todo hook tocado cubre, por la misma vía que usa settings.json
# (bin/guardia <cerrado|abierto> <hook>):
#
#   stdin vacío · JSON inválido · sin jq · error interno (un exit que no es 0 ni 2)
#   · cuelgue (vence el tope) · tiempo con una entrada válida.
#
# Un hook `cerrado` (seguridad) termina en 2 en los cinco primeros; uno `abierto`
# en 0. Nunca otro exit. Uso, desde un runner:
#
#   . "$DIR_TESTS/lib-desenlaces.sh"
#   desenlaces_abierto <desc> <hook> <arg|""> <payload válido>
#   desenlaces_cerrado <desc> <hook> <arg|""> <payload válido>
#   … y al final suma DP (pasan) y DF (fallan).

DP=0; DF=0
_DL_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
GUARDIA="$_DL_DIR/../bin/guardia"
# El runner borra $_DL_T en su propio trap: un trap aquí pisaría el suyo.
_DL_T="$(mktemp -d)"

# PATH sin jq: enlaces a todo lo ejecutable del PATH menos jq.
_DL_SINJQ="$_DL_T/sin-jq"
mkdir -p "$_DL_SINJQ"
IFS=: read -r -a _dl_dirs <<<"$PATH"
for _d in "${_dl_dirs[@]}"; do
  [ -d "$_d" ] || continue
  for _b in "$_d"/*; do
    _n="${_b##*/}"
    [ "$_n" = jq ] && continue
    [ -x "$_b" ] && [ ! -e "$_DL_SINJQ/$_n" ] && ln -s "$_b" "$_DL_SINJQ/$_n" 2>/dev/null
  done
done
# BASH_ENV lo lee todo bash no interactivo, también guardia: la falla se inyecta
# sólo en el hook ($0 no es guardia).
printf 'case "$0" in *guardia) ;; *) exit 7 ;; esac\n' >"$_DL_T/error.sh"
printf 'case "$0" in *guardia) ;; *) sleep 30 ;; esac\n' >"$_DL_T/cuelga.sh"

_dl_ver() { # <desc> <esperado> <real> [ms]
  if [ "$2" = "$3" ]; then DP=$((DP + 1)); else DF=$((DF + 1)); printf '  ❌ %s: exit=%s esperado=%s\n' "$1" "$3" "$2"; fi
}
_dl_corre() { # <modo> <hook> <arg> <stdin> [env…] → exit en $_DL_RC, ms en $_DL_MS
  local modo="$1" hook="$2" arg="$3" entrada="$4" t0
  shift 4
  t0=$(date +%s%N)
  if [ -n "$arg" ]; then
    printf '%s' "$entrada" | env "$@" bash "$GUARDIA" "$modo" "$hook" "$arg" >/dev/null 2>&1
  else
    printf '%s' "$entrada" | env "$@" bash "$GUARDIA" "$modo" "$hook" >/dev/null 2>&1
  fi
  _DL_RC=$?
  _DL_MS=$((($(date +%s%N) - t0) / 1000000))
}
_dl_todos() { # <modo> <esperado> <desc> <hook> <arg> <payload>
  local modo="$1" esp="$2" desc="$3" hook="$4" arg="$5" ok="$6"
  _dl_corre "$modo" "$hook" "$arg" "" X=1;                                   _dl_ver "$desc: stdin vacío" "$esp" "$_DL_RC"
  _dl_corre "$modo" "$hook" "$arg" '{no es json' X=1;                        _dl_ver "$desc: JSON inválido" "$esp" "$_DL_RC"
  _dl_corre "$modo" "$hook" "$arg" "$ok" PATH="$_DL_SINJQ";                  _dl_ver "$desc: sin jq" "$esp" "$_DL_RC"
  _dl_corre "$modo" "$hook" "$arg" "$ok" BASH_ENV="$_DL_T/error.sh";         _dl_ver "$desc: error interno" "$esp" "$_DL_RC"
  _dl_corre "$modo" "$hook" "$arg" "$ok" BASH_ENV="$_DL_T/cuelga.sh" GUARDIA_TOPE=1
  _dl_ver "$desc: se cuelga" "$esp" "$_DL_RC"
  if [ "$_DL_MS" -lt 2500 ]; then DP=$((DP + 1)); else DF=$((DF + 1)); printf '  ❌ %s: colgado tardó %s ms con tope de 1 s\n' "$desc" "$_DL_MS"; fi
  _dl_corre "$modo" "$hook" "$arg" "$ok" X=1
  case "$_DL_RC" in 0 | 2) DP=$((DP + 1)) ;; *) DF=$((DF + 1)); printf '  ❌ %s: entrada válida salió con %s\n' "$desc" "$_DL_RC" ;; esac
  if [ "$_DL_MS" -lt 5000 ]; then DP=$((DP + 1)); else DF=$((DF + 1)); printf '  ❌ %s: tardó %s ms (tope 5 s)\n' "$desc" "$_DL_MS"; fi
  printf '  tiempo de %s con entrada válida: %s ms\n' "$desc" "$_DL_MS"
}
desenlaces_abierto() { _dl_todos abierto 0 "$@"; }
desenlaces_cerrado() { _dl_todos cerrado 2 "$@"; }
