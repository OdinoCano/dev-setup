#!/usr/bin/env bash
# Opcional, después de setup_dev.sh: asdf para tener varias versiones de PHP, Ruby, Python, etc.
#   bash setup-ubuntu-asdf.sh                 # php y ruby
#   bash setup-ubuntu-asdf.sh python java ... # solo los que indiques
. "$(dirname "${BASH_SOURCE[0]}")/common.sh"
check_system

# Desde la 0.16 asdf es otro programa (en Go), sin asdf.sh ni "asdf global": no la subas sin adaptar este script
ASDF_VERSION=v0.14.1

declare -A PLUGINS=(
  [android-sdk]=https://github.com/mise-plugins/mise-android-sdk.git
  [golang]=https://github.com/asdf-community/asdf-golang.git
  [gradle]=https://github.com/rfrancis/asdf-gradle.git
  [helm]=https://github.com/Antiarchitect/asdf-helm.git
  [java]=https://github.com/halcyon/asdf-java.git
  [jq]=https://github.com/lsanwick/asdf-jq.git
  [kotlin]=https://github.com/asdf-community/asdf-kotlin.git
  [kubectl]=https://github.com/asdf-community/asdf-kubectl.git
  [nodejs]=https://github.com/asdf-vm/asdf-nodejs.git
  [php]=https://github.com/asdf-community/asdf-php.git
  [pnpm]=https://github.com/jonathanmorley/asdf-pnpm.git
  [python]=https://github.com/danhper/asdf-python.git
  [ruby]=https://github.com/asdf-vm/asdf-ruby.git
  [rust]=https://github.com/asdf-community/asdf-rust.git
  [yq]=https://github.com/sudermanjr/asdf-yq.git
)

[ $# -gt 0 ] || set -- php ruby
for p in "$@"; do [ -n "${PLUGINS[$p]:-}" ] || die "Plugin desconocido: $p. Disponibles: ${!PLUGINS[*]}"; done

asdf_core() {
  [ -d "$HOME/.asdf" ] || git clone -q --branch "$ASDF_VERSION" https://github.com/asdf-vm/asdf.git "$HOME/.asdf"
  [ -f "$HOME/.asdf/asdf.sh" ]
}

runtime() {
  local version=latest
  [ "$1" != java ] || version=latest:temurin-21
  asdf plugin list 2>/dev/null | grep -x "$1" >/dev/null || asdf plugin add "$1" "${PLUGINS[$1]}"
  asdf install "$1" "$version"
  asdf global "$1" "$version"
}

step 'Dependencias para compilar' apt_install git curl build-essential autoconf automake bison re2c libtool pkg-config patch \
  libssl-dev libyaml-dev libreadline-dev zlib1g-dev libgmp-dev libncurses-dev libffi-dev libgdbm-dev libdb-dev uuid-dev \
  libcurl4-openssl-dev libxml2-dev libxslt1-dev libpng-dev libjpeg-dev libonig-dev libzip-dev libsqlite3-dev libpq-dev \
  libgd-dev libicu-dev libedit-dev gettext unzip
step "asdf $ASDF_VERSION" asdf_core
[ "${#FAILED[@]}" -eq 0 ] || finish ''

export ASDF_DIR="$HOME/.asdf"
. "$ASDF_DIR/asdf.sh"
for p in "$@"; do step "asdf: $p" runtime "$p"; done
step 'Shell' install_shell_config

finish 'Listo. Abre otra terminal. Para usar lo instalado con asdf en un proyecto: asdf local <plugin> <versión>'
