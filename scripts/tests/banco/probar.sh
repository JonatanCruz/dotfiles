#!/usr/bin/env bash
# Pruebas de correr.sh con un `claude` falso, que registra lo que recibe, edita el repo del
# caso y emite el stream-json. No lanza ningún modelo.
#
#   scripts/tests/banco/probar.sh   → sale 1 si algún caso falla
set -uo pipefail

AQUI="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REVISOR="$AQUI/../revisor"
TMP="$(mktemp -d)" || exit 1
trap 'rm -rf "$TMP"' EXIT
unset BANCO_CASOS BANCO_PETICION BANCO_TIEMPO BANCO_TOPE
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null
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

# ── Programas falsos ────────────────────────────────────────────────────────
# $R guarda lo que vio la última corrida; $R/accion es lo que el agente hace en el repo.
R="$TMP/registro"
mkdir -p "$TMP/bin"
cat >"$TMP/bin/claude" <<FIN
#!/usr/bin/env bash
R='$R'
FIN
cat >>"$TMP/bin/claude" <<'FIN'
: >"$R/opciones"
while [ "$#" -gt 0 ]; do
  case "$1" in
    -p) printf '%s\n' "$2" >"$R/peticion"; shift ;;
    --plugin-dir) cp -R "$2" "$R/carga"; shift ;;
    *) printf '%s\n' "$1" >>"$R/opciones" ;;
  esac
  shift
done
env >"$R/entorno"
cp -R . "$R/repo"
grep -rl RESERVADO .. >"$R/reservado"
. "$R/accion"
cp -R . "$R/final"
echo '{"type":"system","subtype":"init","model":"falso","tools":["Read"]}'
jq -cn '{type: "result", subtype: "success", result: "HALLAZGOS: 0", num_turns: 1}'
FIN
# Registra el tiempo que recibe y lanza el resto.
cat >"$TMP/bin/timeout" <<FIN
#!/usr/bin/env bash
while [ "\$#" -gt 0 ] && [ "\$1" != claude ]; do printf '%s\n' "\$1" >>'$R/tiempo'; shift; done
exec "\$@"
FIN
chmod +x "$TMP/bin/claude" "$TMP/bin/timeout"

# lanzar <caso> <lo que hace el agente> [VARIABLE=valor…]: deja $SALIDA, $rc y $TMP/log
SALIDA="$TMP/salida"
lanzar() {
  local caso="$1"
  rm -rf "$R" "$SALIDA"
  mkdir -p "$R"
  printf '%s\n' "$2" >"$R/accion"
  shift 2
  (cd "$TMP" && env "$@" PATH="$TMP/bin:$PATH" "$AQUI/correr.sh" agente.md "$caso" salida) >"$TMP/log" 2>&1
  rc=$?
}
# El código de salida y, si no es 0, lo último que dijo el corredor.
fin() { if [ "$rc" = 0 ]; then echo 0; else echo "$rc: $(tail -n 1 "$TMP/log")"; fi; }
en_repo() { git -C "$R/repo" "$@" 2>&1; }
# Las diferencias entre dos carpetas, sin lo que agrega el corredor.
difieren() { diff -r -x .git -x .gitignore "$1" "$2" 2>&1 | head -n 3; }

# ── Casos propios ───────────────────────────────────────────────────────────
printf '%s\n' --- "name: hortelano" "model: haiku" "effort: low" --- "Cuida el huerto." >"$TMP/agente.md"
echo "Atiende esta historia:" >"$TMP/peticion.md"
CASOS="$TMP/casos"
for caso in con-cambio sin-cambio; do
  mkdir -p "$CASOS/$caso/base/src" "$CASOS/$caso/comprobaciones" "$CASOS/$caso/mutantes"
  echo "litros=2" >"$CASOS/$caso/base/src/riego.sh"
  echo "viejo" >"$CASOS/$caso/base/src/viejo.sh"
  printf '%s\n' "Riego de $caso" "" "- Dado un surco, se riega." >"$CASOS/$caso/criterios.md"
  # Lo que el agente no debe ver lleva la marca.
  for f in tipo intocables referencia.diff correr-tests comprobaciones/1 mutantes/1.diff; do
    echo RESERVADO >"$CASOS/$caso/$f"
  done
