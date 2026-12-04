#!/usr/bin/env bash
# packages.sh — calcula qué falta instalar y con qué comando. No instala nada.
#
# Uso: packages.sh <gestor> <herramienta>...
#   gestor: brew | apt | dnf | pacman | zypper (lo da detect.sh)
#   herramientas: zsh fish starship fzf zoxide ripgrep fd eza bat delta tmux nvim
#
# Salida, una línea por herramienta:
#   OK <herramienta> <binario encontrado>
#   FALTA <herramienta> <paquete>
#   NO_DISPONIBLE <herramienta> <paquete>   (tu gestor no lo tiene: ver alternativas.md)
# y al final, si hay algo que instalar:
#   COMANDO <comando completo>
# Compatible con bash 3.2 (macOS).
set -u

[ $# -ge 2 ] || { echo "uso: packages.sh <gestor> <herramienta>..." >&2; exit 2; }
pm="$1"; shift

bins_of() {
    case "$1" in
        ripgrep) echo "rg" ;;
        fd)      echo "fd fdfind" ;;
        bat)     echo "bat batcat" ;;
        *)       echo "$1" ;;
    esac
}

pkg_of() { # gestor herramienta
    case "$2" in
        fd)    [ "$1" = "apt" ] || [ "$1" = "dnf" ] && echo "fd-find" || echo "fd" ;;
        delta) echo "git-delta" ;;
        nvim)  echo "neovim" ;;
        *)     echo "$2" ;;
    esac
}

available() { # gestor paquete
    case "$1" in
        apt)
            c="$(apt-cache policy "$2" 2>/dev/null | awk '/Candidate:/ {print $2}')"
            [ -n "$c" ] && [ "$c" != "(none)" ] ;;
        brew)   brew info --formula "$2" >/dev/null 2>&1 ;;
        dnf)    dnf -q info "$2" >/dev/null 2>&1 ;;
        pacman) pacman -Si "$2" >/dev/null 2>&1 ;;
        zypper) zypper -q info "$2" 2>/dev/null | grep -q '^Name' ;;
        *)      return 1 ;;
    esac
}

missing=""
for tool in "$@"; do
    found=""
    for b in $(bins_of "$tool"); do
        if p="$(command -v "$b" 2>/dev/null)"; then found="$p"; break; fi
    done
    if [ -n "$found" ]; then
        echo "OK $tool $found"; continue
    fi
    pkg="$(pkg_of "$pm" "$tool")"
    if available "$pm" "$pkg"; then
        echo "FALTA $tool $pkg"
        missing="$missing $pkg"
    else
        echo "NO_DISPONIBLE $tool $pkg"
    fi
done

[ -n "$missing" ] || exit 0

sudo="sudo "
[ "$(id -u)" = "0" ] && sudo=""
case "$pm" in
    brew)   echo "COMANDO brew install$missing" ;;
    apt)    echo "COMANDO ${sudo}apt-get install -y$missing" ;;
    dnf)    echo "COMANDO ${sudo}dnf install -y$missing" ;;
    pacman) echo "COMANDO ${sudo}pacman -S --needed$missing" ;;
    zypper) echo "COMANDO ${sudo}zypper install$missing" ;;
esac
exit 0
