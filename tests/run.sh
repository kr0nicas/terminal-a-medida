#!/usr/bin/env bash
# Pruebas de extremo a extremo sobre un $HOME falso. No toca tu $HOME real.
# Uso: tests/run.sh
set -u

here="$(cd "$(dirname "$0")/.." && pwd)"
B="${BASH_BIN:-bash}"
S="$here/plugins/terminal-a-medida/skills/configurar/scripts"
pass=0; failn=0
t_ok()   { pass=$((pass + 1)); printf '  ok    %s\n' "$1"; }
t_fail() { failn=$((failn + 1)); printf '  FALLA %s\n' "$1"; }
check()  { if eval "$2"; then t_ok "$1"; else t_fail "$1"; fi; }

new_home() {
    HOME="$(mktemp -d)"; export HOME
    git config --file "$HOME/.gitconfig" user.name "Prueba"
}

sel() { # shell prompt theme nerd tools extras aliases
    f="$(mktemp)"
    printf 'SHELL_CHOICE=%s\nPROMPT=%s\nTHEME=%s\nNERD_FONT=%s\nTOOLS="%s"\nEXTRAS="%s"\nALIASES=%s\n' \
        "$1" "$2" "$3" "$4" "$5" "$6" "$7" >"$f"
    echo "$f"
}

ALL_TOOLS="fzf zoxide ripgrep fd eza bat delta"

echo "1. render: cada combinación genera archivos que parsean"
for sh in zsh bash fish; do
    for pr in starship simple keep; do
        for th in catppuccin tokyonight gruvbox nord; do
            out="$(mktemp -d)"
            "$B" "$S/render.sh" "$(sel "$sh" "$pr" "$th" yes "$ALL_TOOLS" "tmux nvim" yes)" "$out" >/dev/null || { t_fail "render $sh/$pr/$th"; continue; }
            if command -v "$sh" >/dev/null 2>&1; then
                "$sh" -n "$out/init.$sh" 2>/dev/null || t_fail "sintaxis $sh/$pr/$th"
            fi
        done
    done
    t_ok "render y sintaxis para $sh (12 combinaciones)"
done

echo "2. render: rechaza valores fuera de la lista"
bad="$(mktemp)"; printf 'SHELL_CHOICE=zsh;rm -rf ~\n' >"$bad"
check "rechaza inyección en SHELL_CHOICE" "! '$B' '$S/render.sh' '$bad' '$(mktemp -d)' 2>/dev/null"
printf 'SHELL_CHOICE=zsh\nTOOLS="fzf htop"\n' >"$bad"
check "rechaza herramienta desconocida" "! '$B' '$S/render.sh' '$bad' '$(mktemp -d)' 2>/dev/null"
printf 'SHELL_CHOICE=zsh\nPATH=/tmp\n' >"$bad"
check "rechaza claves desconocidas" "! '$B' '$S/render.sh' '$bad' '$(mktemp -d)' 2>/dev/null"

echo "3. apply: simulacro, aplicación, idempotencia y respeto a lo existente"
new_home
printf 'export EDITOR=vim\nalias k=kubectl\n' >"$HOME/.zshrc"
cp "$HOME/.zshrc" "$HOME/zshrc.original"
mkdir -p "$HOME/.config/nvim"; printf -- '-- mío\n' >"$HOME/.config/nvim/init.lua"
printf 'set -g prefix C-a\n' >"$HOME/.tmux.conf"
cp "$HOME/.gitconfig" "$HOME/gitconfig.original"
out="$(mktemp -d)"
"$B" "$S/render.sh" "$(sel zsh starship nord no "$ALL_TOOLS" "tmux nvim" yes)" "$out" >/dev/null
"$B" "$S/apply.sh" "$out" >/dev/null
check "el simulacro no escribe nada" "cmp -s '$HOME/.zshrc' '$HOME/zshrc.original' && [ ! -d '$HOME/.config/terminal-a-medida' ]"
"$B" "$S/apply.sh" "$out" --yes >/dev/null
check "el .zshrc conserva lo tuyo" "grep -q 'alias k=kubectl' '$HOME/.zshrc'"
check "el .zshrc tiene un solo bloque" "[ \"\$(grep -c '>>> terminal-a-medida >>>' '$HOME/.zshrc')\" = 1 ]"
check "no pisa un init.lua existente" "grep -q 'mío' '$HOME/.config/nvim/init.lua'"
check "tmux conserva tu prefix" "grep -q 'prefix C-a' '$HOME/.tmux.conf'"
check "delta queda incluido en .gitconfig" "git config --file '$HOME/.gitconfig' --get-all include.path | grep -q delta.gitconfig"
check "hay un respaldo con manifest" "ls '$HOME'/.local/state/terminal-a-medida/backups/*/manifest.tsv >/dev/null 2>&1"
second="$("$B" "$S/apply.sh" "$out" --yes)"
case "$second" in *"Nada que cambiar"*) t_ok "la segunda ejecución no cambia nada" ;; *) t_fail "la segunda ejecución no cambia nada" ;; esac
check "y no deja un respaldo vacío" "[ \"\$(ls '$HOME/.local/state/terminal-a-medida/backups' | wc -l | tr -d ' ')\" = 1 ]"
if command -v zsh >/dev/null 2>&1; then
    # Con una pseudo-terminal, como al abrir una pestaña de verdad. La sintaxis
    # de script(1) cambia entre util-linux y BSD/macOS. Se compara contra un
    # arranque con un .zshrc vacío: lo que imprima el sistema (el compinit
    # global de Ubuntu, el ^D de macOS) aparece en los dos y no cuenta.
    zsh_boot() { # home
        if script -qc true /dev/null >/dev/null 2>&1; then
            HOME="$1" script -qc 'zsh -i -c exit' /dev/null </dev/null 2>&1
        else
            HOME="$1" script -q /dev/null zsh -i -c exit </dev/null 2>&1
        fi | tr -d '\r' | sed 's/\^D//g; /^[[:space:]]*$/d'
    }
    # El compinit global de Ubuntu pregunta por directorios "inseguros" del
    # runner y su salida se mezcla con la de script(1): fuera de la prueba.
    printf 'skip_global_compinit=1\n' >>"$HOME/.zshenv"
    base_home="$(mktemp -d)"; : >"$base_home/.zshrc"; cp "$HOME/.zshenv" "$base_home/"
    zbase="$(zsh_boot "$base_home")"
    zout="$(zsh_boot "$HOME")"
    [ "$zout" = "$zbase" ] && zout=""
    if [ -z "$zout" ]; then t_ok "zsh interactiva arranca sin errores"
    else t_fail "zsh interactiva arranca sin errores"; printf '%s\n' "$zout" | sed 's/^/        /'; fi
