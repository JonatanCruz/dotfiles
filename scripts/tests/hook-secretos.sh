#!/usr/bin/env bash
# Regresión de claude/.claude/hooks/no-filtrar-secretos.sh.
#
# Cada bypass que encontró una revisión de seguridad queda aquí como caso, para
# que un cambio futuro del hook no lo reabra sin que nadie lo note. Las rutas
# son sólo texto: el hook recibe el comando como JSON y nada se ejecuta.
#
#   scripts/tests/hook-secretos.sh   → sale 1 si algún caso falla
set -uo pipefail

RAIZ="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
HOOK="$RAIZ/claude/.claude/hooks/no-filtrar-secretos.sh"
# Hermética: el .claude/hooks.json del proyecto desde el que se corre no cuenta.
export CLAUDE_HOOKS_CONFIG="$RAIZ/.no-existe-hooks.json"
ok=0
mal=0

probar() {
  local esperado="$1" comando="$2" rc
  jq -nc --arg c "$comando" '{tool_name:"Bash",tool_input:{command:$c}}' \
    | bash "$HOOK" >/dev/null 2>&1
  rc=$?
  if [ "$rc" = "$esperado" ]; then
    ok=$((ok + 1))
  else
    mal=$((mal + 1))
    printf '✗ esperado=%s obtenido=%s :: %q\n' "$esperado" "$rc" "$comando"
  fi
}

# Entradas raras: es un control de seguridad, lo que no puede leer lo bloquea.
probar_crudo() {
  local esperado="$1" payload="$2" rc
  printf '%s' "$payload" | bash "$HOOK" >/dev/null 2>&1
  rc=$?
  if [ "$rc" = "$esperado" ]; then ok=$((ok + 1)); else
    mal=$((mal + 1)); printf '✗ esperado=%s obtenido=%s :: payload %q\n' "$esperado" "$rc" "$payload"; fi
}

# ── Permitidos (0) ──────────────────────────────────────────────────────────
probar 0 'ls ~/.ssh'
probar 0 'ls -l ~/.ssh/id_ed25519'
probar 0 'stat ~/.config/zsh/secrets.zsh'
probar 0 'ssh-keygen -l -f ~/.ssh/id_ed25519.pub'
probar 0 'ssh -i ~/.ssh/id_ed25519 host'
probar 0 'git commit -m "no leer .env ni ~/.ssh/id_rsa"'
probar 0 'git tag -a v1 -m "rota ~/.aws/credentials"'
probar 0 'rg secrets docs/'
probar 0 'git status'
probar 0 'cat .env.example'
probar 0 "grep -n 'a\|b' claude/.claude/hooks/no-filtrar-secretos.sh"
probar 0 $'make \\\n  build'
probar 0 $'ls -la \\\n  /tmp'
probar_crudo 2 ''
probar_crudo 2 '   '
probar_crudo 2 '{'
probar_crudo 2 '[1,2]'
probar_crudo 2 '"texto"'
probar_crudo 0 '{"tool_input":{"command":null}}'
probar_crudo 0 '{"tool_input":{}}'

# ── Bloqueados (2): lectura directa ─────────────────────────────────────────
probar 2 'cat ~/.ssh/id_ed25519'
probar 2 'cat "$HOME/.ssh/id_rsa"'
probar 2 'less ~/.aws/credentials'
probar 2 'base64 < ~/.config/zsh/secrets.zsh'
probar 2 'cp .env /tmp/x'
probar 2 'source .env'

# ── Ronda 1: exenciones, pipes y redirecciones ──────────────────────────────
probar 2 'ssh -F ~/.ssh/id_rsa host'
probar 2 'file -f ~/.ssh/id_rsa'
probar 2 'echo x < ~/.ssh/id_rsa'
probar 2 'cat <(cat ~/.ssh/id_rsa)'
probar 2 'cat <<< ~/.ssh/id_rsa'
probar 2 'ls ~/.ssh/id_rsa | xargs cat'
probar 2 "printf '%s' ~/.ssh/id_rsa | sh"
probar 2 'bash -c "cat ~/.ssh/id_rsa"'

