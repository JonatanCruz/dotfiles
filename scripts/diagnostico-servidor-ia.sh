#!/usr/bin/env bash
# ==============================================================================
# DIAGNÓSTICO DE SERVIDOR PARA DESARROLLO CON IA (Linux)
# ==============================================================================
# Revisa si el servidor puede correr agentes de código (Claude Code, OpenCode) con
# el sandbox del sistema operativo y escribe un informe en texto plano.
#
# Se corre como el usuario de desarrollo, NO con `sudo bash`: así ve sus
# herramientas (mise, brew, claude). Pide sudo sólo para las comprobaciones y
# arreglos que lo necesitan.
#
# Uso:
#   scripts/diagnostico-servidor-ia.sh                 # diagnóstico
#   scripts/diagnostico-servidor-ia.sh --arreglar      # además aplica arreglos de root
#   scripts/diagnostico-servidor-ia.sh -o <archivo>    # informe en otra ruta
#
# Salida: 0 sin fallas · 1 con al menos una falla. Nunca imprime secretos: de las
# credenciales sólo informa si existen y sus permisos.
# ==============================================================================

# shellcheck source=scripts/lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
set +e  # cada comprobación maneja su propio error; una falla no corta el informe

ARREGLAR=false
INFORME="$HOME/diagnostico-ia-$(hostname -s)-$(date +%F).txt"

while [[ $# -gt 0 ]]; do
    case "$1" in
        --arreglar) ARREGLAR=true ;;
        -o) INFORME="$2"; shift ;;
        -h|--help) sed -n '2,19p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) echo "Opción desconocida: $1" >&2; exit 2 ;;
    esac
    shift
done

if [[ $EUID -eq 0 ]]; then
    echo "Córrelo como tu usuario, no como root: pide sudo cuando lo necesita." >&2
    exit 2
fi
if ! is_linux; then
    echo "Este diagnóstico es para Linux (sandbox con bubblewrap)." >&2
    exit 2
fi

OK=0; AVISOS=0; FALLAS=0
ACCIONES=()

ok()     { echo "  [OK]     $1"; ((++OK)); }
aviso()  { echo "  [AVISO]  $1"; ((++AVISOS)); [[ -n "${2:-}" ]] && ACCIONES+=("AVISO: $2"); }
falla()  { echo "  [FALLA]  $1"; ((++FALLAS)); [[ -n "${2:-}" ]] && ACCIONES+=("FALLA: $2"); }
info()   { echo "  [INFO]   $1"; }
seccion(){ printf '\n== %s ==\n' "$1"; }

# sudo una sola vez; sin él, las comprobaciones de root quedan como no verificables
SUDO_OK=false
pedir_sudo() {
    $SUDO_OK && return 0
    if sudo -v 2>/dev/null; then SUDO_OK=true; else return 1; fi
}

PERFIL_BWRAP=/etc/apparmor.d/bwrap
# Contenido de https://code.claude.com/docs/en/sandboxing (Ubuntu 24.04+)
PERFIL_BWRAP_CONTENIDO='abi <abi/4.0>,
include <tunables/global>

profile bwrap /usr/bin/bwrap flags=(unconfined) {
  userns,
  include if exists <local/bwrap>
}'
SYSCTL_DEV=/etc/sysctl.d/60-desarrollo-ia.conf
INOTIFY_INSTANCIAS_MIN=512
INOTIFY_WATCHES_MIN=524288

bwrap_funciona() { bwrap --ro-bind / / --unshare-net true >/dev/null 2>&1; }

