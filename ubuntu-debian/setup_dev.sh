#!/usr/bin/env bash
set -euo pipefail

# Colores simples
info() { printf "\n\033[1;34m[INFO]\033[0m %s\n" "$*"; }

info "Actualizando sistema (apt, snap, flatpak)..."
sudo apt-get update
sudo apt-get full-upgrade -y
sudo snap refresh || true

info "Añadiendo repos (PHP PPA, Docker, Kubernetes, Helm, VS Code)..."
sudo install -m 0755 -d /etc/apt/keyrings
# PHP (Ondřej Surý)
sudo add-apt-repository -y ppa:ondrej/php
# Docker
curl -fsSL https://download.docker.com/linux/ubuntu/gpg | sudo gpg --dearmor -o /etc/apt/keyrings/docker.gpg
echo \
  "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/ubuntu \
  $(lsb_release -cs) stable" | sudo tee /etc/apt/sources.list.d/docker.list >/dev/null
# Kubernetes (kubectl)
curl -fsSLo /tmp/kubernetes-apt-keyring.gpg https://pkgs.k8s.io/core:/stable:/v1.30/deb/Release.key
sudo mv /tmp/kubernetes-apt-keyring.gpg /etc/apt/keyrings/kubernetes-apt-keyring.gpg
echo "deb [signed-by=/etc/apt/keyrings/kubernetes-apt-keyring.gpg] https://pkgs.k8s.io/core:/stable:/v1.30/deb/ /" | sudo tee /etc/apt/sources.list.d/kubernetes.list >/dev/null
# Helm
curl https://baltocdn.com/helm/signing.asc | sudo gpg --dearmor -o /etc/apt/keyrings/helm.gpg
echo "deb [signed-by=/etc/apt/keyrings/helm.gpg] https://baltocdn.com/helm/stable/debian/ all main" | sudo tee /etc/apt/sources.list.d/helm-stable-debian.list >/dev/null
# VS Code
curl -fsSL https://packages.microsoft.com/keys/microsoft.asc | sudo gpg --dearmor -o /etc/apt/keyrings/microsoft.gpg
echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/microsoft.gpg] https://packages.microsoft.com/repos/code stable main" | sudo tee /etc/apt/sources.list.d/vscode.list >/dev/null

info "Actualizando índices de apt tras añadir repos..."
sudo apt-get update

info "Instalando paquetes base..."
sudo apt-get install -y \
  curl wget git build-essential ca-certificates software-properties-common \
  apt-transport-https gnupg lsb-release unzip zip \
  python3 python3-pip \
  php8.4 php8.4-cli php8.4-pear php8.4-dev \
  php8.4-curl php8.4-mbstring php8.4-xml php8.4-zip \
  php8.4-mysql php8.4-pgsql php8.4-sqlite3 \
  php8.4-gd php8.4-bcmath php8.4-intl \
  openjdk-17-jdk \
  golang \
  bash-completion \
  docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin \
  kubectl helm code

info "Instalando Flatpak si no está..."
if ! command -v flatpak >/dev/null 2>&1; then
  sudo apt-get install -y flatpak
fi
if command -v flatpak >/dev/null 2>&1; then
  sudo flatpak update -y || true
  # Añadir Flathub si falta
  if ! flatpak remotes | grep -q flathub; then
    flatpak remote-add --if-not-exists flathub https://flathub.org/repo/flathub.flatpakrepo
  fi
  info "Instalando apps Flatpak del usuario (preferidas sobre Snap si hay duplicados)..."
  flatpak install -y --noninteractive flathub \
    com.getpostman.Postman \
    com.google.Chrome \
    com.spotify.Client \
    io.dbeaver.DBeaverCommunity \
    com.github.janbar.noson \
    com.github.tobagim.karere \
    com.github.adishatz.Screenshot \
    org.chromium.Chromium \
    org.libreoffice.LibreOffice \
    org.zaproxy.ZAP || true
fi

info "Instalando snaps (solo los que no están como Flatpak)..."
if command -v snap >/dev/null 2>&1; then
  sudo snap install core20 || true
  sudo snap install core22 || true
  sudo snap install firefox || true
  sudo snap install firmware-updater || true
  sudo snap install gnome-42-2204 || true
  sudo snap install gtk-common-themes || true
  sudo snap install snap-store || true
  sudo snap install snapd-desktop-integration || true
  sudo snap install thunderbird || true
