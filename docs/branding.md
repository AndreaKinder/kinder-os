# Kinder OS - Branding Guidelines

## Official Logo

The **<K>** logo is the official Kinder OS branding. It must be used exclusively throughout the system.

### Logo Files

- `assets/branding/logo.png` - Monochrome K logo (white on black)
- `/usr/share/pixmaps/kinder-logo.svg` - System-wide SVG logo

### Usage Rules

1. **No third-party logos**: CachyOS, Arch Linux, or other distribution logos must NOT appear in the system
2. **Exclusive branding**: Only the Kinder OS <K> logo should be visible to users
3. **Consistency**: Use the same logo across all system components

## Components to Brand

### Fastfetch
- Logo: `~/.config/branding/about.txt` (ASCII art)
- Config: `~/.config/fastfetch/config.jsonc`

### Pi Code Agent
- The Pi Code logo must be replaced with Kinder OS logo
- Use `scripts/replace-pi-logo.sh` after installing `pi-coding-agent-bin`

### GTK Themes
- `~/.config/gtk-3.0/gtk.css`
- `~/.config/gtk-4.0/gtk.css`
- No distro-specific branding in themes

### Plymouth (Boot Animation)
- Should use Kinder OS logo, not CachyOS/Arch

### Greetd/Tuigreet
- Login screen should display Kinder OS branding

## Color Palette

- **Background**: `#000000` (black)
- **Foreground**: `#ffffff` (white)
- **Accent**: `#cccccc` (light gray)

## ASCII Art Logo

```
  <K>

  <K>

  <K>

  <K>

  <K>
```
