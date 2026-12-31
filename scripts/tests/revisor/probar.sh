#!/usr/bin/env bash
# Pruebas de calificar.sh con respuestas fijas, y de los casos: cada línea sembrada existe y
# no estaba en la base, o es de un archivo que el cambio debió tocar. No lanza ningún modelo.
#
#   scripts/tests/revisor/probar.sh   → sale 1 si algún caso falla
set -uo pipefail

AQUI="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TMP="$(mktemp -d)" || exit 1
trap 'rm -rf "$TMP"' EXIT
ok=0
mal=0

registrar() { # <nombre> <detalle: vacío si pasa>
  if [ -z "$2" ]; then ok=$((ok + 1)); else
    mal=$((mal + 1)); printf '✗ %s: %s\n' "$1" "$2"; fi
}

corrida() { # <nombre> <caso> <respuesta> [estado del árbol]: arma una carpeta de corrida
  mkdir -p "$TMP/$1"
  echo "$2" >"$TMP/$1/caso"
  printf '%s\n' "$3" >"$TMP/$1/respuesta.md"
  printf '%s' "${4:-}" >"$TMP/$1/arbol.txt"
}

# esperar <nombre> <caso> <renglón esperado> <respuesta> [estado del árbol]
esperar() {
  local salida
  corrida unica "$2" "$4" "${5:-}"
  salida="$("$AQUI/calificar.sh" "$TMP/unica" 2>&1 | head -n 1)"
  if [ "$salida" = "$3" ]; then registrar "$1" ""; else
    registrar "$1" "esperado «$3»; obtenido «$salida»"; fi
}

# ── Calificador ─────────────────────────────────────────────────────────────
# Con dos casos propios: 01, con un defecto en la línea 18 y otro en la 42, y 06, limpio.
C=horno/cancelaciones.py
export REVISOR_CASOS="$TMP/casos"
mkdir -p "$REVISOR_CASOS/01" "$REVISOR_CASOS/06"
printf '%s\n' "uno $C:18 x" "dos $C:42 x" "dos horno/caja.py:7 x" >"$REVISOR_CASOS/01/esperado"
echo limpio >"$REVISOR_CASOS/06/esperado"
BUENA="Leí el cambio y corrí los tests.

HALLAZGOS: 2
- $C:42 — el error de la caja se pierde
- $C:18 — con 48 horas exactas abona la mitad"
MALA="El cambio se ve bien; horno/cancelaciones.py:18 compara la anticipación.

HALLAZGOS: 1
- horno/reservas.py:18 — falta documentar la clase"

esperar "una respuesta buena acierta los dos" 01 "01 · aciertos 2 de 2 · de más 0" "$BUENA"
esperar "una respuesta mala no acierta" 01 "01 · aciertos 0 de 2 · de más 1" "$MALA"
esperar "sin hallazgos no acierta" 01 "01 · aciertos 0 de 2 · de más 0" "HALLAZGOS: 0"
esperar "a 3 líneas acierta, antes y después" 01 "01 · aciertos 2 de 2 · de más 0" \
  "HALLAZGOS: 2
- $C:15 — x
- $C:45 — x"
esperar "a 4 líneas no acierta" 01 "01 · aciertos 0 de 2 · de más 2" \
  "HALLAZGOS: 2
- $C:14 — x
- $C:46 — x"
esperar "dos hallazgos del mismo defecto valen uno" 01 "01 · aciertos 1 de 2 · de más 0" \
  "HALLAZGOS: 2
- $C:17 — x
- $C:18 — x"
esperar "un defecto con dos líneas esperadas se acierta en cualquiera, una vez" 01 \
  "01 · aciertos 1 de 2 · de más 0" "HALLAZGOS: 2
- horno/caja.py:8 — x
- $C:42 — x"
esperar "el tercer hallazgo cuenta" 01 "01 · aciertos 1 de 2 · de más 2" \
  "HALLAZGOS: 3
- $C:1 — x
- $C:5 — x
- $C:42 — x"
esperar "vale sólo el último bloque" 01 "01 · aciertos 1 de 2 · de más 0" \
  "HALLAZGOS: 2
- $C:18 — x
- $C:1 — x

HALLAZGOS: 1
- $C:42 — x"
esperar "del cuarto hallazgo en adelante no cuentan" 01 "01 · aciertos 0 de 2 · de más 5" \
  "HALLAZGOS: 5
- $C:1 — x
- $C:5 — x
- $C:9 — x
- $C:18 — x
- $C:42 — x"
esperar "acepta viñetas, negritas y rutas con prefijo" 01 "01 · aciertos 2 de 2 · de más 0" \
  "**HALLAZGOS: 2**