fi

info "Instalando Composer..."
if ! command -v composer >/dev/null 2>&1; then
  curl -sS https://getcomposer.org/installer | php -- --install-dir=/usr/local/bin --filename=composer
fi

# NVM
info "Instalando NVM..."
export NVM_DIR="$HOME/.nvm"
if [ ! -d "$NVM_DIR" ]; then
  curl -o- https://raw.githubusercontent.com/nvm-sh/nvm/v0.39.7/install.sh | bash
fi
[ -s "$NVM_DIR/nvm.sh" ] && . "$NVM_DIR/nvm.sh"

info "Instalando Node.js LTS con NVM..."
nvm install --lts
nvm use --lts

# Miniconda
info "Instalando Miniconda..."
if [ ! -d "$HOME/miniconda3" ]; then
  TMP_CONDA="$(mktemp -d)"
  wget -O "$TMP_CONDA/miniconda.sh" https://repo.anaconda.com/miniconda/Miniconda3-latest-Linux-x86_64.sh
  bash "$TMP_CONDA/miniconda.sh" -b -p "$HOME/miniconda3"
  rm -rf "$TMP_CONDA"
  "$HOME/miniconda3/bin/conda" init bash
fi

# PNPM
info "Instalando pnpm..."
if ! command -v pnpm >/dev/null 2>&1; then
  curl -fsSL https://get.pnpm.io/install.sh | sh -
fi

# SDKMAN
info "Instalando SDKMAN..."
if [ ! -d "$HOME/.sdkman" ]; then
  curl -s "https://get.sdkman.io" | bash
fi

# Rust
info "Instalando Rust..."
if [ ! -f "$HOME/.cargo/env" ]; then
  curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y
fi

# Homebrew
info "Instalando Homebrew (Linuxbrew)..."
if [ ! -f "/home/linuxbrew/.linuxbrew/bin/brew" ]; then
  NONINTERACTIVE=1 /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
fi

info "Añadiendo usuario al grupo docker..."
sudo usermod -aG docker "$USER"

# Alias y funciones
info "Configurando ~/.bash_aliases..."
ALIASES="$HOME/.bash_aliases"
touch "$ALIASES"
grep -q "alias actualizar_todo=" "$ALIASES" || cat >> "$ALIASES" <<'EOF'

# Actualiza apt, snap y flatpak
alias actualizar_todo='sudo apt-get update && sudo apt-get full-upgrade -y && sudo snap refresh && sudo flatpak update -y'
EOF

info "Actualizando ~/.bashrc..."
BASHRC="$HOME/.bashrc"
# Añade bloques si no existen
ensure_line() {
  local line="$1"
  grep -qxF "$line" "$BASHRC" || echo "$line" >> "$BASHRC"
}

# NVM
ensure_line 'export NVM_DIR="$HOME/.nvm"'
ensure_line '[ -s "$NVM_DIR/nvm.sh" ] && . "$NVM_DIR/nvm.sh"'
ensure_line '[ -s "$NVM_DIR/bash_completion" ] && . "$NVM_DIR/bash_completion"'

# Conda (dejamos el bloque que mete conda init)
if ! grep -q "conda initialize" "$BASHRC"; then
  "$HOME/miniconda3/bin/conda" init bash
fi

# PNPM
ensure_line 'export PNPM_HOME="$HOME/.local/share/pnpm"'
ensure_line 'case ":$PATH:" in *":$PNPM_HOME:"*) ;; *) PATH="$PNPM_HOME:$PATH";; esac'

# PHP selector
if ! grep -q "use-php()" "$BASHRC"; then
cat >> "$BASHRC" <<'EOF'

