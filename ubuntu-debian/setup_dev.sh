#!/usr/bin/env bash
# Instala las herramientas de desarrollo. Ejecutar con tu usuario (pide sudo cuando hace falta):
#   bash setup_dev.sh [--android] [--osint] [--desktop] [--all]
. "$(dirname "${BASH_SOURCE[0]}")/common.sh"

JAVA_VERSION=21
ANDROID_PACKAGES=(platform-tools emulator
  'platforms;android-34' 'platforms;android-36.1' 'platforms;android-37.0'
  'build-tools;34.0.0' 'build-tools;36.0.0' 'build-tools;37.0.0'
  'ndk;27.1.12297006' 'cmake;3.22.1')

ANDROID='' OSINT='' DESKTOP=''
for arg in "$@"; do
  case "$arg" in
    --android) ANDROID=1 ;;
    --osint) OSINT=1 ;;
    --desktop) DESKTOP=1 ;;
    --all) ANDROID=1 OSINT=1 DESKTOP=1 ;;
    *) die "Opción desconocida: $arg. Usa --android, --osint, --desktop o --all" ;;
  esac
done
check_system

# ============================================================================
# Repositorios y paquetes apt
# ============================================================================

# add_repo NOMBRE URL_CLAVE URL_REPO SUITE [COMPONENTES...]
# No toca un repositorio que ya esté activo: dos claves para la misma URL rompen "apt update".
add_repo() {
  local name="$1" key="$2" url="$3" suite="$4" tmp; shift 4
  if grep -rhsv '^[[:space:]]*#' /etc/apt/sources.list /etc/apt/sources.list.d --include='*.list' --include='*.sources' | grep -F "$url" >/dev/null; then return 0; fi
  tmp="$(mktemp)"
  fetch "$key" "$tmp"
  sudo install -m 0755 -d /etc/apt/keyrings
  if grep -q 'BEGIN PGP' "$tmp"; then gpg --dearmor < "$tmp" > "$tmp.gpg"; else cp "$tmp" "$tmp.gpg"; fi
  sudo install -m 0644 "$tmp.gpg" "/etc/apt/keyrings/$name.gpg"
  rm -f "$tmp" "$tmp.gpg"
  echo "deb [arch=amd64 signed-by=/etc/apt/keyrings/$name.gpg] $url $suite $*" | sudo tee "/etc/apt/sources.list.d/$name.list" >/dev/null
}

update_system() { apt_get update; apt_get full-upgrade -y; }

docker_repo() {
  local id codename
  id="$(. /etc/os-release; case " $ID ${ID_LIKE:-} " in *' ubuntu '*) echo ubuntu ;; *) echo debian ;; esac)"
  codename="$(. /etc/os-release; echo "${UBUNTU_CODENAME:-$VERSION_CODENAME}")"
  add_repo docker "https://download.docker.com/linux/$id/gpg" "https://download.docker.com/linux/$id" "$codename" stable
}

APT_BASE=(
  # Utilidades
  curl wget git gh jq tree htop net-tools bind9-dnsutils bash-completion shellcheck ca-certificates gnupg
  lsb-release software-properties-common zip unzip 7zip pandoc ffmpeg xvfb ubuntu-restricted-addons
  # Compilación
  build-essential cmake autoconf automake libtool bison re2c gettext patch pkg-config protobuf-compiler
  # Bibliotecas para compilar runtimes (asdf), extensiones y apps gráficas
  libasound2-dev libcurl4-openssl-dev libdb-dev libedit-dev libffi-dev libfreetype-dev libgd-dev libgdbm-dev
  libgmp-dev libicu-dev libjpeg-dev libncurses-dev libonig-dev libpng-dev default-libmysqlclient-dev libpq-dev
  libreadline-dev libsqlite3-dev libssl-dev libudev-dev libvulkan-dev libwayland-dev libwebp-dev libxcursor-dev
  libxi-dev libxkbcommon-dev libxml2-dev libxrandr-dev libxslt1-dev libyaml-dev libzip-dev uuid-dev zlib1g-dev
  # Lenguajes
  python3 python3-dev python3-pip python3-venv pipx golang-go gnucobol3
  php-cli php-fpm php-curl php-mbstring php-xml php-zip php-mysql php-pgsql php-sqlite3 php-gd php-bcmath php-intl composer
  # Servicios
  nginx postgresql sqlite3
  # Flatpak y Snap
  flatpak flatpak-builder gnome-software-plugin-flatpak snapd
)

