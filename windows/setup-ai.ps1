# Instala Claude Code + OpenCode con su configuracion y optimizaciones.
#   powershell -ExecutionPolicy Bypass -File .\setup-ai.ps1
#   -ConfigOnly : solo copia los archivos de configuracion (con respaldo)
param([switch]$ConfigOnly)
. "$PSScriptRoot\common.ps1"

function Copy-Config([string]$src, [string]$dst) {
    New-Item -ItemType Directory -Force (Split-Path $dst) | Out-Null
    if (Test-Path $dst) {
        if ((Get-FileHash $src).Hash -eq (Get-FileHash $dst).Hash) { return }
        $bak = "$dst.bak-$(Get-Date -Format yyyyMMdd-HHmmss)"
        Copy-Item $dst $bak
        Write-Host "Respaldo: $bak"
    }
    Copy-Item $src $dst -Force
    Write-Host "Instalado: $dst"
}

if (-not $ConfigOnly) {
    $packages = [ordered]@{
        git = 'Git.Git'; uv = 'astral-sh.uv'; claude = 'Anthropic.ClaudeCode'
    }
    foreach ($cmd in $packages.Keys) {
        if (-not (Test-Cmd $cmd)) { Install-Winget $packages[$cmd] }
    }
    Update-Path
    Install-Node

    if (-not (Test-Cmd opencode)) {
        Invoke-Step 'OpenCode' { npm.cmd install -g '@opencode/cli@latest' }
    }
}

Info 'Configuracion'
Copy-Config "$PSScriptRoot\claude\settings.json" "$HOME\.claude\settings.json"
Copy-Config "$PSScriptRoot\opencode\opencode.jsonc" "$HOME\.config\opencode\opencode.jsonc"
Copy-Config "$PSScriptRoot\opencode\cli.json" "$HOME\.config\opencode\cli.json"

if (-not $ConfigOnly) {
    Invoke-Step 'Plugin ponytail' {
        claude plugin marketplace add DietrichGebert/ponytail
        claude plugin install ponytail@ponytail
        claude plugin update ponytail@ponytail
    }
    Invoke-Step 'Plugin egm' {
        claude plugin marketplace add google/elephant-goldfish-model
        claude plugin install egm@egm
        claude plugin update egm@egm
    }

    # Global y no npx: la descarga en frio agota el timeout de arranque del MCP
    if (-not (Test-Cmd rea)) {
        Invoke-Step 'REA' { npm.cmd install -g rea-agents@latest }
    }

    $mcp = @{
        framex = '--transport', 'http', 'framex', 'http://localhost:47017/mcp'
        rea    = 'rea', '--', 'cmd', '/c', 'rea', 'mcp'
    }
    $claudeJson = "$HOME\.claude.json"
    $known = if (Test-Path $claudeJson) { node -p "Object.keys(JSON.parse(require('fs').readFileSync(process.argv[1],'utf8')).mcpServers||{}).join()" $claudeJson }
    foreach ($name in $mcp.Keys) {
        if (($known -split ',') -contains $name) { continue }
        $mcpArgs = $mcp[$name]
        Invoke-Step "MCP $name" { claude mcp add --scope user @mcpArgs }
    }

    Invoke-Step 'graphify' { uv tool install --upgrade graphifyy }
    Invoke-Step 'graphify: skill Claude Code' { graphify install --platform windows }
    Invoke-Step 'graphify: skill OpenCode' { graphify install --platform opencode }
    Invoke-Step 'agent-reach' {
        uv tool install --upgrade 'agent-reach @ https://github.com/Panniantong/Agent-Reach/releases/latest/download/agent-reach.zip'
    }
    Invoke-Step 'agent-reach: setup' { agent-reach setup --text }
}

Complete-Setup 'Listo. Abre otra terminal e inicia sesion con: claude  /  opencode auth login'
