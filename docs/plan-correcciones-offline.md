# Plan de correcciones — repo offline roto y paquetes no obtenibles

**Fecha:** 2026-12-10
**Complementa:** `auditoria-proyecto-2026-12-10.md` (apartado 2.8)
**Objetivo:** que la instalación offline desde la ISO funcione, que los paquetes que fallaron al obtenerse (pacman + AUR) queden todos en el repo offline y que el instalador TUI **arranque automáticamente** al boot del medio live.

---

## 1. Diagnóstico (verificado)

### 1.1 Validación del instalador sobre el repo offline actual
Comando: `pacman -Sp --config iso/airootfs/etc/pacman-offline.conf --dbpath <db con offline.db> -- <paquete>`, sobre los 85 objetivos (74 de `packages/pacman-*.txt` + 14 extras de `load_packages()` + 3 de `packages/aur.txt`).

**6 objetivos fallan:**

| Paquete que falla | Causa raíz |
|---|---|
| `base-devel` | Grupo sin registro en el repo offline (los 26 miembros sí están; `pacman -Sp` no resuelve grupos) |
| `mate-polkit` | Ausente del repo |
| `xdg-desktop-portal-gnome` | Ausente del repo |
| `networkmanager` | Deps ausentes: `libndp`, `libnewt`, `libteam`, `mobile-broadband-provider-info`, `pcsclite`, `pps-tools` |
| `waybar` | Deps ausentes: `atkmm`, `cairomm`, `fmt`, `jsoncpp`, `glibmm`, `gtkmm3`, `pangomm`, `libsigc++`, `spdlog`, `gtk-layer-shell`, `libdbusmenu-gtk3`, `libmpdclient`, `sndio`, `hidapi`, `gpsd`, `sdl2`… |
| `zen-browser-bin` | Deps ausentes (cascada vía `ffmpeg4.4`): `gsm`, `libsm`, `libass`, `libavc1394`, `libiec61883`, `libraw1394`, `libunibreak`, `sdl3`… |

### 1.2 Lista completa de los 28 paquetes ausentes del repo offline

```
atkmm  cairomm  fmt  gsm  gtk-layer-shell  hidapi  jsoncpp  libavc1394
libdbusmenu-gtk3  libiec61883  libmpdclient  libndp  libnewt  libraw1394
libsigc++  libsm  libteam  libunibreak  libass  mate-polkit
mobile-broadband-provider-info  pangomm  pcsclite  pps-tools  sdl2  sndio
spdlog  xdg-desktop-portal-gnome          (+ base-devel como grupo)
```

### 1.3 AUR: los 3 de `packages/aur.txt` NO están en el repo offline

| Paquete | Estado AUR (RPC) | Estado en la ISO |
|---|---|---|
| `voxtype-bin` | vigente, mantenido; pin 1.3.2 = AUR | **Ausente** (ni `.pkg` ni entrada en `offline.db`) |
| `wvkbd` | vigente, mantenido; 0.21 = pin | **Ausente** |
| `pi-coding-agent-bin` | vigente, mantenido; **AUR 1.9.0 vs pin 1.8.0** | **Ausente** |

`packages/aur.lock` registra su build (07-dic 04:40 UTC) y los PKGBUILDs están pineados en `packages/aur/*/`, pero los `.pkg.tar.zst` no llegaron al repo. El instalador los omite silenciosamente ("opcionales no disponibles").

### 1.4 Causa raíz demostrada (bug de `scripts/setup-offline-repo.sh`)

- Los 28 ausentes **están todos instalados en el host** (`pacman -Qi` 29/29) → `pacman -Sw` omitió exactamente las dependencias ya instaladas.
- Todo el repo se descargó a las 07:53 del 07-dic **con la versión ya parcheada** del script (la del `--dbpath` con local db vacía, líneas 161-169) → **el truco del aislamiento no funciona**: pacman sigue resolviendo contra el sistema real.
- No es transitorio: es reproducible con la versión actual del script.
- Nota adicional: el repo mezcla variantes `x86_64_v3` y `x86_64_v4` (p. ej. `gcc` v3, `waybar` v4) de ejecuciones distintas.

