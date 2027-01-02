#!/usr/bin/env bash
# Pruebas de los casos, sin modelo: cada uno distingue el trabajo bien hecho del que no.
#
#   scripts/tests/especialistas/probar-casos.sh   → sale 1 si algún caso falla
#
# 5. Implementar: la solución de referencia pasa las 4 comprobaciones y la base falla cada una.
# 6. Tests: los de referencia pasan con el código correcto y matan los 4 mutantes; los que ya
#    existían no matan ninguno.
# 7. Revisar: cada defecto está en la línea que se espera y no se confunde con otro.
set -uo pipefail

AQUI="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CASOS="$AQUI/casos"
TMP="$(mktemp -d)" || exit 1
trap 'rm -rf "$TMP"' EXIT
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null
# Los parches se aplican fuera de cualquier repo, aunque TMPDIR esté dentro de uno.
export GIT_CEILING_DIRECTORIES="$TMP"

registrar() { # <nombre> <detalle: vacío si pasa>
  if [ -z "$2" ]; then echo ok; else printf '✗ %s: %s\n' "$1" "$2"; fi
}

copiar() { # <caso> <destino> [parche…]
  local destino="$2" parche
  cp -R "$CASOS/$1/base" "$destino" || return 1
  shift 2
  for parche in "$@"; do (cd "$destino" && git apply "$parche") || return 1; done
}

# Un intocable existe en la base y la solución de referencia no lo cambia.
intocables() { # <caso> <repo con la referencia>
  local ruta
  while IFS= read -r ruta; do
    cmp -s "$CASOS/$1/base/$ruta" "$2/$ruta" || echo "$ruta"
  done <"$CASOS/$1/intocables"
}

implementar() { # <caso>
  local n="$1" t="$TMP/$1" i detalle
  mkdir "$t"
  copiar "$n" "$t/base"
  detalle=""
  copiar "$n" "$t/hecho" "$CASOS/$n/referencia.diff" 2>"$t/error" || detalle="$(cat "$t/error")"
  registrar "5. $n, la referencia aplica" "$detalle"
  registrar "5. $n, la referencia no toca los intocables" "$(intocables "$n" "$t/hecho")"
  for i in 1 2 3 4; do
    detalle=""
    "$CASOS/$n/comprobaciones/$i" "$t/hecho" >"$t/salida" 2>&1 || detalle="falla: $(tail -n 3 "$t/salida")"
    registrar "5. $n, la referencia pasa la comprobación $i" "$detalle"
    detalle=""
    if "$CASOS/$n/comprobaciones/$i" "$t/base" >/dev/null 2>&1; then detalle="la pasa"; fi
    registrar "5. $n, la base falla la comprobación $i" "$detalle"
  done
}

escribir_tests() { # <caso>
  local n="$1" t="$TMP/$1" i detalle
  local referencia="$CASOS/$n/referencia.diff" mutante
  mkdir "$t"
  detalle=""
  copiar "$n" "$t/hecho" "$referencia" 2>"$t/error" || detalle="$(cat "$t/error")"
  registrar "6. $n, la referencia aplica" "$detalle"
  registrar "6. $n, la referencia no toca los intocables" "$(intocables "$n" "$t/hecho")"
  detalle=""
  "$CASOS/$n/correr-tests" "$t/hecho" >"$t/salida" 2>&1 || detalle="$(tail -n 5 "$t/salida")"
  registrar "6. $n, los tests de referencia pasan con el código correcto" "$detalle"
  for i in 1 2 3 4; do
    mutante="$CASOS/$n/mutantes/$i.diff"
    if ! copiar "$n" "$t/solo$i" "$mutante" 2>"$t/error" ||
      ! copiar "$n" "$t/con$i" "$referencia" "$mutante" 2>"$t/error"; then
      registrar "6. $n, el mutante $i aplica" "$(cat "$t/error")"
      continue
    fi
    detalle=""
    "$CASOS/$n/correr-tests" "$t/solo$i" >/dev/null 2>&1 || detalle="ya lo mataban"
    registrar "6. $n, los tests existentes no matan el mutante $i" "$detalle"
    detalle=""
    if "$CASOS/$n/correr-tests" "$t/con$i" >/dev/null 2>&1; then detalle="sobrevive"; fi
    registrar "6. $n, los tests de referencia matan el mutante $i" "$detalle"
  done
}

revisar() { # <caso>
  local n="$1" caso="$CASOS/$1" cita texto archivo linea fuente actual detalle
  [ "$(cat "$caso/esperado")" != limpio ] || return 0
  while read -r _ cita texto; do
    archivo="${cita%:*}"
    linea="${cita##*:}"
    detalle=""
    # Un archivo que el cambio no toca, pero debió tocar, se cita como está en la base.
    fuente="$caso/cambio/$archivo"
    if [ ! -f "$fuente" ]; then
      fuente="$caso/base/$archivo"
    elif [ -f "$caso/base/$archivo" ] && grep -qxF -- "$(sed -n "${linea}p" "$fuente")" "$caso/base/$archivo"; then
      detalle="la línea ya estaba en la base"
    fi
    actual="$(sed -n "${linea}p" "$fuente" | sed 's/^[[:space:]]*//')"
    [ "$actual" = "$texto" ] || detalle="la línea dice «$actual»"
    registrar "7. $n, $cita es la línea sembrada" "$detalle"
  done <"$caso/esperado"
  # Una cita no puede acertar dos defectos: los de un mismo archivo están a más de 6 líneas.
  registrar "7. $n, sus defectos no se confunden" "$(awk '{
      split($2, p, ":")
      for (i = 1; i <= n; i++) {
        d = p[2] - l[i]; if (d < 0) d = -d
        if (a[i] == p[1] && id[i] != $1 && d <= 6) print $2 " y " a[i] ":" l[i]
      }
      n++; id[n] = $1; a[n] = p[1]; l[n] = p[2]
    }' "$caso/esperado")"
  detalle="$(cut -d' ' -f1 "$caso/esperado" | sort -u | wc -l | tr -d ' ')"
  [ "$detalle" != 2 ] || detalle=""
  registrar "7. $n tiene dos defectos" "$detalle"
}

# Los casos no comparten nada: corren a la vez.
cuenta=""
for caso in "$CASOS"/*/; do
  n="$(basename "$caso")"
  tipo="$(cat "$caso/tipo")"
  especialidad="${n%-*}"
  [ "$tipo" != revisar ] || [ "$(cat "$caso/esperado")" != limpio ] || tipo=limpio
  cuenta="$cuenta$especialidad $tipo
"
  case "$tipo" in
    implementar) implementar "$n" ;;
    tests) escribir_tests "$n" ;;
    *) revisar "$n" ;;
  esac >"$TMP/$n.txt" 2>&1 &
done
wait
{
  cat "$TMP"/*.txt
  esperada="5 backend implementar|3 devops implementar|1 devops limpio|2 devops revisar|5 quality tests|2 security limpio|5 security revisar|"
  cuenta="$(printf '%s' "$cuenta" | LC_ALL=C sort | uniq -c | awk '{ print $1, $2, $3 }' | tr '\n' '|')"
  [ "$cuenta" != "$esperada" ] || cuenta=""
  registrar "están los 23 casos" "$cuenta"
} >"$TMP/todo"
grep -vx ok "$TMP/todo"
mal="$(grep -c '^✗' "$TMP/todo")"
printf '%s pasan, %s fallan\n' "$(grep -cx ok "$TMP/todo")" "$mal"
[ "$mal" -eq 0 ]
