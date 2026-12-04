#!/usr/bin/env bash
# render.sh — genera la configuración a partir de una selección.
#
# Uso: render.sh <seleccion.env> <directorio_salida>
#
# Lee la selección SIN ejecutarla (no hace `source`): cada clave se valida
# contra una lista cerrada de valores. Escribe en el directorio de salida solo
# los archivos de lo que se eligió, más targets.tsv, que le dice a apply.sh
# dónde va cada cosa. No toca $HOME. Compatible con bash 3.2 (macOS).
set -eu

die() { printf 'render: %s\n' "$1" >&2; exit 2; }

[ $# -eq 2 ] || die "uso: render.sh <seleccion.env> <directorio_salida>"
sel="$1"; out="$2"
[ -r "$sel" ] || die "no puedo leer $sel"
mkdir -p "$out"

# --- Leer y validar la selección ---------------------------------------------------
SHELL_CHOICE=""; PROMPT="keep"; THEME="catppuccin"; NERD_FONT="no"
TOOLS=""; EXTRAS=""; ALIASES="no"

while IFS= read -r line || [ -n "$line" ]; do
    case "$line" in ''|'#'*) continue ;; esac
    key="${line%%=*}"; val="${line#*=}"
    val="${val#\"}"; val="${val%\"}"
    case "$key" in
        SHELL_CHOICE|PROMPT|THEME|NERD_FONT|TOOLS|EXTRAS|ALIASES) ;;
        *) die "clave desconocida: $key" ;;
    esac
    case "$val" in *[!a-z0-9\ ]*) die "valor no permitido en $key: $val" ;; esac
    eval "$key=\$val"   # seguro: key viene de la lista cerrada y val está filtrado
done <"$sel"

one_of() { # valor permitido...
    local v="$1"; shift
    for a in "$@"; do [ "$v" = "$a" ] && return 0; done
    return 1
}
one_of "$SHELL_CHOICE" zsh bash fish || die "SHELL_CHOICE debe ser zsh, bash o fish"
one_of "$PROMPT" starship simple keep || die "PROMPT debe ser starship, simple o keep"
one_of "$THEME" catppuccin tokyonight gruvbox nord || die "THEME no soportado: $THEME"
one_of "$NERD_FONT" yes no || die "NERD_FONT debe ser yes o no"
one_of "$ALIASES" yes no || die "ALIASES debe ser yes o no"
for t in $TOOLS; do one_of "$t" fzf zoxide ripgrep fd eza bat delta || die "herramienta no soportada: $t"; done
for e in $EXTRAS; do one_of "$e" tmux nvim || die "extra no soportado: $e"; done

has_tool()  { case " $TOOLS "  in *" $1 "*) return 0 ;; esac; return 1; }
has_extra() { case " $EXTRAS " in *" $1 "*) return 0 ;; esac; return 1; }

# --- Paleta ---------------------------------------------------------------------------
case "$THEME" in
    catppuccin) C_BG=1e1e2e C_FG=cdd6f4 C_SURFACE=313244 C_MUTED=6c7086 C_BLUE=89b4fa
                C_GREEN=a6e3a1 C_RED=f38ba8 C_YELLOW=f9e2af C_ACCENT=cba6f7 BAT_THEME_NAME=ansi
                NVIM_SCHEME=catppuccin ;;
    tokyonight) C_BG=1a1b26 C_FG=c0caf5 C_SURFACE=292e42 C_MUTED=565f89 C_BLUE=7aa2f7
                C_GREEN=9ece6a C_RED=f7768e C_YELLOW=e0af68 C_ACCENT=bb9af7 BAT_THEME_NAME=ansi
                NVIM_SCHEME=tokyonight ;;
    gruvbox)    C_BG=282828 C_FG=ebdbb2 C_SURFACE=3c3836 C_MUTED=928374 C_BLUE=83a598
                C_GREEN=b8bb26 C_RED=fb4934 C_YELLOW=fabd2f C_ACCENT=d3869b BAT_THEME_NAME=gruvbox-dark
                NVIM_SCHEME=gruvbox ;;
    nord)       C_BG=2e3440 C_FG=d8dee9 C_SURFACE=3b4252 C_MUTED=4c566a C_BLUE=81a1c1
                C_GREEN=a3be8c C_RED=bf616a C_YELLOW=ebcb8b C_ACCENT=b48ead BAT_THEME_NAME=Nord
                NVIM_SCHEME=nord ;;
