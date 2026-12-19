#!/usr/bin/env bash
# Run as the target user. Only install.sh supplies a backup path and replaces files.
set -euo pipefail
cd "$(dirname "$0")"
kde=$1
backup=${2:-}
config_only=${3:-no}

# A link anywhere in the path can lead into the user's dotfiles, even when
# the destination itself does not exist. This also covers shared wallpapers.
linked() {
    local path=$1
    while [ "$path" != "$HOME" ]; do
        [ ! -L "$path" ] || return 0
        path=${path%/*}
    done
    return 1
}

while IFS= read -r -d '' f; do
    rel=${f#*/}  # home/… or kde/…
    dst="$HOME/$rel"
    linked "$dst" && continue
    if [ -e "$dst" ]; then
        [ -n "$backup" ] || continue
        if ! cmp -s "$f" "$dst"; then
            mkdir -p "$backup/$(dirname "$rel")"
            mv "$dst" "$backup/$rel"
        fi
    fi
    install -D -m "$(stat -c %a "$f")" "$f" "$dst"
    [ -n "$backup" ] || echo "New: $rel"
done < <(find home -type f -print0
         if [ "$kde" = yes ]; then
             if [ "$config_only" = yes ]; then
                 printf '%s\0' kde/.config/plasma-workspace/env/yunagi.sh
             else
                 find kde -path kde/panel -prune -o -type f -print0
             fi
         fi)
