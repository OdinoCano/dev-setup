# Funciones compartidas por setup_dev.sh, setup-ai.sh y setup-ubuntu-asdf.sh (se cargan con source).
set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BIN="$HOME/.local/bin"
OPT="$HOME/.local/opt"
NODE_DIR="$HOME/.local/share/node-default"   # enlace a la versión de Node por defecto de nvm
export NVM_DIR="$HOME/.nvm"
FAILED=()

# Ver lo recién instalado sin abrir otra terminal
export PATH="$BIN:$HOME/.cargo/bin:$HOME/.bun/bin:$HOME/.opencode/bin:$HOME/.elan/bin:$NODE_DIR/bin:$OPT/jdk/bin:$HOME/.dotnet:$HOME/.dotnet/tools:$HOME/.local/share/pnpm/bin:$PATH"
export DOTNET_ROOT="$HOME/.dotnet"

info() { printf '\n\033[1;34m[INFO]\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m[AVISO]\033[0m %s\n' "$*" >&2; }
die()  { printf '\033[1;31m[ERROR]\033[0m %s\n' "$*" >&2; exit 1; }
has()  { command -v "$1" >/dev/null 2>&1; }

# step "nombre" comando...: si falla, lo anota y sigue. No lo llames dentro de un if o con ||: anularía el set -e.
step() {
  local name="$1" rc; shift
  info "$name"
  ( set -e; "$@" )
  rc=$?
  if [ "$rc" -ne 0 ]; then warn "Falló: $name"; FAILED+=("$name"); fi
}

check_system() {
  [ "$(id -u)" -ne 0 ] || die 'Ejecútalo con tu usuario, no como root: el script pide sudo cuando hace falta.'
  has apt-get || die 'Solo funciona en Ubuntu, Debian y derivadas.'
  [ "$(dpkg --print-architecture)" = amd64 ] || die 'Las descargas de este script son solo para amd64.'
  mkdir -p "$BIN" "$OPT" "$(dirname "$NODE_DIR")"
}

apt_get() { sudo env DEBIAN_FRONTEND=noninteractive apt-get "$@"; }

# Instala los paquetes que existan en esta distribución y avisa de los que no
apt_install() {
  local p ok=()
  for p in "$@"; do
    if LC_ALL=C apt-cache policy "$p" 2>/dev/null | grep 'Candidate: [^(]' >/dev/null; then ok+=("$p"); else warn "Sin paquete en esta distribución: $p"; fi
  done
  [ "${#ok[@]}" -eq 0 ] || apt_get install -y "${ok[@]}"
}

# fetch URL DESTINO [SHA256]
fetch() {
  curl -fL --retry 3 --no-progress-meter -o "$2" "$1" || return 1
  [ $# -lt 3 ] && return 0
  echo "$3  $2" | sha256sum -c --quiet - || { rm -f "$2"; echo "SHA-256 incorrecto: $1" >&2; return 1; }
}

# run_installer URL [argumentos...]: descarga completo y luego ejecuta (evita ejecutar un script cortado)
run_installer() {
  local f rc url="$1"; shift
  f="$(mktemp)"
  fetch "$url" "$f" && bash "$f" "$@"
  rc=$?
  rm -f "$f"
  return "$rc"
}

# gh_asset REPO REGEX -> "url sha256" del archivo de la última versión
gh_asset() {
  curl -fsSL "https://api.github.com/repos/$1/releases/latest" | jq -er --arg re "$2" \
    'first(.assets[] | select(.name | test($re)) | select(.digest)) | "\(.browser_download_url) \(.digest | ltrimstr("sha256:"))"'
}

# Reemplaza un archivo de configuración y respalda el anterior si es distinto
copy_config() {
  local src="$1" dst="$2" bak
  mkdir -p "$(dirname "$dst")"
  cmp -s "$src" "$dst" && return 0
  if [ -e "$dst" ]; then bak="$dst.bak-$(date +%Y%m%d-%H%M%S)"; cp -p "$dst" "$bak"; echo "Respaldo: $bak"; fi
  cp "$src" "$dst"
  echo "Instalado: $dst"
}

# Todo lo de la shell vive en un archivo propio; en ~/.bashrc solo se agrega la línea que lo carga
install_shell_config() {
  local line='[ -f ~/.config/dev-setup/bashrc.sh ] && . ~/.config/dev-setup/bashrc.sh'
  copy_config "$HERE/shell/bashrc.sh" "$HOME/.config/dev-setup/bashrc.sh"
  touch "$HOME/.bashrc"
  grep -qxF "$line" "$HOME/.bashrc" || printf '\n# dev-setup\n%s\n' "$line" >> "$HOME/.bashrc"
}

# nvm + Node LTS. Los enlaces permiten que MCP y programas sin ~/.bashrc encuentren node.
install_node() {
  local tag bin c
  tag="$(curl -fsSL https://api.github.com/repos/nvm-sh/nvm/releases/latest | jq -er .tag_name)"
  PROFILE=/dev/null run_installer "https://raw.githubusercontent.com/nvm-sh/nvm/$tag/install.sh"
  set +e   # nvm.sh no es compatible con set -e
  . "$NVM_DIR/nvm.sh" --no-use
  nvm install --lts && nvm alias default 'lts/*' || return 1
  bin="$(dirname "$(nvm which default)")"
  [ -x "$bin/node" ] || return 1
  ln -sfn "$(dirname "$bin")" "$NODE_DIR" || return 1
  for c in node npm npx; do ln -sfn "$NODE_DIR/bin/$c" "$BIN/$c" || return 1; done
}

finish() {
  if [ "${#FAILED[@]}" -gt 0 ]; then
    warn "Pasos con error:"; printf '  - %s\n' "${FAILED[@]}" >&2
    exit 1
  fi
  info "$1"
}