Los 74 paquetes de las listas pacman **sí están disponibles upstream** (todos resuelven en los repos del host): los fallos son del pipeline del repo offline, no de paquetes muertos.

---

## 2. Plan de correcciones

> **Nota (10-dic tarde):** el rediseño del instalador ya existe como diseño en `design/installer-tui/` (commit `2f8027d`, spec en `design/installer-tui/DESIGN.md`): asistente one-shot a pantalla completa en tty1, 8 pasos, re-preguntar por campo en vez de `die`, `esc` = atrás, pantalla FALLO con `enter` reintentar. La **Fase 4** y la **Fase 5** de este plan deben implementarse **dentro de ese rediseño** (rama B del DESIGN.md §9), no sobre el instalador scroll-only actual.

### Fase 1 — Script de descarga con cierre explícito (fix raíz)

**`scripts/setup-offline-repo.sh`:**
1. Sustituir el enfoque `pacman -Sw --dbpath <empty>` por **cierre de dependencias explícito**:
   - Para cada objetivo: `pactree -d 99 "$p"` (limpiando los adornos del árbol) y añadir todos los nodos a la lista de descarga.
   - Pasar **todos** los miembros como targets explícitos de `pacman -Sw` (los targets explícitos nunca se omiten, esté o no instalado en el host).
2. Mantener el retry por paquete, pero iterando sobre el cierre completo (no solo los top-level).
3. Añadir una **verificación final** dentro del script: para cada objetivo, `pacman -Sp` contra un dbpath que solo contenga `offline.db` (como hace el instalador) → fallar si algo no resuelve. Así no vuelve a quedarse un repo cojo.
4. (Opcional) Normalizar la variante v3/v4: parámetro para fijar la variante CachyOS deseada y avisar si el repo queda mixto.

### Fase 2 — Listas de paquetes

5. **`packages/pacman-core.txt`**: quitar `base-devel` (toolchain de compilación innecesaria en el destino; además el grupo no se resuelve contra el repo offline). Si se quiere toolchain para AUR a posteriori, documentarlo en el README, no en core.
6. Añadir a `pacman-core.txt` los paquetes que el escritorio usa y faltan: `rofi`, `nautilus`, `orca` (auditoría §2.1/§2.7).
7. `packages/aur/`: actualizar el pin de `pi-coding-agent-bin` a 1.9.0 (revisar el PKGBUILD antes de commitear).

### Fase 3 — Regenerar y verificar el repo offline

8. Ejecutar: `sudo ./scripts/setup-offline-repo.sh` (con el fix de Fase 1).
9. Ejecutar: `./scripts/build-aur-packages.sh` (build de voxtype-bin, wvkbd, pi-coding-agent-bin al repo; verificar que esta vez los `.pkg` llegan a `iso/airootfs/opt/repo/` y `offline.db` los contiene).
10. **Verificación de aceptación** (la misma que reveló el bug):
    - `pacman -Sp` objetivo a objetivo contra `offline.db` → **0 fallos de 85**.
    - `pacman -Sl offline` debe contener los 3 AUR.
    - Sin ficheros `.part` y sin paquetes huérfanos (`*.pkg` sin entrada en db).

### Fase 4 — Blindaje del instalador (para que esto no vuelva a colarse)

11. **`iso/airootfs/root/install.sh`** — `resolve_packages()`: además de los targets, validar el **cierre de dependencias**: fallar con mensaje claro (listar los paquetes faltantes vía el error de pacman) si alguna dep no es resoluble — hoy ya falla pero el mensaje solo lista targets.
12. Para los AUR opcionales: si ninguno está disponible, avisar **de forma destacada** (hoy es una línea fácil de perder) de que el sistema quedará sin voxtype/wvkbd/pi.

