# Cuando el gestor de paquetes no tiene la herramienta

Ofrece las vías en este orden y deja siempre "omitirla" como opción. Antes de
cualquier instalador remoto, muestra la URL y espera un sí para esa herramienta.

## starship

No está en los repositorios de Ubuntu 24.04 ni en los de Fedora.

1. Si tiene Homebrew en Linux: `brew install starship`.
2. Si tiene Rust: `cargo install starship --locked`.
3. Instalador oficial: `curl -sS https://starship.rs/install.sh | sh`. Descarga
   el binario y lo copia a `/usr/local/bin` (pide sudo). Ofrécelo para que lo
   ejecute la persona con `!`, y sugiere leer el script antes:
   `curl -sS https://starship.rs/install.sh | less`.
4. Cambiar a `PROMPT=simple`, que no necesita nada.

## eza

No está en Debian 12 ni en Ubuntu anteriores a 24.04.

1. `brew install eza` o `cargo install eza`.
2. El repositorio APT del proyecto, siguiendo
   https://github.com/eza-community/eza/blob/main/INSTALL.md (añade una clave GPG
   y una fuente: muéstrale los comandos y que los ejecute ella).

## delta (git-delta)

1. `brew install git-delta` o `cargo install git-delta`.
2. El `.deb` de https://github.com/dandavison/delta/releases (verifica que la
   arquitectura coincide con `arch` de detect.sh).

## Versiones viejas que sí funcionan

- **fzf < 0.48** (Ubuntu 24.04 trae 0.44): no tiene `fzf --zsh`. La
  configuración generada usa los archivos del paquete en su lugar. No hace falta
  actualizar.
- **bat y fd en Debian/Ubuntu** se instalan como `batcat` y `fdfind`. La
  configuración crea los alias `bat` y `fd`.

## Nerd Fonts

Hacen falta para los íconos de eza y del prompt. La skill no instala fuentes ni
cambia los ajustes de la terminal: eso lo hace la persona.

- macOS: `brew install --cask font-jetbrains-mono-nerd-font`.
- Linux: descargar una fuente de https://github.com/ryanoasis/nerd-fonts/releases,
  descomprimirla en `~/.local/share/fonts` y ejecutar `fc-cache -f`.
- Después: elegir la fuente en los ajustes de la terminal y volver a ejecutar la
  skill con `NERD_FONT=yes`.
