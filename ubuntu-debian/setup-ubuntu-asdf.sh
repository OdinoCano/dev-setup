#!/usr/bin/env bash
set -uo pipefail

# ============================================================================
# SCRIPT DE INSTALACIÓN Y CONFIGURACIÓN DE ENTORNO DE DESARROLLO UBUNTU
# Con control de errores, idempotencia y reporte de estado
# ============================================================================

# Colores y funciones de logging
info() { printf "\n\033[1;34m[INFO]\033[0m %s\n" "$*"; }
success() { printf "\033[1;32m[✓]\033[0m %s\n" "$*"; }
warning() { printf "\033[1;33m[⚠]\033[0m %s\n" "$*"; }
error() { printf "\033[1;31m[✗]\033[0m %s\n" "$*"; }

# Arrays para tracking de estado
declare -a SUCCESSFUL_INSTALLS=()
declare -a FAILED_INSTALLS=()
declare -a SKIPPED_INSTALLS=()

# Función para registrar éxito
track_success() {
  SUCCESSFUL_INSTALLS+=("$1")
}

# Función para registrar fallo
track_failure() {
  FAILED_INSTALLS+=("$1: $2")
}

# Función para registrar skip
track_skip() {
  SKIPPED_INSTALLS+=("$1")
}

# Función para ejecutar comandos con manejo de errores
safe_run() {
  local description="$1"
  shift
  if "$@" &>/dev/null; then
    track_success "$description"
    return 0
  else
    track_failure "$description" "Comando falló"
    return 1
  fi
}

# Función para asegurar línea en archivo (idempotente)
ensure_line() {
  local line="$1"
  local file="$2"
  if ! grep -qxF "$line" "$file" 2>/dev/null; then
    echo "$line" >> "$file"
  fi
}

# Función para remover configuraciones antiguas y reconfigurar
reconfigure_bashrc() {
  local pattern="$1"
  local file="$2"
  sed -i "/$pattern/d" "$file" 2>/dev/null || true
}

BASHRC="$HOME/.bashrc"
ALIASES="$HOME/.bash_aliases"

# ============================================================================
info "=== FASE 1: Actualización inicial del sistema ==="
# ============================================================================

if sudo apt-get update && sudo apt-get full-upgrade -y; then
  track_success "Actualización del sistema"
else
  track_failure "Actualización del sistema" "apt-get update/upgrade falló"
fi

if sudo apt-get install -y curl wget git build-essential ca-certificates; then
  track_success "Herramientas básicas (curl, wget, git, build-essential)"
else
  track_failure "Herramientas básicas" "Instalación falló"
fi

# ============================================================================
info "=== FASE 2: Instalando Homebrew (Linux) ==="
# ============================================================================

if command -v brew >/dev/null 2>&1; then
  info "Homebrew ya está instalado, actualizando..."
  if brew update && brew upgrade; then
    track_success "Homebrew (actualización)"
  else
    track_failure "Homebrew (actualización)" "brew update/upgrade falló"
  fi
else
  info "Instalando Homebrew..."
  if NONINTERACTIVE=1 /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"; then
    # Configurar Homebrew en PATH
    if [ -d "/home/linuxbrew/.linuxbrew" ]; then
      eval "$(/home/linuxbrew/.linuxbrew/bin/brew shellenv)"
      reconfigure_bashrc "linuxbrew" "$BASHRC"
      echo 'eval "$(/home/linuxbrew/.linuxbrew/bin/brew shellenv)"' >> "$BASHRC"
    elif [ -d "$HOME/.linuxbrew" ]; then
      eval "$($HOME/.linuxbrew/bin/brew shellenv)"
      reconfigure_bashrc "linuxbrew" "$BASHRC"
      echo 'eval "$($HOME/.linuxbrew/bin/brew shellenv)"' >> "$BASHRC"
    fi
    track_success "Homebrew (instalación)"
  else
    track_failure "Homebrew (instalación)" "Script de instalación falló"
  fi
fi

# Instalar dependencias recomendadas de Homebrew
if command -v brew >/dev/null 2>&1; then
  if brew install gcc; then
    track_success "Homebrew GCC"
  else
    track_failure "Homebrew GCC" "brew install gcc falló"
  fi
fi

# ============================================================================
info "=== FASE 3: Instalando y configurando asdf-vm ==="
# ============================================================================

if [ -d "$HOME/.asdf" ]; then
  info "asdf ya está instalado, actualizando..."
  if cd "$HOME/.asdf" && git fetch --all && git checkout "$(git describe --tags $(git rev-list --tags --max-count=1))" && cd -; then
    track_success "asdf-vm (actualización)"
  else
    track_failure "asdf-vm (actualización)" "git pull falló"
  fi