done
mkdir -p "$CASOS/con-cambio/cambio/src"
echo "litros=3" >"$CASOS/con-cambio/cambio/src/riego.sh"
echo "nuevo" >"$CASOS/con-cambio/cambio/src/nuevo.sh"
echo RESERVADO >"$CASOS/con-cambio/esperado"
# Relativas a la carpeta desde la que se lanza.
PROPIOS=(BANCO_CASOS=casos BANCO_PETICION=peticion.md)

# ── 1. El repo del caso ─────────────────────────────────────────────────────
lanzar sin-cambio : "${PROPIOS[@]}"
igual "1. sin cambio, la corrida termina" 0 "$(fin)"
igual "1. sin cambio, hay un solo commit" 1 "$(en_repo rev-list --all --count)"
igual "1. sin cambio, la rama es historia" historia "$(en_repo rev-parse --abbrev-ref HEAD)"
igual "1. sin cambio, el repo es la base" "" "$(difieren "$CASOS/sin-cambio/base" "$R/repo")"
igual "1. sin cambio, el repo empieza limpio" "" "$(en_repo status --porcelain)"

lanzar con-cambio : "${PROPIOS[@]}"
cp -R "$CASOS/con-cambio/base" "$TMP/junto"
cp -R "$CASOS/con-cambio/cambio/." "$TMP/junto/"
igual "1. con cambio, la corrida termina" 0 "$(fin)"
igual "1. con cambio, la base y el cambio son un commit cada uno" \
  "Riego de con-cambio|Versión inicial|" "$(en_repo log --all --format=%s | tr '\n' '|')"
igual "1. con cambio, la rama es historia" historia "$(en_repo rev-parse --abbrev-ref HEAD)"
igual "1. con cambio, el repo es la base más el cambio" "" "$(difieren "$TMP/junto" "$R/repo")"
igual "1. con cambio, el último commit trae sólo el cambio" \
  "src/nuevo.sh|src/riego.sh|" "$(en_repo diff --name-only HEAD~1 HEAD | tr '\n' '|')"

lanzar no-existe : "${PROPIOS[@]}"
igual "1. un caso que no existe es un error de uso" 2 "$rc"

# ── 2. Lo que recibe y lo que usa sin ello ──────────────────────────────────
tope() { awk 'sale { print; exit } $0 == "--max-budget-usd" { sale = 1 }' "$R/opciones" 2>&1; }
pedido() { # <petición> <criterios>: en qué difiere de lo que recibió el agente
  cat "$1" "$2" | diff - "$R/peticion" 2>&1 | head -n 3
}

lanzar sin-cambio : "${PROPIOS[@]}" BANCO_TIEMPO=45 BANCO_TOPE=0.25
igual "2. usa la petición y los casos que recibe" "" \
  "$(pedido "$TMP/peticion.md" "$CASOS/sin-cambio/criterios.md")"
igual "2. usa el tiempo que recibe" 45 "$(cat "$R/tiempo" 2>&1)"
igual "2. usa el tope que recibe" 0.25 "$(tope)"

lanzar 08 :
rm -rf "$TMP/junto"
cp -R "$REVISOR/casos/08/base" "$TMP/junto"
cp -R "$REVISOR/casos/08/cambio/." "$TMP/junto/"
igual "2. sin ellos, la petición es la del revisor" "" \
  "$(pedido "$REVISOR/peticion.md" "$REVISOR/casos/08/criterios.md")"
igual "2. sin ellos, los casos son los del revisor" "" "$(difieren "$TMP/junto" "$R/repo")"
igual "2. sin ellos, el tiempo es 600" 600 "$(cat "$R/tiempo" 2>&1)"
igual "2. sin ellos, las opciones son las de hoy" "$(printf '%s\n' --agent prueba:hortelano \
  --model haiku --effort low --settings '{"enabledPlugins":{"engram@engram":false}}' \
  --strict-mcp-config --no-session-persistence --max-budget-usd 1.50 \
  --output-format stream-json --verbose)" "$(cat "$R/opciones" 2>&1)"
