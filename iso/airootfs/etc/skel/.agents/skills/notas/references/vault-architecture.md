# Vault Architecture

## Estructura de directorios

```
$NOTES_VAULT/
├── journal/                    # Daily notes (YYYY-MM-DD.md)
├── zettelkasten/               # Atomic knowledge notes
├── projects/                   # Project documentation
│   └── <project-name>/
│       ├── README.md
│       ├── docs/
│       ├── fases/
│       └── backups/
├── finanzas/                   # Financial management
│   └── YYYY/
│       ├── cuentas/            # Monthly accounts (YYYY-MM.md + .xlsx)
│       ├── recibos/
│       └── facturas/
├── todo/                       # Granular task tracking
│   └── YYYY-MM-DD/
│       └── <ID>.md
├── contactos/                  # Contact directory
│   └── <nombre-apellido>.md
├── templates/                  # Note templates
├── inbox/                      # Quick capture staging
├── assets/                     # Binary resources
│   ├── images/
│   └── pdf/
├── archive/                    # Archived projects
└── .obsidian/                  # Obsidian config (read-only)
```

## Reglas estrictas

1. **Nunca** crear archivos en la raíz del vault
2. **Siempre** usar YAML frontmatter obligatorio:
   ```yaml
   ---
   id: <timestamp-or-acronym>
   description: <one-line description>
   aliases: []
   tags: []
   ---
   ```
3. **Daily notes** deben tener tag `daily-notes`
4. **Proyectos** deben tener `README.md` con descripción
5. **Finanzas** deben tener `.md` + `.xlsx` pareados
6. **Contactos** deben tener frontmatter con `role`, `company`, `email`
7. **Zettelkasten** IDs: `<timestamp>-<slug>` o `<timestamp>-<ACRONYM>`

## Variables de entorno

Todas las rutas son configurables:

```bash
export NOTES_VAULT="$HOME/Notas"              # Vault root
export NOTES_JOURNAL="$NOTES_VAULT/journal"   # Daily notes
export NOTES_TEMPLATES="$NOTES_VAULT/templates" # Templates
export NOTES_INDEX_DB="$HOME/.local/share/notas-index/index.db" # Search index
```

## Integración con herramientas

- **Neovim**: obsidian.nvim plugin con keybindings `<leader>o*`
- **calendar-menu**: `~/.local/bin/calendar-menu` para daily notes visuales
- **notas-capture**: `~/.local/bin/notas-capture` para quick capture
- **Obsidian Desktop**: GUI opcional para edición visual
