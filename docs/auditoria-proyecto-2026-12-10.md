# Auditoría del proyecto Kinder OS

**Fecha:** 2026-12-10
**Alcance:** instalador (`iso/airootfs/root/install.sh`), scripts de build (`scripts/`), listas de paquetes (`packages/`), perfil ISO (`iso/`), skel de configuraciones, docs.
**Estado del repo:** commit `a0505ad` (fin del día). El código (`install.sh`, `scripts/`, `packages/`, `iso/`) no ha cambiado desde `c459496` — toda la auditoría de código sigue vigente; lo nuevo del día es el design system del instalador TUI (`2f8027d` y `a0505ad`, ver §7). Los docs de hoy (`auditoria-proyecto-2026-12-10.md`, `plan-correcciones-offline.md`, `plan-correcciones-sistema.md`) y el resto de ficheros del diseño están commiteados en `cd3ab58`/`a0505ad`. Repo offline local de 531 paquetes (1.7 GB, no versionado).

---

## 1. Resumen

Kinder OS es una distro Arch/CachyOS con ISO personalizada, instalador TUI (gum), repo offline embebido y dotfiles con estética "Nothing OS". La calidad del instalador es notable (validación de paquetes antes de borrar el disco, traps de limpieza, repo offline con PKGBUILDs AUR pineados), pero hay **bugs críticos que rompen el sistema instalado** y **bugs que rompen la propia instalación offline** (ver apartado 2, `plan-correcciones-offline.md` y `plan-correcciones-sistema.md`).

---

## 2. Bugs críticos

### 2.1 `rofi` no está en ninguna lista de paquetes (rompe el escritorio entero)
→ **Planificado en `plan-correcciones-sistema.md`, Fase 1.**
- `packages/pacman-core.txt` no lo contiene (hay `fuzzel`, que nadie usa), ni `EXTRA_PKGS` de `setup-offline-repo.sh`, ni `iso/packages.x86_64`.
- Todo lo depende: `binds.kdl:9` (`Mod+Space` = lanzador), `sysmenu` (todo el menú usa `rofi_index`), `calendar-menu:60`, el widget de cliphist.
- Resultado: sistema instalado **sin lanzador, sin menú de sistema y sin calendario**. La validación del instalador no lo detecta porque la lista no lo incluye.

### 2.2 Sin repo offline, el instalador en modo red muere
→ **Planificado en `plan-correcciones-sistema.md`, Fase 2 (punto 7).**
- `iso/pacman.conf` hace `Include = /etc/pacman.d/mirrorlist`, pero `pacman-mirrorlist` **no está** en `iso/packages.x86_64` (sí en el perfil upstream de archiso) y no existe `airootfs/etc/pacman.d/mirrorlist`.
- En modo red, `init_check_db()` (install.sh:377) hace `pacman -Sy --config /etc/pacman.conf` → pacman falla por Include inexistente → `die`. **Solo funciona la vía 100 % offline.**

### 2.3 El sistema instalado no podrá actualizar: mirrors de Arch comentados
→ **Planificado en `plan-correcciones-sistema.md`, Fase 2 (punto 6).**
- `configure_system` cambia el destino a `kinder-target/pacman.conf`, que incluye `/etc/pacman.d/mirrorlist` para `[core]`/`[extra]`. El paquete `pacman-mirrorlist` instala ese archivo **totalmente comentado** y no hay hook ni `sed`/`reflector` en el chroot. Primer `pacman -Syu` → "no servers configured".

### 2.4 Keymap del initramfs inconsistente (la contraseña LUKS puede dejar de validar)
→ **Planificado en `plan-correcciones-sistema.md`, Fase 2 (puntos 5 y 8).**
- En el chroot, `mkinitcpio -P` (línea 871) corre **antes** de escribir `/etc/vconsole.conf` con `KEYMAP=es` (línea 941). El hook `sd-vconsole` embebe vconsole.conf en tiempo de build → el prompt LUKS arranca en layout **US**.
- Además: consola live sin `vconsole.conf` (US), pero `keymap.xkb` de niri usa `pc+es`. Al regenerar el initramfs tras el primer update, el prompt LUKS **cambia de US a es** → una contraseña con caracteres sensibles al layout deja de validar.

