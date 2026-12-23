# Funciones compartidas por setup-dev.ps1 y setup-ai.ps1 (se cargan con dot-source).
$ErrorActionPreference = 'Stop'
$failed = @()

function Info($msg) { Write-Host "`n[INFO] $msg" -ForegroundColor Blue }

function Test-Cmd([string]$name) { [bool](Get-Command $name -ErrorAction SilentlyContinue) }

function Invoke-Step([string]$name, [scriptblock]$cmd, [int[]]$okCodes = @(0)) {
    Info $name
    $global:LASTEXITCODE = 0
    try { & $cmd; $ok = $okCodes -contains $LASTEXITCODE } catch { Write-Warning $_; $ok = $false }
    if (-not $ok) { Write-Warning "Fallo: $name"; $script:failed += $name }
}

# Ver lo recien instalado sin abrir otra terminal
function Update-Path {
    $env:Path = @($env:Path, [Environment]::GetEnvironmentVariable('Path', 'Machine'),
        [Environment]::GetEnvironmentVariable('Path', 'User'), "$HOME\.local\bin") -join ';'
}

function Install-Winget([string]$id, [string[]]$extra = @()) {
    # Sin --no-upgrade: si ya existe, lo actualiza. Ademas de 0: ya es la ultima (0x8A15002B),
    # ya instalado (0x8A150061) y falta reiniciar (0x8A150109)
    Invoke-Step "winget: $id" -okCodes 0, -1978335189, -1978335135, -1978334967 {
        winget install --id $id -e --source winget --accept-package-agreements --accept-source-agreements @extra
    }
}

function Add-UserPath([string]$dir) {
    $current = [Environment]::GetEnvironmentVariable('Path', 'User')
    if (($current -split ';') -notcontains $dir) { [Environment]::SetEnvironmentVariable('Path', "$dir;$current", 'User') }
}

# fnm: gestor de versiones de Node. No toca un Node que ya exista por otra via (p. ej. nvm).
function Install-Node {
    if ((Test-Cmd node) -and -not (Test-Cmd fnm)) { return }
    if (-not (Test-Cmd fnm)) { Install-Winget 'Schniz.fnm'; Update-Path }

    Invoke-Step 'Node LTS (fnm)' {
        fnm install --lts
        if ($LASTEXITCODE) { throw 'fnm no pudo instalar Node' }
        fnm default lts-latest
    }
    # Rutas fijas: MCP y programas sin perfil de PowerShell tambien encuentran node
    # y los paquetes globales de npm sobreviven al cambiar de version.
    Add-UserPath "$env:APPDATA\fnm\aliases\default"
    Add-UserPath "$env:APPDATA\npm"
    Update-Path
    Invoke-Step 'npm: carpeta global' { npm.cmd config set prefix "$env:APPDATA\npm" --location=user }

    # Cambia de version al entrar en una carpeta con .nvmrc o .node-version
    $line = 'fnm env --use-on-cd --shell powershell | Out-String | Invoke-Expression'
    $docs = [Environment]::GetFolderPath('MyDocuments')
    foreach ($p in "$docs\PowerShell\profile.ps1", "$docs\WindowsPowerShell\profile.ps1") {
        if ((Test-Path $p) -and (Select-String -Path $p -SimpleMatch 'fnm env' -Quiet)) { continue }
        New-Item -ItemType Directory -Force (Split-Path $p) | Out-Null
        Add-Content $p "`r`n$line"
    }
    # Windows bloquea los perfiles por defecto
    if ((Get-ExecutionPolicy -Scope CurrentUser) -eq 'Undefined') {
        try { Set-ExecutionPolicy RemoteSigned -Scope CurrentUser -Force } catch { Write-Warning $_ }
    }
}

function Complete-Setup([string]$msg) {
    if ($failed) { Write-Warning "Pasos con error: $($failed -join ', ')"; exit 1 }
    Info $msg
}
