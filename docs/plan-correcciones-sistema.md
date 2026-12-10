# Plan de correcciones — sistema instalado roto, seguridad e infra

**Fecha:** 2026-12-10
**Complementa:** `auditoria-proyecto-2026-12-10.md` (apartados 2.1–2.7, §3, §4, §5) y `plan-correcciones-offline.md`.
**Objetivo:** que el sistema que instala Kinder OS arranque completo (lanzador, menú, calendario, wallpaper), que pueda actualizarse (mirrors), que el prompt LUKS valide siempre, y cerrar los huecos de seguridad y de infraestructura del repo.

**Decisiones de producto ya tomadas (10-dic):**
- **Sway**: se mantiene la opción del instalador con *config mínima funcional* (Fase 4).
- **heymail-waybar**: se quita el módulo de waybar hasta que exista el script (Fase 6).
- **Sudo**: usuario de escritorio → grupo `wheel` **con contraseña**; se elimina `NOPASSWD: ALL` (Fase 5).

---

## 0. Orden de ejecución (coordinación con el plan offline)

Las **Fase 1** de este plan y la **Fase 2** de `plan-correcciones-offline.md` tocan las mismas listas de paquetes. **No regenerar el repo offline (Fase 3 del plan offline) hasta completar ambas**: si se regenera antes de añadir `rofi`/`nautilus`/`orca`, el repo nuevo nace cojo otra vez.

1. Listas de paquetes (este plan, Fase 1 + plan offline Fase 2).
2. Regenerar repo offline (plan offline, Fases 3–4).
3. Resto de fases de este plan (2–7), en orden.

---

## Fase 1 — Paquetes que rompen el escritorio (auditoría §2.1, §2.7)

1. **`packages/pacman-core.txt`**: añadir `rofi`, `nautilus`, `orca`. Decidir `fuzzel`: si nadie lo usa (grep en configs y scripts), quitarlo en la misma pasada.
2. **`iso/packages.x86_64`**: añadir `pacman-mirrorlist` (Fase 2 de este plan lo necesita).
3. **Wallpaper**: empaquetar `nothing-dotmatrix-black.png` en `iso/airootfs/etc/skel/.local/share/backgrounds/` y ajustar la ruta de `startup.kdl` (`~/Imágenes/Wallpapers/` → `~/.local/share/backgrounds/`).
4. **Blindaje anti-regresión** (para que esto no vuelva a colarse): check en `build-iso.sh` (o en la validación del instalador) que extraiga los binarios referenciados de `binds.kdl`, `waybar/config.jsonc` y `scripts/sysmenu`, y verifique que cada uno está en alguna lista de `packages/` o en `iso/packages.x86_64`. Fallar el build si falta alguno.

## Fase 2 — Chroot: mkinitcpio y mirrors (auditoría §2.2, §2.3, §2.4)

5. **`install.sh`**: escribir `/etc/vconsole.conf` (`KEYMAP=es`) en el destino **antes** de `mkinitcpio -P` (línea 871). Mover el bloque de línea 941 arriba del build del initramfs.
6. **Mirrors del destino**: tras copiar `pacman.conf` al target, descomentar el mirrorlist (o generar uno mínimo con `sed` sobre el de pacman-mirrorlist). Alternativa: incluir `reflector` opcional + servicio oneshot. Decidir en implementación; lo mínimo es que el primer `pacman -Syu` del instalado no muera con "no servers configured".
7. **Mirrors del live**: crear `iso/airootfs/etc/pacman.d/mirrorlist` con: `Server = file:///opt/repo/$repo/os/$arch` (repo offline embebido, como `pacman-offline.conf`) **más** un mirror real de Arch para el modo red. Verificar que `iso/pacman.conf` y `pacman-offline.conf` comparten ese include sin conflicto.
8. **Layout de la consola live**: desplegar `vconsole.conf` también en el airootfs (consola live en `es`, coherente con `keymap.xkb` de niri) — así el initramfs regenerado tras updates no cambia el layout del prompt LUKS.