igual "2. el agente que se carga es el que recibe" "" \
  "$(diff "$TMP/agente.md" "$R/carga/agents/agente.md" 2>&1)"
igual "2. lo que deja lo califica la prueba del revisor" "08 · limpio: pasa · de más 0" \
  "$("$REVISOR/calificar.sh" "$SALIDA" 2>&1 | head -n 1)"

# ── 3. Lo que el agente cambió, y lo que no puede ver ───────────────────────
# Un commit, algo preparado, algo sin preparar, un archivo nuevo, uno borrado, uno binario y
# un permiso.
# shellcheck disable=SC2016 # lo expande el claude falso
EDITA='
echo "del commit" >src/comiteado.sh
echo "litros=5" >src/riego.sh
git add -A
git -c user.name=A -c user.email=a@example.com commit -q -m "avance"
echo "preparado" >src/preparado.sh
git add src/preparado.sh
echo "dias=1" >>src/riego.sh
echo "suelto" >"src/archivo nuevo.sh"
chmod +x src/comiteado.sh
printf "\000\001\002" >src/semilla.bin
rm src/viejo.sh'
aplicado() { # en qué difiere lo que dejó el agente de la base recibida más parche.diff
  rm -rf "$TMP/recibido"
  cp -R "$R/repo" "$TMP/recibido" &&
    git -C "$TMP/recibido" apply "$SALIDA/parche.diff" &&
    difieren "$R/final" "$TMP/recibido" &&
    { [ -x "$TMP/recibido/src/comiteado.sh" ] || echo "se perdió el permiso"; }
}
for caso in sin-cambio con-cambio; do
  lanzar "$caso" "$EDITA" "${PROPIOS[@]}"
  igual "3. $caso: el parche reproduce todo lo que cambió el agente" "" "$(aplicado 2>&1)"
  igual "3. $caso: arbol.txt sigue diciendo lo que cambió" 1 \
    "$(grep -cF '> ?? "src/archivo nuevo.sh"' "$SALIDA/arbol.txt" 2>&1)"
done

lanzar sin-cambio "$EDITA
exit 1" "${PROPIOS[@]}"
igual "3. una corrida que falla sale 1" 1 "$rc"
igual "3. una corrida que falla también deja el parche" 1 \
  "$(grep -c '^+litros=5' "$SALIDA/parche.diff" 2>&1)"

lanzar sin-cambio : "${PROPIOS[@]}"
igual "3. sin cambios del agente, el parche existe y está vacío" "existe, 0" \
  "$([ -f "$SALIDA/parche.diff" ] && echo "existe, $(($(wc -c <"$SALIDA/parche.diff")))")"
igual "3. sin cambios del agente, arbol.txt está vacío" "existe, 0" \
  "$([ -f "$SALIDA/arbol.txt" ] && echo "existe, $(($(wc -c <"$SALIDA/arbol.txt")))")"

for caso in sin-cambio con-cambio; do
  lanzar "$caso" : BANCO_CASOS="$CASOS" BANCO_PETICION="$TMP/peticion.md"
  if [ ! -d "$R/repo" ]; then
    registrar "3. $caso: el agente no ve nada más del caso" "no se lanzó: $(fin)"
    continue
  fi
  igual "3. $caso: el agente no ve nada más del caso" "" "$(cat "$R/reservado"
    grep -rl RESERVADO "$R/carga" "$R/peticion" "$R/opciones"
    en_repo log --all --format= --name-only | grep -Ev '^(\.gitignore|src/.*)?$')"
  igual "3. $caso: su entorno no dice dónde están los casos" "" "$(grep -F "$CASOS" "$R/entorno")"
done

printf '%s pasan, %s fallan\n' "$ok" "$mal"
[ "$mal" -eq 0 ]
