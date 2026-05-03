#!/usr/bin/env bash
# lib/modules.sh — Todas las fases de instalación TW-OS

TOTAL=18

# ─── Dispatcher ──────────────────────────────────────────────────────────────

show_plan() {
    local items=(
        "base       apt base, curl, git, dos2unix, build-essential"
        "kernel     zram (RAM virtual), vm.swappiness, preload"
        "gpu        driver radeon + Xorg mínimo para ATI integrada"
        "wm         Openbox + picom (compositor ligero)"
        "input      keyd — remapeo de teclado a nivel kernel"
        "power      cpufreq ondemand, irqbalance, tlp"
        "deskflow   Deskflow GUI completa (cliente o servidor)"
        "files      Thunar + plugins, PDF, EPUB, CBZ/CBR"
        "idle       xscreensaver (reloj analógico) + xautolock"
        "bar        tint2 — barra mínima con hora/bat/WiFi"
        "launcher   rofi + clipcat (historial portapapeles)"
        "monitor    btop"
        "night      redshift — luz nocturna automática"
        "helix      Helix editor"
        "logseq     Logseq AppImage + icono de escritorio"
        "media      mpv, evince, foliate, yacreader"
        "display    scripts xrandr pantalla externa"
        "autostart  .xinitrc, .bash_profile, menú Openbox"
    )
    for item in "${items[@]}"; do
        echo -e "  ${DIM}·${NC} $item"
    done
    echo ""
    ui_info "Si se interrumpe, vuelve a ejecutar — reanuda automáticamente."
    ui_info "Log completo: $LOG_FILE"
}

run_phase() {
    local num="$1" name="$2" label="$3"

    if is_done "$name"; then
        ui_skip "[$num/$TOTAL] $label"
        return 0
    fi

    echo ""
    echo -e "${C}${BOLD}  [$num/$TOTAL] $label${NC}"

    case "$name" in
        base)      phase_base ;;
        kernel)    phase_kernel ;;
        gpu)       phase_gpu ;;
        wm)        phase_wm ;;
        input)     phase_input ;;
        power)     phase_power ;;
        deskflow)  phase_deskflow ;;
        files)     phase_files ;;
        idle)      phase_idle ;;
        bar)       phase_bar ;;
        launcher)  phase_launcher ;;
        monitor)   phase_monitor ;;
        night)     phase_night ;;
        helix)     phase_helix ;;
        logseq)    phase_logseq ;;
        media)     phase_media ;;
        display)   phase_display ;;
        autostart) phase_autostart ;;
        *)         ui_warn "Fase desconocida: $name"; return 1 ;;
    esac

    mark_done "$name"
    ui_ok "$label — listo"
}

# ─── Helper apt silencioso ────────────────────────────────────────────────────

apt_install() {
    DEBIAN_FRONTEND=noninteractive apt-get install -y \
        -o Dpkg::Options::="--force-confdef" \
        -o Dpkg::Options::="--force-confold" \
        "$@" >> "$LOG_FILE" 2>&1
}

apt_update() {
    apt-get update >> "$LOG_FILE" 2>&1
}

# Obtiene la URL del último release de GitHub que coincide con el patrón
github_latest_url() {
    local repo="$1" pattern="$2"
    curl -fsSL "https://api.github.com/repos/$repo/releases/latest" 2>/dev/null \
        | grep "browser_download_url" \
        | grep "$pattern" \
        | cut -d'"' -f4 \
        | head -1
}

# ─── FASE 1: BASE ─────────────────────────────────────────────────────────────

phase_base() {
    ui_run "Actualizando listas de paquetes" apt_update

    ui_run "Instalando herramientas base" apt_install \
        curl wget git dos2unix \
        build-essential cmake pkg-config \
        ca-certificates gnupg lsb-release \
        software-properties-common \
        apt-transport-https \
        bash-completion man-db less \
        dbus-x11 xdg-utils xdg-user-dirs \
        libssl-dev

    ui_step "Configurando hostname: satellite"
    echo "satellite" > /etc/hostname
    hostnamectl set-hostname satellite >> "$LOG_FILE" 2>&1 || true

    ui_step "Configurando timezone: $CFG_TZ"
    timedatectl set-timezone "$CFG_TZ" >> "$LOG_FILE" 2>&1 || \
        ln -sf "/usr/share/zoneinfo/$CFG_TZ" /etc/localtime
}

# ─── FASE 2: KERNEL ───────────────────────────────────────────────────────────

phase_kernel() {
    ui_run "Instalando zram-tools" apt_install zram-tools

    ui_step "Configurando zram (lz4, 50% RAM → ~800MB extra efectiva)"
    cat > /etc/default/zramswap <<'EOF'
ALGO=lz4
PERCENT=50
PRIORITY=100
EOF
    systemctl enable zramswap >> "$LOG_FILE" 2>&1 || true
    systemctl restart zramswap >> "$LOG_FILE" 2>&1 || true

    ui_step "Aplicando parámetros de kernel"
    # Evita duplicados si se ejecuta más de una vez
    grep -q "twos-kernel" /etc/sysctl.conf 2>/dev/null || cat >> /etc/sysctl.conf <<'EOF'

# === TW-OS: optimizaciones para 3GB RAM (Athlon X2) ===
# twos-kernel
vm.swappiness = 10
vm.vfs_cache_pressure = 50
vm.dirty_ratio = 15
vm.dirty_background_ratio = 5
kernel.nmi_watchdog = 0
EOF
    sysctl -p >> "$LOG_FILE" 2>&1 || true

    ui_run "Instalando preload" apt_install preload
    systemctl enable preload >> "$LOG_FILE" 2>&1 || true
}

