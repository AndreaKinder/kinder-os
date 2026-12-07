# Kinder OS

A custom Linux distribution based on CachyOS with a cohesive "Nothing OS" inspired desktop experience.

## Overview

Kinder OS is a pre-configured Arch-based Linux distribution featuring:

- **Base System**: CachyOS (rolling release with `linux-cachyos` kernel)
- **Compositor**: Niri or Sway (Wayland tiling, user choice at install)
- **Terminal**: Foot, Ghostty, or Alacritty (user choice at install)
- **Status Bar**: Waybar with Nothing OS aesthetic
- **Application Launcher**: Rofi
- **Shell**: Fish
- **Editor**: Neovim (KinderNvim) + Micro
- **Browser**: Zen Browser
- **Theme**: "Nothing OS" / "TUIgreet" aesthetic (monochrome, dot-matrix, graphite/white/red, `<K>` branding)
- **Security**: LUKS2 full disk encryption, Btrfs with subvolumes

## Screenshots

> Screenshots will be added after first ISO build

## System Requirements

- **Architecture**: x86_64 (64-bit)
- **RAM**: 2GB minimum, 4GB recommended
- **Storage**: 20GB minimum for installation
- **Graphics**: GPU with Wayland support (Intel, AMD, or NVIDIA with proprietary drivers)

## Installation

### From ISO

1. Download the latest ISO from [GitHub Releases](https://github.com/AndreaKinder/kinder-os/releases)
2. Verify the checksum:
   ```bash
   sha256sum -c kinder-os-*.iso.sha256
   ```
3. Flash the ISO to a USB drive:
   ```bash
   sudo dd if=kinder-os-*.iso of=/dev/sdX bs=4M status=progress oflag=sync
   ```
4. Boot from the USB drive
5. The TUI installer launches automatically. Follow the prompts:
   - Select disk
   - Configure user (username, password)
   - Set LUKS2 encryption password
   - Choose compositor: **Niri** or **Sway**
   - Choose terminal: **Foot**, **Ghostty**, or **Alacritty**
   - Choose filesystem: **Btrfs** (recommended) or Ext4
   - Choose bootloader: **GRUB** or **systemd-boot**
   - Confirm and install
6. Reboot and enjoy!

### Package Lists

All packages are defined in the `packages/` directory:

| File | Contents |
|------|----------|
| `packages/pacman-core.txt` | Required packages (~60): base, desktop, audio, network, fonts, tools |
| `packages/pacman-niri.txt` | Niri compositor (selected at install) |
| `packages/pacman-sway.txt` | Sway compositor (selected at install) |
| `packages/pacman-foot.txt` | Foot terminal (selected at install) |
| `packages/pacman-ghostty.txt` | Ghostty terminal (selected at install) |
| `packages/pacman-alacritty.txt` | Alacritty terminal (selected at install) |
| `packages/aur.txt` | Required AUR packages: voxtype-bin, wvkbd, pi-coding-agent-bin |
| `packages/cargo.txt` | Optional Rust packages |

### Key Included Packages

- **Desktop**: waybar, mako, fuzzel, swaybg, swaylock, cliphist, rofi
- **Audio**: pipewire, wireplumber, playerctl
- **Network**: networkmanager, bluez, ufw
- **Tools**: github-cli, lazygit, chezmoi, ripgrep, fd
- **Hardware**: intel-media-driver, vulkan-intel
- **Apps**: zen-browser-bin, obsidian, firefoxpwa, espeak-ng

## Project Structure

```
kinder-os/
├── iso/                # Arch ISO profile (build system)
│   ├── airootfs/       # Root filesystem for live ISO
│   │   ├── root/       # Installer script (install.sh)
│   │   ├── etc/skel/   # Dotfiles and user config templates
│   │   ├── opt/packages/ # Offline package repository
│   │   └── usr/share/  # Branding assets
│   ├── grub/           # GRUB boot configuration
│   └── packages.x86_64 # Live environment packages
├── configs/desktop/    # Desktop configuration source
├── scripts/            # Installation and utility scripts
├── assets/branding/    # Logo and branding assets
├── packages/           # Package list definitions
└── docs/               # Documentation
```

## Custom Utilities

| Script | Purpose |
|--------|---------|
| `sysmenu` | System menu (Wi-Fi, Bluetooth, audio, brightness, power) |
| `osd` | On-screen display for volume/brightness |
| `calendar-menu` | Visual calendar with daily notes integration |
| `niri-touch-gestures` | Touchscreen gesture daemon for Niri |
| `replace-pi-logo.sh` | Replace Pi Code logo with Kinder OS `<K>` logo |

## Documentation

- [Build and Release Guide](docs/build-and-release.md)
- [Branding Guidelines](docs/branding.md)
- [Security Audit](docs/security-audit.md)

## Building the ISO

```bash
# Clone the repo
git clone https://github.com/AndreaKinder/kinder-os.git
cd kinder-os

# (Optional) Populate offline package repository for 100% offline install
./scripts/setup-offline-repo.sh

# Build the ISO
sudo ./scripts/build-iso.sh

# The ISO will be in ./out/
```

## Contributing

We welcome contributions! Please see [CONTRIBUTING.md](CONTRIBUTING.md) for guidelines.

## License

This project is licensed under the AGPL-3.0-or-later License - see the [LICENSE](LICENSE) file for details.

## Credits

- Based on [CachyOS](https://cachyos.org/)
- Desktop environment inspired by [Nothing OS](https://nothing.tech/)
- Built with open-source tools and community packages

---

**Kinder OS** - A Nothing OS-inspired Linux desktop experience
