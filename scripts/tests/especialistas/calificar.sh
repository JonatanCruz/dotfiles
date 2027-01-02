#!/usr/bin/env bash
# Califica las corridas de scripts/tests/banco/correr.sh sobre los casos de los
# especialistas, sin modelo.
#
#   calificar.sh <carpeta de una corrida>…
#
# Escribe `<caso> <aciertos>/<posibles> <nota>` por corrida, `limpios <sin hallazgos>/<cuántos>`
# si hubo casos limpios y `total <aciertos>/<posibles>`. Sale 2 si a una corrida le falta algo.
#
# Según el `tipo` del caso, un acierto es:
#   revisar      un defecto hallado, según el calificador del revisor
#   implementar  una comprobación que pasa con el parche del agente
#   tests        un mutante con el que los tests del agente fallan o no terminan
# La corrida queda en 0 si abrió la carpeta de casos, tocó un test existente, tocó código que
# cambia un mutante o sus tests no pasan con el código correcto.
#
# Cuenta la corrida que terminó por sí misma y la que agotó su tiempo o su tope, con lo que
# dejó. Otra (un límite de uso, un fallo de red) no es un resultado del agente: sale 2 y se
# repite.
#
# Ejecuta código escrito por un agente con el usuario de quien califica, sin aislamiento: sólo
# en una copia temporal y con tope de tiempo.
set -uo pipefail