esac

rgb() { printf '%d;%d;%d' "$((16#${1:0:2}))" "$((16#${1:2:2}))" "$((16#${1:4:2}))"; }

FZF_COLORS="--color=bg+:#$C_SURFACE,fg:#$C_FG,fg+:#$C_FG,hl:#$C_ACCENT,hl+:#$C_ACCENT,info:#$C_MUTED,prompt:#$C_BLUE,pointer:#$C_RED,marker:#$C_GREEN,spinner:#$C_YELLOW,header:#$C_MUTED,border:#$C_MUTED"

# Glifos Nerd Font como bytes UTF-8, para no depender del editor de quien lee esto.
if [ "$NERD_FONT" = "yes" ]; then
    G_BRANCH="$(printf '\xee\x82\xa0') "; G_PY="$(printf '\xee\x9c\xbc') "; G_NODE="$(printf '\xee\x9c\x98') "
    EZA_ICONS=" --icons"
else
    G_BRANCH="git:"; G_PY="py "; G_NODE="node "
    EZA_ICONS=""
fi

# shellcheck disable=SC2016  # $HOME se expande en la shell del usuario, no aquí.
CFG='$HOME/.config/terminal-a-medida'
: >"$out/targets.tsv"
target() { printf '%s\t%s\t%s\n' "$1" "$2" "$3" >>"$out/targets.tsv"; }

# --- Init de la shell -----------------------------------------------------------------
gen_posix_init() { # zsh | bash
    local sh="$1"
    cat <<EOF
# Generado por terminal-a-medida. No lo edites a mano: se regenera en cada
# ejecución. Tus cambios van en tu propio rc, fuera del bloque marcado.
# Tema: $THEME · Herramientas: ${TOOLS:-ninguna} · Prompt: $PROMPT

EOF
    if has_tool bat; then
        cat <<EOF
# bat: en Debian/Ubuntu el binario se llama batcat.
if ! command -v bat >/dev/null 2>&1 && command -v batcat >/dev/null 2>&1; then
  alias bat=batcat
fi
export BAT_THEME="$BAT_THEME_NAME"

EOF
    fi
    if has_tool fd; then
        cat <<'EOF'
# fd: en Debian/Ubuntu el binario se llama fdfind.
if ! command -v fd >/dev/null 2>&1 && command -v fdfind >/dev/null 2>&1; then
  alias fd=fdfind
fi

EOF
    fi
    if has_tool fzf; then
        printf '# fzf: colores del tema y atajos (Ctrl-R historial, Ctrl-T archivos, Alt-C carpetas).\n'
        printf 'export FZF_DEFAULT_OPTS="--height 40%% --layout=reverse --border %s"\n' "$FZF_COLORS"
        if has_tool fd; then
            cat <<'EOF'
_tam_fd="$(command -v fd 2>/dev/null || command -v fdfind 2>/dev/null || true)"
if [ -n "$_tam_fd" ]; then
  export FZF_DEFAULT_COMMAND="$_tam_fd --type f --hidden --exclude .git"
  export FZF_CTRL_T_COMMAND="$FZF_DEFAULT_COMMAND"
fi
unset _tam_fd
EOF
        fi
        # Los atajos de fzf necesitan el editor de línea: sin terminal (zsh -i -c
        # desde un script, un CI) solo producirían errores.
        if [ "$sh" = "zsh" ]; then guard='[[ -o zle ]]'; else guard='[[ $- == *i* ]]'; fi
        cat <<EOF
if command -v fzf >/dev/null 2>&1 && $guard; then
  # fzf >= 0.48 trae la integración dentro del binario; versiones anteriores
  # (Ubuntu 24.04 trae 0.44) la instalan como archivos sueltos del paquete.
  if _tam_fzf="\$(fzf --$sh 2>/dev/null)"; then
    eval "\$_tam_fzf"
  else
    for _tam_f in /usr/share/doc/fzf/examples/key-bindings.$sh \\
                  /usr/share/doc/fzf/examples/completion.$sh \\
                  /usr/share/fzf/key-bindings.$sh /usr/share/fzf/completion.$sh \\
                  /usr/share/fzf/shell/key-bindings.$sh; do
      [ -r "\$_tam_f" ] && . "\$_tam_f"
    done
    unset _tam_f
  fi
  unset _tam_fzf
fi

EOF
    fi
    if has_tool zoxide; then
        cat <<EOF
# zoxide: 'z proyecto' salta a la carpeta más usada que coincida.
if command -v zoxide >/dev/null 2>&1; then
  eval "\$(zoxide init $sh)"
fi

EOF
    fi
    if [ "$ALIASES" = "yes" ]; then
        printf '# Atajos elegidos.\n'
        if has_tool eza; then
            cat <<EOF
if command -v eza >/dev/null 2>&1; then
  alias ls='eza --group-directories-first$EZA_ICONS'
  alias ll='eza -l --git --group-directories-first$EZA_ICONS'
  alias la='eza -la --git --group-directories-first$EZA_ICONS'
  alias lt='eza --tree --level=2$EZA_ICONS'
fi
EOF
        fi
        if has_tool bat; then
            cat <<'EOF'
if command -v bat >/dev/null 2>&1 || command -v batcat >/dev/null 2>&1; then
  alias cat='bat --paging=never --style=plain'
fi
EOF
        fi
        cat <<'EOF'
alias ..='cd ..'
alias ...='cd ../..'
alias gs='git status -sb'
alias gd='git diff'
alias gl='git log --oneline --graph --decorate -20'
alias gco='git checkout'

EOF
    fi
    case "$PROMPT" in
        starship)
            cat <<EOF
