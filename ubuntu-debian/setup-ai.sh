#!/usr/bin/env bash
# Instala Claude Code + OpenCode con su configuración y optimizaciones.
#   bash setup-ai.sh
#   --config-only : solo copia los archivos de configuración (con respaldo)
. "$(dirname "${BASH_SOURCE[0]}")/common.sh"

CONFIG_ONLY=''
case "${1:-}" in
  '') ;;
  --config-only) CONFIG_ONLY=1 ;;
  *) die "Opción desconocida: $1. Usa --config-only" ;;
esac
check_system

plugin() {   # plugin NOMBRE REPOSITORIO
  claude plugin marketplace add "$2"
  claude plugin install "$1@$1"
  claude plugin update "$1@$1"
}

mcp() {      # mcp NOMBRE argumentos de "claude mcp add"...
  local name="$1"; shift
  if [ -f "$HOME/.claude.json" ] && jq -e --arg n "$name" '.mcpServers[$n]' "$HOME/.claude.json" >/dev/null; then return 0; fi
  claude mcp add --scope user "$@"
}

if [ -z "$CONFIG_ONLY" ]; then
  if ! has git || ! has curl || ! has jq; then
    step 'Paquetes necesarios' apt_get install -y git curl jq
  fi
  [ -x "$NODE_DIR/bin/node" ] || step 'Node LTS (nvm)' install_node
  has uv || step 'uv' env UV_NO_MODIFY_PATH=1 bash -c 'curl -fsSL https://astral.sh/uv/install.sh | sh'
  has claude || step 'Claude Code' run_installer https://claude.ai/install.sh
  has opencode || step 'OpenCode' run_installer https://opencode.ai/install --no-modify-path
fi

# La configuración de Claude Code es la misma que en Windows
step 'Configuración: Claude Code' copy_config "$HERE/../windows/claude/settings.json" "$HOME/.claude/settings.json"
step 'Configuración: OpenCode' copy_config "$HERE/opencode/opencode.jsonc" "$HOME/.config/opencode/opencode.jsonc"
step 'Configuración: OpenCode CLI' copy_config "$HERE/opencode/cli.json" "$HOME/.config/opencode/cli.json"
step 'Shell' install_shell_config

if [ -z "$CONFIG_ONLY" ]; then
  step 'Plugin ponytail' plugin ponytail DietrichGebert/ponytail
  step 'Plugin egm' plugin egm google/elephant-goldfish-model

  # Global y no npx: la descarga en frío agota el tiempo de arranque del MCP
  step 'REA' npm install -g rea-agents@latest
  step 'MCP framex' mcp framex --transport http framex http://localhost:47017/mcp
  step 'MCP rea' mcp rea rea -- rea mcp

  step 'graphify' uv tool install --upgrade graphifyy
  step 'graphify: skill Claude Code' graphify install
  step 'graphify: skill OpenCode' graphify install --platform opencode
  step 'agent-reach' uv tool install --upgrade \
    'agent-reach @ https://github.com/Panniantong/Agent-Reach/releases/latest/download/agent-reach.zip'
  step 'agent-reach: setup' agent-reach setup --text
fi

finish 'Listo. Abre otra terminal e inicia sesión con: claude  /  opencode auth login'