else
  info "Clonando asdf..."
  if git clone https://github.com/asdf-vm/asdf.git "$HOME/.asdf" --branch v0.14.1; then
    track_success "asdf-vm (instalación)"
  else
    track_failure "asdf-vm (instalación)" "git clone falló"
  fi
fi

# Reconfigurar asdf en .bashrc (prioridad al script)
reconfigure_bashrc "asdf" "$BASHRC"
cat >> "$BASHRC" <<'EOF'

# asdf-vm
. "$HOME/.asdf/asdf.sh"
. "$HOME/.asdf/completions/asdf.bash"
EOF

# Cargar asdf en la sesión actual
export ASDF_DIR="$HOME/.asdf"
if [ -f "$HOME/.asdf/asdf.sh" ]; then
  . "$HOME/.asdf/asdf.sh"
  . "$HOME/.asdf/completions/asdf.bash" 2>/dev/null || true
fi

info "Instalando dependencias para plugins de asdf..."
if sudo apt-get install -y \
  autoconf bison patch build-essential rustc libssl-dev libyaml-dev \
  libreadline6-dev zlib1g-dev libgmp-dev libncurses5-dev libffi-dev \
  libgdbm6 libgdbm-dev libdb-dev uuid-dev automake libtool \
  libcurl4-openssl-dev libxml2-dev libxslt1-dev libpng-dev libjpeg-dev \
  libonig-dev libzip-dev libsqlite3-dev libpq-dev; then
  track_success "Dependencias de asdf plugins"
else
  track_failure "Dependencias de asdf plugins" "apt-get install falló"
fi

# ============================================================================
info "=== FASE 4: Instalando plugins de asdf ==="
# ============================================================================

# Helper para instalar plugins de asdf
install_asdf_plugin() {
  local plugin_name="$1"
  local plugin_url="$2"
  local version="${3:-latest}"
  
  info "Configurando $plugin_name con asdf..."
  
  # Agregar plugin si no existe
  if ! asdf plugin list | grep -q "^${plugin_name}$"; then
    if [ -n "$plugin_url" ]; then
      asdf plugin add "$plugin_name" "$plugin_url" 2>/dev/null || true
    else
      asdf plugin add "$plugin_name" 2>/dev/null || true
    fi
  fi
  
  # Verificar si ya está instalada la versión
  if asdf list "$plugin_name" 2>/dev/null | grep -q "$version"; then
    info "$plugin_name $version ya está instalado, reconfigurando..."
    if asdf global "$plugin_name" "$version"; then
      track_skip "$plugin_name (ya instalado, reconfigurado)"
    else
      track_failure "$plugin_name" "Reconfiguración falló"
    fi
  else
    # Instalar versión
    if asdf install "$plugin_name" "$version" && asdf global "$plugin_name" "$version"; then
      track_success "$plugin_name $version"
    else
      track_failure "$plugin_name $version" "Instalación falló"
    fi
  fi
}

# Node.js
install_asdf_plugin "nodejs" "https://github.com/asdf-vm/asdf-nodejs.git" "latest"

# Python
install_asdf_plugin "python" "" "latest"

# PHP
install_asdf_plugin "php" "https://github.com/asdf-community/asdf-php.git" "latest"

# Ruby
install_asdf_plugin "ruby" "https://github.com/asdf-vm/asdf-ruby.git" "latest"

# Java
install_asdf_plugin "java" "https://github.com/halcyon/asdf-java.git" "openjdk-17"

# Go
install_asdf_plugin "golang" "https://github.com/asdf-community/asdf-golang.git" "latest"

# Rust
install_asdf_plugin "rust" "https://github.com/asdf-community/asdf-rust.git" "latest"

# Composer (PHP)
install_asdf_plugin "composer" "https://github.com/asdf-community/asdf-composer.git" "latest"

# pnpm
install_asdf_plugin "pnpm" "" "latest"

# kubectl
install_asdf_plugin "kubectl" "https://github.com/asdf-community/asdf-kubectl.git" "latest"

# Helm
install_asdf_plugin "helm" "https://github.com/Antiarchitect/asdf-helm.git" "latest"

info "Rehashing asdf..."
asdf reshim 2>/dev/null || true

# ============================================================================
info "=== FASE 5: Repositorios adicionales (Docker, VS Code) ==="
# ============================================================================

sudo install -m 0755 -d /etc/apt/keyrings

