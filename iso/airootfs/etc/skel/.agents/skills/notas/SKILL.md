---
name: "notas"
description: "Gestión de notas personales con Obsidian/ZenNotes. Crea, organiza, busca y mantiene notas diarias, zettelkasten, proyectos, finanzas y contactos. Compatible con Neovim (obsidian.nvim) y calendar-menu."
allowed-tools:
  - shell
  - read
  - write
  - edit
references:
  vault-architecture: references/vault-architecture.md
  note-types: references/note-types.md
  workflows: references/workflows.md
---

# Notas - Gestión de Knowledge Base

Sistema de gestión de notas personales con Obsidian/ZenNotes, organizado por tipos: daily notes, zettelkasten, proyectos, finanzas, contactos.

## Configuración

### Variables de entorno

| Variable | Default | Descripción |
|----------|---------|-------------|
| `NOTES_VAULT` | `$HOME/Notas` | Ruta al vault de notas |
| `NOTES_JOURNAL` | `$NOTES_VAULT/journal` | Carpeta de daily notes |
| `NOTES_TEMPLATES` | `$NOTES_VAULT/templates` | Carpeta de templates |
| `NOTES_INDEX_DB` | `$HOME/.local/share/notas-index/index.db` | Base de datos de índice |

### Setup inicial

```bash
# Ejecutar en nuevo sistema
~/.agents/skills/notas/scripts/setup-notes.sh
```

## Routing table

| Tarea | Reference | Action |
|-------|-----------|--------|
| Crear/editar daily note | workflows | `resolve_note.py daily create` |
| Buscar notas | workflows | `resolve_note.py search` |
| Clasificar nueva nota | workflows | `resolve_note.py classify` |
| Gestión financiera | note-types | `finance_excel.py` |
| Crear contacto | note-types | Template + frontmatter |
| Ver estructura del vault | vault-architecture | Ver referencias |

## Comandos rápidos

```bash
# Crear daily note de hoy
python3 ~/.agents/skills/notas/scripts/resolve_note.py daily create

# Buscar notas
python3 ~/.agents/skills/notas/scripts/resolve_note.py search "término"

# Clasificar contenido nuevo
python3 ~/.agents/skills/notas/scripts/resolve_note.py classify "tema"

# Añadir tarea a daily de hoy
python3 ~/.agents/skills/notas/scripts/resolve_note.py daily add-task "Comprar leche" --category personal

# Reconstruir índice de búsqueda
python3 ~/.agents/skills/notas/scripts/notes_index.py build --full
```

## Integración con Neovim

Ver `lua/plugins/obsidian.lua` en KinderNvim para keybindings:
- `<leader>od` - Daily note de hoy
- `<leader>of` - Quick search
- `<leader>on` - Nueva nota zettelkasten
- `<leader>os` - Full-text search

## Integración con calendar-menu

El script `~/.local/bin/calendar-menu` abre/crea daily notes desde el calendario visual en Waybar.

## Convenciones

- **Nunca** crear archivos en la raíz del vault
- **Siempre** usar YAML frontmatter con `id`, `description`, `tags`
- **Daily notes**: formato `YYYY-MM-DD.md` en `journal/`
- **Zettelkasten**: formato `<timestamp>-<slug>.md` en `zettelkasten/`
- **Proyectos**: carpeta `projects/<nombre>/` con `README.md`
- **Finanzas**: `finanzas/YYYY/cuentas/YYYY-MM.md` + `.xlsx` pareado
- **Contactos**: `contactos/<nombre-apellido>.md` con frontmatter
- **Templates**: usar templates de `templates/` para consistencia