# ── Ronda 1-2: ofuscación ───────────────────────────────────────────────────
probar 2 'cat ~/.s\sh/id_rsa'
probar 2 "cat ~/.ss''h/id_rsa"
probar 2 "cat \$'\\x7e/.ssh/id_rsa'"
probar 2 "cat \$'\\x2e\\x73\\x73\\x68/id_rsa'"
probar 2 'cat ~/.{ssh,x}/id_rsa'
probar 2 'cat ~/.s{s,}h/id_rsa'
probar 2 'cat ~/.ss{h..h}/id_rsa'

# ── Ronda 6: $'…' sólo codifica con barras invertidas ───────────────────────
# Sin `\` en su cuerpo, un $'…' es texto literal que la detección de rutas ve
# igual. El `$'` que cierra una regex entrecomillada no abre nada que decodificar.
probar 0 "grep -E ':\$' ci.yml"
probar 0 "grep -n -E '^ *\$' notas.txt"
probar 0 "grep -c 'x\$' a.txt; grep -c 'y\$' b.txt"
probar 0 "grep -v '^#' ci.yml | grep -v '^\$'"
probar 0 "printf %s \$'sin escapes'"
# Con `\` en el cuerpo cuenta el nombre decodificado, y un `'a$'` anterior no se
# traga al `$'\x2e…'` real. `$'\n'` no nombra un secreto y pasa.
probar 2 "echo 'a\$' \$'\\x2e\\x73\\x73\\x68/id_rsa'"
probar 2 "bash -c 'cat \$'\\''\\x2e\\x73\\x73\\x68/id_rsa'\\'''"
probar 2 "cat ~/\$'\\056ssh'/id_rsa"
probar 2 "cat ~/\$'\\u002essh'/id_rsa"
probar 0 "IFS=\$'\\n' read -r a"
# Literal, sin barras: lo detecta la búsqueda de rutas.
probar 2 "cat ~/\$'.ss'h/id_rsa"
probar 2 "cat ~/\$'.ssh/id_rsa'"
probar 2 "cat \$'.env'"
# Comillas internas en un texto que otro intérprete vuelve a leer (bash -c,
# eval, $(…) entre comillas dobles): las comillas parten el nombre y el
# intérprete interno lo junta. Los cuatro primeros pasaban ya antes de esta
# ronda, con comillas simples normales; el resto los halló una revisión.
probar 2 "bash -c \"cat ~/.ss'h'/id_rsa\""
probar 2 "bash -c \"cat .e'nv'\""
probar 2 "eval \"cat ~/.ss'h'/id_rsa\""
probar 2 "echo \"\$(cat .e'nv')\""
probar 2 "bash -c \"cat ~/.ss\$'h'/id_rsa\""
probar 2 "bash -c \"cat .e\$'nv'\""
probar 2 "bash -c \"cat ~/.a\$'ws'/credentials\""
probar 2 "eval \"cat ~/\$'.ssh'/id_rsa\""
probar 2 "echo \"\$(cat ~/\$'.ssh'/id_rsa)\""
probar 2 "echo \"\`cat ~/\$'.ssh'/id_rsa\`\""
probar 2 "echo \"\$(cat ~/.s\$'sh'/id_rsa)\""
probar 2 "cat \"\$(cat ~/\$'.aws'/credentials)\""
probar 2 "cat \"\$(cat .e\$'nv')\""
probar 2 "bash -c 'cat ~/.ss\$'\"'\"'h'\"'\"'/id_rsa'"
# Un apóstrofo en un comentario o en un heredoc desfasa la lectura de comillas
# del hook; con varias líneas, la orden siguiente es real. Los halló la segunda
# ronda de revisión.
probar 2 $'echo hi # don\'t\ncat ~/.ss$\'h\'/id_rsa'
probar 2 $'echo hi # don\'t\ncat .e$\'nv\''
probar 2 $'echo hi # don\'t\ncat ~/.a$\'ws\'/credentials'
probar 2 $'cat <<X\ndon\'t\nX\ncat ~/.ss$\'h\'/id_rsa'
# Comillas dobles con sustituciones dentro: bash abre ahí un contexto de
# comillas nuevo y el hook no. Los halló la tercera ronda de revisión.
probar 2 "echo \"\$(echo \"'\")\"; cat ~/.ss\$'h'/id_rsa"
probar 2 "echo \"\${x:-\"'\"}\"; cat ~/.ss\$'h'/id_rsa"
probar 2 "echo \"\`echo \"'\"\`\"; cat .e\$'nv'"
probar 2 "echo \"\$(echo \"'\")\"; cat ~/.a\$'ws'/credentials"
# Un carácter de control reinicia la lectura de comillas de la normalización
# (\001 es su separador de registros). Lo halló la cuarta ronda de revisión.
probar 2 $'echo \'a\001b\'; cat ~/.ss$\'h\'/id_rsa'
probar 2 $'echo \'a\001b\'; cat .e$\'nv\''
probar 2 $'echo \'a\rb\'; cat .e$\'nv\''
probar 0 $'grep -c \'x$\'\ta.txt'
# En una sola línea un comentario llega hasta el final: no esconde ninguna orden.
probar 0 "grep -c 'x\$' a.txt # don't"
# Lo que no debe romperse: prosa de un commit simple y comillas sin ruta.
probar 0 "git commit -m \"no leer el .env ni ~/.ssh/id_rsa: usar con-env\""
probar 0 "bash -c \"echo 'hola' && ls -la\""
# \$"…" no bloquea por sí mismo, abra o cierre una cadena: cuenta la ruta que el
# comando nombra sin él.
probar 0 "cat \$\"x\""
probar 0 "grep -E \"x\$\" a.txt"
probar 0 "cat \"a\"\$\"x\""
probar 2 "cat \$\"~/.ssh/id_rsa\" \"x\$\""
probar 0 "echo \"\$(cat \$\"x\")\" \"a\$\""
probar 0 "grep \"x\$\" a.txt \"\${y:-\$\"z\"}\""
probar 0 "grep \"x\$\" a.txt \"y"