# Docker
info "Configurando repositorio de Docker..."
if curl -fsSL https://download.docker.com/linux/ubuntu/gpg | sudo gpg --dearmor -o /etc/apt/keyrings/docker.gpg 2>/dev/null; then
  echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/ubuntu $(lsb_release -cs) stable" | sudo tee /etc/apt/sources.list.d/docker.list >/dev/null
  track_success "Repositorio Docker"
else
  track_failure "Repositorio Docker" "Descarga de GPG key falló"
fi

# VS Code
info "Configurando repositorio de VS Code..."
if curl -fsSL https://packages.microsoft.com/keys/microsoft.asc | sudo gpg --dearmor -o /etc/apt/keyrings/microsoft.gpg 2>/dev/null; then
  echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/microsoft.gpg] https://packages.microsoft.com/repos/code stable main" | sudo tee /etc/apt/sources.list.d/vscode.list >/dev/null
  track_success "Repositorio VS Code"
else
  track_failure "Repositorio VS Code" "Descarga de GPG key falló"
fi

info "Actualizando índices de apt..."
sudo apt-get update

# ============================================================================
info "=== FASE 6: Instalando paquetes del sistema ==="
# ============================================================================

# Paquetes básicos
if sudo apt-get install -y software-properties-common apt-transport-https gnupg lsb-release unzip zip jq tree htop net-tools dnsutils bash-completion; then
  track_success "Utilidades del sistema"
else
  track_failure "Utilidades del sistema" "apt-get install falló"
fi

# Docker
if dpkg -l | grep -q docker-ce; then
  info "Docker ya está instalado, reconfigurando..."
  sudo usermod -aG docker "$USER" 2>/dev/null || true
  sudo chmod 666 /var/run/docker.sock 2>/dev/null || true
  track_skip "Docker (ya instalado, reconfigurado)"
else
  if sudo apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin; then
    sudo usermod -aG docker "$USER"
    sudo chmod 666 /var/run/docker.sock 2>/dev/null || true
    track_success "Docker"
  else
    track_failure "Docker" "apt-get install falló"
  fi
fi

# VS Code
if command -v code >/dev/null 2>&1; then
  track_skip "VS Code (ya instalado)"
else
  if sudo apt-get install -y code; then
    track_success "VS Code"
  else
    track_failure "VS Code" "apt-get install falló"
  fi
fi

# ============================================================================
info "=== FASE 7: Instalando Flatpak (PREFERIDO) ==="
# ============================================================================

if ! command -v flatpak >/dev/null 2>&1; then
  if sudo apt-get install -y flatpak gnome-software-plugin-flatpak; then
    track_success "Flatpak"
  else
    track_failure "Flatpak" "apt-get install falló"
  fi
else
  track_skip "Flatpak (ya instalado)"
fi

if command -v flatpak >/dev/null 2>&1; then
  if ! flatpak remotes | grep -q flathub; then
    info "Añadiendo Flathub..."
    sudo flatpak remote-add --if-not-exists flathub https://flathub.org/repo/flathub.flatpakrepo
  fi
  
  info "Actualizando Flatpak..."
  sudo flatpak update -y 2>/dev/null || true
  
  info "Instalando aplicaciones con Flatpak..."
  declare -a FLATPAK_APPS=(
    "com.google.Chrome"
    "com.getpostman.Postman"
    "com.spotify.Client"
    "io.dbeaver.DBeaverCommunity"
    "org.chromium.Chromium"
    "org.libreoffice.LibreOffice"
    "org.mozilla.firefox"
    "org.mozilla.Thunderbird"
    "com.slack.Slack"
    "us.zoom.Zoom"
    "com.discordapp.Discord"
    "org.telegram.desktop"
    "com.visualstudio.code.oss"
    "org.gimp.GIMP"
    "org.inkscape.Inkscape"
    "org.videolan.VLC"
    "org.zaproxy.ZAP"
  )
  
  for app in "${FLATPAK_APPS[@]}"; do
    if flatpak list | grep -q "$app"; then
      track_skip "Flatpak: $app (ya instalado)"
    else
      if flatpak install -y --noninteractive flathub "$app" 2>/dev/null; then
        track_success "Flatpak: $app"
      else
        track_failure "Flatpak: $app" "flatpak install falló"
      fi
    fi
  done
fi

# ============================================================================
info "=== FASE 8: Instalando Snaps (solo complementarios) ==="
# ============================================================================