# ------------------------------------------------------------------------------
diagnosticar() {
    seccion "Recursos"
    local ram_gb swap_total swap_usado disco_libre
    ram_gb=$(awk '/MemTotal/{printf "%d", $2/1048576}' /proc/meminfo)
    info "CPU: $(nproc) núcleos · RAM: ${ram_gb} GiB"
    if (( ram_gb >= 16 )); then ok "RAM suficiente para varias sesiones de agentes"
    else aviso "RAM de ${ram_gb} GiB: cada sesión de agente con sus MCP ocupa ~1-2 GiB" "más RAM o menos sesiones simultáneas"; fi
    swap_total=$(awk '/SwapTotal/{print $2}' /proc/meminfo)
    swap_usado=$(( swap_total - $(awk '/SwapFree/{print $2}' /proc/meminfo) ))
    if (( swap_total > 0 && swap_usado * 100 / swap_total >= 50 )); then
        aviso "swap usado al $(( swap_usado * 100 / swap_total ))%: suele ser sesiones viejas de agentes" "revisar sesiones abandonadas (scripts/reap-stale-claude.sh)"
    else ok "swap en uso moderado"; fi
    disco_libre=$(df -P "$HOME" | awk 'NR==2{print 100-$5}')
    if (( disco_libre >= 15 )); then ok "disco de \$HOME con ${disco_libre}% libre"
    else aviso "disco de \$HOME con ${disco_libre}% libre" "liberar disco (cachés de node/uv/docker)"; fi

    seccion "Límites del kernel"
    local watches instancias
    watches=$(cat /proc/sys/fs/inotify/max_user_watches)
    instancias=$(cat /proc/sys/fs/inotify/max_user_instances)
    if (( watches >= INOTIFY_WATCHES_MIN )); then ok "inotify max_user_watches=$watches"
    else aviso "inotify max_user_watches=$watches (< $INOTIFY_WATCHES_MIN)" "subir inotify (--arreglar)"; fi
    if (( instancias >= INOTIFY_INSTANCIAS_MIN )); then ok "inotify max_user_instances=$instancias"
    else aviso "inotify max_user_instances=$instancias (< $INOTIFY_INSTANCIAS_MIN): agentes, LSP y watchers lo agotan" "subir inotify (--arreglar)"; fi
    # Cuenta el límite hard: node y los agentes suben el soft hasta él por su cuenta
    local nofile_hard; nofile_hard=$(ulimit -Hn)
    if [[ "$nofile_hard" == unlimited ]] || (( nofile_hard >= 65536 )); then
        ok "archivos abiertos: hard=$nofile_hard (soft=$(ulimit -Sn))"
    else aviso "archivos abiertos: hard=$nofile_hard (< 65536)" "subir nofile en /etc/security/limits.d"; fi

    seccion "Sandbox del sistema operativo (bubblewrap)"
    local falta_dep=false
    for b in bwrap socat; do
        if check_command "$b"; then ok "$b instalado"
        else falla "$b no está instalado" "sudo apt install bubblewrap socat"; falta_dep=true; fi
    done
    local restringe
    restringe=$(cat /proc/sys/kernel/apparmor_restrict_unprivileged_userns 2>/dev/null || echo 0)
    info "kernel.apparmor_restrict_unprivileged_userns=$restringe"
    if ! $falta_dep; then
        if bwrap_funciona; then
            ok "bwrap crea namespaces (usuario y red)"
        elif [[ "$restringe" == 1 && ! -f "$PERFIL_BWRAP" ]]; then
            falla "AppArmor bloquea bwrap y no hay perfil $PERFIL_BWRAP: con sandbox.failIfUnavailable=true el agente no arranca" "perfil AppArmor para bwrap (--arreglar)"
        else
            falla "bwrap no puede crear namespaces (ver: journalctl -k | grep apparmor)" "revisar AppArmor/userns de bwrap"
        fi
        [[ "$(command -v bwrap)" == /usr/bin/bwrap ]] \
            || aviso "bwrap no está en /usr/bin/bwrap: el perfil AppArmor documentado no lo cubre" "instalar bwrap del sistema (apt)"
    fi
    if check_command npm && npm ls -g @anthropic-ai/sandbox-runtime >/dev/null 2>&1; then
        ok "filtro seccomp (@anthropic-ai/sandbox-runtime) instalado"
    else
        info "filtro seccomp opcional no instalado (npm install -g @anthropic-ai/sandbox-runtime)"
    fi
    local cfg="$HOME/.claude/settings.json"
    if [[ -f "$cfg" ]] && check_command jq; then
        info "settings: sandbox.enabled=$(jq -r '.sandbox.enabled // false' "$cfg") · failIfUnavailable=$(jq -r '.sandbox.failIfUnavailable // false' "$cfg")"
    fi

    seccion "Agentes y servidores MCP"
    local herramienta version
    for herramienta in claude opencode engram codebase-memory-mcp uv; do
        if ! check_command "$herramienta"; then aviso "$herramienta no está instalado"; continue; fi
        # engram imprime el aviso de actualización con --version; `version` da la suya
        if [[ "$herramienta" == engram ]]; then version=$(engram version 2>/dev/null | tail -1)
        else version=$("$herramienta" --version 2>/dev/null | head -1); fi
        ok "$herramienta: $version"
    done
    if check_command engram && engram --version 2>&1 | grep -q 'Update available'; then
        aviso "engram desactualizado: $(engram --version 2>&1 | grep -m1 'Update available')" \
            "respaldar ~/.engram y actualizar engram"
    fi
    if check_command brew; then
        # `brew outdated` omite en silencio las fórmulas de taps no confiables
        local viejos no_confiables="" tap
        viejos=$(brew outdated --quiet 2>/dev/null | grep -xE 'engram|codebase-memory-mcp|opencode|uv' | tr '\n' ' ')
        while read -r tap; do
            [[ -n "$tap" ]] && brew tap-info "$tap" 2>/dev/null | grep -qx 'Untrusted' && no_confiables+="$tap "
        done < <(brew tap 2>/dev/null)
        if [[ -n "$no_confiables" ]]; then
            aviso "brew no evalúa fórmulas de taps no confiables: $no_confiables" \
                "decidir si confiar: brew trust <tap> (sin eso no se actualizan)"
        fi
        if [[ -n "$viejos" ]]; then aviso "desactualizados en brew: $viejos" "brew upgrade $viejos"
        elif [[ -z "$no_confiables" ]]; then ok "herramientas de brew al día"; fi
    fi
    if [[ -f "$HOME/.claude.json" ]] && check_command jq; then
        info "MCP de usuario: $(jq -r '.mcpServers // {} | keys | join(", ")' "$HOME/.claude.json")"
    fi
    local sesiones
    sesiones=$(pgrep -x claude 2>/dev/null | wc -l)
    info "sesiones de claude abiertas: $sesiones"

    seccion "Runtimes (mise)"
    if check_command mise; then
        local faltantes
        faltantes=$(mise ls --missing 2>/dev/null | awk '{print $1"@"$2}' | tr '\n' ' ')
        if [[ -z "$faltantes" ]]; then ok "mise: versiones declaradas instaladas"
        else falla "mise: faltan $faltantes" "mise install"; fi
        local huerfanas
        huerfanas=$(mise ls 2>/dev/null | awk 'NF==2{print $1"@"$2}' | tr '\n' ' ')
        [[ -n "$huerfanas" ]] && aviso "mise: versiones instaladas que nadie declara: $huerfanas" "mise prune"
    else
        falla "mise no está instalado" "instalar mise (ver CLAUDE.md del repo)"
    fi

    seccion "Git y credenciales (sólo existencia, nunca valores)"
    # --includes: sin él, --global ignora el [include] de ~/.gitconfig-local
    if [[ -n "$(git config --includes --global user.name)" && -n "$(git config --includes --global user.email)" ]]; then
        ok "identidad de git configurada"
    else
        falla "git sin user.name/user.email" "crear ~/.gitconfig-local con [user] (ver git/.gitconfig)"
    fi
    if [[ -f "$HOME/.gitconfig-local" ]]; then
        local p; p=$(stat -c %a "$HOME/.gitconfig-local")
        if [[ "$p" == 600 ]]; then ok "\$HOME/.gitconfig-local con permisos 600"
        else aviso "\$HOME/.gitconfig-local con permisos $p" "chmod 600 \$HOME/.gitconfig-local"; fi
    fi
    if check_command gh && gh auth status >/dev/null 2>&1; then ok "gh autenticado"
    else aviso "gh sin sesión" "gh auth login"; fi
    # GitHub sale con 1 aun autenticado: se lee el mensaje, no el código de salida
    local saludo
    saludo=$(ssh -T -o BatchMode=yes -o ConnectTimeout=5 git@github.com 2>&1)
    if [[ "$saludo" == *"successfully authenticated"* ]]; then
        ok "ssh a GitHub autenticado"
    else aviso "ssh a GitHub no autentica" "agregar una llave ssh a GitHub"; fi

    seccion "Docker"
    if check_command docker && docker info >/dev/null 2>&1; then ok "docker accesible sin sudo"
    elif check_command docker; then aviso "docker instalado pero el usuario no accede al daemon" "agregar el usuario al grupo docker"
    else info "docker no instalado"; fi

    seccion "Comprobaciones de root"
    if pedir_sudo; then
        if sudo aa-status 2>/dev/null | grep -qx '   bwrap'; then ok "perfil AppArmor bwrap cargado"
        elif [[ "$restringe" == 1 ]]; then aviso "perfil AppArmor bwrap no cargado" "perfil AppArmor para bwrap (--arreglar)"; fi
        local dueno=/etc/claude-hooks/dueno.json
        if sudo test -f "$dueno"; then
            local meta; meta=$(sudo stat -c '%U %a' "$dueno")
            if [[ "$meta" == root\ 6[04][04] || "$meta" == root\ 600 ]] && ! sudo test -L "$dueno"; then
                ok "$dueno de root y sin escritura para otros"
            else falla "$dueno tiene dueño/permisos '$meta' (debe ser root y no escribible por otros)" "sudo chown root:root $dueno && sudo chmod 644 $dueno"; fi
            if sudo jq empty "$dueno" 2>/dev/null; then ok "$dueno es JSON válido"
            else falla "$dueno no es JSON válido" "corregir $dueno"; fi
        else
            info "$dueno no existe: los hooks no conceden exenciones (decisión del dueño)"
        fi
    else
        aviso "sin sudo: no se verificó AppArmor ni /etc/claude-hooks" "correr de nuevo con un usuario con sudo"
    fi

    seccion "Dotfiles"
    local repo; repo="$(get_dotfiles_dir)"
    if [[ -x "$repo/scripts/health-check.sh" ]]; then
        local resumen
        resumen=$("$repo/scripts/health-check.sh" 2>&1 | sed 's/\x1b\[[0-9;]*m//g' | grep -E 'Failed:|Warnings:' | tr -s ' ' | tr '\n' ' ')
        if [[ "$resumen" == *"Failed: 0"*"Warnings: 0"* ]]; then ok "health-check: $resumen"
        else aviso "health-check: $resumen" "just health"; fi
    fi
}

