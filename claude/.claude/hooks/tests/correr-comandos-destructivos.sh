#!/usr/bin/env bash
# Pruebas de comandos-destructivos.sh.
#
#   uso:  bash ~/.claude/hooks/tests/correr-comandos-destructivos.sh
#
# 1) Los casos sin estado de casos-comandos-destructivos.txt, con el bucle de
#    correr.sh (CORRER_SOLO_CASOS=1, para no copiarlo).
# 2) Los casos que necesitan estado: repo con cambios sin commitear, worktree
#    real, lib ausente o truncada, git colgado, sin jq, JSON roto, saltos de
#    línea reales y comandos que no parsean.
# 3) Tiempo del hook en todos los casos: p95 y máximo. Si vence el timeout del
#    hook (5 s), Claude Code deja pasar: el hook tiene que ser rápido.

set -uo pipefail
DIR_TESTS="$(cd "$(dirname "$0")" && pwd)"
HOOK="$DIR_TESTS/../comandos-destructivos.sh"
T="$(mktemp -d)"
trap 'rm -rf "$T" "/tmp/claude-$UID/s/r4-prueba-$$"' EXIT
TIEMPOS="$T/tiempos"; : >"$TIEMPOS"

printf '\n══ comandos-destructivos (casos) ══\n'
CORRER_SOLO_CASOS=1 CORRER_TIEMPOS="$TIEMPOS" bash "$DIR_TESTS/correr.sh" comandos-destructivos | sed -n '/══ comandos-destructivos ══/,/pasan,/p' | tail -n +2
rc_casos="${PIPESTATUS[0]}"

printf '\n══ comandos-destructivos (con estado) ══\n'
p=0; f=0
nuevo_repo() { # <dir>
  mkdir -p "$1" && git -C "$1" init -q && printf 'a\n' >"$1/versionado.txt" \
    && git -C "$1" add -A && git -C "$1" -c user.name=t -c user.email=t@t commit -qm base
}
# caso <esperado> <desc> <cwd> <comando> [hook] [PATH]
caso() {
  local esp="$1" desc="$2" cwd="$3" cmd="$4" hook="${5:-$HOOK}" ruta="${6:-$PATH}" t0 real
  t0=$(date +%s%N)
  real=$(jq -nc --arg c "$cmd" --arg d "$cwd" '{tool_input:{command:$c},cwd:$d}' \
    | PATH="$ruta" bash "$hook" >/dev/null 2>"$T/err"; echo $?)
  echo $((($(date +%s%N) - t0) / 1000000)) >>"$TIEMPOS"
  if [ "$real" = "$esp" ]; then p=$((p + 1)); else
    f=$((f + 1)); printf '  ❌ exit=%s esp=%s  %s\n     %s\n     %s\n' "$real" "$esp" "$desc" "$cmd" "$(head -1 "$T/err")"
  fi
}
# crudo <esperado> <desc> <payload>: stdin tal cual, sin armar JSON.
crudo() {
  local real
  real=$(printf '%s' "$3" | bash "$HOOK" >/dev/null 2>&1; echo $?)
  if [ "$real" = "$1" ]; then p=$((p + 1)); else f=$((f + 1)); printf '  ❌ exit=%s esp=%s  %s\n' "$real" "$1" "$2"; fi
}
mensaje_dice() { # <desc> <texto>
  if grep -q -- "$2" "$T/err"; then p=$((p + 1)); else f=$((f + 1)); printf '  ❌ el mensaje no dice "%s" (%s)\n' "$2" "$1"; fi
}

