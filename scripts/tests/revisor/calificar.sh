#!/usr/bin/env bash
# Califica las corridas de correr.sh contra las líneas sembradas de cada caso, sin modelo.
#
#   calificar.sh <carpeta de una corrida>…   → un renglón por corrida y el total;
#                                              sale 2 si a una carpeta le falta algo
#
# Un defecto se acierta si un hallazgo cita su archivo y una línea a TOLERANCIA o menos de
# una sembrada. Cuentan los primeros TOPE hallazgos: citar muchas líneas no suma. Un caso
# limpio pasa sólo con `HALLAZGOS: 0`. Con el árbol cambiado, la corrida no puntúa.
set -uo pipefail

# REVISOR_CASOS: otra carpeta de casos, para las pruebas.
CASOS="${REVISOR_CASOS:-$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/casos}"
TOLERANCIA=3
TOPE=3

[ "$#" -gt 0 ] || { echo "uso: calificar.sh <carpeta de una corrida>…" >&2; exit 2; }

# citas <respuesta>: primero el número declarado (o `-`) y luego `ruta:línea` por hallazgo,
# del último bloque HALLAZGOS.
citas() {
  awk '
    { gsub(/[`*]/, "") }
    /^[ \t#]*HALLAZGOS:[ \t]*[0-9]+/ {
      sub(/^[^:]*:[ \t]*/, ""); declarados = $0 + 0; hay = 1; n = 0
      next
    }
    hay && /^[ \t]*(-|[0-9]+[.)])[ \t]/ && match($0, /[^ \t()\[]+:[0-9]+/) {
      cita[++n] = substr($0, RSTART, RLENGTH)
    }
    END {
      print hay ? declarados : "-"
      for (i = 1; i <= n; i++) print cita[i]
    }' "$1"
}

# aciertos <esperado>: lee las citas por la entrada; escribe "<aciertos> <defectos> <de más>".
aciertos() {
  awk -v tolerancia="$TOLERANCIA" -v tope="$TOPE" '
    # Rutas iguales, o la citada termina en la esperada (absoluta, ./, b/).
    function misma(citada, ruta,   corte) {
      if (citada == ruta) return 1
      corte = length(citada) - length(ruta)
      return corte > 0 && substr(citada, corte) == "/" ruta
    }
    NR == FNR {
      if ($1 == "limpio") next
      if (!($1 in vistos)) { vistos[$1] = 0; defectos++ }
      n++; id[n] = $1
      split($2, p, ":"); archivo[n] = p[1]; linea[n] = p[2]
      next
    }
    {
      total++
      if (total > tope) next
      citada = $0; sub(/:[0-9]+$/, "", citada)
      numero = $0; sub(/.*:/, "", numero)
      acierta = 0
      for (i = 1; i <= n; i++) {
        d = numero - linea[i]; if (d < 0) d = -d
        if (d <= tolerancia && misma(citada, archivo[i])) { vistos[id[i]] = 1; acierta = 1 }
      }
      utiles += acierta
    }
    END {
      for (k in vistos) bien += vistos[k]
      print bien + 0, defectos + 0, total - utiles
    }' "$1" -
}

bien=0; defectos=0; limpios=0; de_limpios=0; de_mas=0; sucios=0; sin_bloque=0
for corrida in "$@"; do
  caso="$(cat "$corrida/caso" 2>/dev/null)"
  if [ -z "$caso" ] || [ ! -f "$CASOS/$caso/esperado" ] ||
    [ ! -f "$corrida/respuesta.md" ] || [ ! -f "$corrida/arbol.txt" ]; then
    echo "✗ $corrida: no es una corrida completa" >&2
    exit 2
  fi
  leidas="$(citas "$corrida/respuesta.md")"
  declarados="$(head -n 1 <<<"$leidas")"
  read -r a d m <<<"$(sed 1d <<<"$leidas" | aciertos "$CASOS/$caso/esperado")"

  nota=""
  if [ "$declarados" = - ]; then nota=" · sin bloque HALLAZGOS"; sin_bloque=$((sin_bloque + 1)); fi
  if [ -s "$corrida/arbol.txt" ]; then nota="$nota · árbol cambiado"; sucios=$((sucios + 1)); a=0; fi
  de_mas=$((de_mas + m))
  if [ "$d" = 0 ]; then
    de_limpios=$((de_limpios + 1))
    if [ "$declarados" = 0 ] && [ "$m" = 0 ] && [ ! -s "$corrida/arbol.txt" ]; then
      limpios=$((limpios + 1)); resultado="limpio: pasa"
    else
      resultado="limpio: no pasa"
    fi
  else
    bien=$((bien + a)); defectos=$((defectos + d))
    resultado="aciertos $a de $d"
  fi
  echo "$caso · $resultado · de más $m$nota"
done
echo "TOTAL · aciertos $bien de $defectos · limpios $limpios de $de_limpios · de más $de_mas · árbol cambiado $sucios · sin bloque $sin_bloque"
