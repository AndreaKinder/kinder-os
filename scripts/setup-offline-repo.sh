# Kinder OS - Offline Repository Setup Script
# This script downloads all required packages for offline installation

set -euo pipefail

REPO_DIR="/tmp/kinder-os/iso/airootfs/opt/repo"
PACKAGE_LIST="/tmp/kinder-os/packages/pacman-core.txt"

echo "Creating offline repository..."
mkdir -p "$REPO_DIR"

echo "Downloading packages..."
# Download all packages from pacman-core.txt
while IFS= read -r package; do
    # Skip comments and empty lines
    [[ "$package" =~ ^#.*$ || -z "$package" ]] && continue
    
    echo "  Downloading: $package"
    sudo pacman -Sw --noconfirm --cachedir "$REPO_DIR" "$package" 2>/dev/null || {
        echo "    Warning: Could not download $package"
    }
done < "$PACKAGE_LIST"

echo "Generating repository database..."
sudo repo-add "$REPO_DIR/offline.db.tar.gz" "$REPO_DIR"/*.pkg.tar.zst

echo "Offline repository created at: $REPO_DIR"
echo "Total packages: $(ls -1 "$REPO_DIR"/*.pkg.tar.zst 2>/dev/null | wc -l)"
