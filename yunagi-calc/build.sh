#!/bin/sh
# Builds Kazu, the calculator (yunagi-calc), and installs it in /usr/local; run as root.
# CMake and GCC stay only if they were already installed.
set -eu
cd "$(dirname "$0")"
had=$(pacman -Qq cmake gcc 2>/dev/null || true)
pacman -S --needed --noconfirm cmake gcc
build=$(mktemp -d)
cmake -S . -B "$build" -DCMAKE_BUILD_TYPE=Release
cmake --build "$build" -j"$(nproc)"
install -Dm755 "$build/yunagi-calc" /usr/local/bin/yunagi-calc
install -Dm644 yunagi-calc.desktop /usr/share/applications/yunagi-calc.desktop
rm -rf "$build"
for p in cmake gcc; do
    echo "$had" | grep -qx "$p" || pacman -Rns --noconfirm "$p" || true
done