# ─── FASE 3: GPU ──────────────────────────────────────────────────────────────

phase_gpu() {
    ui_run "Instalando Xorg y driver radeon" apt_install \
        xorg xserver-xorg-video-radeon \
        xserver-xorg-video-fbdev \
        xserver-xorg-video-vesa \
        x11-xserver-utils \
        xauth xinit xclip xdotool

    ui_step "Generando configuración Xorg para ATI Radeon"
    mkdir -p /etc/X11/xorg.conf.d
    cat > /etc/X11/xorg.conf.d/20-radeon.conf <<'EOF'
Section "Device"
    Identifier  "ATI Radeon"
    Driver      "radeon"
    Option      "AccelMethod"    "glamor"
    Option      "DRI"            "3"
    Option      "TearFree"       "on"
EndSection

Section "Screen"
    Identifier "Default Screen"
    DefaultDepth 24
EndSection
EOF
    ui_info "Si el driver radeon falla al arrancar X, el sistema cae a vesa automáticamente."
}

# ─── FASE 4: WM ───────────────────────────────────────────────────────────────

phase_wm() {
    ui_run "Instalando Openbox" apt_install \
        openbox obconf lxappearance \
        nitrogen arandr

    ui_run "Instalando picom" apt_install picom

    ui_step "Configurando picom para GPU integrada (xrender, sin vsync pesado)"
    mkdir -p "$CFG_HOME/.config/picom"
    cat > "$CFG_HOME/.config/picom/picom.conf" <<'EOF'
# TW-OS picom config — optimizado para GPU integrada ATI
backend = "xrender";
vsync = false;
shadow = false;
fading = true;
fade-delta = 5;
fade-in-step = 0.04;
fade-out-step = 0.04;
inactive-opacity = 1.0;
mark-wmwin-focused = true;
use-ewmh-active-win = true;
log-level = "warn";
EOF
    chown -R "$CFG_USER:$CFG_USER" "$CFG_HOME/.config/picom"

    ui_run "Instalando utilidades gráficas" apt_install \
        xfce4-power-manager gvfs gvfs-backends \
        policykit-1 libpolkit-gobject-1-dev 2>/dev/null || \
    apt_install \
        xfce4-power-manager gvfs gvfs-backends || true
}

# ─── FASE 5: INPUT (keyd) ────────────────────────────────────────────────────

