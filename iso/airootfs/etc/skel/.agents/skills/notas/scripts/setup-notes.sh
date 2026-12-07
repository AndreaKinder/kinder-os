#!/usr/bin/env bash
# =============================================================================
# Kinder OS - Notes Vault Setup Script
# Inicializa la estructura del vault de notas y copia templates
# =============================================================================

set -euo pipefail

# Colores
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

info() { echo -e "${GREEN}[INFO]${NC} $1"; }
warn() { echo -e "${YELLOW}[WARN]${NC} $1"; }
error() { echo -e "${RED}[ERROR]${NC} $1"; }

# Configuración
NOTES_VAULT="${NOTES_VAULT:-$HOME/Notas}"
SKILL_DIR="$HOME/.agents/skills/notas"

usage() {
    cat <<EOF
Usage: $0 [options]

Options:
  --vault <path>    Ruta al vault (default: \$HOME/Notas o \$NOTES_VAULT)
  --dry-run         Mostrar acciones sin ejecutar
  --force           Sobrescribir vault existente
  -h, --help        Mostrar esta ayuda

Ejemplos:
  $0                          # Setup en \$HOME/Notas
  $0 --vault ~/Notes          # Setup en ~/Notes
  $0 --vault /mnt/data/notes  # Setup en ruta custom
EOF
}

# Parseo de argumentos
DRY_RUN=0
FORCE=0

while [[ $# -gt 0 ]]; do
    case "$1" in
        --vault)
            [[ $# -ge 2 ]] || error "--vault requiere una ruta"
            NOTES_VAULT="$2"
            shift
            ;;
        --dry-run) DRY_RUN=1 ;;
        --force) FORCE=1 ;;
        -h|--help) usage; exit 0 ;;
        *) error "Opción desconocida: $1"; usage; exit 1 ;;
    esac
    shift
done

# =============================================================================
# Preflight
# =============================================================================

if [[ -d "$NOTES_VAULT" ]] && [[ $FORCE -eq 0 ]]; then
    error "Vault ya existe en: $NOTES_VAULT"
    warn "Usar --force para sobrescribir"
    exit 1
fi

info "Vault location: $NOTES_VAULT"
info "Skill directory: $SKILL_DIR"

if (( DRY_RUN )); then
    warn "Dry-run mode: no se ejecutarán cambios"
fi

# =============================================================================
# Create directory structure
# =============================================================================

create_dir() {
    local dir="$1"
    if (( DRY_RUN )); then
        info "[dry-run] Crear directorio: $dir"
    else
        mkdir -p "$dir"
        info "Creado: $dir"
    fi
}

info "Creando estructura de directorios..."

create_dir "$NOTES_VAULT/journal"
create_dir "$NOTES_VAULT/zettelkasten"
create_dir "$NOTES_VAULT/projects"
create_dir "$NOTES_VAULT/finanzas"
create_dir "$NOTES_VAULT/todo"
create_dir "$NOTES_VAULT/contactos"
create_dir "$NOTES_VAULT/templates"
create_dir "$NOTES_VAULT/inbox"
create_dir "$NOTES_VAULT/assets/images"
create_dir "$NOTES_VAULT/assets/pdf"
create_dir "$NOTES_VAULT/archive/projects"
create_dir "$NOTES_VAULT/archive/areas"

# =============================================================================
# Copy templates
# =============================================================================

copy_template() {
    local template="$1"
    local dest="$NOTES_VAULT/templates/$template"

    if [[ -f "$SKILL_DIR/templates/$template" ]]; then
        if (( DRY_RUN )); then
            info "[dry-run] Copiar template: $template"
        else
            cp "$SKILL_DIR/templates/$template" "$dest"
            info "Template copiado: $template"
        fi
    else
        warn "Template no encontrado: $SKILL_DIR/templates/$template"
    fi
}

info "Copiando templates..."

copy_template "plantilla-diaria.md"
copy_template "plantilla-zettel.md"
copy_template "plantilla-contacto.md"
copy_template "plantilla-project.md"
copy_template "plantilla-cuentas-mes.md"

# =============================================================================
# Create Obsidian config
# =============================================================================

create_obsidian_config() {
    local obsidian_dir="$NOTES_VAULT/.obsidian"

    if (( DRY_RUN )); then
        info "[dry-run] Crear config de Obsidian"
    else
        mkdir -p "$obsidian_dir"

        # daily-notes.json
        cat > "$obsidian_dir/daily-notes.json" <<EOF
{
  "folder": "journal",
  "format": "YYYY-MM-DD",
  "template": "templates/plantilla-diaria",
  "autorun": true
}
EOF

        # templates.json
        cat > "$obsidian_dir/templates.json" <<EOF
{
  "folder": "templates"
}
EOF

        # app.json
        cat > "$obsidian_dir/app.json" <<EOF
{
  "newFileLocation": "folder",
  "newFileFolderPath": "inbox",
  "attachmentFolderPath": "assets"
}
EOF

        info "Config de Obsidian creada"
    fi
}

info "Configurando Obsidian..."
create_obsidian_config

# =============================================================================
# Set environment variables
# =============================================================================

info "Configurando variables de entorno..."

env_file="$HOME/.config/environment.d/99-notas.conf"
if (( DRY_RUN )); then
    info "[dry-run] Crear $env_file"
else
    mkdir -p "$HOME/.config/environment.d"
    cat > "$env_file" <<EOF
# Kinder OS - Notes vault configuration
NOTES_VAULT=$NOTES_VAULT
NOTES_JOURNAL=$NOTES_VAULT/journal
NOTES_TEMPLATES=$NOTES_VAULT/templates
NOTES_INDEX_DB=$HOME/.local/share/notas-index/index.db
EOF
    info "Variables de entorno configuradas en: $env_file"
fi

# =============================================================================
# Setup search index
# =============================================================================

setup_index() {
    local index_dir="$HOME/.local/share/notas-index"

    if (( DRY_RUN )); then
        info "[dry-run] Crear directorio de índice"
    else
        mkdir -p "$index_dir"
        info "Directorio de índice creado: $index_dir"
    fi
}

info "Configurando índice de búsqueda..."
setup_index

# =============================================================================
# Summary
# =============================================================================

echo ""
info "Setup completado!"
echo ""
echo "Estructura creada:"
echo "  $NOTES_VAULT/"
echo "  ├── journal/          # Daily notes"
echo "  ├── zettelkasten/     # Atomic notes"
echo "  ├── projects/         # Projects"
echo "  ├── finanzas/         # Finance"
echo "  ├── todo/             # Tasks"
echo "  ├── contactos/        # Contacts"
echo "  ├── templates/        # Templates"
echo "  ├── inbox/            # Quick capture"
echo "  ├── assets/           # Attachments"
echo "  └── archive/          # Archived"
echo ""
echo "Templates copiados:"
echo "  - plantilla-diaria.md"
echo "  - plantilla-zettel.md"
echo "  - plantilla-contacto.md"
echo "  - plantilla-project.md"
echo "  - plantilla-cuentas-mes.md"
echo ""
echo "Variables de entorno:"
echo "  NOTES_VAULT=$NOTES_VAULT"
echo "  NOTES_JOURNAL=$NOTES_VAULT/journal"
echo "  NOTES_TEMPLATES=$NOTES_VAULT/templates"
echo ""
echo "Próximos pasos:"
echo "  1. Abrir vault en Obsidian: File → Open Vault → $NOTES_VAULT"
echo "  2. O usar Neovim con obsidian.nvim plugin"
echo "  3. Crear primera daily note:"
echo "     python3 ~/.agents/skills/notas/scripts/resolve_note.py daily create"
echo ""
