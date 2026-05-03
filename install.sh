#!/usr/bin/env bash
# =============================================================================
# TW-OS INSTALLER — Coordinador principal
# =============================================================================
set -euo pipefail
IFS=$'\n\t'

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
export LOG_FILE="/tmp/twos-install-$(date +%Y%m%d-%H%M%S).log"
export HEADLESS=false

for arg in "$@"; do
    [[ "$arg" == "--headless" ]] && HEADLESS=true
done

# Carga librerías
source "$SCRIPT_DIR/lib/ui.sh"
source "$SCRIPT_DIR/lib/checks.sh"
source "$SCRIPT_DIR/lib/state.sh"
source "$SCRIPT_DIR/lib/modules.sh"

# Log doble: pantalla + archivo
exec > >(tee -a "$LOG_FILE") 2>&1

main() {
    ui_clear
    show_intro

    check_requirements
    load_state
    collect_config

    ui_section "Plan de instalación"
    show_plan

    echo ""
    if ! ui_confirm "¿Todo correcto? Comenzar instalación"; then
        echo ""
        ui_warn "Instalación cancelada. Vuelve a ejecutar cuando quieras."
        exit 0
    fi

    # Fases en orden
    run_phase  1 "base"       "Sistema base y herramientas"
    run_phase  2 "kernel"     "Optimizaciones de kernel y RAM"
    run_phase  3 "gpu"        "Driver ATI Radeon + Xorg"
    run_phase  4 "wm"         "Entorno gráfico (Openbox + picom)"
    run_phase  5 "input"      "Teclado inteligente (keyd)"
    run_phase  6 "power"      "Gestión de energía"
    run_phase  7 "deskflow"   "Deskflow KVM (GUI completa)"
    run_phase  8 "files"      "Gestor de archivos (Thunar)"
    run_phase  9 "idle"       "Screensaver y bloqueo"
    run_phase 10 "bar"        "Barra de estado (tint2)"
    run_phase 11 "launcher"   "Lanzador y portapapeles (rofi + clipcat)"
    run_phase 12 "monitor"    "Monitor de recursos (btop)"
    run_phase 13 "night"      "Luz nocturna (redshift)"
    run_phase 14 "helix"      "Editor Helix"
    run_phase 15 "logseq"     "Logseq AppImage"
    run_phase 16 "media"      "Visores de medios"
    run_phase 17 "display"    "Gestión de pantalla externa"
    run_phase 18 "autostart"  "Sesión final y autostart"

    finalize
}

main "$@"
