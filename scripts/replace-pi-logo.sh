#!/usr/bin/env bash
# =============================================================================
# Replace Pi Code logo with Kinder OS logo (<K>) throughout the system
# =============================================================================
# Run after installing pi-coding-agent-bin. The installer invokes this inside
# the target chroot, so it must work both as "sudo ./scripts/replace-pi-logo.sh"
# and as "/usr/local/bin/replace-pi-logo.sh" with HOME=/root.
#
# Usage:
#   sudo ./scripts/replace-pi-logo.sh
# =============================================================================

set -euo pipefail

step() { printf '\n==> %s\n' "$1"; }
info() { printf '  [ok] %s\n' "$1"; }
warn() { printf '  [warn] %s\n' "$1" >&2; }

# El chequeo de root estaba invertido (avisaba justo cuando SÍ se era root) y
# además no salía: como no root los `cp`/`cat >` sobre /usr/lib fallan a mitad.
if [[ "${EUID:-$(id -u)}" -ne 0 ]]; then
    echo "This script must be run as root (sudo)." >&2
    exit 1
fi

# Rutas donde puede vivir pi-logo.js.
# - Instalación de sistema (paquete pi-coding-agent-bin)
# - Instalación por usuario bajo /home/*/.pi (NO $HOME: cuando el instalador
#   ejecuta esto dentro del chroot, $HOME es /root y no se encontraba nada)
PI_LOGO_PATHS=(
    "/usr/lib/node_modules/@earendil-works/pi-coding-agent/dist/modes/interactive/components/pi-logo.js"
)
for home in /home/*; do
    [[ -d "$home" ]] || continue
    PI_LOGO_PATHS+=("${home}/.pi/agent/install/releases/")
done

# El logo Kinder OS se escribe como texto (<K>), no se incrusta ningún fichero
# gráfico; esto solo es informativo. Antes era una precondición dura sobre
# /usr/share/pixmaps/kinder-logo.svg, que no existe en la ISO: el script salía
# siempre con error y el logo de Pi no se reemplazaba nunca.
for logo in /usr/share/pixmaps/kinder-logo.svg /usr/share/kinder-logo.png /usr/share/kinder-branding/logo.png; do
    if [[ -f "$logo" ]]; then
        info "Kinder OS logo encontrado: $logo"
        break
    fi
done

write_kinder_logo() {
    local target="$1"
    cp "$target" "${target}.bak"
    cat > "$target" <<'EOF'
import { foregroundAnsi, isAppleTerminalSession } from "@earendil-works/pi-tui";
import { theme } from "../theme/theme.js";
const RESET = "\x1b[0m";
const WHITE = "\x1b[37m";
const BOLD = "\x1b[1m";
/**
 * Kinder OS logo: <K> symbol
 * Replaces the original Pi Code logo
 */
export function piLogoLines() {
    const mode = theme.getColorMode();
    const top = `${BOLD}${WHITE}<K>${RESET}`;
    const bottom = "";
    return [top, bottom];
}
export function supportsPiLogo() {
    return !isAppleTerminalSession();
}
export function piWordmark() {
    return `${BOLD}${WHITE}<K>${RESET}`;
}
EOF
}

step "Replacing Pi Code logo with Kinder OS logo"

replaced=0
for pi_path in "${PI_LOGO_PATHS[@]}"; do
    if [[ -d "$pi_path" ]]; then
        while IFS= read -r logo_file; do
            [[ -n "$logo_file" ]] || continue
            info "Replacing $logo_file (backup: ${logo_file}.bak)"
            write_kinder_logo "$logo_file"
            replaced=$((replaced + 1))
        done < <(find "$pi_path" -name "pi-logo.js" -type f 2>/dev/null || true)
    elif [[ -f "$pi_path" ]]; then
        info "Replacing $pi_path (backup: ${pi_path}.bak)"
        write_kinder_logo "$pi_path"
        replaced=$((replaced + 1))
    fi
done

if [[ "$replaced" -eq 0 ]]; then
    # No es un error: pi-coding-agent-bin puede no haberse instalado (paquete
    # opcional). El instalador lo invoca de forma no crítica.
    warn "No se encontró ninguna instalación de Pi Code; nada que reemplazar"
    exit 0
fi

step "Logo replacement complete"
info "${replaced} archivo(s) reemplazado(s) con el logo Kinder OS (<K>)"
info "Originales guardados con extensión .bak"
