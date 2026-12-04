#!/usr/bin/env bash
# apply.sh — aplica lo que generó render.sh, con respaldo previo.
#
# Uso: apply.sh <directorio_render>          # simulacro: solo muestra el plan
#      apply.sh <directorio_render> --yes    # aplica
#
# Reglas que no se negocian:
#   - Nada se escribe sin respaldo: cada archivo que existe se copia antes a
#     ~/.local/state/terminal-a-medida/backups/<fecha>/ y queda en manifest.tsv.
#   - En tus archivos (.zshrc, .bashrc, .tmux.conf) solo se escribe un bloque
#     marcado de 3 líneas. Todo lo demás vive en ~/.config/terminal-a-medida/.
#   - Si tu archivo es un symlink (por ejemplo, a tu repo de dotfiles), se
#     escribe a través del symlink: el enlace no se rompe.
#   - Ejecutarlo dos veces seguidas no cambia nada la segunda vez.
# Compatible con bash 3.2 (macOS).
set -eu

die() { printf 'apply: %s\n' "$1" >&2; exit 2; }

[ $# -ge 1 ] || die "uso: apply.sh <directorio_render> [--yes]"
src="$1"; apply=0
[ "${2:-}" = "--yes" ] && apply=1
[ -r "$src/targets.tsv" ] || die "no encuentro $src/targets.tsv (¿corriste render.sh?)"

BEGIN_MARK="# >>> terminal-a-medida >>>"
END_MARK="# <<< terminal-a-medida <<<"
# Un nombre por ejecución, aunque dos caigan en el mismo segundo: un respaldo
# nunca se reutiliza ni se trunca.
stamp="$(date +%Y%m%d-%H%M%S)"
broot="$HOME/.local/state/terminal-a-medida/backups"
n=1
while [ -e "$broot/$stamp" ]; do n=$((n + 1)); stamp="$(date +%Y%m%d-%H%M%S)-$n"; done
bdir="$broot/$stamp"
changes=0

say() { printf '%s\n' "$1"; }

backup() { # ruta relativa a $HOME
    local rel="$1" abs="$HOME/$1"
    mkdir -p "$bdir/files/$(dirname "$rel")"
    if [ -e "$abs" ]; then
        cp "$abs" "$bdir/files/$rel"          # copia el contenido, también tras un symlink
        printf 'modified\t%s\n' "$rel" >>"$bdir/manifest.tsv"
    else
        printf 'created\t%s\n' "$rel" >>"$bdir/manifest.tsv"
    fi
}

write_through() { # contenido_tmp ruta_abs — conserva symlinks y permisos
    mkdir -p "$(dirname "$2")"
    cat "$1" >"$2"
}

state_of() { [ -e "$HOME/$1" ] && printf 'modificar' || printf 'crear'; }

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

if [ $apply -eq 1 ]; then
    mkdir -p "$bdir"
    : >"$bdir/manifest.tsv"
else
    say "SIMULACRO: no se escribe nada. Repite con --yes para aplicar."
fi

while IFS="$(printf '\t')" read -r kind a dest; do
    [ -n "$kind" ] || continue
    abs="$HOME/$dest"
    case "$kind" in
        file)
            if [ -f "$abs" ] && cmp -s "$src/$a" "$abs"; then
                say "  =  ~/$dest (sin cambios)"; continue
            fi
            say "  +  ~/$dest ($(state_of "$dest"))"
            if [ $apply -eq 1 ]; then backup "$dest"; write_through "$src/$a" "$abs"; fi
            changes=$((changes + 1))
            ;;
        block)
            new="$tmp/block.new"
            if [ -f "$abs" ]; then
                awk -v b="$BEGIN_MARK" -v e="$END_MARK" '
                    $0 == b {skip=1; next}
                    $0 == e {skip=0; next}
                    !skip {print}' "$abs" >"$new"
                # Quita líneas en blanco finales para que el bloque no las acumule.
                awk '{lines[NR]=$0} END {n=NR; while (n>0 && lines[n]=="") n--; for (i=1;i<=n;i++) print lines[i]}' "$new" >"$new.2"
                mv "$new.2" "$new"
                [ -s "$new" ] && printf '\n' >>"$new"
            else
                : >"$new"
            fi
            printf '%s\n%s\n%s\n' "$BEGIN_MARK" "$a" "$END_MARK" >>"$new"
            if [ -f "$abs" ] && cmp -s "$new" "$abs"; then
                say "  =  ~/$dest (bloque al día)"; continue
            fi
            note=""; [ -L "$abs" ] && note=", es un symlink a $(readlink "$abs"): se escribe a través de él"
            say "  ~  ~/$dest: bloque terminal-a-medida ($(state_of "$dest")$note)"
            if [ $apply -eq 1 ]; then backup "$dest"; write_through "$new" "$abs"; fi
            changes=$((changes + 1))
            ;;
        create)
            dir="$(dirname "$abs")"
            if [ -e "$abs" ] || [ -e "$dir/init.vim" ]; then
                say "  -  ~/$dest: ya tienes configuración propia, no se toca"; continue
            fi
            say "  +  ~/$dest (crear; desde aquí es tuyo)"
            if [ $apply -eq 1 ]; then backup "$dest"; write_through "$src/$a" "$abs"; fi
            changes=$((changes + 1))
            ;;
        gitinclude)
            if git config --file "$abs" --get-all include.path 2>/dev/null | grep -qxF "$a"; then
                say "  =  ~/$dest (include de delta ya presente)"; continue
            fi
            say "  ~  ~/$dest: añadir include.path = $a ($(state_of "$dest"))"
            if [ $apply -eq 1 ]; then backup "$dest"; git config --file "$abs" --add include.path "$a"; fi
            changes=$((changes + 1))
            ;;
        *) die "tipo desconocido en targets.tsv: $kind" ;;
    esac
done <"$src/targets.tsv"

if [ $apply -eq 1 ]; then
    if [ $changes -eq 0 ]; then
        rm -rf "$bdir"
        say "Nada que cambiar: todo estaba al día."
    else
        say "Aplicado: $changes cambios. Respaldo en $bdir"
        say "Para deshacer: restore.sh $stamp --yes"
    fi
else
    say "Cambios previstos: $changes"
fi
