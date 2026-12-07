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
probar_crudo 2 'no es json'
probar_crudo 2 '[1,2]'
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

# ── $'…' y $"…": sólo fuera de comillas, también a media palabra ─────────────
probar 2 "cat .s\$'\\x73'h/id_rsa"
probar 2 "cat ~/.s\$'s'h/id_rsa"
probar 2 "IFS=\$'\\n'; cat x"
probar 2 'echo $"hola"'
probar 0 "grep -E 'fin\$' notas.txt"
probar 0 "sed 's/a\$//' x.txt"
probar 0 "jq -r '.a | test(\"x\$\")' f.json"
probar 2 "awk '{print \$'\"1\"'}' f"  # costo asumido: intérprete con $' / palabra que coincide con SECRETO o lleva $
probar 0 'echo "precio: $1"'
probar 2 "echo 'a' \$'\\x2e'env"

# ── escapes y comillas vacías: sólo si arman el nombre de un secreto ─────────
probar 0 "grep -E 'a\\|env' notas.txt"
probar 0 'grep -n "process\\.env" src/x.ts'
probar 0 "grep -rn 'aws\\|gcp' docs/"
probar 0 "sed -n 's/ssh\\/x/y/p' f.txt"
probar 2 'cat ~/.s\sh/id_rsa'
probar 2 "cat ~/.a''ws/credentials"
probar 2 'cat .e""nv'

# ── el filtro de jq/yq es un programa, no una ruta ──────────────────────────
probar 2 "jq '.key' ~/.claude/settings.json"  # costo asumido: intérprete con $' / palabra que coincide con SECRETO o lleva $
probar 0 "jq -r '.hooks | keys' ~/.claude/settings.json"
probar 2 "jq --arg k x '.env[\$k]' ~/.claude/settings.json"  # costo asumido: intérprete con $' / palabra que coincide con SECRETO o lleva $
probar 0 "yq '.data.secret' deploy/x.yaml"
probar 2 "jq . ~/.aws/credentials"
probar 2 "jq -r '.key' .env.json ~/.ssh/id_rsa"
probar 2 "jq -f filtro.jq ~/.ssh/id_rsa"

# ── $(…) y `…` reinician las comillas: ahí $'…' vuelve a interpretarse ──────
probar 2 "echo \"\$(cat ~/.s\$'\\x73'h/id_rsa)\""
probar 2 "echo \"x\`cat ~/.s\$'s'h/id_rsa\`\""
probar 2 "echo \"\$(grep -c \$'\\r' f)\""
probar 0 "echo \"\$(grep -c 'fin\$' f)\""
probar 0 "echo \"precio \$(date +%s)\""
# Heredoc con delimitador entrecomillado: su cuerpo es texto.
probar 2 $'python3 - <<\'EOF\'\ns = "IFS=$\'\\\\n\'"\nprint(s)\nEOF'  # costo asumido: intérprete con $' / palabra que coincide con SECRETO o lleva $
probar 0 $'cat > /tmp/x.sh <<\'EOF\'\nIFS=$\'\\n\'\nEOF'
probar 2 $'cat <<EOF\n$(cat ~/.s$\'s\'h/id_rsa)\nEOF'

# ── escapes en un nombre que ya se lee sin ellos: decide la regla normal ────
# (sin escapes también lo nombra: lo decide la regla normal, no la de escapes)
probar 2 'grep -n "module.secret_db_url.secret_id\|DATABASE_URL" infra/main.tf'
probar 0 'grep -n "DATABASE_URL\|PORT" docs/variables.txt'
probar 0 "grep -n 'local.conversation_meta_secrets\\|x' envs/staging/main.tf"

# ── jq con espacios y | dentro del filtro ────────────────────────────────────
probar 0 "gcloud run services describe s --format=json | jq -r '.spec.template.spec.containers[0].env[] | select(.valueFrom) | .valueFrom.secretKeyRef.name'"
probar 0 "jq -r '.[] | .key' ~/.claude/settings.json"
probar 2 "jq -r '.a | .b' ~/.ssh/id_rsa"

# ── llaves: sólo donde bash las expande, en una palabra que es una ruta ──────
probar 0 $'cat > src/a.ts <<\'EOF\'\nimport { A, B } from "./x";\nconst o = {a,b};\nEOF'
probar 0 $'cat > /tmp/x.ts <<EOF\nexport const {a,b} = y;\nEOF'
probar 0 "sed -i 's#^import { a } from x;#import {\\n  a,\\n  b,\\n} from x;#' src/a.ts"
probar 0 'echo {a,b}'
probar 2 'cat ~/.s{s,}h/id_rsa'
probar 2 'cd ~ && cat .s{s,}h/id_rsa'
probar 2 'cat .{s,x}sh/id_rsa'
probar 2 $'cat > /tmp/x <<EOF\ntexto\nEOF\ncat ~/.s{s,}h/id_rsa'