phase_input() {
    ui_run "Instalando dependencias de keyd" apt_install \
        make gcc libc6-dev

    ui_step "Clonando keyd desde GitHub"
    rm -rf /tmp/keyd-build
    git clone --depth=1 https://github.com/rvaiya/keyd /tmp/keyd-build \
        >> "$LOG_FILE" 2>&1

    ui_run "Compilando e instalando keyd" bash -c \
        "cd /tmp/keyd-build && make -j$CFG_CORES && make install"

    ui_step "Escribiendo configuración profunda de keyd"
    mkdir -p /etc/keyd
    cat > /etc/keyd/default.conf <<'EOF'
# =============================================================================
# TW-OS — Configuración keyd (remapeo a nivel kernel)
# Edita este archivo y ejecuta: sudo systemctl restart keyd
# Referencia completa: man keyd
# =============================================================================

[ids]
# Aplica a todos los teclados conectados.
# Para restringir a un teclado específico, pon su ID aquí (ver: keyd -m)
*

# =============================================================================
# CAPA PRINCIPAL — teclas en su comportamiento normal
# =============================================================================
[main]

# ── Modificadores reubicados ──────────────────────────────────────────────────
# CapsLock actúa como Escape al soltar sola, como Ctrl al combinar
capslock = overload(control, esc)

# Barra espaciadora: espacio al soltar sola, layer "nav" al mantener
# (activa navegación tipo Vim sin mover la mano derecha)
space = overload(nav, space)

# ── Teclas de función accesibles sin Fn ──────────────────────────────────────
# La tecla de menú (derecha) activa la capa "fn" mientras se mantiene
compose = layer(fn)

# ── Atajos globales del sistema ───────────────────────────────────────────────
# Super + Espacio → lanzador rofi
meta+space = command(rofi -show drun)

# Super + V → historial portapapeles
meta+v = command(rofi -modi "clipboard:clipcat-menu" -show clipboard)

# Super + T → terminal
meta+t = command(x-terminal-emulator)

# Super + F → pantalla completa (toggle)
meta+f = f11

# Super + Q → cierra ventana activa
meta+q = command(xdotool getactivewindow windowclose)

# Super + R → recarga keyd (útil al editar esta config)
meta+r = command(systemctl restart keyd)

# Super + P → gestión de pantalla externa
meta+p = command(display-switch auto)

# Super + L → bloquea pantalla
meta+l = command(xsecurelock)

# ── Navegación de escritorios virtuales (Openbox) ─────────────────────────────
meta+1 = command(wmctrl -s 0)
meta+2 = command(wmctrl -s 1)
meta+3 = command(wmctrl -s 2)
meta+4 = command(wmctrl -s 3)

# ── Volumen (si el hardware lo soporta) ──────────────────────────────────────
f1 = command(amixer -q sset Master toggle)
f2 = command(amixer -q sset Master 5%-
f3 = command(amixer -q sset Master 5%+)

# =============================================================================
# CAPA NAV — navegación Vim-style (mantener Espacio)
# =============================================================================
[nav:O]

# hjkl → flechas
h = left
j = down
k = up
l = right

# Saltos de palabra
b = C-left
w = C-right

# Inicio / fin de línea
0 = home
4 = end

# Inicio / fin de documento
g = C-home
G = C-end

# Re/Av página
d = pagedown
u = pageup

# Borrar palabra adelante/atrás
x = delete
X = backspace

# =============================================================================
# CAPA FN — teclas de función virtuales (mantener Menú/Compose)
# =============================================================================
[fn:O]

# Fila numérica → F1-F12
1 = f1
2 = f2
3 = f3
4 = f4
5 = f5
6 = f6
7 = f7
8 = f8
9 = f9
0 = f10
minus = f11
equal = f12

# Brillo (requiere xbacklight o brightnessctl instalado)
k = command(brightnessctl set 5%+)
j = command(brightnessctl set 5%-)

# =============================================================================
# CAPA HELIX — atajos específicos para Helix editor
# (activa con: Super + H mientras Helix está abierto — experimental)
# =============================================================================
# Por ahora vacía, agrega aquí macros específicas de Helix si lo necesitas
EOF

    ui_step "Habilitando servicio keyd"
    systemctl enable keyd >> "$LOG_FILE" 2>&1
    systemctl start keyd >> "$LOG_FILE" 2>&1 || \
        ui_warn "keyd no pudo iniciar ahora — iniciará en el próximo arranque"

    groupadd -f keyd
    usermod -aG keyd "$CFG_USER"
    ui_info "Edita /etc/keyd/default.conf para personalizar. Luego: sudo systemctl restart keyd"
}

# ─── FASE 6: POWER ───────────────────────────────────────────────────────────

phase_power() {
    ui_run "Instalando gestión de energía" apt_install \
        cpufrequtils irqbalance tlp

    cat > /etc/default/cpufrequtils <<'EOF'
GOVERNOR="ondemand"
EOF
    systemctl enable irqbalance tlp >> "$LOG_FILE" 2>&1
    systemctl start irqbalance >> "$LOG_FILE" 2>&1 || true
    systemctl start tlp >> "$LOG_FILE" 2>&1 || true
}

# ─── FASE 7: DESKFLOW ────────────────────────────────────────────────────────

phase_deskflow() {
    ui_step "Buscando paquete pre-compilado de Deskflow para Debian amd64..."

    local deb_url
    deb_url=$(github_latest_url "deskflow/deskflow" "amd64.deb")

    if [[ -n "$deb_url" ]]; then
        ui_run "Descargando Deskflow .deb" \
            wget -q "$deb_url" -O /tmp/deskflow.deb
        ui_run "Instalando Deskflow" bash -c \
            "dpkg -i /tmp/deskflow.deb >> '$LOG_FILE' 2>&1 || \
             apt-get install -f -y >> '$LOG_FILE' 2>&1"
    else
        ui_warn "No se encontró .deb pre-compilado. Compilando desde fuente..."
        _build_deskflow_from_source
    fi

    _configure_deskflow
}

_build_deskflow_from_source() {
    apt_install \
        libssl-dev libglib2.0-dev libgdk-pixbuf2.0-dev \
        libgtk-3-dev libavahi-compat-libdnssd-dev \
        qtbase5-dev libcurl4-openssl-dev \
        libxrandr-dev libxtst-dev libxi-dev \
        libx11-dev libxext-dev

    rm -rf /tmp/deskflow-src
    git clone --depth=1 https://github.com/deskflow/deskflow /tmp/deskflow-src \
        >> "$LOG_FILE" 2>&1

    ui_run "Compilando Deskflow (puede tardar 10-20 min en Athlon X2)" bash -c \
        "mkdir -p /tmp/deskflow-src/build && \
         cd /tmp/deskflow-src/build && \
         cmake .. -DCMAKE_BUILD_TYPE=Release >> '$LOG_FILE' 2>&1 && \
         make -j$CFG_CORES >> '$LOG_FILE' 2>&1 && \
         make install >> '$LOG_FILE' 2>&1"
}

_configure_deskflow() {
    if [[ "$CFG_DESKFLOW_MODE" == "manual" ]]; then
        ui_info "Deskflow instalado. Configúralo desde su GUI gráfica."
        return
    fi

    mkdir -p "$CFG_HOME/.config/deskflow"

    if [[ "$CFG_DESKFLOW_MODE" == "client" ]]; then
        # Script de autoconexión con reintento silencioso
        cat > "$CFG_HOME/.local/bin/deskflow-autostart" <<EOF
#!/usr/bin/env bash
# Deskflow cliente — autoconexión con reintento
# Servidor: $CFG_DESKFLOW_HOST
SERVER="$CFG_DESKFLOW_HOST"
NAME="satellite"

while true; do
    if deskflow-core --client --no-tray --debug WARN \\
        --name "\$NAME" "\$SERVER":24800 2>/tmp/deskflow.log; then
        : # salida limpia
    fi
    sleep 8
done
EOF
        chmod +x "$CFG_HOME/.local/bin/deskflow-autostart"
    fi

    if [[ "$CFG_DESKFLOW_MODE" == "server" ]]; then
        # Config mínima de servidor con satellite como host primario
        cat > "$CFG_HOME/.config/deskflow/deskflow.conf" <<'EOF'
section: screens
    satellite:
        halfDuplexCapsLock = false
        halfDuplexNumLock = false
        halfDuplexScrollLock = false
        xtestIsXineramaUnaware = false
        preserveFocus = false
        switchCorners = none
        switchCornerSize = 0
    windows-pc:
        halfDuplexCapsLock = false
        halfDuplexNumLock = false
        halfDuplexScrollLock = false
end

section: links
    satellite:
        right = windows-pc
    windows-pc:
        left = satellite
end

section: options
    relativeMouseMoves = false
    screenSaverSync = false
    win32KeepForeground = false
    clipboardSharing = true
    switchCorners = none
    switchCornerSize = 0
end
EOF
    fi

    chown -R "$CFG_USER:$CFG_USER" \
        "$CFG_HOME/.config/deskflow" \
        "$CFG_HOME/.local/bin/deskflow-autostart" 2>/dev/null || true

    ui_info "Deskflow modo: $CFG_DESKFLOW_MODE"
    ui_info "Puedes cambiar el modo en cualquier momento desde la GUI de Deskflow."
}

# ─── FASE 8: ARCHIVOS ─────────────────────────────────────────────────────────

phase_files() {
    ui_run "Instalando Thunar y plugins" apt_install \
        thunar thunar-volman \
        thunar-archive-plugin \
        thunar-media-tags-plugin \
        file-roller p7zip-full \
        unrar-free || \
    apt_install \
        thunar thunar-volman \
        thunar-archive-plugin \
        file-roller p7zip-full

    ui_run "Instalando generadores de miniaturas" apt_install \
        ffmpegthumbnailer tumbler

    ui_run "Instalando evince (PDF)" apt_install evince

    ui_run "Instalando foliate (EPUB)" \
        bash -c "apt_install foliate 2>/dev/null || \
                 apt_install com.github.johnfactotum.Foliate 2>/dev/null || true"

    # YACReader o mcomix para CBZ/CBR
    ui_step "Instalando visor CBZ/CBR..."
    apt_install yacreader >> "$LOG_FILE" 2>&1 || \
        apt_install mcomix >> "$LOG_FILE" 2>&1 || \
        ui_warn "No se pudo instalar visor CBZ — instala mcomix manualmente."
}

# ─── FASE 9: IDLE ────────────────────────────────────────────────────────────

phase_idle() {
    ui_run "Instalando xscreensaver" apt_install \
        xscreensaver xscreensaver-data xscreensaver-gl \
        xautolock xsecurelock

    cat > "$CFG_HOME/.xscreensaver" <<'EOF'
# TW-OS xscreensaver — máquina dedicada, screensaver tipo reloj
mode:         random
timeout:      0:05:00
lock:         False
dpmsEnabled:  True
dpmsStandby:  0:10:00
dpmsSuspend:  0:20:00
dpmsOff:      0:30:00
programs: \
    GLAnalog -root        \n\
    phosphor -root -scale 6 -program "date '+%H:%M  %a %d %b'" \n\
    fuzzyflakes -root     \n\
    matrix -root          \n\
EOF
    chown "$CFG_USER:$CFG_USER" "$CFG_HOME/.xscreensaver"
}

# ─── FASE 10: BARRA ──────────────────────────────────────────────────────────

phase_bar() {
    ui_run "Instalando tint2" apt_install tint2

    mkdir -p "$CFG_HOME/.config/tint2"
    cat > "$CFG_HOME/.config/tint2/tint2rc" <<'EOF'
# TW-OS tint2 — barra mínima, estilo máquina dedicada
rounded = 0
border_width = 0

#---------------------------------------------
# BACKGROUND
#---------------------------------------------
begin_config
background_color = #111111 96
border_color = #222222 50

#---------------------------------------------
# PANEL
#---------------------------------------------
panel_monitor = all
panel_position = bottom center horizontal
panel_size = 100% 24
panel_items = LTSC
panel_margin = 0 0
panel_padding = 6 2 6
panel_dock = 0
wm_menu = 1
panel_layer = bottom
panel_background_id = 1

#---------------------------------------------
# TASKBAR
#---------------------------------------------
taskbar_name = 0
taskbar_mode = single_desktop

task_text = 1
task_maximum_size = 200 22
task_centered = 1
task_font = monospace 9
task_font_color = #999999 100
task_active_font_color = #eeeeee 100
task_urgent_font_color = #ff6666 100

#---------------------------------------------
# CLOCK
#---------------------------------------------
time1_format = %H:%M
time1_font = monospace bold 11
time1_font_color = #cccccc 100
time2_format = %a %d %b
time2_font = monospace 8
time2_font_color = #666666 100
clock_padding = 4 0

#---------------------------------------------
# SYSTRAY
#---------------------------------------------
systray_padding = 4 3 6
systray_icon_size = 16
systray_sort = ascending

#---------------------------------------------
# BATTERY
#---------------------------------------------
battery = 1
battery_low_status = 15
bat1_font = monospace 9
bat1_font_color = #999999 100
bat2_font = monospace 8
bat2_font_color = #666666 100
battery_padding = 4 0
end_config
EOF
    chown -R "$CFG_USER:$CFG_USER" "$CFG_HOME/.config/tint2"
}

# ─── FASE 11: LAUNCHER ───────────────────────────────────────────────────────

phase_launcher() {
    ui_run "Instalando rofi" apt_install rofi

    # clipcat — intenta binario desde releases
    ui_step "Instalando clipcat..."
    local clipcat_url
    clipcat_url=$(github_latest_url "xrelkd/clipcat" "x86_64-unknown-linux-musl.tar.gz")

    if [[ -n "$clipcat_url" ]]; then
        wget -q "$clipcat_url" -O /tmp/clipcat.tar.gz >> "$LOG_FILE" 2>&1
        tar xf /tmp/clipcat.tar.gz -C /tmp/ >> "$LOG_FILE" 2>&1 || true
        find /tmp -maxdepth 3 -name "clipcatd"      -exec install -m755 {} /usr/local/bin/ \; 2>/dev/null || true
        find /tmp -maxdepth 3 -name "clipcat-menu"  -exec install -m755 {} /usr/local/bin/ \; 2>/dev/null || true
        find /tmp -maxdepth 3 -name "clipcat-notify" -exec install -m755 {} /usr/local/bin/ \; 2>/dev/null || true
        ui_ok "clipcat instalado"
    else
        ui_warn "No se pudo obtener clipcat. El portapapeles funcionará sin historial."
    fi

    mkdir -p "$CFG_HOME/.config/clipcat"
    cat > "$CFG_HOME/.config/clipcat/clipcat.toml" <<'EOF'
[daemon]
max_history = 100
history_file_path = "~/.local/share/clipcat/history"
[log]
level = "warn"
EOF
    chown -R "$CFG_USER:$CFG_USER" "$CFG_HOME/.config/clipcat"
}

# ─── FASE 12: MONITOR ────────────────────────────────────────────────────────

phase_monitor() {
    ui_run "Instalando btop" \
        bash -c "apt_install btop >> '$LOG_FILE' 2>&1 || \
        (git clone --depth=1 https://github.com/aristocratos/btop /tmp/btop-src >> '$LOG_FILE' 2>&1 && \
         cd /tmp/btop-src && make -j$CFG_CORES >> '$LOG_FILE' 2>&1 && make install >> '$LOG_FILE' 2>&1)"
}

# ─── FASE 13: REDSHIFT ───────────────────────────────────────────────────────

phase_night() {
    ui_run "Instalando redshift" apt_install redshift redshift-gtk

    mkdir -p "$CFG_HOME/.config/redshift"
    cat > "$CFG_HOME/.config/redshift/redshift.conf" <<EOF
[redshift]
temp-day=5500
temp-night=3200
brightness-day=1.0
brightness-night=0.85
transition=1
location-provider=manual
adjustment-method=randr

[manual]
lat=$CFG_LAT
lon=$CFG_LON
EOF
    chown -R "$CFG_USER:$CFG_USER" "$CFG_HOME/.config/redshift"
}

# ─── FASE 14: HELIX ──────────────────────────────────────────────────────────

phase_helix() {
    # Intenta repos primero (Debian 13 puede tenerlo)
    if apt_install helix 2>/dev/null; then
        ui_ok "Helix instalado desde repos"
    else
        ui_step "Descargando Helix desde GitHub releases..."
        local hx_url
        hx_url=$(github_latest_url "helix-editor/helix" "x86_64-linux.tar.xz")

        if [[ -n "$hx_url" ]]; then
            wget -q "$hx_url" -O /tmp/helix.tar.xz >> "$LOG_FILE" 2>&1
            mkdir -p /tmp/helix-extract
            tar xf /tmp/helix.tar.xz -C /tmp/helix-extract --strip-components=1 \
                >> "$LOG_FILE" 2>&1
            install -m755 /tmp/helix-extract/hx /usr/local/bin/hx
            # Runtime files (gramáticas, temas)
            mkdir -p /usr/local/share/helix
            cp -r /tmp/helix-extract/runtime /usr/local/share/helix/
            ui_ok "Helix instalado en /usr/local/bin/hx"
        else
            ui_warn "No se pudo descargar Helix. Instálalo manualmente."
            ui_info "Ver: https://helix-editor.com"
            return
        fi
    fi

    # Configuración base
    mkdir -p "$CFG_HOME/.config/helix"
    cat > "$CFG_HOME/.config/helix/config.toml" <<'EOF'
# TW-OS — Configuración Helix
# Referencia: https://docs.helix-editor.com/configuration.html

theme = "dark_plus"

[editor]
line-number = "relative"
mouse = true
auto-save = true
completion-trigger-len = 2
color-modes = true
bufferline = "multiple"
rulers = []

[editor.cursor-shape]
insert = "bar"
normal = "block"
select = "underline"

[editor.file-picker]
hidden = false

[editor.statusline]
left   = ["mode", "spinner", "file-name"]
center = []
right  = ["diagnostics", "selections", "position", "file-encoding", "file-type"]
separator = "│"

[editor.indent-guides]
render = true

[keys.normal]
# Guardar con Ctrl+S
C-s = ":w"
# Salir con Ctrl+Q
C-q = ":q"
# Abrir explorador de archivos
C-e = ":toggle-option file-picker.hidden"
# Navegar buffers
tab   = ":buffer-next"
S-tab = ":buffer-previous"

[keys.insert]
# Guardar desde modo inserción
C-s = ["<esc>", ":w"]
EOF

    chown -R "$CFG_USER:$CFG_USER" "$CFG_HOME/.config/helix"
    ui_info "Ejecuta 'hx' para abrir Helix. Primer arranque descarga gramáticas de lenguajes."
}

# ─── FASE 15: LOGSEQ ─────────────────────────────────────────────────────────

phase_logseq() {
    ui_step "Buscando Logseq AppImage..."
    local lq_url
    lq_url=$(github_latest_url "logseq/logseq" "linux-x64.AppImage")

    # Fallback al patrón alternativo de nombre
    if [[ -z "$lq_url" ]]; then
        lq_url=$(github_latest_url "logseq/logseq" "AppImage")
    fi

    if [[ -z "$lq_url" ]]; then
        ui_warn "No se pudo obtener Logseq automáticamente."
        ui_info "Descárgalo manualmente de: https://github.com/logseq/logseq/releases"
        ui_info "Pon el .AppImage en ~/.local/bin/logseq y dale chmod +x"
        return
    fi

    mkdir -p "$CFG_HOME/.local/bin" "$CFG_HOME/.local/share/applications"
    ui_run "Descargando Logseq AppImage (~150MB)" \
        wget -q "$lq_url" -O "$CFG_HOME/.local/bin/logseq"
    chmod +x "$CFG_HOME/.local/bin/logseq"

    # Icono genérico si no hay uno
    mkdir -p "$CFG_HOME/.local/share/icons"
    wget -q "https://raw.githubusercontent.com/logseq/logseq/master/resources/img/logo.png" \
        -O "$CFG_HOME/.local/share/icons/logseq.png" >> "$LOG_FILE" 2>&1 || true

    # Entrada .desktop para que aparezca en rofi
    cat > "$CFG_HOME/.local/share/applications/logseq.desktop" <<EOF
[Desktop Entry]
Name=Logseq
Comment=Base de conocimiento y notas Markdown
Exec=$CFG_HOME/.local/bin/logseq --no-sandbox %u
Icon=$CFG_HOME/.local/share/icons/logseq.png
Terminal=false
Type=Application
Categories=Office;TextEditor;
StartupWMClass=Logseq
EOF

    chown -R "$CFG_USER:$CFG_USER" \
        "$CFG_HOME/.local/bin/logseq" \
        "$CFG_HOME/.local/share/applications/logseq.desktop" \
        "$CFG_HOME/.local/share/icons/logseq.png" 2>/dev/null || true

    ui_ok "Logseq instalado en ~/.local/bin/logseq"
    ui_warn "Logseq es Electron (~300MB RAM). No lo dejes abierto junto a Deskflow sin necesidad."
}

# ─── FASE 16: MEDIA ──────────────────────────────────────────────────────────

phase_media() {
    ui_run "Instalando mpv (video y audio)" apt_install mpv
    # evince ya instalado en files, solo verificamos
    command -v evince &>/dev/null || apt_install evince
}

# ─── FASE 17: DISPLAY ────────────────────────────────────────────────────────

phase_display() {
    apt_install wmctrl >> "$LOG_FILE" 2>&1 || true
    mkdir -p "$CFG_HOME/.local/bin"

    cat > "$CFG_HOME/.local/bin/display-switch" <<'SCRIPT'
#!/usr/bin/env bash
# display-switch — Gestión de pantalla externa
# Uso: display-switch [auto|ext|mirror|solo]
# Atajo: Super+P (configurado en keyd)

# Detecta outputs conectados
INTERNAL=$(xrandr 2>/dev/null | grep " connected" | grep -vE "DP|HDMI|VGA|DisplayPort" | awk '{print $1}' | head -1)
EXTERNAL=$(xrandr 2>/dev/null | grep " connected" | grep -E "DP|HDMI|VGA|DisplayPort" | awk '{print $1}' | head -1)
[[ -z "$INTERNAL" ]] && INTERNAL="LVDS1"

mode="${1:-auto}"

notify() {
    command -v notify-send &>/dev/null && notify-send "Pantalla" "$1" -i display || true
}

case "$mode" in
    ext|external)
        xrandr --output "$INTERNAL" --off \
               --output "$EXTERNAL" --auto --primary
        notify "Solo externa: $EXTERNAL"
        ;;
    mirror)
        xrandr --output "$INTERNAL" --auto --primary \
               --output "$EXTERNAL" --auto --same-as "$INTERNAL"
        notify "Espejo activado"
        ;;
    solo|internal)
        xrandr --output "$INTERNAL" --auto --primary \
               --output "$EXTERNAL" --off 2>/dev/null || true
        notify "Solo interna"
        ;;
    auto|*)
        if [[ -n "$EXTERNAL" ]]; then
            xrandr --output "$INTERNAL" --auto --primary \
                   --output "$EXTERNAL" --auto --right-of "$INTERNAL"
            notify "Extendida: $EXTERNAL a la derecha"
        else
            echo "No hay pantalla externa conectada."
        fi
        ;;
