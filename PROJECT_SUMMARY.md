# 🐢 💨 Kinder OS - Proyecto Completo

**Estado:** ✅ Listo para build de ISO  
**Fecha:** 2026-12-07  
**Último commit:** `2136e0b`

---

## 📦 Contenido del Repo

### Estructura Principal
```
kinder-os/
├── iso/                          # Arch ISO profile (build system)
│   ├── airootfs/                 # Root filesystem para live ISO
│   │   ├── root/                 # Installer script (install.sh)
│   │   ├── etc/skel/             # Dotfiles y user config templates
│   │   │   ├── .config/          # Desktop configs (Niri, Waybar, etc.)
│   │   │   ├── .local/bin/       # Custom scripts (sysmenu, osd, etc.)
│   │   │   └── .agents/skills/   # AI skills (6 skills)
│   │   ├── opt/packages/         # Offline package repository
│   │   └── usr/share/            # Branding assets
│   ├── grub/                     # GRUB boot configuration
│   └── packages.x86_64           # Live environment packages
├── configs/desktop/              # Desktop configuration source
├── scripts/                      # Installation and utility scripts
├── assets/branding/              # Logo and branding assets
├── packages/                     # Package list definitions
└── docs/                         # Documentation
```

### Skills Incluidas (6 total)

| Skill | Tipo | Descripción |
|-------|------|-------------|
| **system-automation** | NUEVA | Gestión completa del sistema (paquetes, servicios, red, audio, updates, storage, users) |
| **notas** | ADAPTADA | Gestión de notas portable (vault configurable, templates, scripts) |
| **skill-architect** | Genérica | Diseño de skills para agentes AI |
| **dashboard-designer** | Genérica | Diseño de dashboards de datos |
| **find-skills** | Genérica | Búsqueda de skills en ecosistema abierto |
| **implement-plan-phase** | Genérica | Implementación de fases de plan |

### KinderNvim

- **Base:** LazyVim con 69 plugins
- **Características:** obsidian.nvim, avante (AI), minuet-ai, custom Pi assistant
- **Keybindings:** `<leader>a` (AI), `<leader>o` (Obsidian/Notas)
- **Temas:** 20+ temas lazy-loaded
- **Fixes:** Vault path configurable via `NOTES_VAULT` env var

---

## 🎯 Características del Sistema

### Desktop Environment
- **Compositor:** Niri o Sway (Wayland tiling, selección en installer)
- **Terminal:** Foot, Ghostty, o Alacritty (selección en installer)
- **Status Bar:** Waybar con estética Nothing OS
- **Launcher:** Rofi
- **Shell:** Fish
- **Editor:** Neovim (KinderNvim) + Micro
- **Browser:** Zen Browser

### Tema Visual
- **Estética:** Nothing OS (monocromático, dot-matrix, graphite/white/red)
- **Branding:** `<K>` logo (monochrome K)
- **Fuentes:** Space Grotesk, Doto, MesloLGS Nerd Font Mono

### Sistema
- **Base:** CachyOS (Arch-based, rolling release)
- **Kernel:** linux-cachyos (optimizado)
- **Boot:** Limine o systemd-boot o GRUB
- **Filesystem:** Btrfs con subvolúmenes (@, @home, @log, @pkg)
- **Cifrado:** LUKS2 full disk encryption
- **Audio:** PipeWire + WirePlumber
- **Network:** NetworkManager + UFW firewall

### Paquetes Principales (~60 core + opcionales)
- **Desktop:** waybar, mako, fuzzel, swaybg, swaylock, cliphist, rofi
- **Audio:** pipewire, wireplumber, playerctl
- **Network:** networkmanager, bluez, ufw
- **Tools:** github-cli, lazygit, chezmoi, ripgrep, fd
- **Hardware:** intel-media-driver, vulkan-intel
- **Apps:** zen-browser-bin, obsidian, firefoxpwa, espeak-ng
- **AUR:** voxtype-bin (voice), wvkbd (virtual keyboard), pi-coding-agent-bin

