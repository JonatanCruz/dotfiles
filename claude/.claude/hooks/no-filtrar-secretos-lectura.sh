#!/usr/bin/env bash
# PreToolUse (matcher: Read|Grep|NotebookRead). BLOQUEA (exit 2) que una herramienta
# de lectura vuelque el CONTENIDO de un secreto: archivos .env, llaves de ~/.ssh,
# ~/.aws/credentials, ~/.gnupg, secrets.zsh, .credentials.json, llaves .pem/.key y
# archivos de datos con credential o password en el nombre. Sin distinguir mayúsculas.
# Registrado también en Write|Edit|MultiEdit|NotebookEdit: con las MISMAS
# expresiones bloquea que se ESCRIBA en esos archivos (reemplaza a la regla
# `ask: Edit(//**/.env*)`, que en bypassPermissions era un prompt). La ruta viene
# en file_path (Write, Edit, MultiEdit) o notebook_path (NotebookEdit).
#
# Es la contraparte de no-filtrar-secretos.sh (Bash). Reemplaza a la regla
# `deny: Read(//**/.env*)`, que también bloqueaba USAR la credencial desde Bash
# (bin/con-env) y hasta un `ls -l`. Aquí se vigila el valor, no el uso.
# Las plantillas (.env.example/.sample/.template/.dist) y las llaves públicas no
# son secretos.
#
#   stdin: JSON { tool_input: { file_path | path | notebook_path } } · 0 = permitir · 2 = bloquear

set -uo pipefail

payload="$(cat 2>/dev/null || true)"
[ -n "${payload//[[:space:]]/}" ] || exit 0

SECRETO='(^|/)\.env[^/]*$|(^|/)\.ssh(/|$)|\.aws/credentials$|(^|/)\.gnupg(/|$)|secrets\.zsh$|\.credentials\.json$|\.(pem|key)$|(credential|password)[^/]*\.(json|ya?ml|txt|csv|ini|cfg)$'
NO_SECRETO='\.pub$|\.env\.(example|sample|template|dist)$'

# Las rutas se comparan sin distinguir mayúsculas: `${v,,}` no existe en bash 3.2 y un
# `tr` abriría un proceso por ruta.
shopt -s nocasematch || {
  echo "BLOQUEADO (no-filtrar-secretos-lectura): no se pudo activar la comparación sin mayúsculas." >&2
  exit 2
}

if ! command -v jq >/dev/null 2>&1; then
  # Sin jq no se puede saber qué ruta se lee: falla cerrado si el payload nombra
  # algo parecido a un secreto, sin anclar al final de la cadena.
  if printf '%s' "$payload" | grep -qiE '\.env|\.ssh|\.aws/credentials|\.gnupg|secrets\.zsh|credential|password|\.(pem|key)\b'; then
    echo "BLOQUEADO (no-filtrar-secretos-lectura): sin jq y el payload nombra un secreto." >&2
    exit 2
  fi
  exit 0
fi

rutas="$(printf '%s' "$payload" | jq -r '.tool_input | [.file_path, .path, .notebook_path] | map(select(. != null)) | .[]' 2>/dev/null || true)"

# Grep busca dentro de un directorio: un `glob` que alcance un secreto lo leería
# aunque la ruta sea inocente. Se bloquea si el glob nombra uno o es tan abierto
# que incluye archivos ocultos.
glob="$(printf '%s' "$payload" | jq -r '.tool_input.glob // empty' 2>/dev/null || true)"
# No se adivina si un glob es seguro mirando su texto: se expande igual que lo haría
# la búsqueda (incluidos ocultos e ignorados) y cada archivo resultante pasa por la
# misma comprobación de ruta.
# Además, como respaldo, un glob que nombra un secreto, apunta a ocultos o trae
# espacios/comas (varios patrones) se bloquea sin expandir. Todo falla cerrado.
bloquear_glob() {
  echo "BLOQUEADO (no-filtrar-secretos-lectura): el glob \`$glob\` $1" >&2
  exit 2
}
if [ -n "$glob" ]; then
  if printf '%s' "$glob" | grep -qiE 'env|ssh|gnupg|aws|secret|credential|(^|/)\.|[][{}]|[[:space:],]'; then
    bloquear_glob "puede alcanzar un archivo con secretos."
  fi
  command -v rg >/dev/null 2>&1 || bloquear_glob "no se puede expandir: falta rg."
  base="$(printf '%s' "$payload" | jq -r '.cwd // empty' 2>/dev/null || true)"
  raiz="$(printf '%s' "$payload" | jq -r '.tool_input.path // empty' 2>/dev/null || true)"
  [ -n "$raiz" ] || raiz="${base:-}"
  case "$raiz" in
    /*) ;;
    "~"*) raiz="$HOME${raiz#\~}" ;;
    *) [ -n "$base" ] || bloquear_glob "no se pudo resolver el directorio base."; raiz="$base/$raiz" ;;
  esac
  [ -e "$raiz" ] || bloquear_glob "apunta a un directorio que no existe."
  # Sin tope: se revisa cada archivo. Un error de rg (código > 1) bloquea.
  expandidos="$(rg --files --hidden --no-ignore -g "$glob" -- "$raiz" 2>/dev/null)"
  rc=$?
  [ "$rc" -le 1 ] || bloquear_glob "no se pudo expandir (rg salió con $rc)."
  while IFS= read -r ruta; do
    [ -n "$ruta" ] || continue
    [[ "$ruta" =~ $NO_SECRETO ]] && continue
    [[ "$ruta" =~ $SECRETO ]] && bloquear_glob "alcanza un archivo con secretos."
  done <<<"$expandidos"
fi

herramienta="$(printf '%s' "$payload" | jq -r '.tool_name // empty' 2>/dev/null || true)"
while IFS= read -r ruta; do
  [ -n "$ruta" ] || continue
  [[ "$ruta" =~ $NO_SECRETO ]] && continue
  if [[ "$ruta" =~ $SECRETO ]]; then
    case "$herramienta" in
      Write | Edit | MultiEdit | NotebookEdit)
        cat >&2 <<EOF
BLOQUEADO (no-filtrar-secretos-lectura): $ruta contiene secretos y no se escribe
desde aquí ($herramienta). Si hace falta una variable nueva, agrégala a la
plantilla (.env.example) y pídele al dueño que ponga el valor.
EOF
        exit 2 ;;
    esac
    cat >&2 <<EOF
BLOQUEADO (no-filtrar-secretos-lectura): $ruta contiene secretos.
Su valor no se vuelca al contexto. Para USAR una credencial de un .env, pásala al
cliente con ~/.claude/hooks/bin/con-env (ver no-filtrar-secretos.sh).
EOF
    exit 2
  fi
done <<<"$rutas"
exit 0
