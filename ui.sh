#!/usr/bin/env bash
# lib/ui.sh — Sistema de interfaz TW-OS

# Paleta
R='\033[0;31m';  G='\033[0;32m';  Y='\033[1;33m'
B='\033[0;34m';  C='\033[0;36m';  M='\033[0;35m'
W='\033[1;37m';  DIM='\033[2m';   NC='\033[0m'
BOLD='\033[1m'

ui_clear()   { clear; }
ui_ok()      { echo -e "  ${G}✓${NC}  $*"; }
ui_step()    { echo -e "  ${C}→${NC}  $*"; }
ui_info()    { echo -e "  ${B}ℹ${NC}  $*"; }
ui_warn()    { echo -e "  ${Y}⚠${NC}  $*"; }
ui_error()   { echo -e "  ${R}✗${NC}  $*" >&2; }
ui_skip()    { echo -e "  ${DIM}○  $* — ya completado, saltando${NC}"; }

ui_section() {
    echo ""
    echo -e "${C}${BOLD}▶ $*${NC}"
    echo -e "${DIM}$(printf '─%.0s' {1..54})${NC}"
}

# Confirmación Y/n
ui_confirm() {
    local msg="$1" default="${2:-y}"
    $HEADLESS && return 0
    local hint; [[ "$default" == "y" ]] && hint="${W}[Y/n]${NC}" || hint="${W}[y/N]${NC}"
    echo ""
    read -rp "$(echo -e "  ${W}?${NC}  $msg $hint: ")" ans
    ans="${ans:-$default}"
    [[ "$ans" =~ ^[Yy]$ ]]
}

# Input con default
ui_input() {
    local label="$1" default="$2"
    $HEADLESS && { echo "$default"; return; }
    read -rp "$(echo -e "  ${W}›${NC}  $label ${DIM}[$default]${NC}: ")" val
    echo "${val:-$default}"
}

# Selección numerada simple
ui_menu() {
    local title="$1"; shift
    local -a opts=("$@")
    echo ""
    echo -e "  ${W}$title${NC}"
    local i=1
    for o in "${opts[@]}"; do
        echo -e "  ${DIM}[$i]${NC} $o"
        ((i++))
    done
    read -rp "$(echo -e "  ${W}›${NC}  Opción [1]: ")" sel
    echo "${sel:-1}"
}

# Spinner
ui_spinner() {
    local pid=$1 msg="$2"
    local s=('⠋' '⠙' '⠹' '⠸' '⠼' '⠴' '⠦' '⠧' '⠇' '⠏')
    local i=0
    while kill -0 "$pid" 2>/dev/null; do
        printf "\r  ${C}%s${NC}  %s  " "${s[$i]}" "$msg"
        i=$(( (i+1) % 10 ))
        sleep 0.08
    done
    printf "\r  ${G}✓${NC}  %-50s\n" "$msg"
}

# Ejecuta con spinner (output va al log)
ui_run() {
    local msg="$1"; shift
    if $HEADLESS; then
        echo "  → $msg"
        "$@" >> "$LOG_FILE" 2>&1
        return
    fi
    "$@" >> "$LOG_FILE" 2>&1 &
    ui_spinner $! "$msg"
}

show_intro() {
    ui_clear
    echo -e "${W}"
    echo "  ╔══════════════════════════════════════════════════════╗"
    echo "  ║            T W - O S   I N S T A L L E R           ║"
    echo "  ║  satellite · Debian 13 Trixie · AMD Athlon X2      ║"
    echo "  ║  github.com/Aloesativo/TW-OS                       ║"
    echo "  ╚══════════════════════════════════════════════════════╝"
    echo -e "${NC}"
    echo -e "  ${DIM}Stack: Openbox · keyd · Deskflow · Helix · Logseq"
    echo -e "        Thunar · btop · rofi · redshift · tint2${NC}"
    echo ""
    echo -e "  Tiempo estimado: ${W}20–50 minutos${NC} según velocidad de internet"
    echo -e "  Log en tiempo real: ${W}$LOG_FILE${NC}"
    echo ""
    sleep 2
}
