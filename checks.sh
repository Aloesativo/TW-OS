#!/usr/bin/env bash
# lib/checks.sh — Verificaciones previas

check_requirements() {
    ui_section "Verificaciones del sistema"
    local errors=0

    # Root
    if [[ $EUID -eq 0 ]]; then
        ui_ok "Ejecutando como root"
    else
        ui_error "Necesitas ejecutar con sudo"
        ((errors++))
    fi

    # Debian (acepta 12 y 13)
    if [[ -f /etc/os-release ]]; then
        source /etc/os-release
        if [[ "$ID" == "debian" ]]; then
            ui_ok "Debian $VERSION_ID ($VERSION_CODENAME) detectado"
            export DEBIAN_VERSION="$VERSION_ID"
            export DEBIAN_CODENAME="${VERSION_CODENAME:-trixie}"
        else
            ui_warn "No es Debian ($PRETTY_NAME). Puede no funcionar."
        fi
    fi

    # Arquitectura 64-bit
    if [[ "$(uname -m)" == "x86_64" ]]; then
        ui_ok "Arquitectura x86_64"
    else
        ui_error "Arquitectura no soportada: $(uname -m)"
        ((errors++))
    fi

    # RAM
    local ram_mb
    ram_mb=$(awk '/MemTotal/{printf "%d",$2/1024}' /proc/meminfo)
    ui_ok "RAM detectada: ${ram_mb}MB"
    (( ram_mb < 1500 )) && ui_warn "RAM muy baja. El instalador será lento."

    # Disco
    local disk_gb
    disk_gb=$(df -BG / | awk 'NR==2{gsub("G","",$4); print $4}')
    if (( disk_gb >= 5 )); then
        ui_ok "Espacio libre: ${disk_gb}GB"
    else
        ui_error "Espacio insuficiente: ${disk_gb}GB (mínimo 5GB)"
        ((errors++))
    fi

    # Internet
    ui_step "Verificando internet..."
    if ping -c1 -W4 1.1.1.1 &>/dev/null; then
        ui_ok "Conexión a internet OK"
    else
        ui_error "Sin internet. Configura la red primero."
        ((errors++))
    fi

    # apt sin locks
    if fuser /var/lib/dpkg/lock-frontend &>/dev/null 2>&1; then
        ui_warn "apt está ocupado. Esperando 10 segundos..."
        sleep 10
    fi

    # GPU ATI/AMD — detección informativa
    if lspci 2>/dev/null | grep -qi "ATI\|AMD\|Radeon"; then
        ui_ok "GPU AMD/ATI detectada — driver radeon será configurado"
    fi

    if (( errors > 0 )); then
        echo ""
        ui_error "$errors error(es) crítico(s). Corrige y vuelve a ejecutar."
        exit 1
    fi

    ui_ok "Sistema listo para instalar"
    sleep 1
}
