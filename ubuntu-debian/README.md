# Entorno de desarrollo en Ubuntu y Debian

1. `setup_dev.sh`: herramientas de desarrollo.
2. `setup-ai.sh`: Claude Code y OpenCode con su configuración.
3. `setup-ubuntu-asdf.sh` (opcional): varias versiones de PHP, Ruby y otros lenguajes con asdf.

Ejecútalos con tu usuario, no como root: piden `sudo` cuando hace falta. Solo amd64. Se pueden repetir: actualizan casi
todo lo instalado y al final listan los pasos que fallaron.

## Herramientas de desarrollo

```bash
bash setup_dev.sh             # lo principal
bash setup_dev.sh --all       # lo principal y todos los opcionales
```

| Grupo | Incluye |
|---|---|
| Gestores de paquetes | nvm (versiones de Node), pnpm, Bun, uv, pipx, Miniconda, Homebrew, Flatpak, Snap |
| Lenguajes | Node LTS, Python, PHP y Composer, Go, Rust stable y nightly, Java 21 (Temurin), Kotlin, .NET SDK LTS, Lean 4, GnuCOBOL |
| Compilación | build-essential, CMake, autotools, protobuf y bibliotecas `-dev` |
| Editores | VSCodium y Kiro con extensiones, Claude Desktop, Obsidian |
| Terminal | WezTerm con su configuración, htop, jq, yq, Pandoc, FFmpeg, yt-dlp, hyperfine, oha |
| Contenedores y nube | Docker, kubectl, Helm, Terraform, Google Cloud CLI, doctl |
| Servicios | Git, GitHub CLI, Stripe CLI, ElevenLabs CLI, nginx, PostgreSQL, SQLite |
| Calidad y seguridad | SonarQube, ZAP, Gitleaks, cargo-audit, cargo-deny, cargo-fuzz, Ghidra, ShellCheck |
| Herramientas .NET | dotnet-dump, dotnet-sonarscanner, ilspycmd, obfuscar, roslynator, vpk |
| Aplicaciones | Brave Nightly, Chromium, LibreOffice, VLC, KiCad |

| Opción | Agrega |
|---|---|
| `--android` | Android SDK en `~/Android/Sdk` (plataformas, NDK, CMake, emulador) y destinos de Rust. Acepta las licencias de Google por ti |
| `--osint` | ghunt, h8mail, holehe, maigret, sherlock y socialscan |
| `--desktop` | LXQt con SDDM, vídeo Intel (VA-API) y zram |

- Los programas sin paquete apt quedan en `~/.local/bin` y `~/.local/opt`. Cuando el proveedor publica un hash, se verifica.
- Si un paquete no existe en tu distribución, el script avisa y sigue.
- El script pone Node LTS como versión por defecto de nvm. Para usar otra: `nvm install <versión>`, `nvm alias default <versión>`.
- La configuración de la shell queda en `~/.config/dev-setup/bashrc.sh`; en `~/.bashrc` solo se agrega la línea que la carga.
  Si vienes de una versión anterior de estos scripts, borra a mano los bloques viejos de `~/.bashrc` y `~/.bash_aliases`.
- El grupo `docker` equivale a tener root. Las versiones anteriores además abrían el socket a todos los usuarios
  (`chmod 666`); ya no.
- SonarQube no es un servicio. Arráncalo con `~/.local/opt/sonarqube/bin/linux-x86-64/sonar.sh start`.
- `actualizar_todo` actualiza apt, Snap, Flatpak, Rust, pipx, uv, Homebrew y asdf.

## Claude Code y OpenCode

```bash
bash setup-ai.sh                # todo
bash setup-ai.sh --config-only  # solo archivos de configuración
```

Instala los mismos plugins, skills y servidores MCP que en Windows; están descritos en [su README](../windows/README.md#qué-optimiza).
La configuración de Claude Code es el mismo archivo, `windows/claude/settings.json`: usa el modo de permisos `auto` y permite
`ssh` sin preguntar. Revísalo antes de usarlo.

La configuración se reemplaza, no se fusiona. Antes se crea `*.bak-<fecha>`; recupera de ahí lo que sea propio de tu equipo.

Para `mcpdesk`, guarda el token fuera del repositorio, por ejemplo en `~/.profile`: `export MCPDESK_TOKEN='<token>'`

## asdf

```bash
bash setup-ubuntu-asdf.sh              # php y ruby
bash setup-ubuntu-asdf.sh python java  # solo los que indiques
```

Usa asdf 0.14.1 a propósito: desde la 0.16 es otro programa y no es compatible con este script.