esac
SCRIPT
    chmod +x "$CFG_HOME/.local/bin/display-switch"
    chown "$CFG_USER:$CFG_USER" "$CFG_HOME/.local/bin/display-switch"
}

# ─── FASE 18: AUTOSTART ──────────────────────────────────────────────────────

phase_autostart() {
    apt_install xterm >> "$LOG_FILE" 2>&1 || true
    # Preferir alacritty o xfce4-terminal
    apt_install alacritty >> "$LOG_FILE" 2>&1 || \
        apt_install xfce4-terminal >> "$LOG_FILE" 2>&1 || true

    # .xinitrc
    cat > "$CFG_HOME/.xinitrc" <<'EOF'
#!/usr/bin/env bash
# TW-OS .xinitrc — arranca la sesión gráfica completa

export PATH="$HOME/.local/bin:$PATH"
export EDITOR=hx
export VISUAL=hx

# Compositor
picom --daemon &

# Fondo (restaura el último configurado con nitrogen)
nitrogen --restore &

# Barra
tint2 &

# Portapapeles
command -v clipcatd &>/dev/null && clipcatd &

# Screensaver
xscreensaver -no-splash &

# Luz nocturna
redshift-gtk &

# Autolock: bloquea a los 15 min de idle
xautolock -time 15 -locker "xsecurelock" &

# Deskflow autostart (según modo configurado)
if [[ -x "$HOME/.local/bin/deskflow-autostart" ]]; then
    "$HOME/.local/bin/deskflow-autostart" &
fi

# Openbox — siempre al final
exec openbox-session
EOF

    # Arranque automático de X en tty1 al hacer login
    grep -q "twos-startx" "$CFG_HOME/.bash_profile" 2>/dev/null || \
    cat >> "$CFG_HOME/.bash_profile" <<'EOF'

# === TW-OS: arranca X automáticamente en tty1 ===
# twos-startx
if [[ -z "${DISPLAY:-}" && "$(tty)" == "/dev/tty1" ]]; then
    exec startx -- -nolisten tcp
fi
EOF

    # Menú Openbox
    mkdir -p "$CFG_HOME/.config/openbox"
    cat > "$CFG_HOME/.config/openbox/menu.xml" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<openbox_menu>
  <menu id="root-menu" label="TW-OS">
    <item label="Terminal">
      <action name="Execute"><command>x-terminal-emulator</command></action>
    </item>
    <item label="Helix (editor)">
      <action name="Execute"><command>x-terminal-emulator -e hx</command></action>
    </item>
    <item label="Logseq">
      <action name="Execute"><command>logseq --no-sandbox</command></action>
    </item>
    <item label="Archivos (Thunar)">
      <action name="Execute"><command>thunar</command></action>
    </item>
    <item label="Monitor (btop)">
      <action name="Execute"><command>x-terminal-emulator -e btop</command></action>
    </item>
    <separator/>
    <menu id="display-menu" label="Pantalla externa">
      <item label="→ Extendida (auto)">
        <action name="Execute"><command>display-switch auto</command></action>
      </item>
      <item label="→ Solo interna">
        <action name="Execute"><command>display-switch solo</command></action>
      </item>
      <item label="→ Solo externa">
        <action name="Execute"><command>display-switch ext</command></action>
      </item>
      <item label="→ Espejo">
        <action name="Execute"><command>display-switch mirror</command></action>
      </item>
    </menu>
    <separator/>
    <item label="Recargar Openbox"><action name="Reconfigure"/></item>
    <item label="Recargar keyd">
      <action name="Execute"><command>pkexec systemctl restart keyd</command></action>
    </item>
    <item label="Bloquear pantalla">
      <action name="Execute"><command>xsecurelock</command></action>
    </item>
    <separator/>
    <item label="Salir de sesión"><action name="Exit"/></item>
  </menu>
</openbox_menu>
EOF

    # rc.xml mínimo de Openbox
    cat > "$CFG_HOME/.config/openbox/rc.xml" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<openbox_config>
  <resistance><strength>10</strength><screen_edge_strength>20</screen_edge_strength></resistance>
  <focus><focusNew>yes</focusNew><followMouse>no</followMouse><focusLast>yes</focusLast></focus>
  <placement><policy>Smart</policy></placement>
  <theme>
    <name>Clearlooks</name>
    <titleLayout>NLIMC</titleLayout>
    <keepBorder>yes</keepBorder>
  </theme>
  <desktops><number>4</number><firstdesk>1</firstdesk><names><name>main</name><name>notas</name><name>deskflow</name><name>media</name></names></desktops>
  <keyboard>
    <!-- Super+D: escritorio limpio -->
    <keybind key="W-d"><action name="ToggleShowDesktop"/></keybind>
    <!-- Alt+F4: cierra ventana -->
    <keybind key="A-F4"><action name="Close"/></keybind>
    <!-- Alt+Tab: alterna ventanas -->
    <keybind key="A-Tab"><action name="NextWindow"/></keybind>
    <keybind key="A-S-Tab"><action name="PreviousWindow"/></keybind>
  </keyboard>
  <mouse>
    <dragThreshold>1</dragThreshold>
    <doubleClickTime>200</doubleClickTime>
    <context name="Desktop">
      <mousebind button="Right" action="Press">
        <action name="ShowMenu"><menu>root-menu</menu></action>
      </mousebind>
    </context>
  </mouse>
  <applications/>
</openbox_config>
EOF

    # .bashrc del usuario
    grep -q "twos-aliases" "$CFG_HOME/.bashrc" 2>/dev/null || \
    cat >> "$CFG_HOME/.bashrc" <<'EOF'

# === TW-OS aliases ===
# twos-aliases
alias ll='ls -lah --color=auto'
alias e='hx'
alias hx='hx'
alias notes='cd ~/Notes && hx .'
alias btop='btop --utf-force'
alias kbd-edit='sudo hx /etc/keyd/default.conf'
alias kbd-reload='sudo systemctl restart keyd'
alias display='display-switch'
alias df-status='systemctl is-active deskflow 2>/dev/null || echo "deskflow no activo"'
export PATH="$HOME/.local/bin:$PATH"
export EDITOR=hx
export VISUAL=hx
export HELIX_RUNTIME=/usr/local/share/helix/runtime
EOF

    # Carpeta de notas inicial para Logseq/Helix
    mkdir -p "$CFG_HOME/Notes"
    cat > "$CFG_HOME/Notes/README.md" <<'EOF'
# TW-OS Notes

Carpeta de notas. Ábrela con Helix (`hx ~/Notes`) o con Logseq.
EOF

    # Permisos finales
    chown -R "$CFG_USER:$CFG_USER" \
        "$CFG_HOME/.xinitrc" \
        "$CFG_HOME/.bash_profile" \
        "$CFG_HOME/.bashrc" \
        "$CFG_HOME/.config/openbox" \
        "$CFG_HOME/Notes" \
        "$CFG_HOME/.local" \
        2>/dev/null || true

    chmod +x "$CFG_HOME/.xinitrc"
}