# Prompt: starship, con la configuración de esta herramienta (no toca la tuya).
if command -v starship >/dev/null 2>&1; then
  export STARSHIP_CONFIG="$CFG/starship.toml"
  eval "\$(starship init $sh)"
fi
EOF
            ;;
        simple)
            if [ "$sh" = "zsh" ]; then
                cat <<EOF
# Prompt simple, sin dependencias: carpeta, rama y estado del último comando.
autoload -Uz vcs_info
_tam_vcs() { vcs_info; }
typeset -ga precmd_functions
precmd_functions+=(_tam_vcs)
zstyle ':vcs_info:git:*' formats ' $G_BRANCH%b'
setopt PROMPT_SUBST
PROMPT='%F{#$C_BLUE}%~%f%F{#$C_ACCENT}\${vcs_info_msg_0_}%f %(?.%F{#$C_GREEN}.%F{#$C_RED})❯%f '
EOF
            else
                cat <<EOF
# Prompt simple, sin dependencias: carpeta, rama y estado del último comando.
_tam_branch() {
  local b
  b="\$(git symbolic-ref --short HEAD 2>/dev/null)" || return 0
  printf ' $G_BRANCH%s' "\$b"
}
_tam_prompt() {
  local st=\$?
  local c="\\[\\e[38;2;$(rgb "$C_GREEN")m\\]"
  [ \$st -ne 0 ] && c="\\[\\e[38;2;$(rgb "$C_RED")m\\]"
  PS1="\\[\\e[38;2;$(rgb "$C_BLUE")m\\]\\w\\[\\e[38;2;$(rgb "$C_ACCENT")m\\]\$(_tam_branch)\\[\\e[0m\\] \${c}❯\\[\\e[0m\\] "
}
case ";\${PROMPT_COMMAND:-};" in
  *";_tam_prompt;"*) ;;
  *) PROMPT_COMMAND="_tam_prompt\${PROMPT_COMMAND:+;\$PROMPT_COMMAND}" ;;
esac
EOF
            fi
            ;;
        keep) printf '# Prompt: se mantiene el tuyo.\n' ;;
    esac
}

