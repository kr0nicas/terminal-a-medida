#!/usr/bin/env bash
# detect.sh — inventario de solo lectura de la máquina.
#
# No instala, no escribe y no pide sudo. Imprime líneas clave=valor que el
# agente usa para hacer preguntas con contexto ("ya tienes fzf 0.44") en vez
# de preguntas genéricas. Compatible con bash 3.2 (macOS).
set -u

kv() { printf '%s=%s\n' "$1" "$2"; }

# --- Sistema -------------------------------------------------------------------
os="$(uname -s 2>/dev/null || echo desconocido)"
kv os "$os"
kv arch "$(uname -m 2>/dev/null || echo desconocido)"

distro=""
if [ -r /etc/os-release ]; then
    # shellcheck disable=SC1091
    distro="$(. /etc/os-release && printf '%s %s' "${ID:-}" "${VERSION_ID:-}")"
elif [ "$os" = "Darwin" ]; then
    distro="macos $(sw_vers -productVersion 2>/dev/null || true)"
fi
kv distro "$distro"

# Gestor de paquetes: el primero que exista, en orden de preferencia.
pm="ninguno"
for candidate in brew apt-get dnf pacman zypper; do
    if command -v "$candidate" >/dev/null 2>&1; then pm="$candidate"; break; fi
done
[ "$pm" = "apt-get" ] && pm="apt"
kv package_manager "$pm"

# ¿Puede el agente instalar sin pedir contraseña? Solo informa; nunca la pide.
if [ "$(id -u)" = "0" ]; then
    kv sudo "root"
elif command -v sudo >/dev/null 2>&1 && sudo -n true >/dev/null 2>&1; then
    kv sudo "sin_contrasena"
elif command -v sudo >/dev/null 2>&1; then
    kv sudo "pide_contrasena"
else
    kv sudo "no_disponible"
fi
[ "$pm" = "brew" ] && kv sudo_needed "no"

# --- Shell y terminal --------------------------------------------------------------
kv login_shell "$(basename "${SHELL:-desconocido}")"
for sh in zsh bash fish; do
    if command -v "$sh" >/dev/null 2>&1; then
        v="$("$sh" --version 2>/dev/null | head -n1 | tr -d '\r')"
        kv "shell_$sh" "$v"
    else
        kv "shell_$sh" "no"
    fi
done
kv terminal "${TERM_PROGRAM:-${TERMINAL_EMULATOR:-desconocida}}"
kv colorterm "${COLORTERM:-desconocido}"

nerd="desconocido"
if command -v fc-list >/dev/null 2>&1; then
    if fc-list 2>/dev/null | grep -qi 'nerd'; then nerd="si"; else nerd="no"; fi
elif [ "$os" = "Darwin" ]; then
    nerd="no"
    for f in "$HOME"/Library/Fonts/*[Nn]erd* /Library/Fonts/*[Nn]erd*; do
        [ -e "$f" ] && { nerd="si"; break; }
    done
fi
kv nerd_font_instalada "$nerd"

# --- Herramientas ya instaladas ---------------------------------------------------
# Debian/Ubuntu instalan bat como batcat y fd como fdfind: se reportan los dos.
tool_version() {
    local bin="$1"
    if command -v "$bin" >/dev/null 2>&1; then
        "$bin" --version 2>/dev/null | head -n1 | tr -d '\r'
    else
        printf 'no'
    fi
}
for t in starship fzf zoxide rg fd fdfind eza bat batcat delta tmux nvim git; do
    kv "tool_$t" "$(tool_version "$t")"
done

# fzf --zsh existe desde fzf 0.48; Ubuntu 24.04 trae 0.44. Se detecta, no se supone.
if command -v fzf >/dev/null 2>&1 && fzf --zsh >/dev/null 2>&1; then
    kv fzf_shell_integration "integrada"
elif command -v fzf >/dev/null 2>&1; then
    kv fzf_shell_integration "archivos_del_paquete"
fi

# --- Configuración existente --------------------------------------------------------
for f in .zshrc .bashrc .bash_profile .config/fish/config.fish .tmux.conf \
         .config/starship.toml .config/nvim/init.lua .config/nvim/init.vim .gitconfig; do
    p="$HOME/$f"
    if [ -L "$p" ]; then
        kv "config_$f" "symlink -> $(readlink "$p")"
    elif [ -f "$p" ]; then
        if grep -q '>>> terminal-a-medida >>>' "$p" 2>/dev/null; then
            kv "config_$f" "existe (con bloque terminal-a-medida)"
        else
            kv "config_$f" "existe ($(wc -l <"$p" | tr -d ' ') lineas)"
        fi
    else
        kv "config_$f" "no"
    fi
done

# Frameworks que suelen chocar con un prompt nuevo.
[ -d "$HOME/.oh-my-zsh" ] && kv framework "oh-my-zsh"
[ -d "$HOME/.config/omf" ] && kv framework "oh-my-fish"
[ -f "$HOME/.p10k.zsh" ] && kv framework "powerlevel10k"

# Ejecuciones anteriores de esta skill.
state="$HOME/.config/terminal-a-medida/seleccion.env"
if [ -f "$state" ]; then
    kv seleccion_anterior "$state"
fi
backups="$HOME/.local/state/terminal-a-medida/backups"
if [ -d "$backups" ]; then
    kv respaldos "$(ls -1 "$backups" 2>/dev/null | wc -l | tr -d ' ')"
fi
exit 0