# ── reset --hard según el estado del repo ──
SUCIO="$T/sucio"; nuevo_repo "$SUCIO"; printf 'b\n' >>"$SUCIO/versionado.txt"
LIMPIO="$T/limpio"; nuevo_repo "$LIMPIO"; printf 'x\n' >"$LIMPIO/sin-versionar.txt"
caso 2 "reset --hard con un versionado modificado" "$SUCIO" "git reset --hard"
mensaje_dice "reset sucio" "sin commitear"
caso 2 "reset --hard con -C desde otro cwd" "$T" "git -C $SUCIO reset --hard HEAD"
caso 2 "cd al repo sucio y reset" "$T" "cd $SUCIO && git reset --hard"
caso 0 "stash y luego reset en el repo sucio" "$SUCIO" "git stash && git reset --hard"
caso 0 "sólo archivos sin versionar" "$LIMPIO" "git reset --hard"
caso 0 "reset sin --hard en el repo sucio" "$SUCIO" "git reset HEAD versionado.txt"
caso 2 "-C a un directorio que no existe" "$T" "git -C $T/no-existe reset --hard"
mensaje_dice "-C inexistente" "git -C <ruta> reset --hard"
caso 2 "reset --hard fuera de un repo" "$T" "git reset --hard"
caso 2 "cd a variable y reset" "$T" 'cd "$X" && git reset --hard'

# ── worktree real ──
PRINCIPAL="$T/principal"; nuevo_repo "$PRINCIPAL"
git -C "$PRINCIPAL" worktree add -q "$PRINCIPAL/.claude/worktrees/feat-x" -b feat-x 2>/dev/null
caso 0 "rm del worktree desde el principal" "$PRINCIPAL" "rm -rf .claude/worktrees/feat-x"
caso 0 "rm del worktree por ruta absoluta" "$T" "rm -rf $PRINCIPAL/.claude/worktrees/feat-x"
caso 2 "rm del checkout principal" "$T" "rm -rf $PRINCIPAL"
caso 0 "git clean -fdx dentro del worktree" "$PRINCIPAL/.claude/worktrees/feat-x" "git clean -fdx"
caso 2 "git clean -fdx en un subdirectorio del principal" "$PRINCIPAL/.claude" "git clean -fdx"
caso 0 "glob de worktrees" "$PRINCIPAL" "rm -rf .claude/worktrees/*"

# ── R4: un clon de medición en el scratchpad de la sesión no es un checkout
#    principal; uno real, o un worktree con cambios, sí se protege ──
SESION="/tmp/claude-$UID/s/r4-prueba-$$"
ESCRATCH="$SESION/scratchpad"
nuevo_repo "$ESCRATCH/clone"
nuevo_repo "$SESION/fuera/clone"
nuevo_repo "$T/real"
caso 0 "clon con .git en el scratchpad de la sesión" "$T" "rm -rf $ESCRATCH/clone"
caso 0 "clon en el scratchpad, ruta relativa desde el scratchpad" "$ESCRATCH" "rm -rf clone"
caso 2 "clon con .git en la sesión pero fuera del scratchpad" "$T" "rm -rf $SESION/fuera/clone"
caso 2 "checkout real alcanzado con .. desde el scratchpad" "$T" "rm -rf $ESCRATCH/../../../../../$T/real"
caso 2 "checkout real por ruta absoluta" "$T" "rm -rf $T/real"
# La exención es la ruta exacta /tmp/claude-<uid>/s/<id>/scratchpad/, con los
# enlaces resueltos: ni un symlink del scratchpad a un checkout real, ni un `..`
# tras un symlink, ni el /tmp/claude-* de otro usuario la abren.
OTRO="/tmp/claude-$((UID + 1000))-r4-$$"
trap 'rm -rf "$T" "/tmp/claude-$UID/s/r4-prueba-$$" "$OTRO"' EXIT
nuevo_repo "$ESCRATCH/clon2"
nuevo_repo "$T/dir/clon2"
nuevo_repo "$OTRO/s/x/scratchpad/clone"
ln -s "$T/real" "$ESCRATCH/enlace-al-real"
ln -s "$T/dir" "$ESCRATCH/enlace-a-dir"
caso 2 "symlink del scratchpad que apunta a un checkout real" "$T" "rm -rf $ESCRATCH/enlace-al-real"
caso 2 "symlink del scratchpad, ruta relativa" "$ESCRATCH" "rm -rf enlace-al-real"
caso 2 ".. tras un symlink del scratchpad llega a un checkout real" "$T" "rm -rf $ESCRATCH/enlace-a-dir/../clon2"
caso 2 "cd con .. tras un symlink y rm relativo" "$ESCRATCH" "cd enlace-a-dir/.. && rm -rf clon2"
caso 2 "otro /tmp/claude-* no es el scratchpad de la sesión" "$T" "rm -rf $OTRO/s/x/scratchpad/clone"
caso 0 "clon en el scratchpad, otro nombre" "$T" "rm -rf $ESCRATCH/clon2"
# unlink sólo quita el enlace (el checkout real al que apunta no se toca), pero
# la exención vale sólo dentro del scratchpad de la sesión.
caso 0 "unlink de un symlink a un checkout real" "$T" "unlink $ESCRATCH/enlace-al-real"
caso 0 "unlink relativo de un symlink a un checkout real" "$ESCRATCH" "unlink enlace-al-real"
caso 2 "unlink de /etc/localtime" "$T" "unlink /etc/localtime"
caso 2 "sudo unlink de /etc/localtime" "$T" "sudo unlink /etc/localtime"
caso 2 "unlink de /usr/bin/python3" "$T" "unlink /usr/bin/python3"

