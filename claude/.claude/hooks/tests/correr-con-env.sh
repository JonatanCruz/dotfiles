#!/usr/bin/env bash
# Pruebas de bin/con-env: el .env se lee como texto y NUNCA se ejecuta.
#
#   uso:  bash ~/.claude/hooks/tests/correr-con-env.sh
#
# Un `mysql` falso en el PATH imprime sus argumentos y su entorno; el .env trae
# un `$(touch …)` que dejaría un archivo si alguien lo ejecutara.

set -uo pipefail
ORIGINAL="$(cd "$(dirname "$0")/.." && pwd)/bin/con-env"
T="$(mktemp -d)"
trap 'chmod -R u+w "$T"; rm -rf "$T"' EXIT
mkdir -p "$T/bin" "$T/vacio" "$T/ro"
# con-env busca el cliente sólo en directorios fijos y de root, nunca en el
# PATH. La copia de prueba lo busca en $T/bin sin exigir root; las demás, con la
# exigencia del original: en un directorio vacío, en $T/bin y en $T/ro (del
# usuario, aunque sin escritura: el usuario puede devolvérsela).
CON_ENV="$T/con-env"
sed -e "s#^DIRS_CLIENTE=.*#DIRS_CLIENTE=\"$T/bin\"#" -e 's/^EXIGIR_DE_SISTEMA=.*/EXIGIR_DE_SISTEMA=0/' "$ORIGINAL" >"$CON_ENV"
SIN_CLIENTE="$T/con-env-sin-cliente"
sed "s#^DIRS_CLIENTE=.*#DIRS_CLIENTE=\"$T/vacio\"#" "$ORIGINAL" >"$SIN_CLIENTE"
ESCRIBIBLE="$T/con-env-escribible"
sed "s#^DIRS_CLIENTE=.*#DIRS_CLIENTE=\"$T/bin\"#" "$ORIGINAL" >"$ESCRIBIBLE"
SOLO_LECTURA="$T/con-env-solo-lectura"
sed "s#^DIRS_CLIENTE=.*#DIRS_CLIENTE=\"$T/ro\"#" "$ORIGINAL" >"$SOLO_LECTURA"
cat >"$T/bin/mysql" <<'EOF'
#!/usr/bin/env bash
printf 'ARGS:%s\n' "$*"
printf 'PWD:%s\n' "${MYSQL_PWD:-}"
EOF
chmod +x "$T/bin/mysql"
cat >"$T/.env" <<EOF
DB_USER=app
DB_PASSWORD="p@ss word"
export DB_HOST='db.ejemplo.test'
TRAMPA=\$(touch $T/EJECUTADO)
# comentario
PUERTO=3306 # nota
DB_USER=app2
EOF

p=0; f=0
ver() { # <descripción> <condición…>
  local d="$1"; shift
  if "$@"; then p=$((p+1)); else f=$((f+1)); printf '  ❌ %s\n' "$d"; fi
}
correr() { (cd "$T" && PATH="$T/bin:$PATH" bash "$CON_ENV" "$@" 2>"$T/err"); }

salida="$(correr ./.env -- 'MYSQL_PWD={DB_PASSWORD}' mysql -h '{DB_HOST}' -u '{DB_USER}' -P '{PUERTO}' -e "select 1")"
rc=$?
ver "la forma normal sale 0" [ "$rc" = 0 ]
ver "sustituye host, usuario (la última definición) y puerto" [ "$(printf '%s\n' "$salida" | sed -n 1p)" = "ARGS:-h db.ejemplo.test -u app2 -P 3306 -e select 1" ]
ver "la contraseña llega por el entorno, con comillas quitadas" [ "$(printf '%s\n' "$salida" | sed -n 2p)" = "PWD:p@ss word" ]
ver "la contraseña no está en los argumentos" bash -c '! printf "%s" "$1" | grep -q "ARGS:.*p@ss"' _ "$salida"

salida="$(correr ./.env -- mysql -e "{TRAMPA}")"
ver "un \$(…) del .env llega literal" [ "$(printf '%s\n' "$salida" | sed -n 1p)" = "ARGS:-e \$(touch $T/EJECUTADO)" ]
ver "y nada del .env se ejecutó" [ ! -e "$T/EJECUTADO" ]

correr ./.env -- 'MYSQL_PWD={NO_EXISTE}' mysql -e "select 1" >/dev/null
rc=$?
ver "una clave que falta sale 65" [ "$rc" = 65 ]
ver "y el error nombra la clave" grep -q 'NO_EXISTE no está' "$T/err"
ver "sin imprimir ningún valor" bash -c '! grep -q "p@ss" "$1"' _ "$T/err"

correr ./.env -- bash -c "id" >/dev/null; rc=$?
ver "un cliente no admitido sale 64" [ "$rc" = 64 ]
correr ./.env -- 'LD_PRELOAD={DB_USER}' mysql -e "select 1" >/dev/null; rc=$?
ver "una variable de entorno no admitida no se exporta (cliente inválido: 64)" [ "$rc" = 64 ]
correr ./.env mysql -e "select 1" >/dev/null; rc=$?
ver "sin -- sale 64" [ "$rc" = 64 ]
correr ./no-existe -- mysql -e "select 1" >/dev/null; rc=$?
ver "un .env que no existe sale 66" [ "$rc" = 66 ]

salida="$(cd "$T" && PATH="$T/bin:$PATH" bash "$SIN_CLIENTE" ./.env -- 'MYSQL_PWD={DB_PASSWORD}' mysql -e "select 1" 2>/dev/null)"; rc=$?
ver "un mysql que sólo está en el PATH no se ejecuta (69)" [ "$rc" = 69 ]
ver "y no recibe la contraseña" [ -z "$salida" ]
ver "el original no tiene el directorio de prueba" bash -c '! grep -q "$1" "$2"' _ "$T" "$ORIGINAL"
ver "y exige que el cliente sea de root" grep -q '^EXIGIR_DE_SISTEMA=1$' "$ORIGINAL"

salida="$(cd "$T" && bash "$ESCRIBIBLE" ./.env -- 'MYSQL_PWD={DB_PASSWORD}' mysql -e "select 1" 2>/dev/null)"; rc=$?
ver "un mysql en un directorio del usuario no se ejecuta (69)" [ "$rc" = 69 ]
ver "y no recibe la contraseña" [ -z "$salida" ]

cp "$T/bin/mysql" "$T/ro/mysql"
chmod 555 "$T/ro/mysql" "$T/ro"
salida="$(cd "$T" && bash "$SOLO_LECTURA" ./.env -- 'MYSQL_PWD={DB_PASSWORD}' mysql -e "select 1" 2>/dev/null)"; rc=$?
ver "un mysql del usuario sin escritura (555) tampoco se ejecuta (69)" [ "$rc" = 69 ]
ver "y no recibe la contraseña" [ -z "$salida" ]

printf 'con-env: pasan: %s · fallan: %s\n' "$p" "$f"
[ "$f" -eq 0 ]
