# Gestión de audio

Kinder OS usa PipeWire con WirePlumber como session manager.

## wpctl (WirePlumber control)

### Ver estado
```bash
wpctl status                                # Estado completo de audio
wpctl status --color                        # Con colores
```

La salida muestra:
- **Audio**: Sinks (salidas) y Sources (entradas)
- **Video**: Sinks y Sources de video
- Dispositivos activos marcados con `*`

### Volumen
```bash
wpctl get-volume @DEFAULT_AUDIO_SINK@       # Volumen actual
wpctl set-volume @DEFAULT_AUDIO_SINK@ 0.5   # 50%
wpctl set-volume @DEFAULT_AUDIO_SINK@ 50%   # Lo mismo
wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%+   # Subir 5%
wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-   # Bajar 5%
wpctl set-volume @DEFAULT_AUDIO_SINK@ 1.0   # 100%
wpctl set-volume @DEFAULT_AUDIO_SINK@ 1.5   # 150% (over-amplification)
```

### Mute
```bash
wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle  # Toggle mute
wpctl set-mute @DEFAULT_AUDIO_SINK@ 0       # Unmute
wpctl set-mute @DEFAULT_AUDIO_SINK@ 1       # Mute
wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle # Toggle mic mute
```

### Cambiar dispositivo por defecto
```bash
wpctl status                                # Ver IDs de dispositivos
wpctl set-default <ID>                      # Establecer como default
# Ejemplo: wpctl set-default 42
```

### Perfiles de dispositivo
```bash
wpctl inspect <ID>                          # Info detallada
wpctl set-profile <ID> <perfil>             # Cambiar perfil
# Perfiles comunes: off, output:analog-stereo, output:hdmi-stereo
```

## pactl (PulseAudio compatibility)

### Info de dispositivos
```bash
pactl list sinks                            # Listar salidas
pactl list sources                          # Listar entradas
pactl list sink-inputs                      # Aplicaciones reproduciendo
pactl list source-outputs                   # Aplicaciones grabando
```

### Mover streams
```bash
pactl move-sink-input <stream_id> <sink>    # Mover app a otra salida
pactl move-source-output <stream_id> <src>  # Mover app a otra entrada
```

### Aplicaciones
```bash
pactl list sink-inputs | grep -A 15 "Application Name"
# Para ver qué apps están usando audio
```

## Bluetooth Audio

### Conectar auriculares
1. Emparejar con bluetoothctl:
   ```bash
   bluetoothctl scan on
   bluetoothctl pair <MAC>
   bluetoothctl connect <MAC>
   ```
2. Verificar en PipeWire:
   ```bash
   wpctl status                            # Ver dispositivo nuevo
   wpctl set-default <ID>                  # Establecer como default
   ```

### Codecs Bluetooth
```bash
wpctl inspect <ID> | grep -i codec          # Ver codec activo
# Codecs comunes: SBC, AAC, LDAC, aptX
```

## ALSA (bajo nivel)

### Info
```bash
aplay -l                                    # Listar dispositivos de salida
arecord -l                                  # Listar dispositivos de entrada
alsamixer                                   # Mixer interactivo
```

### Test
```bash
speaker-test -c 2                           # Test de altavoces
aplay /usr/share/sounds/alsa/Front_Center.wav  # Test wav
```

## Troubleshooting

### Sin audio
```bash
systemctl --user status pipewire            # Ver estado
systemctl --user status wireplumber
systemctl --user restart pipewire           # Reiniciar
systemctl --user restart wireplumber
wpctl status                                # Ver dispositivos
```

### Audio entrecortado
```bash
# Ajustar quantum size
wpctl set-default <ID>
# O editar /etc/pipewire/pipewire.conf
```

### Micrófono no funciona
```bash
wpctl status                                # Ver sources
wpctl set-default <source_id>               # Establecer mic default
pactl list sources | grep -A 10 "Name:"     # Info detallada
```

### Bluetooth audio de baja calidad
```bash
# Verificar codec
wpctl inspect <device_id> | grep -i codec
# Cambiar perfil a alta calidad
wpctl set-profile <device_id> a2dp-sink
```

## Volumen del sistema (OSD)

Kinder OS incluye el script `osd` para mostrar volumen en pantalla:
```bash
~/.local/bin/osd vol-up                     # Subir volumen + OSD
~/.local/bin/osd vol-down                   # Bajar volumen + OSD
~/.local/bin/osd vol-mute                   # Toggle mute + OSD
~/.local/bin/osd mic-mute                   # Toggle mic mute + OSD
~/.local/bin/osd brightness-up              # Subir brillo + OSD
~/.local/bin/osd brightness-down            # Bajar brillo + OSD
```
