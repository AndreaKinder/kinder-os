# Gestión de paquetes

Kinder OS usa pacman (repositorios oficiales + CachyOS) y AUR (via yay/paru).

## Pacman - Repositorios oficiales

### Buscar paquetes
```bash
pacman -Ss <término>          # Buscar en repositorios
pacman -Si <paquete>          # Info de un paquete
pacman -Qs <término>          # Buscar entre instalados
pacman -Qi <paquete>          # Info de paquete instalado
```

### Instalar
```bash
sudo pacman -S <paquete1> <paquete2>    # Instalar paquetes
sudo pacman -S --needed <paquete>        # Solo si no está instalado
sudo pacman -S base-devel                 # Grupo de paquetes
```

### Remover
```bash
sudo pacman -R <paquete>                  # Remover paquete
sudo pacman -Rs <paquete>                 # Remover + dependencias huérfanas
sudo pacman -Rns <paquete>                # Remover + dependencias + config
```

### Actualizar
```bash
sudo pacman -Syu                          # Actualizar todo el sistema
sudo pacman -Syu --noconfirm              # Sin confirmación
```

### Limpiar cache
```bash
sudo pacman -Scc                          # Limpiar cache completa
sudo pacman -Sc                           # Limpiar paquetes no instalados
paccache -r                               # Mantener últimas 3 versiones
```

### Huérfanos
```bash
pacman -Qdtq                              # Listar huérfanos
sudo pacman -Rns $(pacman -Qdtq)          # Remover todos los huérfanos
```

### Downgrade
```bash
sudo downgrade <paquete>                  # Interactivo
ls /var/cache/pacman/pkg/<paquete>*       # Ver versiones en cache
```

## AUR - Arch User Repository

### Instalar AUR helper
```bash
# CachyOS incluye yay/paru en repos oficiales
sudo pacman -S yay
# o
sudo pacman -S paru
```

### Usar AUR helper
```bash
yay -S <paquete>                          # Instalar desde AUR
yay -Syu                                  # Actualizar sistema + AUR
yay -R <paquete>                          # Remover
yay -Ss <término>                         # Buscar
yay -Qm                                   # Listar solo AUR
yay -Yc                                   # Limpiar cache AUR
```

## Wrapper: package-manager.sh

Script en `scripts/package-manager.sh` para operaciones comunes con logging.

### Uso
```bash
./scripts/package-manager.sh install <paquete>
./scripts/package-manager.sh remove <paquete>
./scripts/package-manager.sh update
./scripts/package-manager.sh search <término>
./scripts/package-manager.sh orphans
./scripts/package-manager.sh info <paquete>
```

## Notas

- CachyOS tiene repos adicionales: `cachyos`, `cachyos-v3`, `cachyos-v4`
- Kernel: `linux-cachyos` (optimizado)
- Siempre actualizar con `sudo pacman -Syu` antes de instalar paquetes nuevos
- Los paquetes AUR no reciben actualizaciones automáticas de pacman (necesita yay)
