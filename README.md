# dev-setup

Scripts de automatización para preparar un entorno de desarrollo en Distros GNU Linux.

## Contenido
- `setup-ubuntu-asdf.sh`: instalación y configuración integral con asdf, Homebrew, Docker, Flatpak/Snap y utilidades de desarrollo.
- `setup_dev.sh`: instalación rápida de runtimes (Node.js, pnpm, SDKMAN, Rust, Homebrew) y utilidades básicas.
- [`windows/`](windows/README.md): herramientas de desarrollo, Claude Code y OpenCode en Windows.

## Requisitos previos
- Distribución GNU Linux con acceso a `sudo`.
- Conexión a internet.

## Uso
1) Dar permisos de ejecución (opcional, también puedes usar `bash` directamente):
```bash
chmod +x setup-ubuntu-asdf.sh setup_dev.sh
```

2) Ejecutar el script deseado (con privilegios de sudo cuando se solicite):
```bash
# Instalación completa basada en asdf
bash setup-ubuntu-asdf.sh

# Instalación rápida de utilidades y runtimes
bash setup_dev.sh
```

## Comportamiento e idempotencia
- Los scripts detectan instalaciones existentes y priorizan la configuración definida en el script.
- Componentes ya instalados se actualizan o se omiten según corresponda, mostrando un resumen final.

## Notas
- Tras la ejecución, recarga tu shell o abre una nueva sesión para aplicar las variables y grupos (por ejemplo, `newgrp docker`).
- Ajusta variables comentadas (Android SDK, etc.) según tus necesidades.

## Licencia
Distribuido bajo la Licencia Pública General de GNU v3. Consulta `LICENSE` para más detalles.
