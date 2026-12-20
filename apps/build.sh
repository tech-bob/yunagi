#!/bin/sh
# build.sh [--dist DIR] [kaku] [kazu] [utsu] [miru]: builds the apps (all without names) and
# installs them in /usr/local; run as root. CMake, GCC and make stay only if they were already
# installed. --dist DIR installs the programs already built in DIR (the ISO's apps/dist) instead.
set -eu
cd "$(dirname "$0")"
dist=
if [ "${1:-}" = --dist ]; then dist=$2; shift 2; fi
apps=${*:-kaku kazu utsu miru}

if [ -z "$dist" ]; then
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

    for p in cmake gcc make; do
        echo "$had" | grep -qx "$p" || pacman -Rns --noconfirm "$p" || true
    done
fi

for a in $apps; do
    if [ -n "$dist" ]; then bin=$dist/$a; else bin=$build/$a/$a; fi
    install -Dm755 "$bin" "/usr/local/bin/$a"
    install -Dm644 "$a/$a.desktop" "/usr/share/applications/$a.desktop"
    # yunagi- first: icon themes such as Papirus have their own "kaku"
    install -Dm644 "$a/$a.svg" "/usr/share/icons/hicolor/scalable/apps/yunagi-$a.svg"
    rm -f "/usr/share/icons/hicolor/scalable/apps/$a.svg"
done
gtk-update-icon-cache -q /usr/share/icons/hicolor 2>/dev/null || true
case " $apps " in *" utsu "*) install -Dm644 utsu/shutter.oga /usr/local/share/utsu/shutter.oga ;; esac
