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
# igual. El `$'` que cierra una regex entrecomillada no es ofuscación.
probar 0 "grep -E ':\$' ci.yml"
probar 0 "grep -n -E '^ *\$' notas.txt"
probar 0 "grep -c 'x\$' a.txt; grep -c 'y\$' b.txt"
probar 0 "grep -v '^#' ci.yml | grep -v '^\$'"
probar 0 "printf %s \$'sin escapes'"
# Con `\` en el cuerpo de CUALQUIER `$'`, bloquea: cada aparición se mira por
# separado, para que un `'a$'` anterior no se trague al `$'\x2e…'` real.
probar 2 "echo 'a\$' \$'\\x2e\\x73\\x73\\x68/id_rsa'"
probar 2 "bash -c 'cat \$'\\''\\x2e\\x73\\x73\\x68/id_rsa'\\'''"
probar 2 "cat ~/\$'\\056ssh'/id_rsa"
probar 2 "cat ~/\$'\\u002essh'/id_rsa"
# `$'\n'` y `$'\t'` enteros sólo escriben un salto o un tabulador: R4 los deja
# pasar (esta línea exigía bloquear `IFS=$'\n' read -r a`, que lee stdin). Lo que
# sigue bloqueando es el archivo secreto que se lea o el escape que haya al lado.
probar 0 "IFS=\$'\\n' read -r a"
probar 2 "IFS=\$'\\n' read -r a < .env"
probar 2 "IFS=\$'\\n' read -r a < ~/.aws/credentials"
probar 2 "IFS=\$'\\n' cat \$'\\x2eenv'"
probar 2 "printf '%s' \$'\\t' \"x\" \$'\\x2e\\x65nv'"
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
# \$"…" sigue bloqueando siempre: con TEXTDOMAIN y un catálogo propio, bash lo
# traduce a cualquier texto.
probar 2 "cat \$\"x\""
probar 2 "grep -E \"x\$\" a.txt"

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

# ── R4: el rm con llaves del scratchpad se ancla al directorio ya resuelto ──
# Un symlink dentro del scratchpad que sale de él, o un scratchpad que es un
# symlink, no abren la exención.
SCR_R4="/tmp/claude-$UID/s/r4-llaves-$$/scratchpad"
FUERA_R4="$(mktemp -d)"
limpiar_r4() { rm -rf "/tmp/claude-$UID/s/r4-llaves-$$" "/tmp/claude-$UID/s/r4-llaves2-$$" "$FUERA_R4"; }
trap limpiar_r4 EXIT
mkdir -p "$SCR_R4" "/tmp/claude-$UID/s/r4-llaves2-$$"
ln -s "$FUERA_R4" "$SCR_R4/enlace"
ln -s "$FUERA_R4" "/tmp/claude-$UID/s/r4-llaves2-$$/scratchpad"
probar 0 "rm -f $SCR_R4/{a,b}.txt"
probar 2 "rm -f $SCR_R4/enlace/{a,b}.txt"
probar 2 "rm -f /tmp/claude-$UID/s/r4-llaves2-$$/scratchpad/{a,b}.txt"

# ── Secretos de proyecto (portados de la rama de gates) ─────────────────────
probar 2 'cat secrets/prod.key'
probar 2 'cat config/db-password.txt'
probar 2 'head -5 certs/server.pem'
probar 2 'cat .gcp-credentials.json'
probar 2 "python3 -c \"print(open('.env').read())\""
probar 2 'cat .e*'
probar 2 'cat .e?'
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
trap 'rm -rf "$D"; limpiar_r4' EXIT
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
