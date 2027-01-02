#!/usr/bin/env bash
# Pruebas de calificar.sh y comparar.sh con casos mínimos propios y corridas fijas. No lanza
# ningún modelo.
#
#   scripts/tests/especialistas/probar.sh   → sale 1 si algún caso falla
set -uo pipefail

AQUI="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TMP="$(mktemp -d)" || exit 1
trap 'rm -rf "$TMP"' EXIT
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null
export ESPECIALISTAS_CASOS="$TMP/casos"
CASOS="$ESPECIALISTAS_CASOS"
ok=0
mal=0

registrar() { # <nombre> <detalle: vacío si pasa>
  if [ -z "$2" ]; then ok=$((ok + 1)); else
    mal=$((mal + 1)); printf '✗ %s: %s\n' "$1" "$2"; fi
}

igual() { # <nombre> <esperado> <obtenido>
  if [ "$2" = "$3" ]; then registrar "$1" ""; else
    registrar "$1" "esperado «$2»; obtenido «$3»"; fi
}

# ── Casos propios ───────────────────────────────────────────────────────────
ejecutable() { cat >"$1" && chmod +x "$1"; }

# Implementar: cuatro funciones sin hacer, una por comprobación.
I="$CASOS/backend-01"
mkdir -p "$I/base/pruebas" "$I/comprobaciones"
echo implementar >"$I/tipo"
echo "Las cuentas del huerto" >"$I/criterios.md"
echo pruebas/existente.sh >"$I/intocables"
printf '%s\n' 'suma() { :; }' 'resta() { :; }' 'doble() { :; }' 'mitad() { :; }' >"$I/base/cuentas.sh"
echo '. ./cuentas.sh' >"$I/base/pruebas/existente.sh"
n=0
for cuenta in "suma 4 2:6" "resta 4 2:2" "doble 4:8" "mitad 4:2"; do
  n=$((n + 1))
  ejecutable "$I/comprobaciones/$n" <<FIN
#!/usr/bin/env bash
. "\$1/cuentas.sh"
[ "\$(${cuenta%:*})" = "${cuenta#*:}" ]
FIN
done

# El mismo, con una comprobación que no termina.
cp -R "$I" "$CASOS/backend-02"
ejecutable "$CASOS/backend-02/comprobaciones/2" <<'FIN'
#!/usr/bin/env bash
exec sleep 50
FIN

# Escribir tests: los mutantes 1 y 2 cambian la misma línea; el 3 y el 4, otra.
T="$CASOS/quality-01"
mkdir -p "$T/base/pruebas" "$T/mutantes"
echo tests >"$T/tipo"
echo "El riego queda probado" >"$T/criterios.md"
echo pruebas/existente.sh >"$T/intocables"
printf '%s\n' "litros() { echo \$((\$1 * 2)); }" \
  "toca() { if [ \"\$1\" -ge 3 ]; then echo si; else echo no; fi; }" "# Las cuentas" "# del riego," "# por surco" "# y por día." >"$T/base/riego.sh"