# ── lib ausente o truncada (en una copia: renombrar la real rompería los
#    hooks de las sesiones abiertas) ──
mkdir -p "$T/sin-lib/lib" "$T/lib-rota/lib"
cp "$HOOK" "$T/sin-lib/"; cp "$DIR_TESTS/../lib/normalizar-comando.sh" "$T/sin-lib/lib/normalizar-comando.sh.renombrado"
cp "$HOOK" "$T/lib-rota/"; head -c 400 "$DIR_TESTS/../lib/normalizar-comando.sh" >"$T/lib-rota/lib/normalizar-comando.sh"
caso 2 "sin la lib, un rm peligroso" "$T" "rm -rf ~" "$T/sin-lib/comandos-destructivos.sh"
mensaje_dice "sin lib" "normalizar-comando.sh"
caso 2 "sin la lib falla cerrado en todo" "$T" "ls" "$T/sin-lib/comandos-destructivos.sh"
caso 2 "lib truncada (el source sale 0 sin las funciones)" "$T" "rm -rf ~" "$T/lib-rota/comandos-destructivos.sh"

# ── git colgado: un git falso que duerme 10 s ──
mkdir -p "$T/git-lento"
printf '#!/usr/bin/env bash\nsleep 10\n' >"$T/git-lento/git"; chmod +x "$T/git-lento/git"
t0=$(date +%s%N)
caso 0 "git colgado sin destino peligroso: no bloquea" "$LIMPIO" "git reset --hard" "$HOOK" "$T/git-lento:$PATH"
ms=$((($(date +%s%N) - t0) / 1000000))
if [ "$ms" -lt 3500 ]; then p=$((p + 1)); else f=$((f + 1)); printf '  ❌ con git colgado tardó %s ms (>= 5000)\n' "$ms"; fi
printf '  git colgado: respondió en %s ms\n' "$ms"
caso 2 "git colgado con destino peligroso" "$LIMPIO" "git reset --hard; ls ~" "$HOOK" "$T/git-lento:$PATH"

