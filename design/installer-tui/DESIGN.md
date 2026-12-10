# Design system — Instalador TUI de Kinder OS

## 0 · Brief

- **Tarea principal**: instalar kinderOS en un único disco (borrado destructivo + LUKS2) con la menor fricción y sin perder datos por un error tarde.
- **Forma de producto**: asistente one-shot a pantalla completa en tty1 del live ISO (sin escritorio). Arranque: autologin root en tty1 (`getty@tty1.service.d/autologin.conf`) → motd pide ejecutar `/root/install.sh` a mano (hoy) → **decisión**: lanzar el instalador automáticamente en el login y reservar la tty para él.
- **Pantallas**: portada, disco, cuenta, sistema, resumen (+overlay confirmar), progreso, fallo, fin, toosmall.
- **Anfitrión / perfil de capacidades**: `#! caps: attrs=bold,inverse colors=16 glyphs=unicode widgets=prompt,menu,form,progress,modal source=code`
  fbcon/TERM=linux: 16 colores, sin truecolor, sin dim fiable, sin italic; fuente eurlatgr (box drawing, ✓ ✗ ▲ · █ ░ ← →). **Pendiente**: confirmar en la ISO con `test_card.py` → pasar a `source=test-card`.
- **Tamaño**: mínimo 80×24 (tty virtual). Layout de 120×30 con paneles extra (portada: MEDIO LIVE; progreso: roster ampliado). Bajo 80×24: pantalla `toosmall`.
- **Puede cambiar**: flujo, pantallas, textos, paleta (dentro de la marca Nothing). **No cambia**: bash+gum como implementación, 8 pasos, LUKS2 + único disco.

## 1 · Concepto elegido

**Asistente con tarjeta por fase**: cabecera fija de marca + progreso de segmentos, cuerpo = la pregunta actual (tabla, formulario o registro), línea de mensaje contextual, keybar en el pie. Se descartó (a) el wizard actual scroll-only (pierde el contexto y no hay vuelta atrás) y (c) el two-pane persistente (no se puede construir bien con gum/bash). Exemplar: instaladores de Calamares/Archinstall + estética Nothing OS (monocromo, inversión como acento, rojo = peligro).

## 2 · Flujo (8 pasos)

1. DISCO — tabla de discos + panel de detalle con chip `SE BORRA`.
2. CUENTA — formulario de 6 campos con validación en línea (re-preguntar, nunca abortar) + panel REGLAS.
3. SISTEMA — 4 campos con opciones `◂ ▸` en un solo formulario + panel SE INSTALARÁN.
4. RESUMEN — campos editables + árbol "EL DISCO HOY (se borra)"; `i` abre overlay CONFIRMAR.
5. PARTICIÓN (automático) · 6. PAQUETES · 7. CONFIGURACIÓN · 8. LISTO — pantalla PROGRESO con gauge, cola de registro en vivo y roster de pasos con duraciones; FALLO con cola del registro y reintento; FIN con QUÉ SIGUE y reinicio.

## 3 · Problemas del diseño anterior que esto resuelve

| Antes | Ahora |
|---|---|
| Error de validación → `die` y repetir todo | re-preguntar por campo; esc = atrás, no abort |
| Esc en menú = abortar sin avisar | esc navega atrás; salir requiere `q` en portada |
| pacstrap en crudo, 100s de líneas sin estilo | gauge + cola de registro + roster con duraciones |
| Logo+box desbordan 80×24 y nunca se limpia | cabecera de 2 filas por pantalla; nada de ASCII gigante |
| Doble cabecera por pregunta (`step` + `--header`) | una sola fila de fase |
| `--height 15` fijo en menús de 2 opciones | alturas ajustadas a los datos |
| Resumen no editable | campos editables campo a campo |
| select_kernel parece pregunta sin serlo | aparece en el resumen como "(autodetectado)" |
| Errata "Confirama", copy EN/ES mezclado | copy unificado en español |

## 4 · Teclas (keymap)

- Global: `?` ayuda completa (gum pager); `q` salir solo en portada; `ctrl+c` cancelar en cualquier momento (con limpieza robusta ya existente).
- Menús: `↑↓` elegir · `enter` confirmar · `esc` atrás.
- Formularios: `↑↓` campo · `enter` editar · `esc` atrás; sistema: `◂▸` cambiar opción.
- Resumen: `↑↓` campo · `enter` editar · `i` instalar → overlay `enter` instalar / `esc` volver.
- Progreso: `l` registro completo · `ctrl+c` cancelar. Fallo: `enter` reintentar · `l` registro · `ctrl+c` salir. Fin: `enter` reiniciar · `esc` salir.

## 5 · Tema `nothing-dark`

Negro `#000000` / blanco `#ffffff` / grises `#cccccc→#565656` (marca de install.sh L9-12). Acento = **inversión** (selección blanca, texto negro); rojo de marca `#D71921` solo como relleno de chip de peligro, texto de error `#ff5252` (la marca pura no pasa el piso 4.5 sobre negro); `✓ verde` y `▲ ámbar` únicamente como estados. Contraste: **20/28 pass truecolor** (8 advisory de selección, aceptados) y **27/27 pass a depth 16**. Tema en `nothing-dark.json` (copiado a la galería de temas de la skill).

## 6 · Estados × tamaños

23 frames en `frames/` (`<variante>--<estado>--<cols>x<rows>.mock`): normal/empty/error/busy × 80x24 y 120x30, overlay `confirmar`, `toosmall` 60x20. PNG revisados en `png/`, galería navegable en `gallery.html`. Lint: 0 errores, 0 avisos de craft; los únicos WARN son la acentuación española (á í ó ú, EAW=A, aceptado) y `caps source=code` (pendiente test-card).

## 7 · Datos

Todos los valores concretos (discos, particiones, recuentos de paquetes, duraciones, líneas de registro, RUTA del log) son **ejemplos inventados** y están marcados con `#! note:` en cada frame. Los datos reales saldrán de `lsblk/pacman` en la implementación.

## 8 · Preguntas abiertas

1. Confirmar el test card en la ISO (16 colores, glifos ✓ ✗ ▲ ← → · █) → `source=test-card`.
2. ¿Autolanzar el instalador en el login de tty1 (recomendado) o mantener el motd?
3. ¿Ruta de log accesible después de reiniciar (¿copiar a /mnt antes de desmontar?) — hoy se pierde con el medio live.
4. ¿Gum es dependencia fija? (los formularios requieren gum ≥1.x; el fallback numerado solo cubre menús).

## 9 · Implementación (rama B)

bash + gum: pantallas dibujadas con `printf`/`tput cup` (clear + redraw por fase), menús `gum choose` sin altura fija, inputs con re-ask en bucle `until`, gauge/log con `pacstrap … 2>&1 | tee /tmp/kinder-install.log` y `tail` en la zona de registro, roster con marcas de tiempo reales. Traps de limpieza existentes se conservan tal cual.