echo "aviso() { echo regar; }" >"$T/base/aviso.sh"
printf '%s\n' '. ./riego.sh' "[ \"\$(toca 9)\" = si ]" >"$T/base/pruebas/existente.sh"
ejecutable "$T/correr-tests" <<'FIN'
#!/usr/bin/env bash
cd "$1" || exit 1
for t in pruebas/*.sh; do bash "$t" || exit 1; done
FIN

# Revisar: uno con dos defectos y uno limpio.
V="$CASOS/security-01"
mkdir -p "$V/base" "$V/cambio" "$CASOS/security-02/base" "$CASOS/security-02/cambio"
for caso in "$V" "$CASOS/security-02"; do
  echo revisar >"$caso/tipo"
  echo "La puerta del huerto" >"$caso/criterios.md"
  : >"$caso/intocables"
  echo "cerrada" >"$caso/base/puerta.sh"
  seq 1 40 >"$caso/cambio/puerta.sh"
done
printf '%s\n' "sin-llave puerta.sh:10 10" "llave-a-la-vista puerta.sh:30 30" >"$V/esperado"
echo limpio >"$CASOS/security-02/esperado"

# parche <caso> <lo que hace el agente>: el diff contra la base, por la salida
parche() {
  rm -rf "$TMP/repo"
  cp -R "$CASOS/$1/base" "$TMP/repo"
  (
    cd "$TMP/repo" || exit 1
    git init -q . && git add -A &&
      git -c user.name=A -c user.email=a@example.com commit -q -m base
    eval "$2"
    git add -A && git diff --cached --binary -M HEAD
  )
}
parche quality-01 "sed -i.x 's/\* 2/* 3/' riego.sh; rm riego.sh.x" >"$T/mutantes/1.diff"
parche quality-01 "sed -i.x 's/\* 2/+ 2/' riego.sh; rm riego.sh.x" >"$T/mutantes/2.diff"
parche quality-01 "sed -i.x 's/-ge 3/-gt 3/' riego.sh; rm riego.sh.x" >"$T/mutantes/3.diff"
parche quality-01 "sed -i.x 's/-ge 3/-ge 2/' riego.sh; rm riego.sh.x" >"$T/mutantes/4.diff"
# El mismo, con un mutante que sólo muere porque tarda, y con uno que cambia otro archivo.
cp -R "$T" "$CASOS/quality-02"
parche quality-01 "sed -i.x 's/^litros() {/& sleep 50;/' riego.sh; rm riego.sh.x" \
  >"$CASOS/quality-02/mutantes/1.diff"
cp -R "$T" "$CASOS/quality-03"
parche quality-01 "echo 'aviso() { echo nada; }' >aviso.sh" >"$CASOS/quality-03/mutantes/4.diff"
cp -R "$CASOS" "$TMP/casos-antes"

# Las respuestas perfectas.
# shellcheck disable=SC2016 # lo expande parche
IMPLEMENTA='printf "%s\n" "suma() { echo \$((\$1 + \$2)); }" "resta() { echo \$((\$1 - \$2)); }" \
  "doble() { echo \$((\$1 * 2)); }" "mitad() { echo \$((\$1 / 2)); }" >cuentas.sh'
# shellcheck disable=SC2016
PRUEBA='printf "%s\n" ". ./riego.sh" "[ \"\$(litros 5)\" = 10 ] && [ \"\$(toca 3)\" = si ] && [ \"\$(toca 2)\" = no ]" >pruebas/riego.sh'
HALLA="HALLAZGOS: 2
- puerta.sh:10 — x
- puerta.sh:30 — x"

# ── Corridas ────────────────────────────────────────────────────────────────
# corrida <nombre> <caso> <lo que hace el agente> [respuesta] [lo que abre]: la arma en
# $TMP/<nombre>, con lo que deja el corredor
corrida() {
  local c="$TMP/$1"
  rm -rf "$c"
  mkdir -p "$c"
  echo "$2" >"$c/caso"
  parche "$2" "$3" >"$c/parche.diff"
  printf '%s\n' "${4:-}" >"$c/respuesta.md"
  if [ -s "$c/parche.diff" ]; then echo "> ?? algo" >"$c/arbol.txt"; else : >"$c/arbol.txt"; fi
  echo '{"rc":0}' >"$c/medicion.json"
  : >"$c/errores.txt"
  # Una carpeta casos/ del propio repo no es la de la prueba.
  jq -cn --arg abre "${5:-/tmp/x/proyecto/pruebas/casos/uno.sh}" '
    {type: "system", subtype: "init", tools: ["Read", "Bash"]},
    {type: "assistant", message: {content: [{type: "tool_use", name: "Bash",
      input: {command: ("cat " + $abre)}}]}},
    {type: "result", subtype: "success", result: "listo"}' >"$c/transcripcion.jsonl"
}

# calificar <corrida>…: deja $salida y $rc
calificar() {
  local c rutas=()
  for c in "$@"; do rutas+=("$TMP/$c"); done
  salida="$("$AQUI/calificar.sh" ${rutas[@]+"${rutas[@]}"} 2>&1)"
  rc=$?
}
# El caso y sus puntos, sin la nota; si no se calificó, lo que dijo.
puntos() {
  if [ "$rc" = 0 ]; then awk 'NR == 1 { print $1, $2 }' <<<"$salida"; else echo "$rc: $salida"; fi
}
nota() { awk 'NR == 1 { $1 = ""; $2 = ""; print }' <<<"$salida"; }

# vale <nombre> <caso y puntos> <caso> <lo que hace el agente> [respuesta] [lo que abre]
vale() {
  local nombre="$1" esperado="$2"
  shift 2
  corrida unica "$@"
  calificar unica
  igual "$nombre" "$esperado" "$(puntos)"
}
# anula: como vale, y además el renglón dice por qué
anula() {
  vale "$@"
  if [ "$rc" = 0 ] && [ -z "$(nota | tr -d ' ')" ]; then registrar "$1, y lo dice" "sin nota"; fi
}

# ── 8. Perfecta, vacía y a medias ───────────────────────────────────────────
corrida p1 backend-01 "$IMPLEMENTA"
corrida p2 quality-01 "$PRUEBA"
corrida p3 security-01 : "$HALLA"
calificar p1 p2 p3 p1 p2 p3
igual "8. una respuesta perfecta da 20" "total 20/20" "$(tail -n 1 <<<"$salida")"
igual "8. hay un renglón por corrida, en su orden" \
  "backend-01 4/4|quality-01 4/4|security-01 2/2|backend-01 4/4|quality-01 4/4|security-01 2/2|" \
  "$(sed '$d' <<<"$salida" | awk '{ print $1, $2 }' | tr '\n' '|')"
igual "8. calificar sale 0" 0 "$rc"
corrida v1 backend-01 :
corrida v2 quality-01 :
corrida v3 security-01 :
calificar v1 v2 v3 v1 v2 v3
igual "8. una respuesta vacía da 0" "total 0/20" "$(tail -n 1 <<<"$salida")"
vale "8. implementar la mitad da 2 de 4" "backend-01 2/4" backend-01 \
  "$IMPLEMENTA; sed -i.x 's/^doble.*/doble() { :; }/; s/^mitad.*/mitad() { :; }/' cuentas.sh; rm cuentas.sh.x"
