# Lo instala dev-setup en ~/.config/dev-setup/bashrc.sh. No lo edites ahí: se reemplaza al repetir el script.

_path_first() { if [ -d "$1" ]; then case ":$PATH:" in *":$1:"*) ;; *) PATH="$1:$PATH" ;; esac; fi; }
_path_last()  { if [ -d "$1" ]; then case ":$PATH:" in *":$1:"*) ;; *) PATH="$PATH:$1" ;; esac; fi; }

# Flatpak tiene prioridad sobre Snap
_path_first /var/lib/flatpak/exports/bin
_path_last /snap/bin

# Java, Kotlin y .NET
if [ -d "$HOME/.local/opt/jdk" ]; then export JAVA_HOME="$HOME/.local/opt/jdk"; _path_first "$JAVA_HOME/bin"; fi
if [ -d "$HOME/.dotnet" ]; then export DOTNET_ROOT="$HOME/.dotnet"; _path_first "$DOTNET_ROOT"; _path_first "$DOTNET_ROOT/tools"; fi

# Go, Rust, Lean, Bun, pnpm, OpenCode, Google Cloud
export GOPATH="$HOME/go"
_path_last "$GOPATH/bin"
_path_first "$HOME/.cargo/bin"
_path_first "$HOME/.elan/bin"
_path_first "$HOME/.bun/bin"
export PNPM_HOME="$HOME/.local/share/pnpm"
_path_first "$PNPM_HOME/bin"
_path_first "$HOME/.opencode/bin"
_path_last "$HOME/google-cloud-sdk/bin"

# Android SDK
if [ -d "$HOME/Android/Sdk/cmdline-tools" ]; then
  export ANDROID_HOME="$HOME/Android/Sdk"
  _path_last "$ANDROID_HOME/cmdline-tools/latest/bin"
  _path_last "$ANDROID_HOME/platform-tools"
  _path_last "$ANDROID_HOME/emulator"
fi

# Ghidra (lo usa el MCP rea)
if [ -d "$HOME/.local/opt/ghidra" ]; then export GHIDRA_INSTALL_DIR="$HOME/.local/opt/ghidra"; fi

# Node por defecto y programas locales
_path_first "$HOME/.local/share/node-default/bin"
_path_first "$HOME/.local/bin"
export PATH
unset -f _path_first _path_last

# nvm, conda, brew y asdf se cargan al usarlos: así la terminal abre rápido
export NVM_DIR="$HOME/.nvm"
if [ -s "$NVM_DIR/nvm.sh" ]; then
  nvm() { unset -f nvm; . "$NVM_DIR/nvm.sh"; nvm "$@"; }
fi
if [ -x "$HOME/miniconda3/bin/conda" ]; then
  conda() { unset -f conda; eval "$("$HOME/miniconda3/bin/conda" shell.bash hook)"; conda "$@"; }
fi
if [ -x /home/linuxbrew/.linuxbrew/bin/brew ]; then
  brew() { unset -f brew; eval "$(/home/linuxbrew/.linuxbrew/bin/brew shellenv)"; brew "$@"; }
fi
if [ -f "$HOME/.asdf/asdf.sh" ]; then
  asdf() { unset -f asdf; . "$HOME/.asdf/asdf.sh"; . "$HOME/.asdf/completions/asdf.bash"; asdf "$@"; }
fi

# Aliases
unalias actualizar_todo 2>/dev/null   # las versiones anteriores lo definían como alias
alias gs='git status'
alias ga='git add'
alias gc='git commit'
alias gp='git push'
alias gl='git log --oneline --graph --decorate'
alias d='docker'
alias dc='docker compose'
alias k='kubectl'
alias asdf-list='asdf current'
alias codium='flatpak run com.vscodium.codium'

# Actualiza lo que tiene gestor de paquetes. Para lo demás, repite setup_dev.sh.
function actualizar_todo {
  sudo apt-get update && sudo apt-get full-upgrade -y
  command -v snap >/dev/null && sudo snap refresh
  command -v flatpak >/dev/null && sudo flatpak update -y
  command -v rustup >/dev/null && rustup update
  command -v pipx >/dev/null && pipx upgrade-all
  command -v uv >/dev/null && uv tool upgrade --all
  if [ -x /home/linuxbrew/.linuxbrew/bin/brew ]; then brew update && brew upgrade; fi
  if [ -f "$HOME/.asdf/asdf.sh" ]; then asdf plugin update --all; fi
}