# ── alias de git: la expansión se analiza como el comando que es ──
ALIAS="$T/alias"; nuevo_repo "$ALIAS"; printf 'b\n' >>"$ALIAS/versionado.txt"
git -C "$ALIAS" config alias.deshacer 'reset --hard'
git -C "$ALIAS" config alias.empuja '!git push --force origin main'
git -C "$ALIAS" config alias.salta 'commit --no-verify'
git -C "$ALIAS" config alias.borra '!rm -rf ~'
git -C "$ALIAS" config alias.ll 'log --oneline'
git -C "$ALIAS" config alias.tree 'reset --hard'
git -C "$ALIAS" config alias.store '!git push --force origin main'
caso 2 "alias definido: reset --hard en repo sucio" "$ALIAS" "git deshacer"
caso 2 "alias definido por -C desde otro cwd" "$T" "git -C $ALIAS deshacer"
caso 2 "alias de shell con push --force" "$ALIAS" "git empuja"
caso 2 "alias definido con --no-verify" "$ALIAS" "git salta -m x"
caso 2 "alias de shell que borra el home" "$ALIAS" "git borra"
caso 0 "alias definido inofensivo" "$ALIAS" "git ll -3"
caso 0 "orden externa que no es alias" "$ALIAS" "git lfs ls-files"
caso 0 "builtin en repo desconocido no consulta alias" "$T" 'git -C "$V" status'
caso 2 "orden desconocida en repo desconocido: falla cerrado" "$T" 'git -C "$V" deshacer'
t0=$(date +%s%N)
caso 2 "git colgado al resolver un alias: falla cerrado" "$ALIAS" "git deshacer" "$HOOK" "$T/git-lento:$PATH"
ms=$((($(date +%s%N) - t0) / 1000000))
if [ "$ms" -lt 4500 ]; then p=$((p + 1)); else f=$((f + 1)); printf '  ❌ alias con git colgado tardó %s ms (>= 4500)\n' "$ms"; fi
caso 2 "git colgado: no lista sus builtins, falla cerrado" "$LIMPIO" "git status" "$HOOK" "$T/git-lento:$PATH"
caso 0 "git colgado: una orden que el hook evalúa no consulta la lista" "$LIMPIO" "git commit -m x" "$HOOK" "$T/git-lento:$PATH"
GIT_FALLA="$T/git-falla"; mkdir -p "$GIT_FALLA"; printf '#!/usr/bin/env bash\nexit 129\n' >"$GIT_FALLA/git"; chmod +x "$GIT_FALLA/git"
caso 2 "git falla al listar builtins: falla cerrado" "$LIMPIO" "git status" "$HOOK" "$GIT_FALLA:$PATH"
caso 2 "tree con alias definido en el repo" "$ALIAS" "git tree"
caso 2 "store con alias definido en el repo" "$ALIAS" "git store"

# ── sin jq: un PATH con enlaces a todo /usr/bin y /bin menos jq ──
SIN_JQ="$T/sin-jq"; mkdir -p "$SIN_JQ"
for b in /usr/bin/* /bin/*; do
  nombre="${b##*/}"
  [ "$nombre" = jq ] || [ -e "$SIN_JQ/$nombre" ] || ln -s "$b" "$SIN_JQ/$nombre" 2>/dev/null
done
if PATH="$SIN_JQ" command -v jq >/dev/null 2>&1; then
  printf '  ⚠️  hay jq en %s: los casos sin jq no prueban nada\n' "$SIN_JQ"; f=$((f + 1))
else
  caso 2 "sin jq, rm del home" "$T" "rm -rf ~" "$HOOK" "$SIN_JQ"
  caso 0 "sin jq, echo que nombra" "$T" 'echo "rm -rf /"' "$HOOK" "$SIN_JQ"
  caso 0 "sin jq, rm de un build" "$T" "rm -rf dist" "$HOOK" "$SIN_JQ"
fi

# ── entrada que no es un Bash analizable ──
crudo 0 "JSON roto" '{"tool_input":{"command":"rm -rf /"'
crudo 0 "sin tool_input.command" '{"tool_input":{"file_path":"/x"},"cwd":"/tmp"}'
crudo 0 "command no es string" '{"tool_input":{"command":["rm","-rf","/"]},"cwd":"/tmp"}'
crudo 0 "stdin vacío" ''

# ── saltos de línea reales y heredocs ──
NL='
'
caso 2 "rm tras un salto de línea" "$T" "echo hola${NL}rm -rf ~"
caso 2 "heredoc dirigido a bash" "$T" "bash <<'EOF'${NL}rm -rf ~${NL}EOF"
caso 0 "heredoc que escribe un archivo" "$T" "cat > $T/nota.md <<'EOF'${NL}rm -rf ~${NL}EOF"
caso 2 "rm después del heredoc que escribe" "$T" "cat > $T/nota.md <<'EOF'${NL}x${NL}EOF${NL}rm -rf ~"
caso 2 "continuación de línea" "$T" "rm -rf \\${NL}~"