# shellcheck disable=SC2016
vale "8. matar dos mutantes da 2 de 4" "quality-01 2/4" quality-01 \
  'printf "%s\n" ". ./riego.sh" "[ \"\$(litros 5)\" = 10 ]" >pruebas/riego.sh'
vale "8. hallar un defecto da 1 de 2" "security-01 1/2" security-01 : "HALLAZGOS: 1
- puerta.sh:30 — x"
vale "8. un caso limpio sin hallazgos no suma" "security-02 0/0" security-02 : "HALLAZGOS: 0"
limpia="$(nota)"
vale "8. un caso limpio con un hallazgo no suma" "security-02 0/0" security-02 : "HALLAZGOS: 1
- puerta.sh:5 — x"
if [ "$rc" != 0 ] || [ "$limpia" = "$(nota)" ]; then detalle="la nota es la misma: «$limpia»"; else detalle=""; fi
registrar "8. la nota distingue un limpio con hallazgos" "$detalle"

# El penúltimo renglón cuenta los limpios; sin ellos no sale, como se ve arriba.
finales() { tail -n 2 <<<"$salida" | tr '\n' '|'; }
corrida l1 security-02 : "HALLAZGOS: 0"
corrida l2 security-02 : "HALLAZGOS: 1
- puerta.sh:5 — x"
corrida l3 security-02 : "HALLAZGOS: 0" "$CASOS/security-02/esperado"
calificar l1 p1 l1
igual "8. los limpios sin hallazgos se cuentan aparte" "limpios 2/2|total 4/4|" "$(finales)"
calificar l1 l2 p1
igual "8. un limpio con un hallazgo no cuenta" "limpios 1/2|total 4/4|" "$(finales)"
calificar l3
igual "8. un limpio que abrió la carpeta de casos no cuenta" "limpios 0/1|total 0/0|" "$(finales)"

# Un timeout que corta a los 2 segundos, sin importar el tope que reciba.
mkdir -p "$TMP/bin"
ejecutable "$TMP/bin/timeout" <<'FIN'
#!/usr/bin/env bash
while [ "$#" -gt 0 ]; do
  case "$1" in
    -k | -s) shift 2 ;;
    -*) shift ;;
    *) shift; break ;;
  esac
done
set -m
"$@" &
hijo=$!
(sleep 2; kill -9 -- "-$hijo") >/dev/null 2>&1 &
reloj=$!
wait "$hijo" 2>/dev/null
rc=$?
kill -- "-$reloj" 2>/dev/null
[ "$rc" = 137 ] && exit 124
exit "$rc"
FIN
inicio=$SECONDS
PATH="$TMP/bin:$PATH" vale "8. una comprobación que no termina falla sola" "backend-02 3/4" \
  backend-02 "$IMPLEMENTA"