# ── Ronda 3: texto entrecomillado sin intérprete de la lista ────────────────
probar 2 'watch -n1 "cat ~/.ssh/id_rsa"'
probar 2 'git commit -m "$(cat ~/.ssh/id_rsa)"'
probar 2 'git commit -m "x" ; cat ~/.ssh/id_rsa'
probar 2 'ssh -i ~/.ssh/id_rsa -o ProxyCommand="cat ~/.ssh/id_rsa" host'
probar 2 'sudo cat "x y" ~/.ssh/id_rsa'
probar 2 'nohup cat "$HOME/.aws/credentials"'

# ── Ronda 4: continuaciones de línea ────────────────────────────────────────
probar 2 $'cat ~/.s\\\nsh/id_rsa'
probar 2 $'cat ~/.ssh/id_\\\nrsa'
probar 2 $'cat ~/.a\\\nws/credentials'
probar 2 $'cat "~/.s\\\nsh/id_rsa"'

# ── Ronda 5: la unión de continuaciones no debe borrar un separador real ────
# En `\\⏎` la barra está escapada y el salto separa comandos: la excepción de
# git commit y la de comandos simples se evalúan sobre el comando original.
probar 2 $'git commit -m x \\\\\ncat ~/.ssh/id_rsa'
probar 2 $'git commit -m "a b" \\\\\nbash -c "cat ~/.ssh/id_rsa"'
probar 2 $'ls ~/.ssh \\\\\ncat ~/.ssh/id_rsa'
probar 2 $'git commit -m "no leer\n~/.ssh/id_rsa"'

# ── Heredoc que ESCRIBE texto (documentación) vs heredoc que ejecuta ────────
probar 0 $'cat > /tmp/pr.md <<\'EOF\'\nla ruta .env en una tabla, y ~/.ssh/id_rsa\nEOF'
probar 0 $'cat > /tmp/pr.md <<EOF\nla ruta .env sin sustituciones\nEOF'
probar 0 $'git commit -F - <<\'EOF\'\nfix: no leer ~/.ssh/id_rsa\nEOF'
probar 2 $'cat > /tmp/x <<EOF\n$(cat ~/.ssh/id_rsa)\nEOF'
probar 2 $'cat > /tmp/x <<EOF\n`cat .env`\nEOF'
probar 2 $'cat > /tmp/x <<\'EOF\'\ntexto\nEOF\ncat ~/.ssh/id_rsa'
probar 2 $'bash <<EOF\ncat .env\nEOF'
probar 2 $'cat > /tmp/x <<EOF ; cat .env\ntexto\nEOF'

