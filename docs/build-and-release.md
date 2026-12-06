# Kinder OS - ISO Build and Release Instructions

## Building the ISO Locally

### Prerequisites

1. **Arch-based system** (CachyOS, Arch, EndeavourOS, etc.)
2. **Required packages:**
   ```bash
   sudo pacman -S archiso squashfs-tools xorriso grub
   ```

3. **Disk space:** At least 10GB free

### Build Steps

1. **Clone the repository:**
   ```bash
   git clone https://github.com/AndreaKinder/kinder-os.git
   cd kinder-os
   ```

2. **Populate offline repository (optional but recommended):**
   ```bash
   ./scripts/setup-offline-repo.sh
   ```
   This downloads all packages for 100% offline installation. Skip if you want hybrid mode.

3. **Build the ISO:**
   ```bash
   sudo ./scripts/build-iso.sh
   ```
   
   The ISO will be created in `./out/kinder-os-1.0.0-x86_64.iso`

4. **Verify the ISO:**
   ```bash
   sha256sum out/kinder-os-1.0.0-x86_64.iso
   ```

### Testing in QEMU

Before flashing to USB, test in QEMU:

```bash
# UEFI mode
qemu-system-x86_64 -enable-kvm -m 4G -drive file=out/kinder-os-1.0.0-x86_64.iso,format=raw,if=cdrom -boot d -bios /usr/share/ovmf/x64/OVMF_CODE.fd

# BIOS mode
qemu-system-x86_64 -enable-kvm -m 4G -drive file=out/kinder-os-1.0.0-x86_64.iso,format=raw,if=cdrom -boot d
```

## Flashing to USB

### Method 1: dd (command line)

```bash
sudo dd if=out/kinder-os-1.0.0-x86_64.iso of=/dev/sdX bs=4M status=progress oflag=sync
```

Replace `/dev/sdX` with your USB device (check with `lsblk`).

### Method 2: Ventoy (recommended)

1. Install Ventoy to USB: https://www.ventoy.net/
2. Copy ISO file to Ventoy partition
3. Boot and select Kinder OS from menu

### Method 3: BalenaEtcher (GUI)

1. Download from https://www.balena.io/etcher/
2. Select ISO file
3. Select USB drive
4. Click "Flash"

## Creating GitHub Release

### Using GitHub CLI

```bash
# Install gh if not present
sudo pacman -S github-cli

# Login
gh auth login

# Create release
gh release create v1.0.0 \
  --title "Kinder OS v1.0.0" \
  --notes-file RELEASE_NOTES.md \
  out/kinder-os-1.0.0-x86_64.iso \
  out/kinder-os-1.0.0-x86_64.iso.sha256
```

### Manual Upload

1. Go to https://github.com/AndreaKinder/kinder-os/releases/new
2. Tag version: `v1.0.0`
3. Title: `Kinder OS v1.0.0`
4. Paste release notes from `RELEASE_NOTES.md`
5. Upload ISO and checksum files
6. Publish release

## Post-Release Verification

After publishing:

1. **Download the ISO** from GitHub Releases
2. **Verify checksum:**
   ```bash
   sha256sum -c kinder-os-1.0.0-x86_64.iso.sha256
   ```
3. **Test boot** in QEMU or on real hardware
4. **Complete installation** following the TUI installer
5. **Verify post-install:**
   - Desktop environment loads
   - All custom utilities work
   - Branding is correct (`<K>` logo everywhere)
   - No CachyOS/Arch logos visible

## Troubleshooting

### Build fails with "mkarchiso not found"
```bash
sudo pacman -S archiso
```

### Build fails with insufficient space
- Clear `/tmp/kinder-os-build` directory
- Ensure at least 10GB free in `/tmp`

### ISO too large
- The ISO includes all packages for offline installation (~2-3GB)
- For smaller ISO, skip `setup-offline-repo.sh` (hybrid mode)

### Boot fails in QEMU
- Ensure KVM is enabled: `ls -la /dev/kvm`
- Try without KVM: remove `-enable-kvm` flag
- Check UEFI firmware: `sudo pacman -S edk2-ovmf`

## Support

For issues and questions:
- GitHub Issues: https://github.com/AndreaKinder/kinder-os/issues
- Documentation: https://github.com/AndreaKinder/kinder-os/tree/main/docs

---

**Kinder OS** - Built with 🐢 💨 by [Codely](https://codely.com)'s Turbotuga™