step 'Actualizar el sistema' update_system
step 'Paquetes base' apt_install "${APT_BASE[@]}"
has curl && has jq || die 'curl y jq son necesarios para continuar.'

step 'Repositorio: Docker' docker_repo
step 'Repositorio: WezTerm' add_repo wezterm https://apt.fury.io/wez/gpg.key https://apt.fury.io/wez/ '*' '*'
step 'Repositorio: Brave Nightly' add_repo brave-browser-nightly \
  https://brave-browser-apt-nightly.s3.brave.com/brave-browser-nightly-archive-keyring.gpg \
  https://brave-browser-apt-nightly.s3.brave.com stable main
step 'Repositorio: Claude Desktop' add_repo claude-desktop https://downloads.claude.ai/claude-desktop/key.asc \
  https://downloads.claude.ai/claude-desktop/apt/stable stable main
step 'Actualizar índices' apt_get update
step 'Docker' apt_install docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
step 'Docker: grupo' sudo usermod -aG docker "$(id -un)"
step 'WezTerm, Brave Nightly y Claude Desktop' apt_install wezterm brave-browser-nightly claude-desktop

# ============================================================================
# Lenguajes y gestores (en tu carpeta personal, sin sudo)
# ============================================================================

# install_dir NOMBRE ARCHIVO: extrae en ~/.local/opt/NOMBRE (sin la carpeta raíz del archivo) y reemplaza lo anterior
install_dir() {
  local tmp root
  tmp="$(mktemp -d -p "$OPT")"
  case "$2" in *.zip) unzip -q "$2" -d "$tmp" ;; *) tar -xf "$2" -C "$tmp" ;; esac
  root="$(find "$tmp" -mindepth 1 -maxdepth 1 -type d | head -n1)"
  [ -n "$root" ]
  rm -rf "${OPT:?}/$1"
  mv "$root" "$OPT/$1"
  rm -rf "$tmp" "$2"
}

# Guarda qué URL se instaló para no descargar otra vez la misma versión
is_current() { [ -e "$2" ] && [ "$(cat "$OPT/.$1.url" 2>/dev/null)" = "$3" ]; }
mark_current() { echo "$2" > "$OPT/.$1.url"; }

# opt_archive NOMBRE URL SHA256
opt_archive() {
  local f
  is_current "$1" "$OPT/$1" "$2" && return 0
  f="$(mktemp -d)/$(basename "$2")"
  fetch "$2" "$f" "$3"
  install_dir "$1" "$f"
  mark_current "$1" "$2"
}

# bin_archive COMANDO URL SHA256: un ejecutable suelto o dentro de un .tar.gz/.zip
bin_archive() {
  local d f src
  is_current "$1" "$BIN/$1" "$2" && return 0
  d="$(mktemp -d)"; f="$d/$(basename "$2")"
  fetch "$2" "$f" "$3"
  case "$f" in
    *.tar.gz) mkdir "$d/x"; tar -xzf "$f" -C "$d/x"; src="$(find "$d/x" -type f -name "$1" | head -n1)" ;;
    *.zip) mkdir "$d/x"; unzip -q "$f" -d "$d/x"; src="$(find "$d/x" -type f -name "$1" | head -n1)" ;;
    *) src="$f" ;;
  esac
  [ -n "$src" ]
  install -m 0755 "$src" "$BIN/$1"
  rm -rf "$d"
  mark_current "$1" "$2"
}

gh_bin() { local a; a="$(gh_asset "$2" "$3")"; bin_archive "$1" "${a% *}" "${a#* }"; }
gh_opt() { local a; a="$(gh_asset "$2" "$3")"; opt_archive "$1" "${a% *}" "${a#* }"; }