### 2.5 Bug lógico en `bootstrap.sh`: los paquetes AUR-fallback se pierden silenciosamente
→ **Planificado en `plan-correcciones-sistema.md`, Fase 3.**
- `install_aur_packages()` (línea 254) lee `local -a aur_pkgs=("${aur_fallback[@]}")`, pero `aur_fallback` es **local de `install_pacman_packages()`** (ya destruida) — el global correcto es `AUR_FALLBACK`. Reproducido: con bash 5.3 no crashea, **devuelve array vacío** → cualquier paquete detectado como "no está en repos" nunca se instala vía AUR.

### 2.6 Sway es elegible pero está sin configurar
→ **Planificado en `plan-correcciones-sistema.md`, Fase 4 (decisión 10-dic: config mínima funcional).**
- No existe `/etc/skel/.config/sway`; `waybar/config.jsonc` solo tiene módulos `niri/*`; `sysmenu` usa `niri msg action…` (dpms-off/logout fallan). Elegir Sway = escritorio a defaults.

### 2.7 Cosas referenciadas que no se despliegan
→ **Planificado en `plan-correcciones-sistema.md`, Fases 1 y 6 (decisión 10-dic: quitar el módulo heymail).**
- `nautilus` (`Mod+E`) y `orca` — en `binds.kdl`, ausentes de las listas.
- Widget de waybar `custom/heymail` ejecuta `~/.local/bin/heymail-waybar` — **el script no existe** ni en `skel/.local/bin` ni en `scripts/`.
- `startup.kdl` arranca `swaybg` con `~/Imágenes/Wallpapers/nothing-dotmatrix-black.png` — **no se empaqueta ningún wallpaper**.

### 2.8 Repo offline: 6 de los 85 objetivos fallan la validación (instalación offline aborta)
Detalle completo y evidencia en `plan-correcciones-offline.md`. Resumen:
- `base-devel` (grupo no resoluble en el repo offline), `mate-polkit`, `xdg-desktop-portal-gnome` ausentes; `networkmanager`, `waybar`, `zen-browser-bin` con dependencias ausentes (28 paquetes en total).
- Causa raíz demostrada: `pacman -Sw --dbpath` con local db vacía **omite las dependencias ya instaladas en el host**; los 28 ausentes están todos instalados en la máquina de desarrollo.
- Los 3 paquetes AUR (`voxtype-bin`, `wvkbd`, `pi-coding-agent-bin`) **no están** en el repo offline pese a que `aur.lock` registra su build → el instalador los omite silenciosamente.

---

## 3. Seguridad

→ **Planificado en `plan-correcciones-sistema.md`, Fase 5 (decisión 10-dic: wheel con contraseña).**

- **Sudo sin contraseña para el usuario de escritorio** (`install.sh:858`: `NOPASSWD: ALL`). Para una distro "con LUKS2" es un hueco grande: cualquier proceso del usuario es root.
- La contraseña de usuario/hostname viajan en **variables de entorno exportadas** al chroot (`INSTALL_USER_PASS`) — visibles en `/proc` durante la instalación.
- `ufw` se instala pero **nunca se habilita** ni configura.
- `docs/security-audit.md` está desactualizado: dice "No .agents directories found" pero hoy hay 30 ficheros de skills de terceros en `iso/airootfs/etc/skel/.agents/` que se copian al home de cada usuario instalado.

## 4. Bugs menores / detalle
→ **Todos planificados en `plan-correcciones-sistema.md`, Fase 6.**

