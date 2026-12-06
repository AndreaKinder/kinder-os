test -f /usr/share/cachyos-fish-config/cachyos-config.fish; and source /usr/share/cachyos-fish-config/cachyos-config.fish

# fastfetch al abrir la terminal (logo: ~/.config/branding/about.txt)
function fish_greeting
    fastfetch
end


fish_add_path -p "$HOME/.local/bin"

# Added by Antigravity CLI installer (solo si Linuxbrew existe)
if test -x /home/linuxbrew/.linuxbrew/bin/brew
    eval (/home/linuxbrew/.linuxbrew/bin/brew shellenv)
end

# Cargar todos los archivos de ~/.config/fish/alias/ (cada alias queda como función)
for f in $__fish_config_dir/alias/*.fish
    test -e $f; and source $f
end