fi

echo "4. symlinks: un .zshrc enlazado a tu repo de dotfiles sigue enlazado"
new_home
mkdir -p "$HOME/dotfiles"; printf 'alias g=git\n' >"$HOME/dotfiles/zshrc"
ln -s "$HOME/dotfiles/zshrc" "$HOME/.zshrc"
out="$(mktemp -d)"
"$B" "$S/render.sh" "$(sel zsh simple gruvbox no "fzf" "" no)" "$out" >/dev/null
"$B" "$S/apply.sh" "$out" --yes >/dev/null
check ".zshrc sigue siendo symlink" "[ -L '$HOME/.zshrc' ]"
check "el bloque quedó en el archivo del repo" "grep -q 'terminal-a-medida' '$HOME/dotfiles/zshrc'"

echo "5. restore --all: vuelve exactamente al estado original"
new_home
printf 'export EDITOR=vim\n' >"$HOME/.zshrc"; cp "$HOME/.zshrc" "$HOME/zshrc.original"
cp "$HOME/.gitconfig" "$HOME/gitconfig.original"
out1="$(mktemp -d)"; out2="$(mktemp -d)"
"$B" "$S/render.sh" "$(sel zsh starship nord no "fzf" "" no)" "$out1" >/dev/null
"$B" "$S/apply.sh" "$out1" --yes >/dev/null
sleep 1
"$B" "$S/render.sh" "$(sel zsh simple tokyonight no "fzf delta" "tmux" yes)" "$out2" >/dev/null
"$B" "$S/apply.sh" "$out2" --yes >/dev/null
"$B" "$S/restore.sh" --all --yes >/dev/null
check ".zshrc idéntico al original" "cmp -s '$HOME/.zshrc' '$HOME/zshrc.original'"
check ".gitconfig idéntico al original" "cmp -s '$HOME/.gitconfig' '$HOME/gitconfig.original'"
check "no queda .tmux.conf creado por la skill" "[ ! -e '$HOME/.tmux.conf' ]"
check "no queda init.zsh" "[ ! -e '$HOME/.config/terminal-a-medida/init.zsh' ]"

echo "6. fish usa conf.d y no toca config.fish"
new_home
mkdir -p "$HOME/.config/fish"; printf 'set -g x 1\n' >"$HOME/.config/fish/config.fish"
cp "$HOME/.config/fish/config.fish" "$HOME/config.fish.original"
out="$(mktemp -d)"
"$B" "$S/render.sh" "$(sel fish simple catppuccin yes "fzf zoxide eza" "" yes)" "$out" >/dev/null
"$B" "$S/apply.sh" "$out" --yes >/dev/null
check "config.fish intacto" "cmp -s '$HOME/.config/fish/config.fish' '$HOME/config.fish.original'"
check "conf.d/terminal-a-medida.fish existe" "[ -f '$HOME/.config/fish/conf.d/terminal-a-medida.fish' ]"

echo "7. detect y verify corren sin errores"
check "detect.sh termina bien" "'$B' '$S/detect.sh' >/dev/null"
new_home
out="$(mktemp -d)"
"$B" "$S/render.sh" "$(sel bash simple nord no "fzf bat" "tmux" yes)" "$out" >/dev/null
"$B" "$S/apply.sh" "$out" --yes >/dev/null
check "verify.sh pasa" "'$B' '$S/verify.sh' >/dev/null"

echo
echo "Resultado: $pass ok, $failn fallas"
[ $failn -eq 0 ]
