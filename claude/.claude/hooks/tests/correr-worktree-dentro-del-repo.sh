#!/usr/bin/env bash
# Pruebas de worktree-dentro-del-repo.sh: el destino se resuelve como lo haría
# el shell (cd, variables, git -C, for) contra el repo real del comando.
#
#   uso:  bash ~/.claude/hooks/tests/correr-worktree-dentro-del-repo.sh

set -uo pipefail
DIR_TESTS="$(cd "$(dirname "$0")" && pwd)"
HOOK="$DIR_TESTS/../worktree-dentro-del-repo.sh"
command -v jq >/dev/null 2>&1 || { echo "  (sin jq: se omite)"; exit 0; }
. "$DIR_TESTS/lib-desenlaces.sh"
T="$(mktemp -d)"; trap 'rm -rf "$T" "$_DL_T"' EXIT
T="$(realpath "$T")"
printf '\n══ worktree-dentro-del-repo ══\n'
p=0; f=0

# PLAT y DOT adoptaron .claude/worktrees; LIBRE no.
for r in PLAT DOT LIBRE; do
  git init -q "$T/$r" && git -C "$T/$r" -c user.name=t -c user.email=t@t commit -q --allow-empty -m x
done
mkdir -p "$T/PLAT/.claude/worktrees" "$T/DOT/.claude/worktrees" "$T/PLAT/infra/envs/staging" "$T/fuera"
export HOME="$T"   # ~/DOT es el repo DOT

caso() { # <exit esperado> <desc> <cwd> <comando>
  local rc
  jq -nc --arg c "$4" --arg w "$3" '{tool_name:"Bash",tool_input:{command:$c},cwd:$w}' \
    | bash "$HOOK" >/dev/null 2>&1
  rc=$?
  if [ "$rc" = "$1" ]; then p=$((p + 1)); else f=$((f + 1)); printf '  ❌ exit=%s esp=%s  %s\n' "$rc" "$1" "$2"; fi
}
P="$T/PLAT"

# Lo útil sigue bloqueando.
caso 2 "junto al repo" "$P" "git worktree add -q ../PLAT-wt -b x origin/main"
caso 2 "en /tmp" "$P" "git worktree add -q -b x /tmp/wt-x origin/main"
caso 2 "otra carpeta del repo" "$P" "git worktree add -q .worktrees/x -b x"
caso 2 "cd a otro repo y junto a él" "$P" "cd ~/DOT && git fetch -q origin && git worktree add -q -b x ../DOT-x origin/main"
caso 2 "variable que apunta afuera" "$P" "WT=$T/fuera/wt; git -C $P worktree add --detach \$WT origin/x"
caso 2 "variable con prefijo afuera y resto desconocido" "$P" "S=$T/fuera; git worktree add -q --detach \$S/\$(date +%s) origin/main"
caso 2 "move hacia afuera" "$P" "git worktree move .claude/worktrees/a ../a"
caso 2 "git -C relativo desde un cd" "$T" "cd PLAT && git -C . worktree add ../x"

# Falsos positivos medidos: el destino real está dentro.
caso 0 "cwd en un subdirectorio, cd al repo y ruta relativa" "$P/infra/envs/staging" "cd $P && git worktree add -q .claude/worktrees/x -b x origin/main"
caso 0 "cwd vacío, cd al repo" "" "cd $P && git worktree add .claude/worktrees/x -b x origin/main 2>&1 | tail -1"
caso 0 "variable absoluta dentro" "$P" "W=$P/.claude/worktrees/x; git worktree add -q \$W -b x"
caso 0 "variable en otra línea" "$P" $'cd '"$P"$'\nW='"$P"$'/.claude/worktrees/x\ngit worktree add -q $W -b x'
caso 0 "R y W encadenadas" "$P/infra" "R=$P; W=\$R/.claude/worktrees; cd \$R && git worktree add -q -b a \$W/a origin/main && git worktree add -q -b b \$W/b origin/main"
caso 0 "W relativa" "$P" "W=.claude/worktrees && git worktree add \$W/rb x 2>&1 | tail -1"
caso 0 "for con \$(…) bajo .claude/worktrees" "$P" "for b in fix/a fix/b; do d=.claude/worktrees/\$(echo \$b | tr / -); git worktree add -q -b \$b \$d origin/main; done"
caso 0 "for con variable y \${b##*/}" "$P" "for b in docs/a refactor/b; do w=.claude/worktrees/push-\${b##*/}; git worktree add -q \$w \$b; done"
caso 0 "git -C al repo con ruta absoluta en variable" "$P/infra" "W=$P/.claude/worktrees/x; git -C $P fetch -q origin main && git -C $P worktree add -q \$W -b x origin/main"
caso 0 "el worktree de otro repo, en ese repo" "$P" "cd ~/DOT && git worktree add -q ~/DOT/.claude/worktrees/x -b x origin/main"
caso 0 "export" "$P" "export W=$P/.claude/worktrees/x && git worktree add \$W"
caso 0 "repo sin la convención" "$T/LIBRE" "git worktree add ../LIBRE-x"
caso 0 "fuera de un repo" "$T/fuera" "git worktree add ../x"
caso 0 "un mensaje de commit que nombra el patrón" "$P" "git commit -m 'git worktree add ../x'"
caso 0 "variable desconocida sin prefijo" "$P" "git worktree add \$DESCONOCIDA/x"
caso 0 "list no es add" "$P" "git worktree list"

printf '  %s pasan, %s fallan\n' "$p" "$f"
desenlaces_abierto "worktree-dentro-del-repo" "$HOOK" "" "$(jq -nc --arg c "git worktree add ../x" --arg w "$P" '{tool_input:{command:$c},cwd:$w}')"
printf '  total: %s pasan, %s fallan\n' "$((p + DP))" "$((f + DF))"
[ "$((f + DF))" -eq 0 ]
