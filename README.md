# Kinder OS

A custom Linux distribution based on CachyOS with a cohesive "Nothing OS" inspired desktop experience.

## Overview

Kinder OS is a pre-configured Arch-based Linux distribution featuring:

- **Base System**: CachyOS (rolling release with `linux-cachyos` kernel)
- **Desktop Environment**: Niri (Wayland compositor)
- **Status Bar**: Waybar with Nothing OS aesthetic
- **Application Launcher**: Rofi
- **Terminal**: Foot terminal emulator
- **Shell**: Fish + Zsh
- **Theme**: "Nothing OS" / "TUIgreet" aesthetic (monochrome, dot-matrix, graphite/white/red)

## Screenshots

> Screenshots will be added in Phase 4

## System Requirements

- **Architecture**: x86_64 (64-bit)
- **RAM**: 2GB minimum, 4GB recommended
- **Storage**: 20GB minimum for installation
- **Graphics**: GPU with Wayland support (Intel, AMD, or NVIDIA with proprietary drivers)

## Installation

### From ISO

1. Download the latest ISO from [GitHub Releases](https://github.com/AndreaKinder/kinder-os/releases)
2. Flash the ISO to a USB drive:
   ```bash
   sudo dd if=kinderso-*.iso of=/dev/sdX bs=4M status=progress oflag=sync
   ```
3. Boot from the USB drive
4. Run the console installer: `kinderso-install`
5. Follow the on-screen instructions

### Post-Installation

After installation, you can run the bootstrap script to apply additional configurations:

```bash
./scripts/bootstrap.sh
```

## Project Structure

```
kinder-os/
├── configs/          # System configurations
├── scripts/          # Installation and utility scripts
├── assets/           # Branding (logo, wallpapers, icons)
├── packages/         # Package lists (pacman, AUR, cargo)
└── docs/             # Documentation
```

## Documentation

- [Installation Guide](docs/installation.md)
- [Customization Guide](docs/customization.md)
- [Package List](docs/packages.md)
- [Branding Guidelines](docs/branding.md)

## Contributing

We welcome contributions! Please see [CONTRIBUTING.md](CONTRIBUTING.md) for guidelines.

## License

This project is licensed under the AGPL-3.0-or-later License - see the [LICENSE](LICENSE) file for details.

## Credits

- Based on [CachyOS](https://cachyos.org/)
- Desktop environment inspired by Nothing OS
- Built with open-source tools and community packages

---

**Kinder OS** - A Nothing OS-inspired Linux desktop experience