### Fase 5 — Auto-arranque del instalador TUI en el medio live

Hoy la ISO hace autologin de `root` en tty1 (`getty@tty1.service.d/autologin.conf`) y el motd pide ejecutar `/root/install.sh` a mano, pero el README promete que el instalador arranca automáticamente. Se implementa el auto-arranque de forma robusta. **El diseño TUI (`DESIGN.md` §0) ya toma la decisión: lanzar el instalador automáticamente en el login y reservar la tty para él** — este unit es la implementación de esa decisión. Pasos:

13. **Nueva unidad systemd en el airootfs** `iso/airootfs/etc/systemd/system/kinder-installer.service`:
    ```ini
    [Unit]
    Description=Kinder OS - TUI installer (auto-start)
    After=getty@tty1.service network-online.target
    Wants=network-online.target
    ConditionPathExists=/root/install.sh

    [Service]
    Type=oneshot
    StandardInput=tty
    StandardOutput=tty
    TTYPath=/dev/tty1
    TTYReset=yes
    TTYVTDisallocate=yes
    ExecStart=/root/install.sh
    ExecStartPost=/usr/bin/systemctl --no-wall reboot

    [Install]
    WantedBy=getty.target
    ```
14. **Habilitarla**: `ln -s /etc/systemd/system/kinder-installer.service` en `getty.target.wants/` dentro del airootfs (mkarchiso copia el árbol tal cual).
15. **Comportamiento en fallo/cancelación**: envolver `ExecStart` en un wrapper (`/root/run-installer.sh`) que si `install.sh` sale != 0 o el usuario cancela, muestre un menú minimal (`gum choose`: "Reintentar instalador / Shell root / Apagar") en vez de un loop de crash. Nunca `Restart=` infinito del unit. *Alinear con la pantalla FALLO del diseño TUI (`DESIGN.md` §2/§4): `enter` = reintentar, `ctrl+c` = salir; el wrapper solo cubre el caso de que el TUI muera antes de poder pintarse.*
16. **Exclusiones**: no arrancar en consolas de serie ni en el modo accesibilidad (`ConditionKernelCommandLine=!accessibility=on` o condición equivalente en el wrapper), y seguir respetando `script=` de `.automated_script.sh` (el auto-arranque solo si no hay script automatizado).
17. **Coherencia docs**: actualizar el motd ("El instalador arranca automáticamente; Ctrl-C para un shell") y dejar el README tal cual ya está (su frase pasa a ser cierta).

### Criterios de aceptación globales

- [ ] `pacman -Sp` offline: 0/85 fallos.
- [ ] `voxtype-bin`, `wvkbd`, `pi-coding-agent-bin` presentes en `offline.db`.
- [ ] `setup-offline-repo.sh` idempotente (re-ejecutarlo no pierde los AUR ya copiados).
- [ ] La verificación final del script falla con código != 0 si falta algo (test: borrar adrede un `.pkg` y comprobar que lo detecta).
- [ ] Boot QEMU: el TUI del instalador aparece solo en tty1 sin intervención.
- [ ] Ctrl-C o cancelación en el instalador ofrece reintento/shell y no reinicia en bucle.
- [ ] Con `script=` en cmdline (o modo accesibilidad) el auto-arranque se inhibe.

---

## 3. Fuera de alcance de este plan (en la auditoría)

El resto de bugs de `auditoria-proyecto-2026-12-10.md` (rofi/mirrorlist/vconsole, bootstrap `AUR_FALLBACK`, Sway, seguridad, CI…) están planificados en `plan-correcciones-sistema.md`; este plan cubre el pipeline del repo offline, los paquetes que fallaron al obtenerse y el auto-arranque del instalador TUI. Las Fases 2 (listas) de ambos planes comparten paso para regenerar el repo offline una sola vez.