# ── R4: falsos positivos medidos el 2026-12-22 (deben pasar) ────────────────
# Un heredoc que ESCRIBE prosa con el nombre de un hook, y un script de python
# cuyas llaves de dict están cerca de una ruta de configuración, no abren ningún
# secreto.
probar 0 $'cat > /tmp/x/r3.md <<\'EOF\'\nEl hook no-filtrar-secretos-lectura.sh cubre Read, Grep y Write.\nEOF'
# El .sh es código y ya pasaba; el .txt con ese nombre, fuera de tests/, no.
probar 0 $'cat > /tmp/x/r3.md <<\'EOF\'\n# R3\nVer no-filtrar-secretos-lectura.sh y casos-no-filtrar-secretos.txt.\nEOF\necho hecho'
probar 0 $'python3 - <<\'PY\'\nimport json, pathlib\np = pathlib.Path.home() / ".claude/settings.json"\nd = json.loads(p.read_text())\nprint({k: len(v) for k, v in d.items()})\nPY'

# Lo que queda tras el terminador se evalúa como cualquier comando; el cuerpo no.
probar 2 $'cat > /tmp/x/r3.md <<\'EOF\'\ntexto\nEOF\ncat .env'
probar 2 $'cat > /tmp/x/r3.md <<\'EOF\'\ntexto\nEOF\nbash <<X\ncat .env\nX'
probar 2 $'cat > /tmp/x/r3.md <<\'EOF\'\ntexto\nEOF\n$(cat .env)'
probar 2 $'cat > /tmp/x/a.md <<\'EOF\'\na\nEOF\ncat > /tmp/x/b.md <<\'EOF\'\nb\nEOF\ncat ~/.aws/credentials'
probar 0 $'cat > /tmp/x/a.md <<\'EOF\'\na .env\nEOF\ncat > /tmp/x/b.md <<\'EOF\'\nb ~/.ssh/id_rsa\nEOF'
# Con delimitador sin comillas, bash 5.3 ejecuta `${ cmd; }` en el cuerpo.
probar 2 $'cat > /tmp/x/a <<EOF2\n${ cat .env; }\nEOF2\necho hecho'
probar 2 $'cat > /tmp/x/a <<EOF2\n${ cat .env; }\nEOF2'
# Un python que abre un secreto, o un bash con llaves, sigue bloqueando.
probar 2 $'python3 - <<\'PY\'\nprint({"a": 1}, open("/home/x/.env").read())\nPY'
probar 2 $'bash <<\'X\'\ncat ~/.s{s,}h/id_rsa\nX'

# ── R4: los 4 bypass de #2686 siguen bloqueando ─────────────────────────────
# 1. Un heredoc dirigido a un intérprete NO es inerte.
probar 2 $'python3 - <<\'PY\'\nprint(open(\'.env\').read())\nPY'
probar 2 $'node - <<\'JS\'\nrequire(\'fs\').readFileSync(\'.env\')\nJS'
# 2. Un `<<` que no abre heredoc (entre comillas, `<<<`, aritmética) no esconde
#    la orden de la línea siguiente.
probar 2 $'echo "<<EOF"\ncat .env'
probar 2 $'cat <<< x\ncat .env'
probar 2 $'(( x = 1<<2 ))\ncat .env'
# 3. `$\'` dentro de comillas con un intérprete: ya cubierto arriba (Ronda 6,
#    `bash -c "cat ~/.ss$\'h\'/id_rsa"` y variantes).
# 4. La redacción de jq no borra la redirección ni el único posicional de yq.
probar 2 'jq . < ~/.aws/credentials'
probar 2 'jq . <~/.aws/credentials'
probar 2 "jq '.key' < ~/.aws/credentials"
probar 2 'yq ~/.aws/credentials'
probar 2 'yq .env'
# Rediseño de R4: sólo ` `, tab y salto de línea parten palabras en las llaves.
# CR y VT las dejan en una palabra, y bash expande `~/.s{s,<CR>}h`.
probar 2 $'cat ~/.s{s,\r}h/id_rsa'
probar 2 $'cat ~/.aws/credential{s,\v}'

