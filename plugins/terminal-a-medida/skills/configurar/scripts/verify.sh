#!/usr/bin/env bash
# verify.sh — comprueba que lo aplicado funciona, sin confiar en que "debería".
#
# Uso: verify.sh
# Lee ~/.config/terminal-a-medida/seleccion.env y comprueba:
#   1. que cada archivo generado parsea con su propio intérprete;
#   2. que cada herramienta elegida responde (o avisa de cuál falta);
#   3. cuánto tarda en arrancar la shell interactiva, para que lo veas.
# Compatible con bash 3.2 (macOS).
set -u

cfg="$HOME/.config/terminal-a-medida"
sel="$cfg/seleccion.env"
[ -r "$sel" ] || { echo "verify: no hay selección aplicada ($sel)" >&2; exit 2; }

get() { sed -n "s/^$1=\"\{0,1\}\([^\"]*\)\"\{0,1\}$/\1/p" "$sel"; }
shell_choice="$(get SHELL_CHOICE)"; prompt="$(get PROMPT)"
tools="$(get TOOLS)"; extras="$(get EXTRAS)"
fail=0
ok()  { printf '  ok     %s\n' "$1"; }
bad() { printf '  FALLA  %s\n' "$1"; fail=1; }
warn(){ printf '  aviso  %s\n' "$1"; }

echo "Sintaxis"
case "$shell_choice" in
    zsh)  zsh -n "$cfg/init.zsh" 2>/dev/null && ok "init.zsh" || bad "init.zsh no parsea" ;;
    bash) bash -n "$cfg/init.bash" 2>/dev/null && ok "init.bash" || bad "init.bash no parsea" ;;
    fish) f="$HOME/.config/fish/conf.d/terminal-a-medida.fish"
          fish -n "$f" 2>/dev/null && ok "terminal-a-medida.fish" || bad "terminal-a-medida.fish no parsea" ;;
esac
if [ -f "$cfg/tmux.conf" ] && command -v tmux >/dev/null 2>&1; then
    sock="tam-verify-$$"
    if tmux -L "$sock" -f /dev/null new-session -d \; source-file "$cfg/tmux.conf" \; kill-server 2>/dev/null; then
        ok "tmux.conf"
    else
        tmux -L "$sock" kill-server 2>/dev/null
        bad "tmux.conf no carga"
    fi
fi
if [ "$prompt" = "starship" ] && command -v starship >/dev/null 2>&1; then
    if STARSHIP_CONFIG="$cfg/starship.toml" starship prompt >/dev/null 2>&1; then ok "starship.toml"
    else bad "starship no renderiza con starship.toml"; fi
fi

echo "Herramientas"
check() { # nombre binarios...
    local name="$1"; shift
    for b in "$@"; do
        if command -v "$b" >/dev/null 2>&1; then ok "$name ($b)"; return; fi
    done
    warn "$name no está instalado: su parte de la configuración queda inactiva, sin errores"
}
for t in $tools $extras; do
    case "$t" in
        ripgrep) check ripgrep rg ;;
        fd)      check fd fd fdfind ;;
        bat)     check bat bat batcat ;;
        *)       check "$t" "$t" ;;
    esac
done
[ "$prompt" = "starship" ] && check starship starship

echo "Arranque de $shell_choice interactiva (3 corridas, segundos)"
if command -v "$shell_choice" >/dev/null 2>&1; then
    TIMEFORMAT='%R'
    for _ in 1 2 3; do
        t="$( { time "$shell_choice" -i -c exit </dev/null >/dev/null 2>&1; } 2>&1 )"
        printf '  %s\n' "$t"
    done
else
    warn "$shell_choice no está instalada todavía"
fi

[ $fail -eq 0 ] && echo "Todo en orden." || echo "Hay fallas: revisa las líneas FALLA."
exit $fail
