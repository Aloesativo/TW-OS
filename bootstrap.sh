#!/usr/bin/env bash
# =============================================================================
# TW-OS BOOTSTRAP
# Laptop como teclado inteligente — Debian 13 Trixie
# Aloesativo/TW-OS @ GitHub
#
# USO DESDE INTERNET (una vez subido a GitHub):
#   curl -fsSL https://raw.githubusercontent.com/Aloesativo/TW-OS/main/bootstrap.sh | sudo bash
#
# USO LOCAL (desde carpeta descargada o clonada):
#   sudo bash bootstrap.sh
# =============================================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" 2>/dev/null && pwd)"
REPO_URL="https://github.com/Aloesativo/TW-OS"
INSTALL_DIR="/opt/TW-OS"

# Colores mínimos para el bootstrap (antes de cargar ui.sh)
G='\033[0;32m'; Y='\033[1;33m'; R='\033[0;31m'; NC='\033[0m'; W='\033[1;37m'

echo ""
echo -e "${W}  ╔══════════════════════════════════════════════════╗"
echo -e "  ║          T W - O S   B O O T S T R A P         ║"
echo -e "  ║   satellite · Debian 13 · AMD Athlon X2        ║"
echo -e "  ╚══════════════════════════════════════════════════╝${NC}"
echo ""

# Verifica root
if [[ $EUID -ne 0 ]]; then
    echo -e "${R}  ✗ Ejecuta con sudo: sudo bash bootstrap.sh${NC}"
    exit 1
fi

# ¿Modo local (carpeta con install.sh presente) o modo remoto?
if [[ -f "$SCRIPT_DIR/install.sh" && -d "$SCRIPT_DIR/lib" ]]; then
    echo -e "${G}  → Archivos locales detectados en: $SCRIPT_DIR${NC}"
    # Corrige saltos de línea Windows por si acaso (CRLF→LF)
    if command -v dos2unix &>/dev/null; then
        find "$SCRIPT_DIR" -name "*.sh" -exec dos2unix {} \; 2>/dev/null
    else
        find "$SCRIPT_DIR" -name "*.sh" -exec sed -i 's/\r$//' {} \;
    fi
    chmod +x "$SCRIPT_DIR/install.sh" "$SCRIPT_DIR/lib/"*.sh
    exec bash "$SCRIPT_DIR/install.sh" "$@"
else
    echo -e "${Y}  → Modo remoto: descargando TW-OS desde GitHub...${NC}"
    apt-get install -y git curl dos2unix > /dev/null 2>&1
    rm -rf "$INSTALL_DIR"
    git clone --depth=1 "$REPO_URL" "$INSTALL_DIR"
    find "$INSTALL_DIR" -name "*.sh" -exec dos2unix {} \; 2>/dev/null
    chmod +x "$INSTALL_DIR/install.sh" "$INSTALL_DIR/lib/"*.sh
    exec bash "$INSTALL_DIR/install.sh" "$@"
fi
