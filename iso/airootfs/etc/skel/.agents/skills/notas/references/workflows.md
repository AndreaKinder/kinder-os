# Workflows

## Daily Note Workflow

### 1. Crear daily note

```bash
python3 ~/.agents/skills/notas/scripts/resolve_note.py daily create
```

Crea `journal/YYYY-MM-DD.md` desde template si no existe.

### 2. Añadir tareas

```bash
# Añadir tarea a daily de hoy
python3 ~/.agents/skills/notas/scripts/resolve_note.py daily add-task "Buy milk" --category personal

# Añadir tarea a daily específica
python3 ~/.agents/skills/notas/scripts/resolve_note.py daily add-task "Meeting with client" --category work --date 2026-12-08

# Categorías: personal, work, social
```

### 3. Ver daily note

```bash
# Daily de hoy
python3 ~/.agents/skills/notas/scripts/resolve_note.py daily get

# Daily de ayer
python3 ~/.agents/skills/notas/scripts/resolve_note.py daily get --date ayer

# Daily de fecha específica
python3 ~/.agents/skills/notas/scripts/resolve_note.py daily get --date 2026-12-07
```

### 4. Marcar tarea completada

Editar el archivo directamente y cambiar `- [ ]` a `- [x]`.

### 5. Posponer tarea

```bash
# Mover tarea de hoy a mañana
python3 ~/.agents/skills/notas/scripts/resolve_note.py daily postpone-task "Buy milk" --from hoy --to manana
```

---

## Zettelkasten Workflow

### 1. Crear nota

```bash
python3 ~/.agents/skills/notas/scripts/resolve_note.py zettel create --title "Concept name" --content "Brief description"
```

### 2. Buscar notas relacionadas

```bash
python3 ~/.agents/skills/notas/scripts/resolve_note.py search "concept"
```

### 3. Clasificar contenido nuevo

```bash
python3 ~/.agents/skills/notas/scripts/resolve_note.py classify "Is this about programming or finance?"
```

Devuelve: `zettelkasten`, `journal`, `projects`, `finanzas`, `contactos`, etc.

---

## Search Workflow

### Búsqueda léxica

```bash
python3 ~/.agents/skills/notas/scripts/resolve_note.py search "term"
```

Busca en filenames y contenido.

### Búsqueda semántica

```bash
python3 ~/.agents/skills/notas/scripts/notes_index.py find "concept" -k 10
```

Usa embeddings de Ollama + SQLite FTS5. Requiere Ollama corriendo con modelo `snowflake-arctic-embed2`.

### Filtros

```bash
# Por tipo
python3 ~/.agents/skills/notas/scripts/notes_index.py find "concept" --type daily-notes

# Por tag
python3 ~/.agents/skills/notas/scripts/notes_index.py find "concept" --tag project

# Por fecha
python3 ~/.agents/skills/notas/scripts/notes_index.py find "concept" --since 2026-01-01

# Output JSON
python3 ~/.agents/skills/notas/scripts/notes_index.py find "concept" --json
```

---

## Finance Workflow

### 1. Crear cuenta mensual

```bash
# Crear markdown + excel para mes actual
python3 ~/.agents/skills/notas/scripts/finance_excel.py create 2026-12
```

### 2. Sincronizar markdown ↔ excel

```bash
# Actualizar excel desde markdown
python3 ~/.agents/skills/notas/scripts/finance_excel.py sync finanzas/2026/cuentas/2026-12.md

# Actualizar markdown desde excel
python3 ~/.agents/skills/notas/scripts/finance_excel.py sync finanzas/2026/cuentas/2026-12.xlsx
```

### 3. Generar resumen anual

```bash
python3 ~/.agents/skills/notas/scripts/finance_excel.py annual-summary 2026
```

---

## Quick Capture Workflow

### Desde terminal

```bash
# Capturar nota
notas-capture note

# Capturar imagen (screenshot)
notas-capture image

# Capturar link desde navegador
notas-capture link
```

### Desde Neovim

```vim
:CaptureNote          " Capturar nota rápida
:CaptureImage         " Capturar imagen
:CaptureLink          " Capturar link
```

### Desde Waybar (calendar-menu)

Click en reloj → calendario visual → seleccionar día → abre/crea daily note en Neovim.

---

## Maintenance Workflow

### Reconstruir índice

```bash
python3 ~/.agents/skills/notas/scripts/notes_index.py build --full
```

### Limpiar inbox

```bash
# Mover notas de inbox a destino final
for file in inbox/*.md; do
    category=$(python3 ~/.agents/skills/notas/scripts/resolve_note.py classify "$(head -20 $file)")
    mv "$file" "$category/"
done
```

### Archivar proyectos completados

```bash
mv projects/completed-project/ archive/projects/
```