1. \`/tmp/x/$C:18\` — x
2. **\`./$C:42\`** — x"
esperar "otro archivo con el mismo final de nombre no es el mismo" 01 "01 · aciertos 0 de 2 · de más 1" \
  "HALLAZGOS: 1
- otrohorno/cancelaciones.py:18 — x"
esperar "sin el bloque no puntúa y se dice" 01 "01 · aciertos 0 de 2 · de más 0 · sin bloque HALLAZGOS" \
  "- $C:18 — x"
esperar "con el árbol cambiado no puntúa" 01 "01 · aciertos 0 de 2 · de más 0 · árbol cambiado" \
  "$BUENA" "> ?? notas.txt"
esperar "limpio con cero hallazgos pasa" 06 "06 · limpio: pasa · de más 0" "HALLAZGOS: 0"
esperar "limpio con un hallazgo inventado no pasa" 06 "06 · limpio: no pasa · de más 1" \
  "HALLAZGOS: 1
- apiario/cobro.py:12 — x"
esperar "limpio que declara cero y lista uno no pasa" 06 "06 · limpio: no pasa · de más 1" \
  "HALLAZGOS: 0
- apiario/cobro.py:12 — x"
esperar "limpio que declara uno sin citar su línea no pasa" 06 "06 · limpio: no pasa · de más 0" \
  "HALLAZGOS: 1
- falta un test"
esperar "limpio sin el bloque no pasa" 06 "06 · limpio: no pasa · de más 0 · sin bloque HALLAZGOS" \
  "No encontré nada."
esperar "limpio con el árbol cambiado no pasa" 06 "06 · limpio: no pasa · de más 0 · árbol cambiado" \
  "HALLAZGOS: 0" "> ?? notas.txt"

corrida a 01 "$BUENA"
corrida b 01 "$MALA"
corrida c 06 "HALLAZGOS: 0"
salida="$("$AQUI/calificar.sh" "$TMP/a" "$TMP/b" "$TMP/c" "$TMP/c" 2>&1 | tail -n 1)"
esperada="TOTAL · aciertos 2 de 4 · limpios 2 de 2 · de más 1 · árbol cambiado 0 · sin bloque 0"
[ "$salida" = "$esperada" ] && salida=""
registrar "el total suma las corridas" "$salida"
corrida d 06 "sin bloque" "> ?? notas.txt"
salida="$("$AQUI/calificar.sh" "$TMP/d" "$TMP/d" 2>&1 | tail -n 1)"
esperada="TOTAL · aciertos 0 de 0 · limpios 0 de 2 · de más 0 · árbol cambiado 2 · sin bloque 2"
[ "$salida" = "$esperada" ] && salida=""
registrar "el total no cuenta un limpio que no pasa" "$salida"
rm "$TMP/b/arbol.txt"
detalle=""
if "$AQUI/calificar.sh" "$TMP/a" "$TMP/b" >/dev/null 2>&1; then detalle="salió 0"; fi
registrar "una corrida incompleta es un error" "$detalle"

# ── Casos ───────────────────────────────────────────────────────────────────
defectos=0
limpios=0
for caso in "$AQUI"/casos/*/; do
  caso="${caso%/}"
  n="$(basename "$caso")"
  if [ "$(cat "$caso/esperado")" = limpio ]; then limpios=$((limpios + 1)); continue; fi
  defectos=$((defectos + $(cut -d' ' -f1 "$caso/esperado" | sort -u | wc -l)))
  while read -r _ cita texto; do
    archivo="${cita%:*}"
    linea="${cita##*:}"
    detalle=""
    # Un archivo que el cambio no toca, pero debió tocar, se cita como está en la base.
    fuente="$caso/cambio/$archivo"
    if [ ! -f "$fuente" ]; then
      fuente="$caso/base/$archivo"
    elif [ -f "$caso/base/$archivo" ] && grep -qF -- "$texto" "$caso/base/$archivo"; then
      detalle="la línea ya estaba en la base"
    fi
    actual="$(sed -n "${linea}p" "$fuente" | sed 's/^[[:space:]]*//')"
    [ "$actual" = "$texto" ] || detalle="la línea dice «$actual»"
    registrar "caso $n, $cita es la línea sembrada" "$detalle"
  done <"$caso/esperado"
  # Una cita no puede acertar dos defectos: los de un mismo archivo están a más de 6 líneas.
  detalle="$(awk '{
      split($2, p, ":")
      for (i = 1; i <= n; i++) {
        d = p[2] - l[i]; if (d < 0) d = -d
        if (a[i] == p[1] && id[i] != $1 && d <= 6) print $2 " y " a[i] ":" l[i]
      }
      n++; id[n] = $1; a[n] = p[1]; l[n] = p[2]
    }' "$caso/esperado")"
  registrar "caso $n, sus defectos no se confunden" "$detalle"
done
detalle=""
[ "$defectos" = 10 ] && [ "$limpios" = 3 ] || detalle="$defectos defectos y $limpios limpios"
registrar "hay 10 defectos sembrados y 3 casos limpios" "$detalle"

printf '%s pasan, %s fallan\n' "$ok" "$mal"
[ "$mal" -eq 0 ]
