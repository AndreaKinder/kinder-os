# Gestión de servicios systemd

Kinder OS usa systemd para gestionar servicios del sistema.

## Comandos básicos

### Estado de servicios
```bash
systemctl status <servicio>                 # Estado de un servicio
systemctl list-units --type=service         # Listar servicios activos
systemctl list-units --type=service --all   # Todos incluyendo inactivos
systemctl list-unit-files --type=service    # Archivos de unidad disponibles
```

### Control de servicios
```bash
sudo systemctl start <servicio>             # Iniciar
sudo systemctl stop <servicio>              # Detener
sudo systemctl restart <servicio>           # Reiniciar
sudo systemctl reload <servicio>            # Recargar configuración
sudo systemctl enable <servicio>            # Habilitar en boot
sudo systemctl disable <servicio>           # Deshabilitar en boot
sudo systemctl enable --now <servicio>      # Habilitar + iniciar
```

### Análisis
```bash
systemctl failed                            # Servicios fallidos
systemctl --failed                          # Lo mismo
journalctl -u <servicio>                    # Logs de un servicio
journalctl -u <servicio> -f                 # Logs en tiempo real
journalctl -u <servicio> --since today      # Logs de hoy
```

### Servicios de usuario
```bash
systemctl --user status <servicio>          # Estado (sin sudo)
systemctl --user start <servicio>           # Iniciar
systemctl --user enable <servicio>          # Habilitar en login
systemctl --user list-units                 # Listar activos
```

## Servicios clave en Kinder OS

### Siempre activos
| Servicio | Propósito |
|----------|-----------|
| `NetworkManager.service` | Gestión de red |
| `bluetooth.service` | Bluetooth |
| `greetd.service` | Login manager (tuigreet) |
| `pipewire.service` | Audio server |
| `pipewire-pulse.service` | PulseAudio compatibility |
| `wireplumber.service` | Session manager para PipeWire |

### Habilitados típicamente
| Servicio | Propósito |
|----------|-----------|
| `fstrim.timer` | TRIM semanal para SSD |
| `tlp.service` | Power management (laptops) |
| `thermald.service` | Thermal management |
| `flatpak-system-helper.service` | Flatpak |
| `docker.service` | Docker (si instalado) |

### Servicios de usuario
| Servicio | Propósito |
|----------|-----------|
| `pipewire.socket` | Audio socket |
| `pipewire-pulse.socket` | PulseAudio socket |
| `wireplumber.service` | Audio session |
| `voxtype.service` | Voice transcription (si instalado) |

## Comandos útiles

### Ver dependencias
```bash
systemctl list-dependencies <servicio>      # Qué depende de qué
systemctl show <servicio>                   # Propiedades completas
```

### Analizar tiempo de boot
```bash
systemd-analyze                             # Tiempo total de boot
systemd-analyze blame                       # Servicios más lentos
systemd-analyze critical-chain              # Cadena crítica
```

## Troubleshooting

### Servicio no inicia
```bash
systemctl status <servicio>                 # Ver error
journalctl -u <servicio> -n 50              # Últimos 50 logs
sudo systemctl reset-failed <servicio>      # Resetear estado fallido
```

### Servicio no existe
```bash
systemctl list-unit-files | grep <nombre>   # Verificar nombre
sudo pacman -Ql <paquete> | grep service    # Encontrar en paquete
```