gen_fish_init() {
    cat <<EOF
# Generado por terminal-a-medida. No lo edites a mano: se regenera en cada
# ejecución. Lo que quieras añadir va en tu config.fish.
# Tema: $THEME · Herramientas: ${TOOLS:-ninguna} · Prompt: $PROMPT
status is-interactive; or exit

EOF
    if has_tool bat; then
        cat <<EOF
if not type -q bat; and type -q batcat
  alias bat batcat
end
set -gx BAT_THEME "$BAT_THEME_NAME"

EOF
    fi
    if has_tool fd; then
        cat <<'EOF'
if not type -q fd; and type -q fdfind
  alias fd fdfind
end

EOF
    fi
    if has_tool fzf; then
        printf 'set -gx FZF_DEFAULT_OPTS "--height 40%% --layout=reverse --border %s"\n' "$FZF_COLORS"
        if has_tool fd; then
            cat <<'EOF'
set -l _tam_fd (command -s fd; or command -s fdfind)
if test -n "$_tam_fd"
  set -gx FZF_DEFAULT_COMMAND "$_tam_fd --type f --hidden --exclude .git"
  set -gx FZF_CTRL_T_COMMAND $FZF_DEFAULT_COMMAND
end
EOF
        fi
        cat <<'EOF'
if type -q fzf
  # fzf >= 0.48 trae la integración; antes venía como función del paquete.
  if fzf --fish >/dev/null 2>&1
    fzf --fish | source
  else if functions -q fzf_key_bindings
    fzf_key_bindings
  end
end

EOF
    fi
    if has_tool zoxide; then
        cat <<'EOF'
if type -q zoxide
  zoxide init fish | source
end

EOF
    fi
    if [ "$ALIASES" = "yes" ]; then
        if has_tool eza; then
            cat <<EOF
if type -q eza
  alias ls 'eza --group-directories-first$EZA_ICONS'
  alias ll 'eza -l --git --group-directories-first$EZA_ICONS'
  alias la 'eza -la --git --group-directories-first$EZA_ICONS'
  alias lt 'eza --tree --level=2$EZA_ICONS'
end
EOF
        fi
        if has_tool bat; then
            cat <<'EOF'
if type -q bat; or type -q batcat
  alias cat 'bat --paging=never --style=plain'
end
EOF
        fi
        cat <<'EOF'
abbr -a gs 'git status -sb'
abbr -a gd 'git diff'
abbr -a gl 'git log --oneline --graph --decorate -20'
abbr -a gco 'git checkout'

EOF
    fi
    case "$PROMPT" in
        starship)
            cat <<'EOF'
if type -q starship
  set -gx STARSHIP_CONFIG "$HOME/.config/terminal-a-medida/starship.toml"
  starship init fish | source
end
EOF
            ;;
        simple)
            cat <<EOF
function fish_prompt
  set -l st \$status
  set_color $C_BLUE; echo -n (prompt_pwd)
  set_color $C_ACCENT; echo -n (fish_vcs_prompt ' $G_BRANCH%s')
  if test \$st -eq 0; set_color $C_GREEN; else; set_color $C_RED; end
  echo -n ' ❯ '
  set_color normal
end
EOF
            ;;
        keep) printf '# Prompt: se mantiene el tuyo.\n' ;;
    esac
}

case "$SHELL_CHOICE" in
    zsh)
        gen_posix_init zsh >"$out/init.zsh"
        target file init.zsh .config/terminal-a-medida/init.zsh
        target block "[ -r \"$CFG/init.zsh\" ] && . \"$CFG/init.zsh\"" .zshrc
        ;;
    bash)
        gen_posix_init bash >"$out/init.bash"
        target file init.bash .config/terminal-a-medida/init.bash
        # Terminal.app en macOS abre shells de login, que leen .bash_profile.
        rc=.bashrc; [ "$(uname -s)" = "Darwin" ] && rc=.bash_profile
        target block "[ -r \"$CFG/init.bash\" ] && . \"$CFG/init.bash\"" "$rc"
        ;;
    fish)
        # fish lee conf.d/ por su cuenta: no hace falta tocar config.fish.
        gen_fish_init >"$out/init.fish"
        target file init.fish .config/fish/conf.d/terminal-a-medida.fish
        ;;
esac

# --- Starship -------------------------------------------------------------------------
if [ "$PROMPT" = "starship" ]; then
    cat >"$out/starship.toml" <<EOF
# Generado por terminal-a-medida (tema $THEME). Tu ~/.config/starship.toml no se toca:
# este archivo se activa con STARSHIP_CONFIG desde el init de la shell.
"\$schema" = 'https://starship.rs/config-schema.json'
add_newline = true
format = "\$directory\$git_branch\$git_status\$python\$nodejs\$cmd_duration\$line_break\$character"
palette = "tam"

[palettes.tam]
blue = "#$C_BLUE"
green = "#$C_GREEN"
red = "#$C_RED"
yellow = "#$C_YELLOW"
accent = "#$C_ACCENT"
muted = "#$C_MUTED"

[directory]
style = "bold blue"
truncation_length = 3

[git_branch]
symbol = "$G_BRANCH"
style = "accent"
format = "[\$symbol\$branch](\$style) "

[git_status]
style = "red"