# ── Secretos de proyecto (portados de la rama de gates) ─────────────────────
probar 2 'cat secrets/prod.key'
probar 2 'cat config/db-password.txt'
probar 2 'head -5 certs/server.pem'
probar 2 'cat .gcp-credentials.json'
probar 2 "python3 -c \"print(open('.env').read())\""
probar 2 'cat .e*'
# `.e?` sólo da nombres de tres caracteres.
probar 0 'cat .e?'
probar 2 'gcloud secrets versions access latest --secret=X'
probar 2 'gcloud --project p secrets versions access --secret=X latest'
probar 0 'gcloud secrets list'
# Falso positivo asumido: el texto citado cuenta (sólo un git commit simple es prosa).
probar 2 'echo "gcloud secrets versions access es el comando que lee"'
probar 0 'git commit -m "docs: gcloud secrets versions access es el comando que lee"'
probar 0 'cat pkg/auth/src/admin/reset-user-password.usecase.ts'
probar 0 'grep -n password logs/app.log'
probar 0 'wc -l .env'
probar 0 'ls *.sh'
probar 0 'grep -n x claude/.claude/hooks/tests/casos-no-filtrar-secretos.txt'

# ── El archivo de exenciones del dueño ──────────────────────────────────────
# El real es /etc/claude-hooks/dueno.json y tiene que ser de root.
LIB_REAL="$RAIZ/claude/.claude/hooks/lib/config.sh"
grep -qx '_CFG_DUENO_ARCHIVO=/etc/claude-hooks/dueno.json' "$LIB_REAL" && ok=$((ok + 1)) \
  || { mal=$((mal + 1)); echo '✗ lib/config.sh no lee /etc/claude-hooks/dueno.json'; }
grep -qx '_CFG_DUENO_UID=0' "$LIB_REAL" && ok=$((ok + 1)) \
  || { mal=$((mal + 1)); echo '✗ lib/config.sh no exige que el archivo sea de root'; }
# Las pruebas usan copias de lib/ que leen un archivo temporal: si el dueño
# instala el suyo, el resultado no cambia.
D="$(mktemp -d)"
trap 'rm -rf "$D"' EXIT
chmod 755 "$D"
copia() { # <nombre> <uid exigido> → copia del hook que lee $D/etc/claude-hooks/dueno.json
  mkdir -p "$D/$1"
  cp -R "$RAIZ/claude/.claude/hooks/no-filtrar-secretos.sh" "$RAIZ/claude/.claude/hooks/lib" "$D/$1/"
  sed -i.bak -e "s/^_CFG_DUENO_UID=.*/_CFG_DUENO_UID=$2/" \
    -e "s#^_CFG_DUENO_ARCHIVO=.*#_CFG_DUENO_ARCHIVO=$D/etc/claude-hooks/dueno.json#" "$D/$1/lib/config.sh"
}
copia raiz 0
copia usuario "$(id -u)"
HOOK_REAL="$HOOK"
GCP='gcloud secrets versions access latest --secret=db --project=ejemplo-staging'

# Sin archivo no hay ninguna exención.
HOOK="$D/usuario/no-filtrar-secretos.sh"
probar 2 "$GCP"
# La tilde va literal a propósito: es el texto que el hook recibe.
# shellcheck disable=SC2088
probar 2 '~/.claude/hooks/bin/con-env ./.env.local -- MYSQL_PWD={P} mysql -e "select 1"'
probar 2 'set -a; . ./.env.local; set +a; mysql -e "select 1"'

