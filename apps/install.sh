#!/bin/sh
# Install the binaries passed by the ISO, release updater or source build.
set -eu
here=$(dirname "$(readlink -f "$0")")
for binary do
    app=${binary##*/}
    case $app in
        yunagi-pkg) dir=$here/../yunagi-pkg; icon=yunagi-pkg ;;
        kaku|kazu|utsu|miru) dir=$here/$app; icon=yunagi-$app ;;
        *) echo "Unknown app: $app" >&2; exit 1 ;;
    esac
    install -Dm755 "$binary" "/usr/local/bin/$app"
    install -Dm644 "$dir/$app.desktop" "/usr/share/applications/$app.desktop"
    install -Dm644 "$dir/$app.svg" "/usr/share/icons/hicolor/scalable/apps/$icon.svg"
    if [ "$app" = utsu ]; then
        install -Dm644 "$here/../sounds/screenshot.oga" /usr/local/share/utsu/shutter.oga
    fi
done
gtk-update-icon-cache -q /usr/share/icons/hicolor 2>/dev/null || true
