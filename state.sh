#!/usr/bin/env bash
# lib/state.sh — Configuración de usuario y persistencia de estado

STATE_FILE="/tmp/twos-state"

# Variables de configuración exportadas a todos los módulos
export CFG_USER=""
export CFG_HOME=""
export CFG_TZ="America/Santiago"
export CFG_DESKFLOW_MODE=""   # client | server
export CFG_DESKFLOW_HOST=""
export CFG_LAT="-33.45"
export CFG_LON="-70.66"
export CFG_CORES
CFG_CORES=$(nproc)

declare -gA DONE=()

load_state() {
    if [[ -f "$STATE_FILE" ]]; then
        ui_warn "Instalación previa incompleta detectada."
        if ui_confirm "¿Reanudar desde donde se interrumpió?"; then
            # shellcheck disable=SC1090
            source "$STATE_FILE"
            ui_ok "Retomando. Fases ya completadas: ${!DONE[*]:-ninguna}"
            return
        else
            rm -f "$STATE_FILE"
        fi
    fi
}

save_state() {
    {
        echo "declare -gA DONE"
        for k in "${!DONE[@]}"; do echo "DONE[$k]=1"; done
        echo "CFG_USER='$CFG_USER'"
        echo "CFG_HOME='$CFG_HOME'"
        echo "CFG_TZ='$CFG_TZ'"
        echo "CFG_DESKFLOW_MODE='$CFG_DESKFLOW_MODE'"
        echo "CFG_DESKFLOW_HOST='$CFG_DESKFLOW_HOST'"
        echo "CFG_LAT='$CFG_LAT'"
        echo "CFG_LON='$CFG_LON'"
    } > "$STATE_FILE"
}

mark_done()  { DONE["$1"]=1; save_state; }
is_done()    { [[ -v "DONE[$1]" ]]; }

collect_config() {
    ui_section "Configuración inicial"
    echo ""
    ui_info "Responde las siguientes preguntas. ENTER acepta el valor por defecto."
    echo ""

    # Usuario — detecta el usuario real detrás de sudo
    local detected_user
    detected_user="${SUDO_USER:-$(who am i | awk '{print $1}' 2>/dev/null || echo 'user')}"
    CFG_USER=$(ui_input "Tu usuario del sistema" "$detected_user")
    CFG_HOME=$(getent passwd "$CFG_USER" | cut -d: -f6)

    if [[ -z "$CFG_HOME" || ! -d "$CFG_HOME" ]]; then
        ui_error "No se encontró el home de '$CFG_USER'. ¿El usuario existe?"
        ui_info  "Crea el usuario primero: sudo adduser $CFG_USER"
        exit 1
    fi
    ui_ok "Home: $CFG_HOME"

    # Timezone
    CFG_TZ=$(ui_input "Zona horaria" "America/Santiago")

    # Deskflow modo
    echo ""
    ui_info "Deskflow: ¿este laptop es cliente o servidor?"
    echo -e "  ${DIM}[1]${NC} Cliente  — este laptop recibe el teclado/mouse desde otro PC"
    echo -e "  ${DIM}[2]${NC} Servidor — este laptop comparte su teclado/mouse con otros PCs"
    echo -e "  ${DIM}[3]${NC} Configurar después desde la GUI de Deskflow"
    local df_sel
    df_sel=$(ui_input "Opción" "1")
    case "$df_sel" in
        2) CFG_DESKFLOW_MODE="server" ;;
        3) CFG_DESKFLOW_MODE="manual" ;;
        *) CFG_DESKFLOW_MODE="client" ;;
    esac

    if [[ "$CFG_DESKFLOW_MODE" == "client" ]]; then
        CFG_DESKFLOW_HOST=$(ui_input "IP del PC servidor Deskflow (ej: 192.168.1.100)" "192.168.1.100")
    fi

    # Redshift
    echo ""
    ui_info "Ubicación para luz nocturna automática (redshift)."
    CFG_LAT=$(ui_input "Latitud  (Santiago = -33.45)" "-33.45")
    CFG_LON=$(ui_input "Longitud (Santiago = -70.66)" "-70.66")

    # Resumen
    echo ""
    echo -e "  ${DIM}────────────────────────────────────────────────${NC}"
    echo -e "  Usuario:   ${W}$CFG_USER${NC}  (home: $CFG_HOME)"
    echo -e "  Hostname:  ${W}satellite${NC}"
    echo -e "  Timezone:  ${W}$CFG_TZ${NC}"
    echo -e "  Deskflow:  ${W}$CFG_DESKFLOW_MODE${NC}${CFG_DESKFLOW_HOST:+  →  $CFG_DESKFLOW_HOST}"
    echo -e "  Redshift:  ${W}$CFG_LAT, $CFG_LON${NC}"
    echo -e "  CPU cores: ${W}$CFG_CORES${NC}"
    echo -e "  ${DIM}────────────────────────────────────────────────${NC}"
    echo ""

    save_state
}
