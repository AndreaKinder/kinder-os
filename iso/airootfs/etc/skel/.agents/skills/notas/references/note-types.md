# Note Types

## Daily Notes (`journal/YYYY-MM-DD.md`)

**Template:** `templates/plantilla-diaria.md`

**Frontmatter:**
```yaml
---
id: YYYY-MM-DD
description: Daily note for YYYY-MM-DD
tags: [daily-notes]
events: []
---
```

**Estructura:**
```markdown
## TODO

### Casa / Personal
- [ ] Task 1
- [ ] Task 2

### Work
- [ ] Task 1

### Social
- [ ] Task 1
```

**Comandos:**
```bash
# Crear daily de hoy
python3 ~/.agents/skills/notas/scripts/resolve_note.py daily create

# Añadir tarea
python3 ~/.agents/skills/notas/scripts/resolve_note.py daily add-task "Buy milk" --category personal

# Ver daily de hoy
python3 ~/.agents/skills/notas/scripts/resolve_note.py daily get
```

---

## Zettelkasten (`zettelkasten/<timestamp>-<slug>.md`)

**Template:** `templates/plantilla-zettel.md`

**Frontmatter:**
```yaml
---
id: 20261207120000-slug-or-acronym
description: One-line description
aliases: []
tags: []
---
```

**Estructura:**
```markdown
## Content

Main content here with [[wikilinks]] to other notes.

## References

- Source 1
- Source 2
```

**Convenciones:**
- IDs: `<YYYYMMDDHHmmss>-<kebab-case-slug>` o `<YYYYMMDDHHmmss>-<ACRONYM>`
- Una idea por nota (atomic)
- Conectar con otras notas via `[[wikilinks]]`

---

## Projects (`projects/<name>/README.md`)

**Template:** `templates/plantilla-project.md`

**Frontmatter:**
```yaml
---
id: project-<name>
description: Project description
status: active | paused | completed | archived
tags: [project]
---
```

**Estructura:**
```markdown
# Project Name

## Goal
One-line goal.

## Scope
What's included and what's not.

## Milestones
- [ ] Milestone 1
- [ ] Milestone 2

## Tasks
- [ ] Task 1
- [ ] Task 2

## Notes
Additional notes.
```

**Directorio:**
```
projects/<name>/
├── README.md          # Project overview
├── docs/              # Documentation
├── fases/             # Phase plans
└── backups/           # Backups
```

---

## Contacts (`contactos/<nombre-apellido>.md`)

**Template:** `templates/plantilla-contacto.md`

**Frontmatter:**
```yaml
---
id: contact-<name>
description: Contact info for <name>
role: <job title>
company: <company>
email: <email>
phone: <phone>
tags: [contact]
---
```

**Estructura:**
```markdown
# Nombre Apellido

**Role:** Job Title
**Company:** Company Name
**Email:** email@example.com
**Phone:** +34 600 000 000

## Notes

Interaction history and notes.
```

---

## Finance (`finanzas/YYYY/cuentas/YYYY-MM.md`)

**Template:** `templates/plantilla-cuentas-mes.md`

**Frontmatter:**
```yaml
---
id: finance-YYYY-MM
description: Monthly accounts for YYYY-MM
month: YYYY-MM
year: YYYY
tags: [finance]
---
```

**Estructura:**
```markdown
# Cuentas YYYY-MM

## Resumen
| Concepto | Amount |
|----------|--------|
| Ingresos | €0.00 |
| Gastos | €0.00 |
| Balance | €0.00 |

## Ingresos
| Date | Source | Amount |
|------|--------|--------|

## Gastos

### Suscripciones
| Date | Service | Amount |
|------|---------|--------|

### Hogar
| Date | Concept | Amount |
|------|---------|--------|

### Comida
| Date | Store | Amount |
|------|-------|--------|

### Salud
| Date | Concept | Amount |
|------|---------|--------|

### Otros
| Date | Concept | Amount |
|------|---------|--------|
```

**Nota:** Cada `.md` debe tener un `.xlsx` pareado generado por `finance_excel.py`.

---

## Quick Capture (`inbox/<timestamp>-captura-<tipo>.md`)

**Frontmatter:**
```yaml
---
id: CAPN-<timestamp>
description: Quick capture
type: note | image | link
captured: YYYY-MM-DDTHH:MM:SS
tags: [inbox]
---
```

**Destino final:** Mover a `journal/`, `zettelkasten/`, `projects/`, o `archive/` según contenido.