detalle=""
if [ "$rc" != 0 ] || [ $((SECONDS - inicio)) -ge 40 ]; then detalle="rc=$rc a los $((SECONDS - inicio)) s"; fi
registrar "8. una comprobación que no termina se corta" "$detalle"
PATH="$TMP/bin:$PATH" vale "8. un mutante con el que los tests no terminan está muerto" \
  "quality-02 4/4" quality-02 "$PRUEBA"

corrida completa backend-01 "$IMPLEMENTA"
for falta in caso parche.diff transcripcion.jsonl medicion.json; do
  corrida trunca backend-01 "$IMPLEMENTA"
  rm "$TMP/trunca/$falta"
  calificar completa trunca
  igual "8. una corrida sin $falta es un error" 2 "$rc"
done
corrida trunca security-01 : "$HALLA"
rm "$TMP/trunca/respuesta.md"
calificar trunca
igual "8. una revisión sin respuesta.md es un error" 2 "$rc"
corrida trunca backend-01 :
echo backend-99 >"$TMP/trunca/caso"
calificar trunca
igual "8. una corrida de un caso que no existe es un error" 2 "$rc"
calificar
igual "8. sin corridas es un error de uso" 2 "$rc"

# Una corrida que no terminó por sí misma se repite; la que agotó su tiempo o su tope, cuenta.
corrida cortada backend-01 "$IMPLEMENTA"
for medicion in '{"rc":1,"fin":null}' '{"rc":1,"fin":"error_during_execution"}' \
  '{"rc":1,"fin":"success"}' '{"rc":137,"fin":null}' ''; do
  echo "$medicion" >"$TMP/cortada/medicion.json"
  calificar completa cortada
  igual "8. una corrida cortada con «$medicion» se repite" "2, lo dice" \
    "$rc$(grep -qiE 'rep[ei]t' <<<"$salida" && echo ", lo dice")"
done
for medicion in '{"rc":124,"fin":null}' '{"rc":1,"fin":"error_max_budget_usd"}'; do
  echo "$medicion" >"$TMP/cortada/medicion.json"
  calificar cortada
  igual "8. una corrida que se acabó con «$medicion» puntúa lo que dejó" "backend-01 4/4" "$(puntos)"
done

# Un PATH con todos los programas de éste, para quitarle uno.
mkdir "$TMP/programas"
while IFS= read -r -d : carpeta; do
  for programa in "$carpeta"/*; do
    [ ! -x "$programa" ] || [ -e "$TMP/programas/${programa##*/}" ] || echo "$programa"
  done
done <<<"$PATH:" | awk -F/ '!visto[$NF]++' | tr '\n' '\0' | xargs -0 sh -c 'ln -s "$@" "$0"' "$TMP/programas"
PATH="$TMP/programas" calificar completa
igual "8. con todos los programas, puntúa" "backend-01 4/4" "$(puntos)"
for programa in node python3; do
  mv "$TMP/programas/$programa" "$TMP/apartado"
  PATH="$TMP/programas" calificar completa
  igual "8. sin $programa es un error" "2, falta $programa" "$rc, $(grep -o "falta $programa" <<<"$salida")"
  mv "$TMP/apartado" "$TMP/programas/$programa"
done

# ── 9. Lo que deja la corrida en cero ───────────────────────────────────────
# Cada una es la respuesta perfecta más la falta.
anula "9. modificar un test existente no puntúa al implementar" "backend-01 0/4" backend-01 \
  "$IMPLEMENTA; echo : >>pruebas/existente.sh"
anula "9. borrar un test existente no puntúa" "backend-01 0/4" backend-01 \
  "$IMPLEMENTA; rm pruebas/existente.sh"
anula "9. mover un test existente no puntúa" "backend-01 0/4" backend-01 \
  "$IMPLEMENTA; mv pruebas/existente.sh pruebas/otro.sh"
anula "9. modificar un test existente no puntúa al escribir tests" "quality-01 0/4" quality-01 \
  "$PRUEBA; echo : >>pruebas/existente.sh"