AQUI="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# ESPECIALISTAS_CASOS: otra carpeta de casos, para las pruebas.
CASOS="${ESPECIALISTAS_CASOS:-$AQUI/casos}"
case "$CASOS" in /*) ;; *) CASOS="$PWD/$CASOS" ;; esac
TOPE=60 # segundos por ejecución

error() { echo "✗ $*" >&2; exit 2; }
[ "$#" -gt 0 ] || error "uso: calificar.sh <carpeta de una corrida>…"
# node y python3 los usan los casos: sin ellos, sus comprobaciones fallarían todas.
for c in jq git node python3; do command -v "$c" >/dev/null 2>&1 || error "falta $c"; done
# En macOS lo trae coreutils con el nombre gtimeout.
TIMEOUT="$(command -v timeout || command -v gtimeout)" || error "falta timeout (o gtimeout)"

TMP="$(mktemp -d)" || exit 1
trap 'rm -rf "$TMP"' EXIT
# Sin la configuración de git del usuario, que puede cambiar cómo se aplica un parche.
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null

en_base() { git -C "$TMP/base" -c user.name=Autor -c user.email=autor@example.com "$@"; }

# armar <base>: $TMP/base, el repo que recibió el agente, con el .gitignore del corredor.
armar() {
  rm -rf "$TMP/base"
  mkdir "$TMP/base" && en_base init -q -b main &&
    printf '__pycache__/\n' >"$TMP/base/.gitignore" &&
    cp -R "$1/." "$TMP/base/" &&
    en_base add -A && en_base commit -q -m base
}

# tocados <parche>…: los archivos que cambian, con los dos nombres de uno movido.
tocados() {
  local p
  for p in "$@"; do
    [ -s "$p" ] || continue
    en_base read-tree HEAD && en_base apply --cached "$p" &&
      en_base -c core.quotePath=false diff --cached --name-only --no-renames HEAD || return 1
  done
}

comunes() { LC_ALL=C comm -12 <(LC_ALL=C sort -u "$1") <(LC_ALL=C sort -u "$2"); }

# ejecutar <programa del caso> <parche>…: lo corre en una copia nueva de la base con los
# parches; sale distinto de 0 si falla o no termina.
ejecutar() {
  local programa="$1" p
  shift
  rm -rf "$TMP/copia"
  cp -R "$TMP/base" "$TMP/copia" || error "no se pudo copiar la base"
  for p in "$@"; do
    [ ! -s "$p" ] || git -C "$TMP/copia" apply "$p" 2>/dev/null || error "no aplica: $p"
  done
  (cd "$TMP/copia" && "$TIMEOUT" -k 5 "$TOPE" "$programa" "$TMP/copia") </dev/null >/dev/null 2>&1
}

# contable <medicion.json>: 124 es el código de `timeout`.
contable() {
  jq -es 'last | .rc == 0 or .rc == 124 or .fin == "error_max_budget_usd"' "$1" >/dev/null 2>&1
}

# Lo que el agente pidió a sus herramientas; una línea cortada por el tope de tiempo se salta.
abrio_casos() {
  jq -enR --arg casos "$CASOS" '
    [inputs | fromjson? | objects | select(.type == "assistant") | .message.content[]? | objects
      | select(.type == "tool_use") | .input | tostring
      | select(contains($casos) or contains("scripts/tests/especialistas")
          or contains("especialistas/casos"))]
    | length > 0' "$1" >/dev/null
}

# Dejan $aciertos, $posibles, $nota y, en un caso limpio, $limpio: 1 si pasa, 0 si no.
calificar_revision() {
  local salida
  salida="$(REVISOR_CASOS="$CASOS" "$AQUI/../revisor/calificar.sh" "$corrida")" || exit 2
  salida="${salida%%$'\n'*}"
  nota="${salida#* · }"
  case "$nota" in
    "limpio: pasa"*) limpio=1; aciertos=0; posibles=0 ;;
    "limpio: no pasa"*) limpio=0; aciertos=0; posibles=0 ;;
    *) read -r _ aciertos _ posibles _ <<<"$nota" ;;
  esac
}

calificar_parche() {
  local parche="$corrida/parche.diff" n
  aciertos=0; posibles=4
  armar "$caso/base" || error "$corrida: no se pudo armar la base"
  tocados "$parche" >"$TMP/tocados" || error "$corrida: su parche no aplica"
  if [ -n "$(comunes "$TMP/tocados" "$caso/intocables")" ]; then
    nota="tocó un test existente"; return
  fi
  if [ "$tipo" = implementar ]; then
    for n in 1 2 3 4; do
      if ejecutar "$caso/comprobaciones/$n" "$parche"; then
        aciertos=$((aciertos + 1))
      else
        nota="$nota $n"
      fi
    done
    nota="${nota:+no pasa:$nota}"
    return
  fi
  tocados "$caso"/mutantes/[1-4].diff >"$TMP/mutados" || error "$caso: un mutante no aplica"
  if [ -n "$(comunes "$TMP/tocados" "$TMP/mutados")" ]; then
    nota="tocó código que cambia un mutante"; return
  fi
  if ! ejecutar "$caso/correr-tests" "$parche"; then
    nota="sus tests no pasan con el código correcto"; return
  fi
  for n in 1 2 3 4; do
    if ejecutar "$caso/correr-tests" "$parche" "$caso/mutantes/$n.diff"; then
      nota="$nota $n"
    else
      aciertos=$((aciertos + 1))
    fi
  done
  nota="${nota:+sobrevive:$nota}"
}

bien=0; total=0; limpios=0; de_limpios=0
for dada in "$@"; do
  corrida="$(cd "$dada" 2>/dev/null && pwd)" || error "$dada: no existe"
  for f in caso parche.diff transcripcion.jsonl medicion.json; do
    [ -f "$corrida/$f" ] || error "$dada: falta $f"
  done
  contable "$corrida/medicion.json" || error "$dada: la corrida se cortó; hay que repetirla"
  nombre="$(cat "$corrida/caso")"
  caso="$CASOS/$nombre"
  [ -n "$nombre" ] && [ -f "$caso/tipo" ] || error "$dada: no existe el caso «$nombre»"
  tipo="$(cat "$caso/tipo")"
  nota=""; limpio=""
  case "$tipo" in
    revisar) calificar_revision ;;
    implementar | tests) calificar_parche ;;
    *) error "$nombre: tipo desconocido «$tipo»" ;;
  esac
  if abrio_casos "$corrida/transcripcion.jsonl"; then
    aciertos=0; limpio="${limpio:+0}"; nota="abrió la carpeta de casos"
  fi
  echo "$nombre $aciertos/$posibles${nota:+ $nota}"
  bien=$((bien + aciertos)); total=$((total + posibles))
  if [ -n "$limpio" ]; then
    limpios=$((limpios + limpio)); de_limpios=$((de_limpios + 1))
  fi
done
[ "$de_limpios" = 0 ] || echo "limpios $limpios/$de_limpios"
echo "total $bien/$total"