# ─── FINALIZACIÓN ────────────────────────────────────────────────────────────

finalize() {
    rm -f "$STATE_FILE"
    echo ""
    echo -e "${G}${BOLD}"
    echo "  ╔══════════════════════════════════════════════════════╗"
    echo "  ║          INSTALACIÓN COMPLETADA — TW-OS             ║"
    echo "  ╚══════════════════════════════════════════════════════╝"
    echo -e "${NC}"
    cat <<EOF

  PRÓXIMOS PASOS
  ─────────────────────────────────────────────────────────
  1. Reinicia:                     sudo reboot

  2. Al iniciar sesión en tty1, X arranca automáticamente.
     Si no:                        startx

  3. Clic derecho en escritorio → menú TW-OS

  TECLAS (keyd)
  ─────────────────────────────────────────────────────────
  CapsLock                → Escape  (o Ctrl al combinar)
  Espacio (mantener)      → Capa de navegación Vim
  Espacio+h/j/k/l         → ← ↓ ↑ →
  Espacio+b / w           → Palabra anterior / siguiente
  Super + Space           → Lanzador (rofi)
  Super + V               → Historial portapapeles
  Super + T               → Terminal
  Super + L               → Bloquear pantalla
  Super + P               → Pantalla externa (toggle)
  Super + Q               → Cerrar ventana
  Super + 1/2/3/4         → Escritorios virtuales
  Editar teclas:          sudo hx /etc/keyd/default.conf
  Aplicar cambios:        sudo systemctl restart keyd

  DESKFLOW
  ─────────────────────────────────────────────────────────
  IP de este laptop:      $(hostname -I | awk '{print $1}')
  Modo configurado:       $CFG_DESKFLOW_MODE
  Puerto:                 24800
  En Windows: descarga Deskflow desde https://deskflow.org

  LOG COMPLETO
  ─────────────────────────────────────────────────────────
  $LOG_FILE
  ─────────────────────────────────────────────────────────

EOF
}
