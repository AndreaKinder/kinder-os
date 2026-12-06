# Kinder OS v1.0.0

**First stable release of Kinder OS** - A Nothing OS-inspired Linux distribution based on CachyOS.

## 🎯 What is Kinder OS?

Kinder OS is a custom Arch-based Linux distribution featuring:
- **Desktop:** Niri or Sway (Wayland compositor)
- **Theme:** Nothing OS aesthetic (monochrome, dot-matrix typography)
- **Terminal:** Foot, Ghostty, or Alacritty (user choice)
- **Shell:** Fish with custom aliases and completions
- **Editor:** Neovim (KinderNvim) + Micro
- **Browser:** Zen Browser
- **Security:** LUKS2 encryption by default
- **Filesystem:** Btrfs with subvolumes (@, @home, @log, @pkg)

## 📦 Installation

### Requirements
- x86_64 architecture
- 2GB RAM minimum (4GB recommended)
- 20GB storage minimum
- USB drive (4GB+)

### Install from ISO

1. **Download the ISO** and verify checksum:
   ```bash
   sha256sum -c kinder-os-1.0.0-x86_64.iso.sha256
   ```

2. **Flash to USB:**
   ```bash
   sudo dd if=kinder-os-1.0.0-x86_64.iso of=/dev/sdX bs=4M status=progress oflag=sync
   ```
   Or use [Ventoy](https://www.ventoy.net/) / [BalenaEtcher](https://www.balena.io/etcher/)

3. **Boot from USB** and follow the TUI installer:
   - Select disk
   - Configure user (username, password)
   - Set LUKS2 encryption password
   - Choose filesystem (Btrfs recommended)
   - Choose bootloader (GRUB or systemd-boot)
   - Confirm and install

4. **Reboot** and enjoy your Nothing OS-inspired desktop!

## ✨ Features

### Nothing OS Aesthetic
- Monochrome color palette (black, white, gray)
- Dot-matrix typography
- Minimalist UI across all components
- Custom `<K>` branding throughout

### Security
- Full disk encryption with LUKS2
- Btrfs filesystem with automatic snapshots support
- Root account locked (sudo only)
- Regular security updates from CachyOS

### Pre-installed Software
- **Desktop:** Niri/Sway, Waybar, Rofi, Mako
- **Terminal:** Foot/Ghostty/Alacritty, Fish shell
- **Editor:** Neovim, Micro
- **Browser:** Zen Browser
- **Media:** VLC, qBittorrent
- **Communication:** Telegram Desktop, Element
- **Development:** Git, GitHub CLI, LazyGit, Node.js, Python, Rust
- **System:** Btrfs Assistant, Snapper, Tailscale, UFW

### Custom Utilities
- `sysmenu` - System menu (Wi-Fi, Bluetooth, audio, brightness, power)
- `osd` - On-screen display for volume/brightness
- `calendar-menu` - Visual calendar with daily notes
- `niri-touch-gestures` - Touchscreen gesture support

## 🔧 Post-Installation

After first boot, you can customize your system:

```bash
# Update system
sudo pacman -Syu

# Install additional packages
sudo pacman -S <package>

# Clone your dotfiles (optional)
chezmoi init https://github.com/AndreaKinder/KinderDots.git
chezmoi apply
```

## 📚 Documentation

- [Installation Guide](https://github.com/AndreaKinder/kinder-os/blob/main/docs/installation.md)
- [Customization Guide](https://github.com/AndreaKinder/kinder-os/blob/main/docs/customization.md)
- [Package List](https://github.com/AndreaKinder/kinder-os/blob/main/docs/packages.md)
- [Branding Guidelines](https://github.com/AndreaKinder/kinder-os/blob/main/docs/branding.md)
- [Security Audit](https://github.com/AndreaKinder/kinder-os/blob/main/docs/security-audit.md)

## 🐛 Known Issues

- Pi Code AI agent logo replacement requires manual run of `replace-pi-logo.sh` if installed from AUR after initial setup
- Touchscreen gestures require manual configuration for non-Raydium devices (set `NIRI_TOUCH_DEVICE` env var)

## 🤝 Contributing

Contributions are welcome! See [CONTRIBUTING.md](https://github.com/AndreaKinder/kinder-os/blob/main/CONTRIBUTING.md)

## 📄 License

This project is licensed under the AGPL-3.0-or-later License. See [LICENSE](https://github.com/AndreaKinder/kinder-os/blob/main/LICENSE)

## 🙏 Credits

- Based on [CachyOS](https://cachyos.org/)
- Desktop environment inspired by [Nothing OS](https://nothing.tech/)
- Built with open-source tools and community packages

---

**Kinder OS** - A Nothing OS-inspired Linux desktop experience 🐢 💨
