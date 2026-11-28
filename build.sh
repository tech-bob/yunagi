#!/bin/sh
# Builds Kaku, the text editor (yunagi-edit), and installs it in /usr/local; run as root.
# CMake and GCC stay only if they were already installed.
set -eu
cd "$(dirname "$0")"
had=$(pacman -Qq cmake gcc 2>/dev/null || true)
pacman -S --needed --noconfirm cmake gcc
build=$(mktemp -d)
cmake -S . -B "$build" -DCMAKE_BUILD_TYPE=Release
cmake --build "$build" -j"$(nproc)"
install -Dm755 "$build/yunagi-edit" /usr/local/bin/yunagi-edit
install -Dm644 yunagi-edit.desktop /usr/share/applications/yunagi-edit.desktop
rm -rf "$build"
for p in cmake gcc; do
    echo "$had" | grep -qx "$p" || pacman -Rns --noconfirm "$p" || true
done
