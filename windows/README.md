# Entorno de desarrollo en Windows

1. `setup-dev.ps1`: herramientas de desarrollo. Ejecútalo **como administrador**.
2. `setup-ai.ps1`: Claude Code y OpenCode con su configuración. Ejecútalo en una terminal normal.

## Herramientas de desarrollo

```powershell
powershell -ExecutionPolicy Bypass -File .\setup-dev.ps1
```

| Grupo | Incluye |
|---|---|
| Gestores de paquetes | winget (si falta), Chocolatey, pnpm, Bun, uv, fnm (versiones de Node) |
| Lenguajes | Node LTS, Python, Go, Rust stable, Java LTS (Temurin), .NET SDK, Lean 4 |
| Compilación | Visual Studio Community con el entorno de C++ (MSVC y Windows SDK) |
| Editores | Kiro con extensiones, Claude Desktop |
| Terminal | PowerShell 7, Windows Terminal, 7-Zip, Pandoc, FFmpeg |
| Servicios | Git, GitHub CLI, doctl, Stripe CLI, PostgreSQL |
| Calidad y seguridad | SonarQube, ZAP, Gitleaks, cargo-audit, Ghidra |
| Herramientas .NET | dotnet-dump, dotnet-sonarscanner, ilspycmd, obfuscar, roslynator, vpk |

Siempre instala la última versión estable; de Node y Java, la última LTS. Se puede repetir: actualiza casi todo
lo instalado y al final lista los pasos que fallaron.

- Node se maneja con [fnm](https://github.com/Schniz/fnm): `fnm install <versión>`, `fnm use <versión>`. Cambia solo al entrar
  en una carpeta con `.nvmrc`. Si ya tienes Node por otra vía, el script no lo toca.
- Para eso agrega una línea a tu perfil de PowerShell y, si no hay política de ejecución, pone `RemoteSigned` para tu usuario.
- PostgreSQL se instala sin preguntar la contraseña de `postgres`. Cámbiala al terminar.
- SonarQube queda en `C:\Tools` y no es un servicio. Arráncalo con `bin\windows-x86-64\StartSonar.bat`.
- Visual Studio Community tiene límites de uso comercial. Revisa su licencia.

## Claude Code y OpenCode

Instala ambos agentes con su configuración, plugins, skills y servidores MCP.

```powershell
powershell -ExecutionPolicy Bypass -File .\setup-ai.ps1              # todo
powershell -ExecutionPolicy Bypass -File .\setup-ai.ps1 -ConfigOnly  # solo archivos de configuración
```

Requiere `winget`. Se puede repetir: antes de reemplazar una configuración distinta crea `*.bak-<fecha>`.
La configuración se reemplaza, no se fusiona; recupera del respaldo lo que sea propio de tu equipo.

### Qué optimiza

| Pieza | Claude Code | OpenCode | Para qué |
|---|---|---|---|
| ponytail | plugin | plugin | Soluciones mínimas: menos código y menos tokens |
| graphify | skill | skill + plugin | Consultar un grafo del código en vez de leer archivos completos |
| agent-reach | skill | skill (lee `~/.claude/skills`) | Leer páginas y redes sociales |
| egm | plugin | no | Revisión de documentos con varios agentes |
| `skillOverrides` | sí | no | Apaga skills pesadas que casi no se usan |

En cada proyecto, crea el grafo con `graphify update .` (solo código, sin LLM) y mantenlo al día con
`graphify hook install`. Agrega `graphify-out/` al `.gitignore`.

### Servidores MCP

- `rea`: ingeniería inversa. Necesita Node 22.23.4+, 24.22.1+ o 26.12.1+.
- `framex`: solo conecta con FrameX abierto.
- `mcpdesk` (OpenCode): solo conecta con mcpdesk abierto. Guarda su token fuera del repositorio:
  `[Environment]::SetEnvironmentVariable('MCPDESK_TOKEN', '<token>', 'User')`

### Después de instalar

Abre otra terminal e inicia sesión con `claude` y `opencode auth login`.

`claude/settings.json` usa el modo de permisos `auto` y permite `ssh` sin preguntar. Revísalo antes de
usarlo en otro equipo.

No guardes aquí credenciales, tokens ni el `CLAUDE.md` personal: el repositorio es público.
