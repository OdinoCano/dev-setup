#Requires -RunAsAdministrator
# Instala la ultima version de las herramientas de desarrollo. Ejecutar como administrador:
#   powershell -ExecutionPolicy Bypass -File .\setup-dev.ps1
. "$PSScriptRoot\common.ps1"
$toolsDir = 'C:\Tools'

if (-not (Test-Cmd winget)) {
    Invoke-Step 'winget' {
        Install-PackageProvider NuGet -MinimumVersion 2.8.5.201 -Force | Out-Null
        Install-Module Microsoft.WinGet.Client -Scope CurrentUser -Force
        Repair-WinGetPackageManager
    }
    Update-Path
}
if (-not (Test-Cmd winget)) { throw 'winget no esta disponible. Instala "App Installer" desde Microsoft Store y repite.' }

# Para paquetes con la version en el ID. $filter descarta versiones (p. ej. las que no son LTS)
function Get-LatestId([string]$prefix, [string]$suffix = '', [scriptblock]$filter = { $true }) {
    $re = '(?<=\s)' + [regex]::Escape($prefix) + '(\d+)' + [regex]::Escape($suffix) + '(?=\s)'
    $out = winget search --id $prefix --source winget --accept-source-agreements | Out-String
    $latest = [regex]::Matches($out, $re) | ForEach-Object { [int]$_.Groups[1].Value } |
        Where-Object $filter | Sort-Object | Select-Object -Last 1
    if (-not $latest) { throw "winget no encontro $prefix*$suffix" }
    "$prefix$latest$suffix"
}

function Install-LatestId([string]$prefix, [string]$suffix = '', [scriptblock]$filter = { $true }) {
    try { $id = Get-LatestId $prefix $suffix $filter }
    catch { Write-Warning $_; $script:failed += $prefix; return }
    Install-Winget $id
}

# Se omiten si el comando ya existe, aunque no lo haya instalado winget
$byCommand = [ordered]@{
    choco  = 'Chocolatey.Chocolatey'
    git    = 'Git.Git'
    pnpm   = 'pnpm.pnpm'
    bun    = 'Oven-sh.Bun'
    uv     = 'astral-sh.uv'
    ffmpeg = 'Gyan.FFmpeg'
    doctl  = 'DigitalOcean.Doctl'
}
foreach ($cmd in $byCommand.Keys) { if (-not (Test-Cmd $cmd)) { Install-Winget $byCommand[$cmd] } }
Install-Node

@(
    # Terminal y utilidades
    'Microsoft.PowerShell', 'Microsoft.WindowsTerminal', '7zip.7zip', 'JohnMacFarlane.Pandoc'
    # Lenguajes
    'Python.PythonInstallManager', 'GoLang.Go'
    # Editores, servicios y seguridad
    'Amazon.Kiro', 'Anthropic.Claude'
    'GitHub.cli', 'Stripe.StripeCli', 'Gitleaks.Gitleaks', 'ZAP.ZAP'
) | ForEach-Object { Install-Winget $_ }

Install-LatestId 'Microsoft.DotNet.SDK.'
Install-LatestId 'PostgreSQL.PostgreSQL.'
# LTS (21, 25, 29...): SonarQube no arranca con las demas
Install-LatestId 'EclipseAdoptium.Temurin.' '.JDK' { $_ -ge 21 -and ($_ - 21) % 4 -eq 0 }

# Compilador y SDK de Windows; Rust los necesita para enlazar
Install-Winget 'Microsoft.VisualStudio.Community' '--override', ('--passive --wait --norestart' +
    ' --add Microsoft.VisualStudio.Workload.NativeDesktop --includeRecommended')
Install-Winget 'Rustlang.Rustup'
Update-Path

Invoke-Step 'Python' { pymanager install -y -u 3 }
Invoke-Step 'Rust' { rustup update stable }
Invoke-Step 'cargo-audit' { cargo install cargo-audit --locked }

# "update" tambien instala si falta
foreach ($t in 'dotnet-dump', 'dotnet-sonarscanner', 'ilspycmd', 'obfuscar.globaltool', 'roslynator.dotnet.cli', 'vpk') {
    Invoke-Step "dotnet: $t" { dotnet tool update -g $t }
}

if (-not (Test-Cmd elan) -and -not (Test-Path "$HOME\.elan\bin\elan.exe")) {
    Invoke-Step 'Lean (elan)' {
        $f = "$env:TEMP\elan-init.ps1"
        curl.exe -fsSL -o $f https://raw.githubusercontent.com/leanprover/elan/master/elan-init.ps1
        if ($LASTEXITCODE) { throw 'No se pudo descargar elan' }
        & $f -NoPrompt 1 -DefaultToolchain 'leanprover/lean4:stable'
    }
}

foreach ($ext in 'anthropic.claude-code', 'astro-build.astro-vscode', 'eamodio.gitlens') {
    Invoke-Step "Kiro: $ext" { kiro --install-extension $ext }
}

function Install-Zip([string]$dir, [string]$url, [string]$sha256) {
    if (Test-Path "$toolsDir\$dir") { return }
    New-Item -ItemType Directory -Force $toolsDir | Out-Null
    $zip = "$env:TEMP\$dir.zip"
    curl.exe -fL -o $zip $url
    if ($LASTEXITCODE) { throw "No se pudo descargar $url" }
    if ((Get-FileHash $zip -Algorithm SHA256).Hash -ne $sha256) { Remove-Item $zip; throw "SHA-256 incorrecto: $url" }
    & "$env:SystemRoot\System32\tar.exe" -xf $zip -C $toolsDir
    if ($LASTEXITCODE) { throw "No se pudo extraer $zip" }
    Remove-Item $zip
}

function Get-Release([string]$repo) { Invoke-RestMethod "https://api.github.com/repos/$repo/releases/latest" -UseBasicParsing }

Invoke-Step 'Ghidra' {
    $asset = (Get-Release 'NationalSecurityAgency/ghidra').assets | Where-Object name -like 'ghidra_*_PUBLIC_*.zip' | Select-Object -First 1
    $dir = $asset.name -replace '_\d+\.zip$'
    Install-Zip $dir $asset.browser_download_url ($asset.digest -replace '^sha256:')
    [Environment]::SetEnvironmentVariable('GHIDRA_INSTALL_DIR', "$toolsDir\$dir", 'User')
}
Invoke-Step 'SonarQube' {
    $dir = "sonarqube-$((Get-Release 'SonarSource/sonarqube').tag_name)"
    $url = "https://binaries.sonarsource.com/Distribution/sonarqube/$dir.zip"
    Install-Zip $dir $url (curl.exe -fsSL "$url.sha256")
}

$jdk = Get-ChildItem 'C:\Program Files\Eclipse Adoptium' -Filter 'jdk-*' -ErrorAction SilentlyContinue |
    Sort-Object { [int]($_.Name -replace '^jdk-(\d+).*', '$1') } | Select-Object -Last 1
if ($jdk) { [Environment]::SetEnvironmentVariable('JAVA_HOME', $jdk.FullName, 'User') }

Complete-Setup 'Listo. Reinicia el equipo, abre una terminal normal y ejecuta setup-ai.ps1'
