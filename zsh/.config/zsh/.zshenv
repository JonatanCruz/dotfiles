# ==============================================================================
# $ZDOTDIR/.zshenv - Entorno de todas las shells
# ==============================================================================
# Lo carga zsh directamente cuando ZDOTDIR viene heredado, o ~/.zshenv con
# `source` cuando no. Sólo entorno: nada que imprima ni que dependa de una TTY.

# Shims de mise para las shells no interactivas (scripts, IDE, agentes, servidores
# MCP): `mise activate` sólo actualiza el PATH desde el hook del prompt, que ahí no
# corre. En la shell interactiva, `mise activate` (config/environment.zsh) pone
# los binarios reales por delante de los shims.
# https://mise.jdx.dev/dev-tools/shims.html
_mise_shims="${MISE_DATA_DIR:-${XDG_DATA_HOME:-$HOME/.local/share}/mise}/shims"
# `typeset -U`: un zsh anidado no repite la ruta en el PATH.
typeset -U path
[[ -d "$_mise_shims" ]] && path=("$_mise_shims" $path)
unset _mise_shims