# ── heredoc: sólo se exime el cuerpo de un escritor verificado ──────────────
probar 2 $'bash <<EOF\ncat ~/.s{s,}h/id_rsa\nEOF'
probar 2 $'sh <<\'EOF\'\ncat ~/.s{s,}h/id_rsa\nEOF'
probar 2 $'python3 - <<\'EOF\'\nimport os; os.system("cat ~/.s{s,}h/id_rsa")\nEOF'
probar 2 $'source /dev/stdin <<\'EOF\'\ncat ~/.s{s,}h/id_rsa\nEOF'
probar 2 $'eval "$(cat <<\'EOF\'\ncat ~/.s{s,}h/id_rsa\nEOF\n)"'
probar 2 $'cd /tmp && cat > x.sh <<\'EOF\'\ncat ~/.s{s,}h/id_rsa\nEOF\nbash x.sh'
probar 2 $'cat <<\'EOF\' | sh\ncat ~/.s{s,}h/id_rsa\nEOF'
probar 2 $'tee /tmp/x <<\'EOF\'\ncat .s\\sh/id_rsa\nEOF'
probar 0 $'cd /tmp && cat > x.ts <<\'EOF\'\nconst p = {a,b}/x;\nEOF'
probar 0 $'cd /tmp && git commit -F - <<\'EOF\'\nfix: rutas {a,b}/c\nEOF'

# ── heredoc: la detección respeta comillas, comentarios, <<< y aritmética ────
probar 2 $'echo "<<EOF"\ncat ~/.s{s,}h/id_rsa\nEOF'
probar 2 $'echo \'x <<EOF\'\ncat ~/.s{s,}h/id_rsa\nEOF'
probar 2 $'# <<EOF\ncat ~/.s{s,}h/id_rsa\nEOF'
probar 2 $'cat <<<EOF\ncat ~/.s{s,}h/id_rsa\nEOF'
probar 2 $'(( a = b<<c ))\ncat ~/.s{s,}h/id_rsa\nc'
probar 2 $'echo $(( 1<<EOF ))\ncat ~/.s{s,}h/id_rsa\nEOF'
probar 2 $'# don\'t\ncat $\'\\x7e\'/.ssh/id_rsa'

# ── $'…' entre comillas: con un intérprete en el comando, bloquea ────────────
probar 2 'bash -c "cat $'"'"'\x7e'"'"'/.ssh/id_rsa"'
probar 2 'sh -c "cat $'"'"'\x2e'"'"'env"'
probar 2 'eval "cat $'"'"'\x2e'"'"'env"'
probar 2 'echo x | xargs sh -c "cat $'"'"'\x2e'"'"'env"'
probar 2 'source "$'"'"'\x2e'"'"'env"'
probar 0 'grep -c "$'"'"'x'"'"'" notas.txt'

# ── filtro jq: sólo un programa real; el destino de una redirección cuenta ───
probar 2 'jq <~/.aws/credentials'
probar 2 'jq < ~/.aws/credentials'
probar 2 'jq 2>/dev/null ~/.aws/credentials'
probar 2 'yq ~/.aws/credentials'
probar 2 'yq -p ~/.aws/credentials x.yaml'
probar 2 'jq .env'
probar 2 'jq -r ".password.txt"'
probar 2 'jq -fr x.jq ~/.aws/credentials'
probar 0 'jq -r .data.secret f.json'
probar 0 'yq .data.secret f.yaml'
probar 0 'jq ".a < 3" f.json'

# ── lo útil sigue bloqueando ─────────────────────────────────────────────────
probar 2 'gcloud secrets versions access latest --secret=X'
probar 2 'gcloud auth print-access-token'
probar 2 'gcloud auth application-default print-access-token'

# ── CLIs que devuelven el valor de un secreto, en un comando de varias líneas ─
probar 2 $'ls\naws secretsmanager get-secret-value --secret-id x'
probar 2 $'kubectl get secrets\nkubectl get secret x -o yaml'
probar 0 $'kubectl get secrets\naws secretsmanager list-secrets'

# Sin jq no se puede leer el comando: falla cerrado en todo.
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