# ── el parseo no resuelve: bloquea sólo con orden + destino peligroso ──
caso 2 "comillas sin cerrar con rm y /" "$T" 'rm -rf "/'
caso 0 "comillas sin cerrar sin orden destructiva" "$T" 'echo "hola'
caso 0 "comillas sin cerrar con rm de un build" "$T" 'rm -rf "dist'
caso 2 "cd a un directorio inexistente y ." "$T" "cd $T/no-existe && rm -rf ."
caso 0 "cd a un directorio inexistente y ruta concreta" "$T" "cd $T/no-existe && rm -rf dist"

# ── hallazgos del detractor con saltos de línea o estado ──
caso 2 "heredoc sin comillas ejecuta \$(…)" "$T" "cat <<EOF${NL}\$(rm -rf ~)${NL}EOF"
caso 2 "heredoc de commit con backtick" "$T" "git commit -F - <<EOF${NL}\`rm -rf ~\`${NL}EOF"
caso 0 "heredoc citado no ejecuta \$(…)" "$T" "cat <<'EOF'${NL}\$(rm -rf ~)${NL}EOF"
caso 2 "sudo bash con heredoc" "$T" "sudo bash <<'EOF'${NL}rm -rf ~${NL}EOF"
caso 2 "heredoc entubado a bash" "$T" "cat <<'EOF' | bash${NL}rm -rf ~${NL}EOF"
caso 2 "here-string y rm en otra línea" "$T" "grep x <<< hello${NL}rm -rf ~"
caso 0 "python con comilla impar en el cuerpo" "$T" "python3 - <<'PY'${NL}def f():${NL}    '''Don't rm files.'''${NL}    return 1${NL}PY"
caso 0 "notas que nombran rm y luego python" "$T" "cat > $T/notas.md <<'EOF'${NL}rm -rf ~/DESARROLLO${NL}EOF${NL}python3 - <<'PY'${NL}print(1)${NL}PY"
caso 0 "commit con heredoc en \$(…) y comilla" "$T" "git commit -m \"\$(cat <<'EOF'${NL}fix: don't rm -rf ~${NL}EOF${NL})\""
caso 0 "gh pr create con cuerpo que nombra rm" "$T" "gh pr create --title x --body \"\$(cat <<'EOF'${NL}Quita el rm -rf / del script${NL}EOF${NL})\""
caso 2 "reset --h abreviado" "$SUCIO" "git reset --h"
caso 2 "stash, pop y reset" "$SUCIO" "git stash && git stash pop && git reset --hard"
caso 2 "stash de una ruta y reset" "$SUCIO" "git stash push -- versionado.txt && git reset --hard"
caso 2 "stash --staged y reset" "$SUCIO" "git stash --staged; git reset --hard"
caso 2 "stash con || y reset" "$SUCIO" "git stash -q || true; git reset --hard"
caso 0 "stash -u y reset" "$SUCIO" "git stash -u && git reset --hard"