if command -v snap >/dev/null 2>&1; then
  sudo snap refresh 2>/dev/null || true
  
  declare -a SNAP_APPS=("core" "snap-store" "snapd-desktop-integration")
  for app in "${SNAP_APPS[@]}"; do
    if snap list | grep -q "^${app} "; then
      track_skip "Snap: $app (ya instalado)"
    else
      if sudo snap install "$app" 2>/dev/null; then
        track_success "Snap: $app"
      else
        track_failure "Snap: $app" "snap install falló"
      fi
    fi
  done
fi

# ============================================================================
info "=== FASE 9: Configurando Git ==="
# ============================================================================

if [ -z "$(git config --global user.name 2>/dev/null || true)" ]; then
  warning "Git no está configurado. Configúralo manualmente con:"
  echo "  git config --global user.name 'Tu Nombre'"
  echo "  git config --global user.email 'tu@email.com'"
  track_skip "Git (requiere configuración manual)"
else
  track_success "Git (ya configurado: $(git config --global user.name))"
fi

# ============================================================================
info "=== FASE 10: Configurando aliases y funciones útiles ==="
# ============================================================================

touch "$ALIASES"

# Reconfigurar aliases (prioridad al script)
if grep -q "actualizar_todo=" "$ALIASES"; then
  sed -i '/actualizar_todo=/,/asdf-list=/d' "$ALIASES"
fi

cat >> "$ALIASES" <<'EOF'

# Actualiza todo el sistema (apt, snap, flatpak, asdf, brew)
alias actualizar_todo='sudo apt-get update && sudo apt-get full-upgrade -y && sudo snap refresh && sudo flatpak update -y && brew update && brew upgrade && asdf plugin update --all && asdf reshim'

# Aliases de desarrollo
alias gs='git status'
alias ga='git add'
alias gc='git commit'
alias gp='git push'
alias gl='git log --oneline --graph --decorate'
alias d='docker'
alias dc='docker-compose'
alias k='kubectl'

# Listar versiones instaladas con asdf
alias asdf-list='asdf current'
EOF

track_success "Aliases de desarrollo"

# ============================================================================
info "=== FASE 11: Configurando PATH y variables de entorno ==="
# ============================================================================

# Limpiar configuraciones antiguas y reconfigurar
reconfigure_bashrc "Flatpak" "$BASHRC"
reconfigure_bashrc "JAVA_HOME" "$BASHRC"
reconfigure_bashrc "GOPATH" "$BASHRC"
reconfigure_bashrc "Android SDK" "$BASHRC"
reconfigure_bashrc "Snap" "$BASHRC"
reconfigure_bashrc "bash_aliases" "$BASHRC"

# Flatpak primero (MÁXIMA PRIORIDAD)
cat >> "$BASHRC" <<'EOF'

# Flatpak (PRIORIDAD sobre snap)
export PATH="$HOME/.local/share/flatpak/exports/bin:/var/lib/flatpak/exports/bin:$PATH"
EOF

# Java (para compatibilidad con herramientas que lo necesiten)
if command -v asdf >/dev/null 2>&1 && asdf where java &>/dev/null; then
  JAVA_PATH="$(asdf where java)"
  echo "export JAVA_HOME=\"$JAVA_PATH\"" >> "$BASHRC"
fi

# Go (para go install)
if command -v asdf >/dev/null 2>&1 && asdf where golang &>/dev/null; then
  cat >> "$BASHRC" <<'EOF'
export GOPATH="$HOME/go"
export PATH="$PATH:$GOPATH/bin"
EOF
fi

# Android (comentado, para configuración manual)
cat >> "$BASHRC" <<'EOF'

# Android SDK (configura si lo necesitas)
# export ANDROID_SDK_ROOT="$HOME/Android/Sdk"
# export ANDROID_HOME="$ANDROID_SDK_ROOT"
# export PATH="$PATH:$ANDROID_SDK_ROOT/emulator:$ANDROID_SDK_ROOT/platform-tools"
EOF

# Snap (BAJA PRIORIDAD)
cat >> "$BASHRC" <<'EOF'

# Snap (baja prioridad)
export PATH="$PATH:/snap/bin"
EOF

# bash aliases
cat >> "$BASHRC" <<'EOF'

# Cargar aliases personalizados
if [ -f ~/.bash_aliases ]; then . ~/.bash_aliases; fi
EOF

# bash completion
if ! grep -q "bash_completion" "$BASHRC"; then
cat >> "$BASHRC" <<'EOF'