| Dónde | Problema |
|---|---|
| `scripts/calendar-menu:88` | Clicar el header del año "2026" → regex `^\d{1,2}` casa "20" → abre la nota del día 20 |
| `skel/.config/fish/fish_variables` | `fish_user_paths=/home/live/...` hardcodeado (usuario live que no existirá) |
| `scripts/osd` | `vol-down` no limita al 100 % (`-l 1.0` solo en `vol-up`) |
| `install.sh:473` | Typo "Confirama contraseña"; `get_user_pass_confirm` muere en vez de reintentar. *El nuevo diseño TUI ya lo resuelve por diseño (re-preguntar por campo, `die` prohibido en validación) — a implementar* |
| `install.sh:457` | Regex de usuario sin límite de longitud (useradd falla >32 chars) y acepta empezar por `_` |
| `scripts/build-iso.sh` | Al correr como root deja `iso/airootfs/opt/packages/` owned por root (setup-offline-repo sí restaura owner) |
| `bootstrap.sh:107` | `_load_packages_from_file` no recorta comentarios inline/whitespace (install.sh sí) |
| `iso/profiledef.sh` | `bootmodes` no incluye `uefi.grub` → todo `iso/grub/` está muerto en UEFI |
| `skel/.config/nvim/spell/` | `en_custom.txt` = 11.7 MB / 955k líneas de basura generada (incluye rutas `/Users/anua/...`); 24 MB de spell files van a la ISO y a cada home |
| README | Dice que el instalador "launches automatically" — la ISO hace autologin root y el motd pide ejecutarlo a mano. Referencia `CONTRIBUTING.md` que no existe. *Nota (10-dic tarde): el diseño TUI ya toma la decisión de auto-lanzar el instalador en tty1 (ver §7); falta implementarlo (plan-correcciones-offline.md, Fase 5)* |
| `install.sh` | En modo BIOS se crea y formatea la partición EFI de 2 GiB igualmente (512 MiB sería normal; en BIOS no se usa) |
| Repo offline | Mezcla variantes `x86_64_v3` y `x86_64_v4` de CachyOS de ejecuciones distintas (frágil en CPUs sin v4) |

## 5. Qué falta
→ **Planificado en `plan-correcciones-sistema.md`, Fase 7 (CI, sync configs↔skel, limpieza ISO, tests).**

1. **CI/CD**: no hay GitHub Actions (ni shellcheck, ni build de ISO, ni smoke test en QEMU).
2. **Sincronización `configs/desktop/` ↔ `iso/airootfs/etc/skel/`**: dos copias manuales idénticas hoy; nada las sincroniza (el mecanismo existe para `packages/`, falta para configs).
3. **Sway completo** (config + waybar por-WM) o quitar la opción del instalador.
4. **Wallpapers** empaquetados, script `heymail-waybar`, `rofi`/`nautilus`/`orca` en listas.
5. **Limpieza de `iso/packages.x86_64`**: hereda todo el paquete rescue de archiso (clonezilla, brltty, irssi, gpm, open-iscsi…) → ISO innecesariamente grande (que encima lleva 1.7 GB de repo offline).
6. **Tests** para el instalador (shellcheck + dry-run del chroot script).

## 6. Qué mejoraría (por orden de impacto)
→ **Este orden se operativiza en `plan-correcciones-sistema.md` (Fases 1–7); los puntos 1–2 y 5–6 son condición previa a regenerar el repo offline.**