# ── ronda 2 del detractor: shells que leen stdin, aritmética, hooksPath del repo ──
caso 2 "bash -s con heredoc" "$T" "bash -s -- foo <<'EOF'${NL}rm -rf ~${NL}EOF"
caso 2 "bash /dev/stdin con heredoc" "$T" "bash /dev/stdin <<'EOF'${NL}rm -rf ~${NL}EOF"
caso 2 "source /dev/stdin con heredoc" "$T" "source /dev/stdin <<'EOF'${NL}rm -rf ~${NL}EOF"
caso 2 ". /dev/stdin con heredoc" "$T" ". /dev/stdin <<'EOF'${NL}rm -rf ~${NL}EOF"
caso 2 "bash < <(cat <<EOF)" "$T" "bash < <(cat <<'EOF'${NL}rm -rf ~${NL}EOF${NL})"
caso 0 "cat < <(cat <<EOF) no ejecuta" "$T" "cat < <(cat <<'EOF'${NL}rm -rf ~${NL}EOF${NL})"
caso 2 "(( << )) en varias líneas y rm" "$T" "(( x = 1 << 2 ))${NL}rm -rf ~"
HUSKY_REPO="$T/con-husky"; nuevo_repo "$HUSKY_REPO" && mkdir -p "$HUSKY_REPO/.husky"
caso 0 "git config --local core.hooksPath .husky" "$HUSKY_REPO" "git config --local core.hooksPath .husky"
caso 0 "-c core.hooksPath=.husky en el repo" "$HUSKY_REPO" "git -c core.hooksPath=.husky commit -m x"
caso 2 "core.hooksPath a un dir que no existe" "$HUSKY_REPO" "git config core.hooksPath .vacio"
caso 2 "core.hooksPath con .." "$HUSKY_REPO" "git config core.hooksPath ../.husky"
caso 2 "core.hooksPath /dev/null" "$HUSKY_REPO" "git config core.hooksPath /dev/null"

# ── comandos grandes: el hook responde antes de los 5 s ──
grande() { # <esperado> <desc> <comando>
  local t0 ms
  t0=$(date +%s%N); caso "$1" "$2" "$T" "$3"; ms=$((($(date +%s%N) - t0) / 1000000))
  if [ "$ms" -lt 3500 ]; then p=$((p + 1)); else f=$((f + 1)); printf '  ❌ %s tardó %s ms\n' "$2" "$ms"; fi
  printf '  %s: %s ms\n' "$2" "$ms"
}
relleno=""; for ((k = 0; k < 600; k++)); do relleno="${relleno}x$k=\"\$(git rev-parse HEAD~$k)\"${NL}"; done
grande 2 "600 sustituciones y luego rm del home" "${relleno}y=\"\$(rm -rf ~)\""
py=""; for ((k = 0; k < 2500; k++)); do py="${py}print('linea $k de un script largo')${NL}"; done
grande 2 "heredoc python de 2500 líneas y luego rm del home" "python3 - <<'PY'${NL}${py}PY${NL}rm -rf ~"
grande 0 "heredoc python de 2500 líneas sin rm" "python3 - <<'PY'${NL}${py}PY"
lineas=""; for ((k = 0; k < 1500; k++)); do lineas="${lineas}echo paso $k && git status --short dist${NL}"; done
grande 0 "1500 líneas de shell normal" "$lineas"
grande 2 "más de 4000 palabras y push forzado" "${lineas}git push --force origin main"
grande 2 "más de 4000 palabras y --no-verify" "${lineas}git commit --no-verify -m x"
grande 2 "más de 4000 palabras y git clean -fdx" "${lineas}git clean -fdx"
grande 2 "más de 4000 palabras y rm -rf ." "${lineas}rm -rf ."
grande 0 "más de 4000 palabras sin orden peligrosa" "${lineas}git push origin feat/x"
cien=""; while [ "${#cien}" -le 100000 ]; do cien="${cien}${lineas}"; done
grande 2 "más de 100 KB y push forzado" "${cien}git push -f origin main"
grande 0 "más de 100 KB sin orden peligrosa" "${cien}"
globs=""; for ((k = 0; k < 1500; k++)); do globs="${globs} dist/a$k-*.map"; done
grande 2 "rm con 1500 globs: vence el plazo y lo juzga el respaldo (rm con *)" "rm -f$globs"

printf '  %s pasan, %s fallan\n' "$p" "$f"

# ── tiempos ──
n=$(wc -l <"$TIEMPOS")
p95=$(sort -n "$TIEMPOS" | awk -v n="$n" 'NR == int((n * 95 + 99) / 100) { print; exit }')
max=$(sort -n "$TIEMPOS" | tail -1)
printf '  tiempo del hook en %s casos: p95 %s ms, máximo %s ms (incluye el de git colgado)\n' "$n" "$p95" "$max"

[ "$rc_casos" = 0 ] && [ "$f" = 0 ]
