# Gestión de usuarios y grupos

## Usuarios

### Crear usuario
```bash
sudo useradd -m -G wheel,audio,video,network -s /usr/bin/fish <usuario>
sudo passwd <usuario>
```

Opciones de `useradd`:
- `-m` : Crear home directory
- `-G` : Grupos suplementarios
- `-s` : Shell por defecto
- `-c` : Comentario (nombre completo)

### Modificar usuario
```bash
sudo usermod -aG <grupo> <usuario>          # Añadir a grupo (sin quitar de otros)
sudo usermod -s /usr/bin/fish <usuario>     # Cambiar shell
sudo usermod -d /nuevo/home <usuario>       # Cambiar home
sudo usermod -l <nuevo_nombre> <usuario>    # Renombrar
```

### Eliminar usuario
```bash
sudo userdel <usuario>                      # Solo usuario
sudo userdel -r <usuario>                   # Usuario + home directory
```

### Información
```bash
id <usuario>                                # UID, GID, grupos
groups <usuario>                            # Lista de grupos
getent passwd <usuario>                     # Info de passwd
```

### Listar usuarios
```bash
cat /etc/passwd                             # Todos los usuarios
cut -d: -f1 /etc/passwd                     # Solo nombres
who                                         # Usuarios conectados
w                                           # Usuarios + actividad
last                                        # Historial de logins
```

## Grupos

### Crear grupo
```bash
sudo groupadd <grupo>
```

### Eliminar grupo
```bash
sudo groupdel <grupo>
```

### Listar miembros de grupo
```bash
getent group <grupo>                        # Miembros del grupo
groupmems -g <grupo> -l                     # Otra forma
```

### Grupos importantes en Kinder OS
| Grupo | Propósito |
|-------|-----------|
| `wheel` | Acceso a sudo |
| `audio` | Dispositivos de audio |
| `video` | Dispositivos de video/GPU |
| `network` | Gestión de red |
| `input` | Dispositivos de entrada (touchscreen, etc.) |
| `storage` | Dispositivos de almacenamiento |
| `optical` | Unidades ópticas |

## Sudo

### Configurar sudoers
```bash
sudo visudo                                 # Editar /etc/sudoers seguro
sudo visudo -f /etc/sudoers.d/<usuario>     # Archivo separado (recomendado)
```

### Formato de regla
```
usuario ALL=(ALL:ALL) ALL                   # Acceso total con password
usuario ALL=(ALL:ALL) NOPASSWD: ALL         # Acceso total sin password
%grupo ALL=(ALL) ALL                        # Todos en grupo con sudo
```

### Verificar permisos
```bash
sudo -l                                     # Comandos permitidos para el usuario actual
sudo -l -U <usuario>                        # Para otro usuario
```

## Shell por defecto

### Shells disponibles
```bash
cat /etc/shells                             # Lista de shells válidos
```

### Cambiar shell del usuario
```bash
chsh -s /usr/bin/fish                       # Cambiar propia shell
sudo chsh -s /usr/bin/fish <usuario>        # Cambiar shell de otro
```

### Shells comunes
| Shell | Path | Uso |
|-------|------|-----|
| Fish | `/usr/bin/fish` | Default en Kinder OS |
| Bash | `/usr/bin/bash` | Estándar |
| Zsh | `/usr/bin/zsh` | Popular con plugins |

## Contraseñas

### Cambiar contraseña
```bash
passwd                                      # Cambiar propia contraseña
sudo passwd <usuario>                       # Cambiar de otro usuario
```

### Bloquear/desbloquear cuenta
```bash
sudo passwd -l <usuario>                    # Bloquear
sudo passwd -u <usuario>                    # Desbloquear
```

### Expiración
```bash
sudo chage -l <usuario>                     # Ver política de expiración
sudo chage -M 90 <usuario>                  # Expira en 90 días
sudo chage -E YYYY-MM-DD <usuario>          # Expira en fecha específica
```

## Troubleshooting

### Usuario no puede usar sudo
```bash
# Verificar que está en grupo wheel
groups <usuario>
# Añadir a wheel si falta
sudo usermod -aG wheel <usuario>
# Re-login necesario
```

### Shell no válida
```bash
# Verificar que la shell está en /etc/shells
cat /etc/shells | grep fish
# Si no está, añadir:
echo "/usr/bin/fish" | sudo tee -a /etc/shells
```

### Home directory no existe
```bash
sudo mkhomedir_helper <usuario>             # Crear home con skel
# O manualmente:
sudo mkdir -p /home/<usuario>
sudo cp -r /etc/skel/. /home/<usuario>/
sudo chown -R <usuario>:<usuario> /home/<usuario>
```
