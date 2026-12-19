#!/bin/sh
# build.sh [kaku] [kazu] [utsu] [miru]: builds the apps (all without names) and installs them in
# /usr/local; run as root. CMake, GCC and make stay only if they were already installed.
set -eu
cd "$(dirname "$0")"
apps=${*:-kaku kazu utsu miru}
had=$(pacman -Qq cmake gcc make 2>/dev/null || true)
pacman -S --needed --noconfirm cmake gcc make qt6-declarative
case " $apps " in *" utsu "*) pacman -S --needed --noconfirm layer-shell-qt grim wl-clipboard ;; esac
# WebP, TIFF and more for Miru
case " $apps " in *" miru "*) pacman -S --needed --noconfirm qt6-imageformats qt6-svg ;; esac

build=$(mktemp -d)
trap 'rm -rf "$build"' EXIT
flags=
for a in kaku kazu utsu miru; do
    case " $apps " in *" $a "*) on=ON ;; *) on=OFF ;; esac
    flags="$flags -DBUILD_$(echo "$a" | tr a-z A-Z)=$on"
done
# shellcheck disable=SC2086
cmake -S . -B "$build" -DCMAKE_BUILD_TYPE=Release $flags
cmake --build "$build" -j"$(nproc)"
set --
for a in $apps; do set -- "$@" "$build/$a/$a"; done
sh install.sh "$@"
for a in $apps; do rm -f "/usr/share/icons/hicolor/scalable/apps/$a.svg"; done

# The names they had inside Yunagi
rm -f /usr/local/bin/yunagi-edit /usr/local/bin/yunagi-calc \
    /usr/share/applications/yunagi-edit.desktop /usr/share/applications/yunagi-calc.desktop

for p in cmake gcc make; do
    echo "$had" | grep -qx "$p" || pacman -Rns --noconfirm "$p" || true
done