# Bash completion
if ! shopt -oq posix; then
  if [ -f /usr/share/bash-completion/bash_completion ]; then
    . /usr/share/bash-completion/bash_completion
  elif [ -f /etc/bash_completion ]; then
    . /etc/bash_completion
  fi
fi
EOF
fi

track_success "Configuración de PATH y variables de entorno"

# ============================================================================
info "=== FASE 12: Limpieza del sistema ==="
# ============================================================================

if sudo apt-get autoremove -y && sudo apt-get autoclean -y; then
  track_success "Limpieza del sistema"
else
  track_failure "Limpieza del sistema" "apt-get autoremove/autoclean falló"
fi

# ============================================================================
info "=== REPORTE FINAL DE INSTALACIÓN ==="
# ============================================================================

echo ""
echo "╔════════════════════════════════════════════════════════════════╗"
echo "║                    RESUMEN DE INSTALACIÓN                      ║"
echo "╚════════════════════════════════════════════════════════════════╝"
echo ""

# Instalaciones exitosas
if [ ${#SUCCESSFUL_INSTALLS[@]} -gt 0 ]; then
  echo "✅ INSTALACIONES EXITOSAS (${#SUCCESSFUL_INSTALLS[@]}):"
  echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
  for item in "${SUCCESSFUL_INSTALLS[@]}"; do
    echo "  ✓ $item"
  done
  echo ""
fi

# Instalaciones omitidas (ya existían)
if [ ${#SKIPPED_INSTALLS[@]} -gt 0 ]; then
  echo "⏭️  OMITIDAS - YA INSTALADAS (${#SKIPPED_INSTALLS[@]}):"
  echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
  for item in "${SKIPPED_INSTALLS[@]}"; do
    echo "  ⊙ $item"
  done
  echo ""
fi

# Instalaciones fallidas
if [ ${#FAILED_INSTALLS[@]} -gt 0 ]; then
  echo "❌ INSTALACIONES FALLIDAS (${#FAILED_INSTALLS[@]}):"
  echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
  for item in "${FAILED_INSTALLS[@]}"; do
    echo "  ✗ $item"
  done
  echo ""
  warning "Revisa los errores anteriores para más detalles"
  echo ""
fi

# Verificación de herramientas instaladas
echo "╔════════════════════════════════════════════════════════════════╗"
echo "║                  VERIFICACIÓN DE HERRAMIENTAS                  ║"
echo "╚════════════════════════════════════════════════════════════════╝"
echo ""

# asdf
if command -v asdf >/dev/null 2>&1; then
  echo "📦 asdf plugins instalados:"
  asdf plugin list 2>/dev/null || echo "  (ninguno)"
  echo ""
  echo "🔧 Versiones actuales (asdf):"
  asdf current 2>/dev/null || echo "  (ninguna)"
  echo ""
fi

# Homebrew
if command -v brew >/dev/null 2>&1; then
  echo "🍺 Homebrew:"
  brew --version | head -n1
  echo ""
fi

# Docker
if command -v docker >/dev/null 2>&1; then
  echo "🐳 Docker:"
  docker --version
  echo ""
fi

# VS Code
if command -v code >/dev/null 2>&1; then
  echo "💻 VS Code:"
  code --version | head -n1
  echo ""
fi

# Flatpak
if command -v flatpak >/dev/null 2>&1; then
  echo "📱 Flatpak apps:"
  FLATPAK_COUNT=$(flatpak list --app 2>/dev/null | wc -l)
  echo "  $FLATPAK_COUNT aplicaciones instaladas"
  echo ""
fi

echo "╔════════════════════════════════════════════════════════════════╗"
echo "║                         PRÓXIMOS PASOS                         ║"
echo "╚════════════════════════════════════════════════════════════════╝"
echo ""
warning "IMPORTANTE: Para que todos los cambios tengan efecto:"
echo "  1. Cierra sesión y vuelve a iniciar"
echo "  2. O ejecuta: source ~/.bashrc && newgrp docker"
echo ""
success "Para cambiar versiones de herramientas usa: asdf install <plugin> <version>"
success "Ejemplo: asdf install nodejs 18.20.0 && asdf global nodejs 18.20.0"
echo ""
success "Alias disponibles: actualizar_todo, asdf-list, gs, ga, gc, gp, gl, d, dc, k"
echo ""

# Código de salida basado en fallos
if [ ${#FAILED_INSTALLS[@]} -gt 0 ]; then
  warning "Script completado con algunos errores (${#FAILED_INSTALLS[@]} fallos)"
  exit 1
else
  success "✅ Script completado exitosamente - Todo instalado correctamente"
  exit 0
fi