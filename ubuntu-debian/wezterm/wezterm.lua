local wezterm = require 'wezterm'
local act = wezterm.action
local config = wezterm.config_builder()

-- Shell por defecto (login shell, respeta ~/.bashrc y ~/.bash_aliases)
config.default_prog = { '/bin/bash', '-l' }
config.default_cwd = wezterm.home_dir

-- Tipografia (Ubuntu Mono ya viene en Ubuntu, cero instalacion extra)
config.font = wezterm.font('Ubuntu Mono', { weight = 'Regular' })
config.font_size = 11.0

-- Menos adornos = menos recursos
config.hide_tab_bar_if_only_one_tab = true
config.enable_scroll_bar = false
config.scrollback_lines = 4000
config.audible_bell = 'Disabled'
config.window_decorations = 'RESIZE'
config.window_padding = { left = 6, right = 6, top = 6, bottom = 6 }
config.adjust_window_size_when_changing_font_size = false

-- Tema Tokyo Night
config.colors = {
  foreground = '#c0caf5',
  background = '#1a1b26',
  cursor_bg = '#c0caf5',
  cursor_fg = '#1a1b26',
  cursor_border = '#c0caf5',
  selection_fg = '#c0caf5',
  selection_bg = '#33467c',
  scrollbar_thumb = '#292e42',
  split = '#16161e',
  ansi = {
    '#15161e', '#f7768e', '#9ece6a', '#e0af68',
    '#7aa2f7', '#bb9af7', '#7dcfff', '#a9b1d6',
  },
  brights = {
    '#414868', '#f7768e', '#9ece6a', '#e0af68',
    '#7aa2f7', '#bb9af7', '#7dcfff', '#c0caf5',
  },
}

config.keys = {
  -- Migrado de VS Code (keybindings.json):
  -- Shift+Enter en la terminal -> ESC + CR (inserta linea nueva en Claude Code CLI)
  { key = 'Enter', mods = 'SHIFT', action = act.SendString '\x1b\r' },
}

return config