use-php() {
  case "$1" in
    8.2) sudo update-alternatives --set php /usr/bin/php8.2
         sudo update-alternatives --set phpize /usr/bin/phpize8.2
         sudo update-alternatives --set php-config /usr/bin/php-config8.2
         sudo update-alternatives --set phar /usr/bin/phar8.2
         sudo update-alternatives --set phar.phar /usr/bin/phar.phar8.2
         php -v ;;
    8.3) sudo update-alternatives --set php /usr/bin/php8.3
         sudo update-alternatives --set phpize /usr/bin/phpize8.3
         sudo update-alternatives --set php-config /usr/bin/php-config8.3
         sudo update-alternatives --set phar /usr/bin/phar8.3
         sudo update-alternatives --set phar.phar /usr/bin/phar.phar8.3
         php -v ;;
    8.4) sudo update-alternatives --set php /usr/bin/php8.4
         sudo update-alternatives --set phpize /usr/bin/phpize8.4
         sudo update-alternatives --set php-config /usr/bin/php-config8.4
         sudo update-alternatives --set phar /usr/bin/phar8.4
         sudo update-alternatives --set phar.phar /usr/bin/phar.phar8.4
         php -v ;;
    *) echo "usa: use-php 8.2|8.3|8.4" ;;
  esac
}
EOF
fi

# Java / Android / Go
ensure_line 'export JAVA_HOME="/usr/lib/jvm/java-17-openjdk-amd64/"'
ensure_line 'PATH="$PATH:$JAVA_HOME/bin"'
ensure_line 'export ANDROID_SDK_ROOT="$HOME/Android/Sdk"'
ensure_line 'export ANDROID_HOME="$ANDROID_SDK_ROOT"'
ensure_line 'PATH="$PATH:$ANDROID_SDK_ROOT/emulator:$ANDROID_SDK_ROOT/tools:$ANDROID_SDK_ROOT/tools/bin:$ANDROID_SDK_ROOT/platform-tools"'
ensure_line 'PATH="$PATH:/usr/local/go/bin"'

# Flatpak (preferido sobre snap si hay apps duplicadas)
ensure_line 'PATH="$HOME/.local/share/flatpak/exports/bin:/var/lib/flatpak/exports/bin:$PATH"'

# Snap
ensure_line 'PATH="$PATH:/snap/bin"'

# SDKMAN
ensure_line 'export SDKMAN_DIR="$HOME/.sdkman"'
ensure_line '[ -s "$SDKMAN_DIR/bin/sdkman-init.sh" ] && . "$SDKMAN_DIR/bin/sdkman-init.sh"'

# Rust
ensure_line '[ -f "$HOME/.cargo/env" ] && . "$HOME/.cargo/env"'

# Homebrew
if [ -d "/home/linuxbrew/.linuxbrew" ]; then
  ensure_line 'eval "$(/home/linuxbrew/.linuxbrew/bin/brew shellenv)"'
elif [ -d "$HOME/.linuxbrew" ]; then
  ensure_line 'eval "$HOME/.linuxbrew/bin/brew shellenv"'
fi

# Docker socket permisos
info "Ajustando permisos del socket de Docker..."
sudo chmod 666 /var/run/docker.sock || true

info "Configurando Git (si no está configurado)..."
if [ -z "$(git config --global user.name)" ]; then
  echo "Configura tu nombre para Git:"
  read -r git_name
  git config --global user.name "$git_name"
fi
if [ -z "$(git config --global user.email)" ]; then
  echo "Configura tu email para Git:"
  read -r git_email
  git config --global user.email "$git_email"
fi

info "Verificando instalaciones..."
command -v docker && docker --version || true
command -v kubectl && kubectl version --client || true
command -v node && node --version || true
command -v php && php --version || true
command -v python3 && python3 --version || true

info "Limpiando paquetes innecesarios..."
sudo apt-get autoremove -y
sudo apt-get autoclean -y

echo -e "\n\033[1;33m⚠️  IMPORTANTE:\033[0m Para que el grupo docker tome efecto, cierra sesión y vuelve a iniciarla."
echo -e "O ejecuta: \033[1;36mnewgrp docker\033[0m"

# bash aliases
ensure_line 'if [ -f ~/.bash_aliases ]; then . ~/.bash_aliases; fi'

# bash completion (solo añade si no está)
if ! grep -q "bash_completion" "$BASHRC"; then
cat >> "$BASHRC" <<'EOF'
if ! shopt -oq posix; then
  if [ -f /usr/share/bash-completion/bash_completion ]; then
    . /usr/share/bash-completion/bash_completion
  elif [ -f /etc/bash_completion ]; then
    . /etc/bash_completion
  fi
fi
EOF
fi

info "Listo. Recarga la shell con: source ~/.bashrc"