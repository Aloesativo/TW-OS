# TW-OS — Teclado Inteligente
**Debian 13 Trixie · AMD Athlon X2 · ATI Radeon integrada · 3GB RAM**
`satellite` · `github.com/Aloesativo/TW-OS`

---

## Stack completo

| Categoría | App | Por qué |
|-----------|-----|---------|
| WM | Openbox + picom | Ultraligero, ~200MB idle |
| Teclado | keyd | Remapeo a nivel kernel |
| KVM WiFi | Deskflow | Controla PCs Windows |
| RAM | zram lz4 | +800MB efectivos |
| Editor | Helix | Modal moderno, sin Electron |
| Notas | Logseq AppImage | Base de conocimiento Markdown |
| Archivos | Thunar + plugins | PDF, EPUB, CBZ, video |
| Lanzador | rofi + clipcat | Apps + historial portapapeles |
| Monitor | btop | Recursos en TUI |
| Luz nocturna | redshift | Automática por coordenadas |
| Screensaver | xscreensaver | Reloj analógico, bloqueo idle |
| Barra | tint2 | Hora, batería, WiFi |

---

## Instalación — de cero a funcional

### Paso 1: Configurar git e identidad GitHub

Desde la terminal de Debian (después de instalar el SO sin entorno gráfico):

```bash
# Instala git si no está
sudo apt-get install -y git curl

# Tu identidad (aparece en los commits)
git config --global user.name "Aloesativo"
git config --global user.email "TU_EMAIL@ejemplo.com"

# Editor por defecto (nano es más amigable para empezar)
git config --global core.editor nano

# Verifica
git config --list
```

### Paso 2: Autenticarte con GitHub

GitHub ya no acepta contraseñas por línea de comandos. Usa token o SSH.

**Opción A — Token (más simple):**

1. En GitHub web: Settings → Developer Settings → Personal access tokens → Tokens (classic)
2. New token → selecciona `repo` → Generate → copia el token (solo se ve una vez)
3. Guárdalo en tu máquina:

```bash
# Guarda credenciales en memoria por 1 hora
git config --global credential.helper "cache --timeout=3600"

# La primera vez que hagas push, git pedirá usuario y contraseña
# Usuario: Aloesativo
# Contraseña: pega el TOKEN (no tu contraseña de GitHub)
```

**Opción B — SSH (más cómodo a largo plazo):**

```bash
# Genera par de claves
ssh-keygen -t ed25519 -C "TU_EMAIL@ejemplo.com"
# Presiona Enter en todo para usar defaults

# Muestra la clave pública
cat ~/.ssh/id_ed25519.pub
# Copia TODO ese texto

# En GitHub web: Settings → SSH and GPG keys → New SSH key → pega y guarda
```

Prueba la conexión SSH:
```bash
ssh -T git@github.com
# Respuesta correcta: "Hi Aloesativo! You've successfully authenticated..."
```

### Paso 3: Subir TW-OS a tu repositorio

```bash
# Clona tu repo vacío (créalo en GitHub primero si no existe)
git clone https://github.com/Aloesativo/TW-OS.git
# O con SSH:
git clone git@github.com:Aloesativo/TW-OS.git

# Entra al directorio
cd TW-OS

# Copia los archivos del instalador aquí
# (si los tienes en otro lado, cópialos a esta carpeta)
cp -r /ruta/donde/estan/los/archivos/. .

# Verifica qué hay
ls -la

# Añade todo al staging
git add .

# Primer commit
git commit -m "TW-OS v1.0 — instalador inicial"

# Sube a GitHub
git push origin main
# (o git push origin master, según cómo se llame tu rama)
```

### Paso 4: Instalar en la máquina destino

Una vez subido a GitHub, en cualquier Debian 13 con internet:

```bash
curl -fsSL https://raw.githubusercontent.com/Aloesativo/TW-OS/main/bootstrap.sh | sudo bash
```

O clonando primero:
```bash
git clone --depth=1 https://github.com/Aloesativo/TW-OS.git
sudo bash TW-OS/bootstrap.sh
```

---

## Si la instalación se interrumpe

Simplemente vuelve a ejecutar el mismo comando. El instalador detecta las fases ya completadas y continúa desde donde se quedó.

Para empezar de cero:
```bash
sudo rm -f /tmp/twos-state
sudo bash TW-OS/bootstrap.sh
```

---

## Personalizar el teclado después de instalar

El archivo de configuración de keyd está en:
```
/etc/keyd/default.conf
```

Para editarlo y aplicar cambios:
```bash
# Editar (requiere sudo porque es del sistema)
sudo hx /etc/keyd/default.conf

# O desde el atajo en .bashrc:
kbd-edit

# Aplicar cambios sin reiniciar:
sudo systemctl restart keyd

# O desde el atajo:
kbd-reload
```

Referencia completa de sintaxis keyd:
```bash
man keyd
```

---

## Teclas configuradas

| Atajo | Acción |
|-------|--------|
| `CapsLock` | Escape (o Ctrl si se combina) |
| `Espacio` (mantener) | Capa de navegación Vim |
| `Esp + h/j/k/l` | ←↓↑→ |
| `Esp + b / w` | Palabra atrás / adelante |
| `Esp + 0 / 4` | Inicio / fin de línea |
| `Esp + g / G` | Inicio / fin de documento |
| `Esp + d / u` | Página abajo / arriba |
| `Super + Space` | Lanzador (rofi) |
| `Super + V` | Historial portapapeles |
| `Super + T` | Terminal |
| `Super + L` | Bloquear pantalla |
| `Super + P` | Pantalla externa |
| `Super + Q` | Cerrar ventana |
| `Super + F` | Pantalla completa |
| `Super + 1/2/3/4` | Escritorios virtuales |
| `Menú` (mantener) | Capa Fn (1-0 = F1-F10) |

---

## Comandos útiles post-instalación

```bash
# Abrir Helix
hx archivo.md

# Abrir carpeta de notas
notes

# Gestión de pantalla externa
display auto      # detecta y extiende
display mirror    # espejo
display solo      # solo pantalla interna
display ext       # solo externa

# Monitor de recursos
btop

# Estado de Deskflow
df-status

# Editar teclado
kbd-edit

# Aplicar cambios de teclado
kbd-reload
```

---

## Estructura del repositorio

```
TW-OS/
├── bootstrap.sh       ← entrada única (curl | sudo bash)
├── install.sh         ← coordinador de fases
├── lib/
│   ├── ui.sh          ← colores, spinners, wizard
│   ├── checks.sh      ← verificaciones previas
│   ├── state.sh       ← config + persistencia de estado
│   └── modules.sh     ← 18 fases de instalación
└── README.md          ← este archivo
```

---

## Actualizar el instalador

```bash
cd TW-OS

# Edita lo que necesites
hx lib/modules.sh

# Guarda y sube
git add .
git commit -m "descripción del cambio"
git push
```

---

*TW-OS — hardware como arquitectura expuesta, software como ritual.*
*`satellite` · Aloesativo · Debian 13 Trixie*