1. Añadir `rofi` (+`nautilus`, `orca`) a `pacman-core.txt` y `pacman-mirrorlist` a `iso/packages.x86_64`.
2. En el chroot: `vconsole.conf` antes de `mkinitcpio -P`, y descomentar `mirrorlist` del destino (o `reflector`).
3. Arreglar `aur_fallback` → `AUR_FALLBACK` en `bootstrap.sh:254`.
4. Decisión sobre Sway: generar config o eliminar la opción.
5. Seguridad: repensar `NOPASSWD: ALL` y habilitar `ufw`.
6. CI: workflow con `shellcheck` + build de ISO + boot QEMU con `expect`.
7. `build-iso.sh` que sincronice también `configs/desktop → skel`.
8. Auto-lanzar el instalador en tty1 (coherente con README) y limpiar los spell files del nvim. *El auto-lanzamiento está ya decidido y diseñado (`design/installer-tui/DESIGN.md` §0 y Fase 5 de `plan-correcciones-offline.md`); queda implementar el unit systemd.*

## 7. Novedad del 10-dic: design system del instalador TUI

Commit `2f8027d` añade `design/installer-tui/` — el rediseño completo del instalador (bash + gum) como diseño, aún sin implementar en código:

- **Qué es**: asistente one-shot a pantalla completa en tty1, "tarjeta por fase" (cabecera de marca + progreso de segmentos + cuerpo + keybar), 8 pasos: DISCO → CUENTA → SISTEMA → RESUMEN (+ overlay CONFIRMAR) → PARTICIÓN/PAQUETES/CONFIGURACIÓN → PROGRESO → FALLO → FIN, más pantalla `toosmall` bajo 80×24.
- **Contenido del commit**: 23 frames mock (`frames/*.mock`, estados normal/empty/error/busy × 80×24 y 120×30), galería navegable (`gallery.html`), generador (`gen_frames.py`), tema `nothing-dark.json` (16 colores fbcon, 27/27 contrastes a depth 16). Commiteado en `a0505ad` tras la auditoría: `DESIGN.md` (spec completa: flujo, keymap, decisiones) y `png/` (+`.ansi`).
- **Problemas del instalador actual que el diseño resuelve** (todo pendiente de implementar): validación con `die` → re-preguntar por campo; `esc` = atrás en vez de abortar; resumen editable campo a campo; gauge + cola de registro + roster con duraciones para el pacstrap; fin del logo ASCII que desborda 80×24; errata "Confirama" y copy EN/ES mezclado (§4).
- **Decisión de producto que cierra**: auto-lanzar el instalador en el login de tty1 y reservar la tty para él (coherente con el README y con la Fase 5 de `plan-correcciones-offline.md`).
- **Preguntas abiertas del diseño** (DESIGN.md §8): confirmar test card de capacidades en la ISO, ruta de log superviviente al reinicio, y fijar gum como dependencia (el fallback numerado solo cubre menús, no formularios).
- **Relación con §3 seguridad**: `skills-lock.json` (sin commitear) fija la skill de terceros `tui-design` (`diegomarino/tui-design`) usada para producir este diseño — mismo patrón que las 30 ficheros de skills en `iso/airootfs/etc/skel/.agents/`.

## 8. Evidencia de los checks ejecutados

- `bash -n` correcto en todos los scripts (sintaxis).
- Diffs `configs/desktop/` vs `iso/airootfs/etc/skel/`: idénticos salvo `nvim/` (solo en skel).
- `pacman -Sp` contra `pacman-offline.conf` + `offline.db`, objetivo a objetivo: 6 fallos de 85.
- AUR RPC (`aur.archlinux.org/rpc/v5/info`): los 3 paquetes AUR vivos y mantenidos; `pi-coding-agent-bin` en AUR va por 1.9.0 (pin 1.8.0 desactualizado).
- `pacman -Qi`: los 28 paquetes ausentes del repo offline están todos instalados en el host.
- `ls -la iso/airootfs/opt/repo/`: los 536 ficheros con mtime 07:53 del 07-dic, tras el último commit del script (06:18) → el bug es reproducible, no transitorio.
- Diseño TUI (10-dic): lint de los 23 frames con 0 errores y 0 avisos de craft (solo WARN de acentuación española y `caps source=code`, aceptados); `git diff c459496..2f8027d` confirma que ningún fichero de código cambió — el nuevo commit es 100 % `design/`.