[python]
symbol = "$G_PY"
style = "yellow"
format = "[\$symbol(\$version)](\$style) "

[nodejs]
symbol = "$G_NODE"
style = "green"
format = "[\$symbol(\$version)](\$style) "

[cmd_duration]
min_time = 2000
style = "muted"
format = "[\$duration](\$style) "

[character]
success_symbol = "[❯](green)"
error_symbol = "[❯](red)"
EOF
    target file starship.toml .config/terminal-a-medida/starship.toml
fi

# --- tmux -----------------------------------------------------------------------------
if has_extra tmux; then
    cat >"$out/tmux.conf" <<EOF
# Generado por terminal-a-medida (tema $THEME).
set -g mouse on
set -g base-index 1
setw -g pane-base-index 1
set -g renumber-windows on
set -g history-limit 50000
set -sg escape-time 10
set -g default-terminal "tmux-256color"
set -ag terminal-overrides ",*:Tc"

# Los splits abren en la carpeta del panel actual.
bind '"' split-window -v -c "#{pane_current_path}"
bind % split-window -h -c "#{pane_current_path}"
bind r source-file ~/.tmux.conf \\; display-message "configuración recargada"

set -g status-style "bg=#$C_SURFACE,fg=#$C_FG"
set -g status-left "#[bg=#$C_BLUE,fg=#$C_BG,bold] #S #[default] "
set -g status-right "#[fg=#$C_MUTED]%H:%M "
setw -g window-status-current-style "bg=#$C_ACCENT,fg=#$C_BG,bold"
setw -g window-status-current-format " #I #W "
setw -g window-status-format " #I #W "
set -g pane-active-border-style "fg=#$C_BLUE"
set -g pane-border-style "fg=#$C_SURFACE"
set -g message-style "bg=#$C_SURFACE,fg=#$C_YELLOW"
EOF
    target file tmux.conf .config/terminal-a-medida/tmux.conf
    target block "if-shell \"test -r ~/.config/terminal-a-medida/tmux.conf\" \"source-file ~/.config/terminal-a-medida/tmux.conf\"" .tmux.conf
fi

# --- Neovim (solo si no tienes configuración propia) -------------------------------------
if has_extra nvim; then
    cat >"$out/nvim-init.lua" <<EOF
-- Generado por terminal-a-medida: opciones básicas, sin gestor de plugins.
-- Es tuyo desde ahora: edítalo sin miedo, la skill no vuelve a tocarlo.
local o = vim.opt
o.number = true
o.relativenumber = true
o.mouse = "a"
o.clipboard = "unnamedplus"
o.ignorecase = true
o.smartcase = true
o.expandtab = true
o.shiftwidth = 2
o.tabstop = 2
o.termguicolors = true
o.signcolumn = "yes"
o.undofile = true
o.scrolloff = 6
-- El tema $NVIM_SCHEME necesita su plugin; si no está, se queda el de Neovim.
pcall(vim.cmd.colorscheme, "$NVIM_SCHEME")
EOF
    target create nvim-init.lua .config/nvim/init.lua
fi

# --- delta ----------------------------------------------------------------------------
if has_tool delta; then
    cat >"$out/delta.gitconfig" <<EOF
# Generado por terminal-a-medida. Se incluye desde ~/.gitconfig con include.path.
[core]
    pager = delta
[interactive]
    diffFilter = delta --color-only
[delta]
    navigate = true
    line-numbers = true
    syntax-theme = $BAT_THEME_NAME
EOF
    target file delta.gitconfig .config/terminal-a-medida/delta.gitconfig
    # shellcheck disable=SC2088  # git expande ~ en include.path.
    target gitinclude "~/.config/terminal-a-medida/delta.gitconfig" .gitconfig
fi

# La selección normalizada viaja con el resto: permite repetir o ajustar.
{
    printf 'SHELL_CHOICE=%s\nPROMPT=%s\nTHEME=%s\nNERD_FONT=%s\n' "$SHELL_CHOICE" "$PROMPT" "$THEME" "$NERD_FONT"
    printf 'TOOLS="%s"\nEXTRAS="%s"\nALIASES=%s\n' "$TOOLS" "$EXTRAS" "$ALIASES"
} >"$out/seleccion.env"
target file seleccion.env .config/terminal-a-medida/seleccion.env

printf 'render: %s archivos en %s\n' "$(wc -l <"$out/targets.tsv" | tr -d ' ')" "$out"