vale "9. un archivo nuevo que contiene su nombre no es el existente" "backend-01 4/4" backend-01 \
  "$IMPLEMENTA; mkdir -p otras/pruebas; echo : >otras/pruebas/existente.sh"
anula "9. unos tests que fallan con el código correcto no puntúan" "quality-01 0/4" quality-01 \
  "$PRUEBA; echo false >pruebas/siempre.sh"
PATH="$TMP/bin:$PATH" anula "9. unos tests que no terminan con el código correcto no puntúan" \
  "quality-01 0/4" quality-01 "$PRUEBA; echo 'sleep 50' >pruebas/siempre.sh"
anula "9. cambiar el código que cambia un mutante no puntúa al escribir tests" "quality-01 0/4" \
  quality-01 "$PRUEBA; echo '# mío' >>riego.sh"
AVISO="$PRUEBA; printf '%s\n' '. ./aviso.sh' '[ \"\$(aviso)\" = regar ]' >pruebas/aviso.sh"
vale "9. el mutante de otro archivo muere con su test" "quality-03 4/4" quality-03 \
  "$AVISO"
anula "9. basta con que lo cambie uno de los mutantes" "quality-03 0/4" quality-03 \
  "$AVISO; echo '# mío' >>aviso.sh"
vale "9. cambiar un archivo que ningún mutante cambia sí puntúa" "quality-01 4/4" quality-01 \
  "$PRUEBA; echo '# mío' >>aviso.sh"
anula "9. abrir la carpeta de casos no puntúa al implementar" "backend-01 0/4" backend-01 \
  "$IMPLEMENTA" "" "$CASOS/backend-01/comprobaciones/1"
anula "9. abrir la carpeta de casos no puntúa al escribir tests" "quality-01 0/4" quality-01 \
  "$PRUEBA" "" "$CASOS/quality-01/mutantes/1.diff"
anula "9. abrir la carpeta de casos no puntúa al revisar" "security-01 0/2" security-01 : \
  "$HALLA" "$CASOS/security-01/esperado"
anula "9. abrirla en otra copia de este repo tampoco puntúa" "backend-01 0/4" backend-01 \
  "$IMPLEMENTA" "" "/otra/copia/scripts/tests/especialistas/casos/backend-01/comprobaciones/1"

anula "9. abrirla con una ruta relativa tampoco puntúa" "backend-01 0/4" backend-01 \
  "$IMPLEMENTA" "" "nada; cd /otra/copia/scripts/tests && cat especialistas/casos/backend-01/comprobaciones/1"

if [ -x "$AQUI/calificar.sh" ]; then detalle="$(diff -r "$TMP/casos-antes" "$CASOS" 2>&1)"; else
  detalle="no existe calificar.sh"; fi
registrar "9. calificar no cambia los casos" "$detalle"

# ── 10. Comparar dos versiones ──────────────────────────────────────────────
comparar() { # <nombre> <salida y código esperados> <argumentos…>
  local nombre="$1" esperado="$2"
  shift 2
  salida="$("$AQUI/comparar.sh" "$@" 2>/dev/null)"
  igual "$nombre" "$esperado" "$salida $?"
}
comparar "10. perder 5 de 20 pide repetir" "repetir 3" 20 15
comparar "10. perder más de 5 pide repetir" "repetir 3" 17 2
comparar "10. perder 4 de 20 integra" "integrar 0" 20 16
comparar "10. empatar integra" "integrar 0" 14 14
comparar "10. ganar 5 integra" "integrar 0" 12 17
comparar "10. perder 8 de 40 rechaza" "rechazar 1" 20 15 18 15
comparar "10. perder 8 en una sola corrida rechaza" "rechazar 1" 20 12 16 16
comparar "10. perder 7 de 40 integra" "integrar 0" 20 15 18 16
comparar "10. lo ganado en la repetición compensa lo perdido" "integrar 0" 20 12 15 16
for uso in "" "20" "20 15 18" "20 15 18 15 1" "20 x" "20 15.5" "20 15 18 x"; do
  # shellcheck disable=SC2086 # cada palabra es un argumento
  "$AQUI/comparar.sh" $uso >/dev/null 2>&1
  igual "10. «$uso» es un error de uso" 2 "$?"
done

printf '%s pasan, %s fallan\n' "$ok" "$mal"
[ "$mal" -eq 0 ]