mkdir -p "$D/etc/claude-hooks"
chmod 755 "$D/etc" "$D/etc/claude-hooks"
cp "$RAIZ/claude/.claude/hooks/tests/fixtures/dueno.json" "$D/etc/claude-hooks/dueno.json"
chmod 644 "$D/etc/claude-hooks/dueno.json"
# Un archivo del USUARIO no cuenta si se exige root: el agente corre como el
# usuario y podría haberlo escrito él.
HOOK="$D/raiz/no-filtrar-secretos.sh"
probar 2 "$GCP"
# Con el usuario como dueño exigido se prueban las demás condiciones.
HOOK="$D/usuario/no-filtrar-secretos.sh"
probar 0 "$GCP"
chmod 666 "$D/etc/claude-hooks/dueno.json"
probar 2 "$GCP"
chmod 644 "$D/etc/claude-hooks/dueno.json"
chmod 777 "$D/etc/claude-hooks"
probar 2 "$GCP"
chmod 755 "$D/etc/claude-hooks"
chmod 777 "$D/etc"
probar 2 "$GCP"
chmod 755 "$D/etc"
mv "$D/etc/claude-hooks/dueno.json" "$D/dueno-real.json"
ln -s "$D/dueno-real.json" "$D/etc/claude-hooks/dueno.json"
probar 2 "$GCP"
HOOK="$HOOK_REAL"

# ── CLIs que devuelven el valor de un secreto, en un comando de varias líneas ─
probar 2 $'ls\naws secretsmanager get-secret-value --secret-id x'
probar 2 $'kubectl get secrets\nkubectl get secret x -o yaml'
probar 0 $'kubectl get secrets\naws secretsmanager list-secrets'

# ── Heredocs cuyo cuerpo no nombra un secreto ───────────────────────────────
# Llaves de un dict de python.
probar 0 $'python3 - <<\'PY\'\nimport json\nd={\'pedidos\':3,\'almacen\':2}\nprint(json.dumps(d), \'/tmp/x/datos.json\')\nPY'
# Negritas de markdown tras un punto: `.**` no es un comodín de archivos ocultos.
probar 0 $'cat >> notas.md <<\'EOF\'\n**Listo (con folio).** Falta el aviso.\nEOF'

# ── Tamaño máximo medido y fallo cerrado, con su motivo ─────────────────────
# probar_motivo <exit> <regex del stderr> <comando> <programa que recibe el JSON…>
# El código solo no basta: bin/guardia también sale 2 cuando el hook se pasa del
# tope, y un 2 por otra razón ocultaría el defecto. El tiempo se mide aquí porque
# guardia no pone tope donde no hay `timeout` ni `gtimeout`. SECONDS cuenta segundos
# enteros: 4.5 s pueden verse como 5.
probar_motivo() {
  local esperado="$1" patron="$2" comando="$3" motivo rc inicio=$SECONDS tardo
  shift 3
  motivo="$(jq -nc --arg c "$comando" '{tool_name:"Bash",tool_input:{command:$c}}' | "$@" 2>&1 >/dev/null)"
  rc=$?
  tardo=$((SECONDS - inicio))
  if [ "$rc" = "$esperado" ] && [[ "$motivo" =~ $patron ]] && [ "$tardo" -le 5 ]; then
    ok=$((ok + 1))
  else
    mal=$((mal + 1))
    printf '✗ esperado=%s /%s/ obtenido=%s en %s s :: %q… :: %s\n' \
      "$esperado" "$patron" "$rc" "$tardo" "${comando:0:60}" "${motivo%%$'\n'*}"
  fi
}
# El tope es el de guardia por defecto, el mismo con el que corre en una sesión.
CON_TOPE=(env -u GUARDIA_TOPE bash "$RAIZ/claude/.claude/hooks/bin/guardia" cerrado "$HOOK")

# 3240 palabras: `ls` y 3239 archivos, 25.9 KB.
palabras_max="ls$(printf ' %04d.ts' $(seq 3239))"
probar_motivo 0 '^$' "$palabras_max" "${CON_TOPE[@]}"
# 721 líneas, 26.7 KB.
lineas_max="$(printf 'echo "renglon %04d del pedido nuevo"\n' $(seq 721))"
probar_motivo 0 '^$' "$lineas_max" "${CON_TOPE[@]}"
# El mismo comando largo con una lectura al final bloquea por la ruta, no por tiempo.
probar_motivo 2 'nombra .*\.env' "$palabras_max; cat .env" "${CON_TOPE[@]}"

