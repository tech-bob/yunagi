#!/usr/bin/env bash
# Shared media in /home/delat, run as root by install.sh and yunagi-update:
#   shared-media.sh USER...
# The group delat, /home/delat/yunagi/media/{backgrounds,pictures,videos} and
# /home/delat/screenshots, /home/delat/yunagi/themes (themes made with AI), Yunagi's
# backgrounds in backgrounds, and for each USER:
# membership in delat and ~/Pictures/wallpapers as a link to backgrounds. Pictures
# already in ~/Pictures/wallpapers are copied there if missing. The original
# folder stays private as ~/Pictures/wallpapers.old-DATE, including hidden files.
set -euo pipefail
cd "$(dirname "$(readlink -f "$0")")"

media=/home/delat/yunagi/media
groupadd -f delat
for d in /home/delat /home/delat/yunagi "$media" "$media/backgrounds" "$media/pictures" \
         "$media/videos" /home/delat/screenshots /home/delat/yunagi/themes /home/delat/yunagi/themes/backgrounds; do
    [ -d "$d" ] || install -d -m 2775 -o root -g delat "$d"
done
for f in home/Pictures/wallpapers/*; do
    [ -e "$media/backgrounds/${f##*/}" ] || install -m 664 -g delat "$f" "$media/backgrounds/"
done

for u in "$@"; do
    id "$u" &>/dev/null || continue
    id -nG "$u" | grep -qw delat || usermod -aG delat "$u"
    home=$(getent passwd "$u" | cut -d: -f6)
    w=$home/Pictures/wallpapers
    [ -L "$w" ] && continue
    if [ -d "$w" ]; then
        for f in "$w"/[!.]*; do
            [ ! -L "$f" ] && [ -f "$f" ] || continue
            dst=$media/backgrounds/${f##*/}
            [ -e "$dst" ] || [ -L "$dst" ] || install -m 664 -g delat "$f" "$dst"
        done
        # Never recursively delete a user's directory or publish its hidden files.
        rmdir "$w" 2>/dev/null || mv -T "$w" "$w.old-$(date +%F-%H%M%S)"
    fi
    runuser -u "$u" -- mkdir -p "$home/Pictures"
    runuser -u "$u" -- ln -s "$media/backgrounds" "$w"
done
