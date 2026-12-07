# Gestión de almacenamiento

Kinder OS usa Btrfs con subvolúmenes por defecto, cifrado LUKS2, y snapper para snapshots.

## Btrfs

### Info del filesystem
```bash
btrfs filesystem show                       # Todos los filesystems Btrfs
btrfs filesystem usage /                    # Uso de espacio en /
btrfs filesystem df /                       # Espacio por tipo (data/metadata/system)
btrfs filesystem sync /                     # Sincronizar filesystem
```

### Subvolúmenes
```bash
btrfs subvolume list /                      # Listar subvolúmenes
btrfs subvolume show <path>                 # Info de subvolumen
btrfs subvolume create <path>               # Crear subvolumen
btrfs subvolume delete <path>               # Eliminar subvolumen
btrfs subvolume snapshot <origen> <destino> # Crear snapshot
```

### Subvolúmenes en Kinder OS
| Subvolumen | Montaje | Propósito |
|------------|---------|-----------|
| `@` | `/` | Sistema raíz |
| `@home` | `/home` | Datos de usuario |
| `@log` | `/var/log` | Logs |
| `@pkg` | `/var/cache/pacman/pkg` | Cache de paquetes |

### Montar subvolumen específico
```bash
mount -o subvol=@ /dev/mapper/cryptroot /mnt
mount -o subvol=@home /dev/mapper/cryptroot /mnt/home
```

## Snapper - Snapshots automáticos

### Configurar
```bash
sudo snapper create-config /                # Crear config para /
sudo snapper create-config /home            # Crear config para /home
```

### Snapshots
```bash
sudo snapper list                           # Listar snapshots
sudo snapper create --description "antes de actualizar"  # Manual
sudo snapper delete <número>                # Eliminar snapshot
```

### Rollback
```bash
# Desde GRUB: seleccionar "Boot from snapshot"
# O manualmente:
sudo snapper rollback <número>              # Rollback completo
reboot
```

### Configurar automático
```bash
# /etc/snapper/configs/root
TIMELINE_CREATE=yes                         # Snapshots automáticos
TIMELINE_LIMIT_HOURLY=10                    # Máximos por período
TIMELINE_LIMIT_DAILY=10
TIMELINE_LIMIT_WEEKLY=10
TIMELINE_LIMIT_MONTHLY=10
```

## Uso de disco

### df (disk free)
```bash
df -h                                       # Uso de todos los mounts
df -h /                                     # Solo raíz
df -hT                                      # Con tipo de filesystem
```

### du (disk usage)
```bash
du -sh ~                                    # Tamaño de home
du -sh /var/*                               # Tamaño de /var subdirs
du -sh /home/usuario/*                      # Tamaño de archivos en home
ncdu /                                      # Navegador interactivo (ncurses)
```

### btrfs balance
```bash
btrfs balance start /                       # Rebalancear
btrfs balance status /                      # Estado de balance
btrfs balance start -dusage=50 /            # Solo bloques <50% usados
```

### btrfs scrub
```bash
sudo btrfs scrub start /                    # Verificar integridad
sudo btrfs scrub status /                   # Estado de scrub
# Programar semanalmente con timer
```

## TRIM (SSD)

### TRIM manual
```bash
sudo fstrim -av                             # TRIM todos los mounts
```

### TRIM automático (ya habilitado)
```bash
systemctl status fstrim.timer               # Ver estado del timer
sudo systemctl enable fstrim.timer          # Habilitar si no está
```

## LUKS2 (cifrado)

### Info del volumen cifrado
```bash
sudo cryptsetup status cryptroot            # Estado de volumen abierto
sudo cryptsetup luksDump /dev/sdX2          # Info LUKS (header)
sudo cryptsetup luksOpen --test-passphrase /dev/sdX2  # Verificar passphrase
```

### Cambiar passphrase
```bash
sudo cryptsetup luksChangeKey /dev/sdX2     # Cambiar clave
```

### Añadir clave de respaldo
```bash
sudo cryptsetup luksAddKey /dev/sdX2        # Añadir segunda clave
```

## Particiones

### Ver particiones
```bash
lsblk                                       # Lista de bloques
lsblk -f                                    # Con filesystems
lsblk -o NAME,SIZE,FSTYPE,MOUNTPOINT        # Info específica
fdisk -l                                    # Tabla de particiones
```

### UUID y labels
```bash
blkid                                       # UUID de todos los dispositivos
blkid /dev/sdX2                             # UUID específico
```

## SMART (salud de disco)

### Verificar salud
```bash
sudo smartctl -a /dev/sdX                   # Info completa SMART
sudo smartctl -H /dev/sdX                   # Solo salud (PASSED/FAILED)
sudo smartctl -t short /dev/sdX             # Test corto
sudo smartctl -t long /dev/sdX              # Test largo
sudo smartctl -l selftest /dev/sdX          # Resultados de tests
```

## Troubleshooting

### Disco lleno pero df muestra espacio
```bash
# Puede ser espacio reservado o subvolúmenes eliminados
sudo btrfs filesystem sync /
sudo btrfs balance start -dusage=0 /        # Liberar espacio
```

### Btrfs read-only
```bash
mount -o remount,rw /                       # Remontar en lectura-escritura
# Verificar dmesg para errores:
dmesg | tail -50
```

### Snapshot no bootable
```bash
# Desde ISO live o GRUB rescue:
mount -o subvol=@ /dev/mapper/cryptroot /mnt
# Copiar datos importantes antes de rollback
```