# 531 441 combinaciones pasan el presupuesto de la decodificación.
probar_motivo 2 'tope|presupuesto' 'echo {1..9}{1..9}{1..9}{1..9}{1..9}{1..9}' bash "$HOOK"
# Sin awk no hay comando decodificado que mirar.
AWK_ROTO="$D/awk-roto"
mkdir -p "$AWK_ROTO"
printf '#!/bin/sh\nexit 2\n' >"$AWK_ROTO/awk"
chmod +x "$AWK_ROTO/awk"
probar_motivo 2 'awk|decodific' "printf 'a\\n'" env PATH="$AWK_ROTO:$PATH" bash "$HOOK"

# Mil llaves abiertas pasan el tope de pasos sin ninguna combinación.
probar_motivo 2 'tope|presupuesto' "echo $(printf '%1000s' '' | tr ' ' '{')" bash "$HOOK"

# Con clientes de base de datos declarados el hook busca además las {CLAVE} del
# comando: los textos largos con llaves caben igual en el tope.
rm "$D/etc/claude-hooks/dueno.json"
mv "$D/dueno-real.json" "$D/etc/claude-hooks/dueno.json"
HOOK="$D/usuario/no-filtrar-secretos.sh"
probar 0 "$GCP" # el archivo del dueño está activo
CON_DUENO=(env -u GUARDIA_TOPE bash "$RAIZ/claude/.claude/hooks/bin/guardia" cerrado "$HOOK")
probar_motivo 0 '^$' "$(awk 'BEGIN { printf "ls"; for (i = 1; i <= 3239; i++) printf " a{b}" }')" "${CON_DUENO[@]}"
# shellcheck disable=SC2016  # las ${…} son texto del heredoc
probar_motivo 0 '^$' "$(awk 'BEGIN { print "python3 - <<\047PY\047"; for (i = 1; i <= 721; i++) printf "log(\"${a%d}-${b}\")\n", i; print "PY" }')" "${CON_DUENO[@]}"
HOOK="$HOOK_REAL"

# ── Un comentario y un heredoc no esconden la línea siguiente ───────────────
# En bash una `\` al final de un comentario no une las líneas.
probar 2 $'# nota \\\ncat .[e]nv'
# El delimitador es `A.B`: la línea `A` no cierra nada.
probar 2 $'cat <<A.B\nx\nA.B\ncat .[e]nv\nA'

# ── Falla cerrado si muere una sola llamada interna ─────────────────────────
# Envoltorios en el PATH que numeran sus llamadas (mkdir es atómico: dos procesos de
# una tubería no toman el mismo número) y mueren en la que dice MUERE.
MUERTES="$D/muertes"
mkdir -p "$MUERTES/bin"
for b in grep sed tr head jq git wc; do
  cat >"$MUERTES/bin/$b" <<EOF
#!/bin/sh
n=1
while ! mkdir "$MUERTES/n/$b.\$n" 2>/dev/null; do n=\$((n + 1)); done
[ "$b.\$n" != "\$MUERE" ] || kill -KILL \$\$
exec $(command -v "$b") "\$@"
EOF
  chmod +x "$MUERTES/bin/$b"
done
llamadas=0
probar_muertes() { # <herramienta> <comando>: bloquea muera la llamada que muera
  local h="$1" comando="$2" n=0 rc pasan=""
  while :; do
    n=$((n + 1))
    rm -rf "$MUERTES/n"
    mkdir "$MUERTES/n"
    jq -nc --arg c "$comando" '{tool_name:"Bash",tool_input:{command:$c}}' \
      | MUERE="$h.$n" PATH="$MUERTES/bin:$PATH" bash "$HOOK" >/dev/null 2>&1
    rc=$?
    # El hook no llega a la llamada n: ya se probaron todas.
    [ -d "$MUERTES/n/$h.$n" ] || break
    [ "$rc" = 2 ] || pasan="$pasan $n"
  done
  llamadas=$((llamadas + n - 1))
  if [ -z "$pasan" ]; then ok=$((ok + 1)); else
    mal=$((mal + 1)); printf '✗ deja pasar %q si muere su %s número:%s (de %s)\n' "$comando" "$h" "$pasan" "$((n - 1))"; fi
}
probar_muertes grep 'cat ~/.s{s,}h/id_rsa'
probar_muertes sed 'cat ~/.s{s,}h/id_rsa'
probar_muertes tr 'op read op://a/b/c'
# La tabla de CLIs del proyecto: si no se puede leer, su CLI no pasa inadvertido.
PROYECTO="$D/proyecto"
mkdir -p "$PROYECTO/.claude"
git -C "$PROYECTO" init -q
echo '{"secretos":{"clis":["mycli secret reveal"]}}' >"$PROYECTO/.claude/hooks.json"
CLAUDE_HOOKS_CONFIG='' CLAUDE_PROJECT_DIR="$PROYECTO" probar 2 'mycli secret reveal x'
CLAUDE_HOOKS_CONFIG='' CLAUDE_PROJECT_DIR="$PROYECTO" probar 0 'mycli secret list'
for h in head jq git grep sed tr wc; do
  CLAUDE_HOOKS_CONFIG='' CLAUDE_PROJECT_DIR="$PROYECTO" probar_muertes "$h" 'mycli secret reveal x'