pnpm_install() { if has pnpm; then pnpm self-update; else SHELL=/bin/bash run_installer https://get.pnpm.io/install.sh; fi; }
bun_install() { if has bun; then bun upgrade; else SHELL=/bin/sh run_installer https://bun.sh/install; fi; }
uv_install() { UV_NO_MODIFY_PATH=1 run_installer https://astral.sh/uv/install.sh; }

rust() {
  has rustup || run_installer https://sh.rustup.rs -y --no-modify-path
  rustup toolchain install stable
  rustup default stable
  rustup toolchain install nightly --profile minimal   # cargo-fuzz lo necesita
}

java_install() {
  local a
  a="$(curl -fsSL "https://api.adoptium.net/v3/assets/latest/$JAVA_VERSION/hotspot?architecture=x64&image_type=jdk&os=linux&vendor=eclipse" |
    jq -er '.[0].binary.package | "\(.link) \(.checksum)"')"
  opt_archive jdk "${a% *}" "${a#* }"
}

kotlin_install() {
  local c
  gh_opt kotlin JetBrains/kotlin '^kotlin-compiler-[0-9.]+\.zip$'
  for c in kotlin kotlinc; do ln -sfn "$OPT/kotlin/bin/$c" "$BIN/$c"; done
}

dotnet_sdk() { run_installer https://dot.net/v1/dotnet-install.sh --channel LTS --install-dir "$HOME/.dotnet" --no-path; }

lean() {
  if has elan; then elan self update; else
    run_installer https://raw.githubusercontent.com/leanprover/elan/master/elan-init.sh \
      -y --no-modify-path --default-toolchain leanprover/lean4:stable
  fi
}

miniconda() {
  local f
  [ ! -d "$HOME/miniconda3" ] || return 0
  f="$(mktemp --suffix=.sh)"
  fetch https://repo.anaconda.com/miniconda/Miniconda3-latest-Linux-x86_64.sh "$f"
  bash "$f" -b -p "$HOME/miniconda3"
  rm -f "$f"
}

homebrew() {
  local brew=/home/linuxbrew/.linuxbrew/bin/brew
  [ -x "$brew" ] || NONINTERACTIVE=1 run_installer https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh
  "$brew" install gcc
}

step 'Node LTS (nvm)' install_node
step 'pnpm' pnpm_install
step 'Bun' bun_install
step 'uv' uv_install
step 'Rust' rust
step "Java $JAVA_VERSION (Temurin)" java_install
step 'Kotlin' kotlin_install
step '.NET SDK LTS' dotnet_sdk
step 'Lean (elan)' lean
step 'Miniconda' miniconda
step 'Homebrew' homebrew

step 'npm: ElevenLabs CLI' npm install -g @elevenlabs/cli
for crate in cargo-audit cargo-deny cargo-fuzz hyperfine oha; do
  step "cargo: $crate" cargo install --locked "$crate"
done
# "update" también instala si falta
for t in dotnet-dump dotnet-sonarscanner ilspycmd obfuscar.globaltool roslynator.dotnet.cli vpk; do
  step "dotnet: $t" dotnet tool update -g "$t"
done

# ============================================================================
# Nube, servicios y seguridad
# ============================================================================

kubectl_install() {
  local v url
  v="$(curl -fsSL https://dl.k8s.io/release/stable.txt)"
  url="https://dl.k8s.io/release/$v/bin/linux/amd64/kubectl"
  bin_archive kubectl "$url" "$(curl -fsSL "$url.sha256")"
}

helm_install() {
  local v url sum
  v="$(curl -fsSL https://get.helm.sh/helm4-latest-version)"
  url="https://get.helm.sh/helm-$v-linux-amd64.tar.gz"
  sum="$(curl -fsSL "$url.sha256sum")"
  bin_archive helm "$url" "${sum%% *}"
}

terraform_install() {
  local v base sum
  v="$(curl -fsSL https://checkpoint-api.hashicorp.com/v1/check/terraform | jq -er .current_version)"
  base="https://releases.hashicorp.com/terraform/$v/terraform_$v"
  sum="$(curl -fsSL "${base}_SHA256SUMS" | grep '_linux_amd64\.zip$')"
  bin_archive terraform "${base}_linux_amd64.zip" "${sum%% *}"
}

gcloud_install() {
  local f
  if [ -d "$HOME/google-cloud-sdk" ]; then "$HOME/google-cloud-sdk/bin/gcloud" components update --quiet; return; fi
  f="$(mktemp --suffix=.tar.gz)"
  fetch https://dl.google.com/dl/cloudsdk/channels/rapid/downloads/google-cloud-cli-linux-x86_64.tar.gz "$f"
  tar -xzf "$f" -C "$HOME"
  rm -f "$f"
}

sonarqube() {
  local v url
  v="$(curl -fsSL https://api.github.com/repos/SonarSource/sonarqube/releases/latest | jq -er .tag_name)"
  url="https://binaries.sonarsource.com/Distribution/sonarqube/sonarqube-$v.zip"
  # Nunca se reemplaza: dentro de su carpeta están los datos
  if [ -d "$OPT/sonarqube" ]; then echo 'Ya instalado; actualízalo a mano para conservar sus datos.'; return 0; fi
  opt_archive sonarqube "$url" "$(curl -fsSL "$url.sha256")"
}

step 'kubectl' kubectl_install
step 'Helm' helm_install
step 'Terraform' terraform_install
step 'Google Cloud CLI' gcloud_install
step 'doctl' gh_bin doctl digitalocean/doctl 'linux-amd64\.tar\.gz$'
step 'Stripe CLI' gh_bin stripe stripe/stripe-cli 'linux_x86_64\.tar\.gz$'
step 'Gitleaks' gh_bin gitleaks gitleaks/gitleaks 'linux_x64\.tar\.gz$'
step 'yq' gh_bin yq mikefarah/yq '^yq_linux_amd64$'
step 'yt-dlp' gh_bin yt-dlp yt-dlp/yt-dlp '^yt-dlp_linux$'
step 'Ghidra' gh_opt ghidra NationalSecurityAgency/ghidra '^ghidra_.*_PUBLIC_.*\.zip$'
step 'SonarQube' sonarqube

# ============================================================================
# Aplicaciones
# ============================================================================

obsidian() {
  local a d
  a="$(gh_asset obsidianmd/obsidian-releases '_amd64\.deb$')"
  is_current obsidian /usr/bin/obsidian "${a% *}" && return 0
  d="$(mktemp -d)"; chmod 755 "$d"   # apt lee el .deb con otro usuario
  fetch "${a% *}" "$d/obsidian.deb" "${a#* }"
  chmod 644 "$d/obsidian.deb"
  apt_get install -y "$d/obsidian.deb"
  rm -rf "$d"
  mark_current obsidian "${a% *}"
}

kiro_install() {
  local url f
  url="$(curl -fsSL https://prod.download.desktop.kiro.dev/stable/metadata-linux-x64-stable.json |
    jq -er 'first(.releases[].updateTo.url | select(endswith(".tar.gz")))')"
  if ! is_current kiro "$OPT/kiro" "$url"; then
    f="$(mktemp --suffix=.tar.gz)"
    fetch "$url" "$f"
    install_dir kiro "$f"
    mark_current kiro "$url"
  fi
  ln -sfn "$OPT/kiro/bin/kiro" "$BIN/kiro"
  mkdir -p "$HOME/.local/share/applications"
  cat > "$HOME/.local/share/applications/kiro.desktop" <<DESKTOP
[Desktop Entry]
Type=Application
Name=Kiro
Exec="$OPT/kiro/bin/kiro" %F
Icon=$OPT/kiro/resources/app/resources/linux/code.png
Categories=Development;IDE;
DESKTOP
}

FLATPAKS=(
  com.vscodium.codium org.chromium.Chromium org.libreoffice.LibreOffice org.videolan.VLC org.zaproxy.ZAP
  org.kicad.KiCad org.kicad.KiCad.Library.{Footprints,Packages3D,Symbols,Templates}
)
flathub() { sudo flatpak remote-add --if-not-exists flathub https://flathub.org/repo/flathub.flatpakrepo; }

CODIUM_EXTENSIONS=(
  anthropic.claude-code sst-dev.opencode eamodio.gitlens editorconfig.editorconfig
  astro-build.astro-vscode bradlc.vscode-tailwindcss dbaeumer.vscode-eslint esbenp.prettier-vscode
  golang.go rust-lang.rust-analyzer redhat.java fwcd.kotlin bitlang.cobol ms-python.python
  hashicorp.terraform redhat.vscode-yaml ms-azuretools.vscode-containers ms-azuretools.vscode-docker
  ms-kubernetes-tools.vscode-kubernetes-tools neo4j-extensions.neo4j-for-vscode
  mtxr.sqltools mtxr.sqltools-driver-mssql mtxr.sqltools-driver-mysql mtxr.sqltools-driver-pg mtxr.sqltools-driver-sqlite
)

step 'Obsidian' obsidian
step 'Kiro' kiro_install
step 'Flathub' flathub
for app in "${FLATPAKS[@]}"; do
  step "Flatpak: $app" sudo flatpak install -y --noninteractive --or-update flathub "$app"
done
step 'Snap: snapcraft' sudo snap install snapcraft --classic

for ext in "${CODIUM_EXTENSIONS[@]}"; do
  step "VSCodium: $ext" flatpak run com.vscodium.codium --install-extension "$ext"
done
for ext in anthropic.claude-code astro-build.astro-vscode eamodio.gitlens; do
  step "Kiro: $ext" "$BIN/kiro" --install-extension "$ext"
done

# ============================================================================
# Opcionales
# ============================================================================

android() {
  local sdk="$HOME/Android/Sdk" xml zip sha1 d mgr
  mgr="$sdk/cmdline-tools/latest/bin/sdkmanager"
  export JAVA_HOME="$OPT/jdk"
  if [ ! -x "$mgr" ]; then
    d="$(mktemp -d)"
    xml="$(curl -fsSL https://dl.google.com/android/repository/repository2-3.xml)"
    zip="$(grep -oE 'commandlinetools-linux-[0-9]+_latest\.zip' <<< "$xml" | sort -V | tail -n1)"
    sha1="$(grep -B1 -m1 "<url>$zip" <<< "$xml" | grep -oE '[0-9a-f]{40}')"
    fetch "https://dl.google.com/android/repository/$zip" "$d/tools.zip"
    echo "$sha1  $d/tools.zip" | sha1sum -c --quiet -
    unzip -q "$d/tools.zip" -d "$d"
    mkdir -p "$sdk/cmdline-tools"
    mv "$d/cmdline-tools" "$sdk/cmdline-tools/latest"
    rm -rf "$d"
  fi
  # "yes" termina con SIGPIPE; lo que importa es el resultado de sdkmanager
  set +o pipefail
  yes | "$mgr" --sdk_root="$sdk" --licenses >/dev/null
  yes | "$mgr" --sdk_root="$sdk" "${ANDROID_PACKAGES[@]}"
}

zram() {
  apt_install zram-tools
  printf 'ALGO=lz4\nPERCENT=50\nPRIORITY=100\n' | sudo tee /etc/default/zramswap >/dev/null
  sudo systemctl restart zramswap
}

if [ -n "$ANDROID" ]; then
  step 'Android SDK' android
  step 'Rust: destinos Android' rustup target add aarch64-linux-android x86_64-linux-android
fi
if [ -n "$OSINT" ]; then
  for p in ghunt h8mail holehe maigret sherlock-project socialscan; do step "pipx: $p" pipx install "$p"; done
fi
if [ -n "$DESKTOP" ]; then
  step 'LXQt' apt_install lxqt-core lxqt-config lxqt-panel lxqt-runner lxqt-session pcmanfm-qt qterminal sddm adwaita-qt6 qgnomeplatform-qt6
  step 'Vídeo Intel (VA-API)' apt_install intel-media-va-driver vainfo
  step 'zram' zram
fi

# ============================================================================
# Configuración
# ============================================================================

step 'Shell' install_shell_config
step 'WezTerm: configuración' copy_config "$HERE/wezterm/wezterm.lua" "$HOME/.config/wezterm/wezterm.lua"
step 'Limpieza' apt_get autoremove -y

if [ -z "$(git config --global user.name)" ] || [ -z "$(git config --global user.email)" ]; then
  warn "Configura Git: git config --global user.name 'Tu Nombre' && git config --global user.email 'tu@email.com'"
fi

finish 'Listo. Cierra sesión y vuelve a entrar (grupo docker y PATH); luego ejecuta: bash setup-ai.sh'