**Verificación (QEMU):** boot en modo red → `init_check_db()` no muere; tras instalar, en el target `pacman -Syu` resuelve; prompt LUKS valida una contraseña con caracteres sensibles al layout (`es`).

## Fase 3 — `bootstrap.sh` (auditoría §2.5)

9. Línea 254: `aur_fallback` → `AUR_FALLBACK` (el global; el local de `install_pacman_packages()` ya está destruido en ese punto).
10. Añadir `shellcheck` al CI (Fase 7) — habría detectado el local-vs-global. Regla del proyecto: ningún script nuevo sin `shellcheck` limpio.

## Fase 4 — Sway: config mínima funcional (auditoría §2.6)

11. **`skel/.config/sway/config`**: binds equivalentes a los de niri (`binds.kdl`): lanzador `rofi`, `sysmenu`, `nautilus` (Mod+E), osd, capturas, y salida de sesión vía `swaymsg exit`.
12. **Waybar por-WM**: `waybar/config.sway.jsonc` que reutilice los módulos no-`niri/*` del config actual (los módulos `niri/msg`/`niri/workspaces` se sustituyen por `sway/workspaces`); `waybar` elige config por variable de entorno o script wrapper según el compositor activo.
13. **`scripts/sysmenu`**: detección de compositor (`[ -n "$SWAYSOCK" ]` → `swaymsg …`; `niri msg` en caso contrario) para que dpms-off y logout funcionen en ambos.
14. **Mínimo no negociable**: si en la implementación algo no puede quedar funcional, la opción vuelve a la mesa (quitarla) — no se vuelve a permitir Sway a defaults.

## Fase 5 — Seguridad (auditoría §3)

15. **Sudo**: en el chroot, añadir el usuario a `wheel` (con contraseña) y eliminar la línea `NOPASSWD: ALL` de `install.sh:858`. El usuario **live** puede conservar NOPASSWD si la instalación lo necesita (decidir en implementación; el wheel del target nunca).
16. **Contraseñas fuera de `ENV`**: dejar de exportar `INSTALL_USER_PASS` al chroot (visible en `/proc`). Escribir la contraseña en un fichero temporal dentro del chroot con permisos `600` (tmpfs), consumirla con `chpasswd`/`useradd --password` y borrarla inmediatamente.
17. **`ufw`**: habilitarlo en el chroot (`ufw default deny incoming`, `ufw default allow outgoing`, `ufw enable` + `systemctl enable ufw` en el target).
18. **`docs/security-audit.md`**: actualizar con fecha nueva, inventario de las skills de terceros en `iso/airootfs/etc/skel/.agents/` (30 ficheros hoy) y la decisión de si se distribuyen a cada home instalado o solo al live. Mismo criterio para `skills-lock.json` (raíz del repo, sin commitear): commitearlo o ignorarlo de forma consciente.

## Fase 6 — Bugs menores (auditoría §4)

Checklist, una entrada por fila de la tabla:

- [ ] `scripts/calendar-menu:88`: regex del header del año (`^\d{1,2}` casa "20") → anclar el parseo al formato real del header.
- [ ] `skel/.config/fish/fish_variables`: eliminar el `fish_user_paths=/home/live/...` hardcodeado (o parametrizarlo al primer arranque).
- [ ] `scripts/osd`: limitar `vol-down` con `-l 1.0` como en `vol-up`.
- [ ] `install.sh:457`: regex de usuario con límite (`^[a-z_][a-z0-9_-]{0,31}$`) — el propio shellcheck/motivo: useradd falla >32 chars. (La errata "Confirama" y el re-ask se resuelven con el rediseño TUI, ver Fase 7.)
- [ ] `scripts/build-iso.sh`: restaurar owner de `iso/airootfs/opt/packages/` (o del árbol que toque) al correr como root.
- [ ] `bootstrap.sh:107`: recortar comentarios inline/whitespace en `_load_packages_from_file` (paridad con install.sh).
- [ ] `iso/profiledef.sh`: incluir `uefi.grub` en `bootmodes` **o** eliminar `iso/grub/` si la decisión es GRUB solo en BIOS.
- [ ] `skel/.config/nvim/spell/`: regenerar `en_custom.txt` limpio (11.7 MB / 955k líneas con rutas `/Users/anua/...`); 24 MB de spell files fuera de la ISO y de cada home.
- [ ] README: corregir la frase del auto-arranque (cierra con la Fase 5 de `plan-correcciones-offline.md` + `DESIGN.md`) y crear o quitar la referencia a `CONTRIBUTING.md`.
- [ ] `install.sh`: en modo BIOS, partición EFI de 512 MiB (o ninguna si no se usa); hoy 2 GiB.
- [ ] Widget `custom/heymail` de waybar: **quitar el módulo** (decisión 10-dic). Vuelve cuando exista la integración con HEY.
- [ ] `fuzzel`: quitar si nadie lo usa (decisión de Fase 1).

## Fase 7 — Infraestructura (auditoría §5)

19. **CI (GitHub Actions)**: workflow con (a) `shellcheck` sobre `scripts/` e `install.sh`/`bootstrap.sh`, (b) build de ISO en runner, (c) smoke test QEMU con `expect`/`pexpect`: boot → TUI aparece en tty1 → instalación offline → reboot → login. Empezar por (a) y (c); el build de ISO puede ir en job separado programado.
20. **Sync `configs/desktop/` ↔ `skel/`**: extender `build-iso.sh` para copiar `configs/desktop/` → `iso/airootfs/etc/skel/` en cada build (elimina las dos copias manuales).
21. **Limpieza de `iso/packages.x86_64`**: podar el paquete rescue de archiso (clonezilla, brltty, irssi, gpm, open-iscsi…) manteniendo lo estrictamente necesario para boot/rescate mínimo; la ISO lleva encima 1.7 GB de repo offline.
22. **Rediseño TUI**: la implementación de la rama B (`design/installer-tui/DESIGN.md` §9) absorbe los fixes de UX del instalador (re-pask, errata, copy ES, resumen editable). Este plan no los duplica; coordinar el orden: rediseño TUI después de Fases 1–5 para no re-trabajar el `install.sh` actual.

---

## Criterios de aceptación globales

- [ ] Boot QEMU (modo red): instalación completa sin `die`; sistema instalado con lanzador, menú de sistema, calendario, wallpaper y `Mod+E` funcionando.
- [ ] En el sistema instalado: `pacman -Syu` resuelve sin editar nada a mano.
- [ ] Contraseña LUKS con caracteres sensibles al layout valida tras instalar y tras el primer update.
- [ ] El check anti-regresión de binarios (Fase 1.4) falla el build si un binario referenciado no está en las listas (test: quitar `rofi` adrede y comprobar).
- [ ] `shellcheck` limpio en CI sobre todos los scripts del repo.
- [ ] `sudo` en el sistema instalado pide contraseña (test: `sudo -n true` debe fallar como usuario).
- [ ] No queda `INSTALL_USER_PASS` (ni equivalente) exportado en el entorno del chroot.
- [ ] `ufw status` = active en el sistema instalado.
- [ ] Elegir Sway en el instalador produce un escritorio funcional (binds, waybar, sysmenu).
- [ ] ISO sin spell files de nvim basura ni paquete rescue innecesario.

---

## Nota de alcance

Los fixes del repo offline (pacman/AUR/auto-arranque) siguen en `plan-correcciones-offline.md`; el rediseño del instalador TUI vive en `design/installer-tui/DESIGN.md`. Este plan no duplica nada de eso: sus Fases 1–2 comparten el paso de "listas de paquetes" con la Fase 2 del plan offline para regenerar el repo una sola vez.