# ------------------------------------------------------------------------------
arreglar() {
    seccion "Arreglos (--arreglar)"
    if ! pedir_sudo; then echo "  Sin sudo no se puede arreglar nada de root."; return; fi

    if check_command bwrap && ! bwrap_funciona && [[ "$(command -v bwrap)" == /usr/bin/bwrap ]]; then
        if confirm "  ¿Instalar el perfil AppArmor documentado en $PERFIL_BWRAP?"; then
            printf '%s\n' "$PERFIL_BWRAP_CONTENIDO" | sudo tee "$PERFIL_BWRAP" >/dev/null \
                && sudo apparmor_parser -r "$PERFIL_BWRAP" \
                && { bwrap_funciona && echo "  [ARREGLADO] bwrap ya crea namespaces" \
                     || echo "  [FALLA] perfil cargado pero bwrap sigue fallando"; }
        fi
    fi

    local w i
    w=$(cat /proc/sys/fs/inotify/max_user_watches); i=$(cat /proc/sys/fs/inotify/max_user_instances)
    if (( w < INOTIFY_WATCHES_MIN || i < INOTIFY_INSTANCIAS_MIN )); then
        if confirm "  ¿Subir inotify (watches>=$INOTIFY_WATCHES_MIN, instancias>=$INOTIFY_INSTANCIAS_MIN) de forma persistente en $SYSCTL_DEV?"; then
            printf 'fs.inotify.max_user_watches=%d\nfs.inotify.max_user_instances=%d\n' \
                $(( w > INOTIFY_WATCHES_MIN ? w : INOTIFY_WATCHES_MIN )) \
                $(( i > INOTIFY_INSTANCIAS_MIN ? i : INOTIFY_INSTANCIAS_MIN )) \
                | sudo tee "$SYSCTL_DEV" >/dev/null \
                && sudo sysctl -q -p "$SYSCTL_DEV" && echo "  [ARREGLADO] inotify actualizado"
        fi
    fi
    echo "  Reinicia las sesiones de Claude Code para que tomen el sandbox."
}

# ------------------------------------------------------------------------------
# Arreglar va antes: el informe describe el estado final, no el previo
{
    . /etc/os-release
    echo "Diagnóstico de servidor para desarrollo con IA"
    echo "Fecha: $(date '+%F %T')  ·  $PRETTY_NAME  ·  kernel $(uname -r)"
    $ARREGLAR && arreglar
    diagnosticar
    seccion "Resumen"
    echo "  OK: $OK · Avisos: $AVISOS · Fallas: $FALLAS"
    if (( ${#ACCIONES[@]} )); then
        echo; echo "Acciones pendientes:"
        printf '%s\n' "${ACCIONES[@]}" | sort -u | sed 's/^/  - /'
    fi
} 2>&1 | tee "$INFORME"

echo; echo "Informe escrito en: $INFORME"
grep -q 'Fallas: 0' "$INFORME"
