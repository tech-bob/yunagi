#!/usr/bin/env bash
# Fetch the x86_64 binaries for this checkout, without installing build tools.
set -euo pipefail
cd "$(dirname "$0")/.."
version=$(cat VERSION)
if [[ ! $version =~ ^[0-9]+[.][0-9]+[.][0-9]+$ ]] ||
   [ "$(git rev-parse HEAD)" != "$(git rev-parse "refs/tags/v$version^{commit}")" ]; then
    echo "Expected the release tag v$version. Check the checkout before updating apps." >&2
    exit 1
fi
archive="yunagi-apps-$version-x86_64.tar.zst"
url="https://github.com/tech-bob/yunagi/releases/download/v$version"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

for file in "$archive.sha256" "$archive"; do
    curl -fsSL --proto '=https' --retry 2 -o "$tmp/$file" "$url/$file" || {
        echo "Could not download $file. Retry when the release is available." >&2
        exit 1
    }
done
# Check only this archive. Never take a local path from a downloaded checksum file.
read -r digest _ < "$tmp/$archive.sha256"
[[ $digest =~ ^[[:xdigit:]]{64}$ ]] || { echo "Invalid checksum for $archive" >&2; exit 1; }
printf '%s  %s\n' "$digest" "$tmp/$archive" | sha256sum -c -

# Read only the five expected binaries, as the user, before touching the system.
binaries=()
for app in kaku kazu utsu miru yunagi-pkg; do
    bsdtar -xOf "$tmp/$archive" "$app" > "$tmp/$app"
    [ -s "$tmp/$app" ] || { echo "Empty binary: $app" >&2; exit 1; }
    binaries+=("$tmp/$app")
done
sudo sh apps/install.sh "${binaries[@]}"
