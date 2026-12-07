# Gestión de red

Kinder OS usa NetworkManager para red, bluetoothctl para Bluetooth, y UFW para firewall.

## NetworkManager

### Estado general
```bash
nmcli general status                        # Estado general
nmcli networking connectivity check         # Conectividad
nmcli device status                         # Dispositivos de red
nmcli connection show                       # Conexiones guardadas
```

### Wi-Fi

#### Escanear y conectar
```bash
nmcli device wifi list                      # Listar redes disponibles
nmcli device wifi list --rescan yes         # Forzar rescan
nmcli device wifi connect "<SSID>"          # Conectar (abierto)
nmcli device wifi connect "<SSID>" password "<clave>"  # Conectar (WPA)
```

#### Gestionar Wi-Fi
```bash
nmcli radio wifi                            # Ver estado Wi-Fi
nmcli radio wifi on                         # Activar
nmcli radio wifi off                        # Desactivar
nmcli device disconnect <iface>             # Desconectar
nmcli connection delete "<SSID>"            # Olvidar red
```

#### Perfiles guardados
```bash
nmcli connection show                       # Listar perfiles
nmcli connection show "<nombre>"            # Detalles de perfil
nmcli connection modify "<nombre>" ...      # Modificar
nmcli connection up "<nombre>"              # Activar perfil
nmcli connection down "<nombre>"            # Desactivar perfil
```

### Ethernet
```bash
nmcli device status                         # Ver interfaces
nmcli connection add type ethernet ...      # Crear perfil
nmcli connection up "<nombre>"              # Activar
```

### VPN
```bash
nmcli connection show --active              # Conexiones activas
nmcli connection up "<vpn>"                 # Activar VPN
nmcli connection down "<vpn>"               # Desactivar VPN
```

### Información IP
```bash
ip addr show                                # Direcciones IP
ip route show                               # Tabla de rutas
nmcli -f IP4 device show <iface>            # Info IP de interfaz
```

## Bluetooth

### bluetoothctl
```bash
bluetoothctl power on                       # Encender Bluetooth
bluetoothctl power off                      # Apagar
bluetoothctl scan on                        # Escanear dispositivos
bluetoothctl devices                        # Listar dispositivos
bluetoothctl pair <MAC>                     # Emparejar
bluetoothctl connect <MAC>                  # Conectar
bluetoothctl disconnect <MAC>               # Desconectar
bluetoothctl trust <MAC>                    # Marcar como confiable
bluetoothctl remove <MAC>                   # Olvidar dispositivo
bluetoothctl info <MAC>                     # Info de dispositivo
```

### Audio Bluetooth
```bash
bluetoothctl devices Connected              # Dispositivos conectados
# Luego usar PipeWire/wireplumber para cambiar output de audio
wpctl status                                # Ver dispositivos de audio
wpctl set-default <id>                      # Establecer dispositivo por defecto
```

## Firewall (UFW)

### Estado y control
```bash
sudo ufw status                             # Ver estado y reglas
sudo ufw status numbered                    # Reglas numeradas
sudo ufw enable                             # Activar firewall
sudo ufw disable                            # Desactivar
sudo ufw reload                             # Recargar reglas
```

### Reglas
```bash
sudo ufw allow <puerto>                     # Permitir puerto
sudo ufw allow <puerto>/tcp                 # TCP específico
sudo ufw allow from <IP>                    # Permitir IP
sudo ufw deny <puerto>                      # Denegar puerto
sudo ufw delete <número>                    # Eliminar regla (numerada)
```

### Perfiles comunes
```bash
sudo ufw allow ssh                          # Puerto 22
sudo ufw allow http                         # Puerto 80
sudo ufw allow https                        # Puerto 443
sudo ufw allow 8080/tcp                     # Puerto custom
```

### Logs
```bash
sudo ufw logging on                         # Activar logs
sudo journalctl -u ufw -f                   # Ver logs en tiempo real
```

## Tailscale (opcional)

```bash
sudo tailscale up                           # Conectar a red Tailscale
sudo tailscale down                         # Desconectar
tailscale status                            # Estado de la red
tailscale ip                                # IPs asignadas
```

## Troubleshooting

### Wi-Fi no conecta
```bash
nmcli device wifi list --rescan yes         # Rescanear
nmcli device disconnect <iface> && nmcli device connect <iface>
sudo systemctl restart NetworkManager
```

### Bluetooth no detecta dispositivos
```bash
sudo systemctl restart bluetooth
bluetoothctl power off && bluetoothctl power on
bluetoothctl scan on
```

### Sin conectividad
```bash
nmcli networking connectivity check
ping -c 4 8.8.8.8                           # Test ICMP
ping -c 4 google.com                        # Test DNS
sudo systemctl restart NetworkManager
```