done
# Que no haya tabla no es un fallo: fuera de un repo, sin hooks.json o con uno ilegible
# quedan los valores por defecto.
mkdir -p "$D/sin-repo" "$D/sin-tabla" "$D/ilegible/.claude"
git -C "$D/sin-tabla" init -q
git -C "$D/ilegible" init -q
echo '{' >"$D/ilegible/.claude/hooks.json"
for d in sin-repo sin-tabla ilegible; do
  CLAUDE_HOOKS_CONFIG='' CLAUDE_PROJECT_DIR="$D/$d" probar 0 'ls'
  CLAUDE_HOOKS_CONFIG='' CLAUDE_PROJECT_DIR="$D/$d" probar 2 'op read op://a/b/c'
done
# Un git que sale 1 equivale a no tener git: bloquear todo impediría repararlo.
GIT_ROTO="$D/git-roto"
mkdir -p "$GIT_ROTO"
printf '#!/bin/sh\nexit 1\n' >"$GIT_ROTO/git"
chmod +x "$GIT_ROTO/git"
CLAUDE_HOOKS_CONFIG='' CLAUDE_PROJECT_DIR="$PROYECTO" PATH="$GIT_ROTO:$PATH" probar 0 'ls -la'
CLAUDE_HOOKS_CONFIG='' CLAUDE_PROJECT_DIR="$PROYECTO" PATH="$GIT_ROTO:$PATH" probar 2 'cat .env'
if [ "$llamadas" -gt 0 ]; then ok=$((ok + 1)); else
  mal=$((mal + 1)); echo '✗ los envoltorios no recibieron ninguna llamada'; fi

# Un jq que sale 1 sin escribir nada no dice que el comando esté vacío.
JQ_MUDO="$D/jq-mudo"
mkdir -p "$JQ_MUDO"
printf '#!/bin/sh\nexit 1\n' >"$JQ_MUDO/jq"
chmod +x "$JQ_MUDO/jq"
probar_motivo 2 'jq|JSON' 'ls' env PATH="$JQ_MUDO:$PATH" bash "$HOOK"

# Sin jq no hay cómo leer el comando: falla cerrado.
SINJQ="$(mktemp -d)"
for b in bash cat grep sed tr awk head dirname git; do
  ln -sf "$(command -v "$b")" "$SINJQ/$b" 2>/dev/null || true
done
sinjq() {
  local esperado="$1" payload="$2" rc
  printf '%s' "$payload" | PATH="$SINJQ" bash "$HOOK" >/dev/null 2>&1
  rc=$?
  if [ "$rc" = "$esperado" ]; then ok=$((ok + 1)); else
    mal=$((mal + 1)); printf '✗ sin jq: esperado=%s obtenido=%s :: %s\n' "$esperado" "$rc" "$payload"; fi
}
sinjq 2 '{"tool_input":{"command":"vault kv get secret/x"}}'
sinjq 2 '{"tool_input":{"command":"gcloud secrets versions access latest --secret=X"}}'
sinjq 2 '{"tool_input":{"command":"vault kv list secret/"}}'
sinjq 2 '{"tool_input":{"command":"ls"}}'
rm -rf "$SINJQ"

echo "hook-secretos: ok=$ok mal=$mal"
[ "$mal" -eq 0 ]