### Custom Scripts
| Script | Propósito |
|--------|-----------|
| `sysmenu` | Menú de sistema (Wi-Fi, Bluetooth, audio, brillo, power) |
| `osd` | On-screen display para volumen/brillo |
| `calendar-menu` | Calendario visual con daily notes |
| `niri-touch-gestures` | Gestos táctiles para Niri |
| `replace-pi-logo.sh` | Reemplazar logo de Pi Code con `<K>` |

---

## 🛠️ Build de ISO

### Requisitos
- Arch-based system (CachyOS, Arch, EndeavourOS)
- `sudo pacman -S archiso squashfs-tools xorriso grub`
- ~10GB espacio libre en `/tmp`

### Pasos

1. **Clonar repo:**
   ```bash
   git clone https://github.com/AndreaKinder/kinder-os.git
   cd kinder-os
   ```

2. **Populate offline repo (opcional, para instalación 100% offline):**
   ```bash
   ./scripts/setup-offline-repo.sh
   ```

3. **Build ISO:**
   ```bash
   sudo ./scripts/build-iso.sh
   ```

4. **Verificar:**
   ```bash
   sha256sum -c out/kinder-os-*.iso.sha256
   ```

5. **Test en QEMU (opcional):**
   ```bash
   qemu-system-x86_64 -enable-kvm -m 4G \
     -drive file=out/kinder-os-*.iso,format=raw,if=cdrom \
     -boot d -bios /usr/share/ovmf/x64/OVMF_CODE.fd
   ```

6. **Flashear a USB:**
   ```bash
   sudo dd if=out/kinder-os-*.iso of=/dev/sdX bs=4M status=progress oflag=sync
   ```

---

## 📄 Documentación

- [README.md](README.md) - Visión general del proyecto
- [RELEASE_NOTES.md](RELEASE_NOTES.md) - Notas de release v1.0.0
- [docs/branding.md](docs/branding.md) - Guidelines de marca
- [docs/security-audit.md](docs/security-audit.md) - Auditoría de seguridad
- [docs/build-and-release.md](docs/build-and-release.md) - Guía de build y release

---

## 🚀 Instalación

El installer TUI (con `gum`) guía al usuario:

1. Selección de disco
2. Configuración de usuario (username, password)
3. Contraseña LUKS2
4. Selección de compositor: **Niri** o **Sway**
5. Selección de terminal: **Foot**, **Ghostty**, o **Alacritty**
6. Filesystem: **Btrfs** (recomendado) o Ext4
7. Bootloader: **GRUB** o **systemd-boot**
8. Confirmar e instalar

Post-instalación:
- Dotfiles copiados desde skel
- Skills copiadas a `~/.agents/skills/`
- KinderNvim copiado a `~/.config/nvim/`
- Logo de Pi Code reemplazado con `<K>`
- Servicios habilitados: NetworkManager, greetd, bluetooth, pipewire

---

## 📊 Estadísticas del Proyecto

| Métrica | Valor |
|---------|-------|
| **Commits** | 11 |
| **Archivos en ISO** | ~200+ |
| **Skills** | 6 |
| **Plugins Neovim** | 69 |
| **Paquetes core** | ~60 |
| **Paquetes AUR** | 3 |
| **Líneas de código (installer)** | ~495 |
| **Líneas de código (bootstrap)** | ~588 |
| **Tamaño ISO estimado** | ~2-3 GB (con offline repo) |

---

## 🤝 Contribuir

Contribuciones son bienvenidas:
- Fork el repo
- Crea una rama feature
- Commit tus cambios
- Push y abre Pull Request

Ver [CONTRIBUTING.md](CONTRIBUTING.md) para guidelines.

---

## 📄 Licencia

AGPL-3.0-or-later. Ver [LICENSE](LICENSE).

---

## 🙏 Créditos

- **Base:** [CachyOS](https://cachyos.org/)
- **Estética:** Inspirada en [Nothing OS](https://nothing.tech/)
- **Desktop:** [Niri](https://niri-wm.github.io/) Wayland compositor
- **Neovim:** [LazyVim](https://lazyvim.github.io/) distribution
- **AI Skills:** [Agent Skills](https://github.com/agent-skills) standard
- **Herramientas:** Open-source tools y community packages

---

**Kinder OS** - A Nothing OS-inspired Linux desktop experience

🐢 💨 *Built with Turbotuga™, [Codely](https://codely.com)'s mascot*
