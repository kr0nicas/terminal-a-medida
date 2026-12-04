#!/usr/bin/env bash
# restore.sh — deshace lo que hizo apply.sh a partir de sus respaldos.
#
# Uso: restore.sh --list                 # lista los respaldos
#      restore.sh <fecha|latest> [--yes] # deshace una ejecución
#      restore.sh --all [--yes]          # deshace todas, de la más nueva a la
#                                        # más vieja: vuelve al estado original
# Sin --yes es un simulacro. Compatible con bash 3.2 (macOS).
set -eu

root="$HOME/.local/state/terminal-a-medida/backups"
die() { printf 'restore: %s\n' "$1" >&2; exit 2; }

[ -d "$root" ] || die "no hay respaldos en $root"
list() { ls -1 "$root" | sort; }

[ $# -ge 1 ] || die "uso: restore.sh --list | <fecha|latest> [--yes] | --all [--yes]"
apply=0; [ "${2:-}" = "--yes" ] && apply=1

case "$1" in
    --list)
        for d in $(list); do
            printf '%s  (%s archivos)\n' "$d" "$(wc -l <"$root/$d/manifest.tsv" | tr -d ' ')"
        done
        exit 0 ;;
    --all)  stamps="$(list | sort -r)" ;;
    latest) stamps="$(list | tail -n1)" ;;
    *)      [ -d "$root/$1" ] || die "no existe el respaldo $1"; stamps="$1" ;;
esac
[ -n "$stamps" ] || die "no hay respaldos"
[ $apply -eq 1 ] || printf 'SIMULACRO: no se escribe nada. Repite con --yes para restaurar.\n'

for s in $stamps; do
    printf 'Respaldo %s\n' "$s"
    while IFS="$(printf '\t')" read -r action rel; do
        [ -n "$action" ] || continue
        abs="$HOME/$rel"
        case "$action" in
            modified)
                printf '  <  ~/%s vuelve a su versión anterior\n' "$rel"
                # cat > conserva el symlink si ~/.zshrc apunta a tu repo de dotfiles.
                [ $apply -eq 1 ] && cat "$root/$s/files/$rel" >"$abs"
                ;;
            created)
                printf '  x  ~/%s se elimina (lo creó la skill)\n' "$rel"
                [ $apply -eq 1 ] && rm -f "$abs"
                ;;
        esac
    done <"$root/$s/manifest.tsv"
done
[ $apply -eq 1 ] && printf 'Restaurado. Los respaldos se conservan en %s\n' "$root"
exit 0
