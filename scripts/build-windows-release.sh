#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
compiler=$(command -v "${KMC:-kmc}")
python3 portable/build.py --kmc "$compiler"
build="$PWD/.build/portable"
base=https://downloads.keyman.com/windows/stable/18.0.255
fetch() {
    local name="$1" checksum="$2"
    if [[ ! -f "$build/$name" ]]; then
        curl --fail --location --retry 2 "$base/$name" -o "$build/$name.part"
        mv "$build/$name.part" "$build/$name"
    fi
    (cd "$build" && echo "$checksum  $name" | shasum -a 256 -c -)
}
fetch keymandesktop.msi 0b2ba02994c75978230627e09ab087471ee47a0405fe3e9dd4b5c417968c1a29
fetch setup-redist.zip 5f49a40341f1fae858cd9e86f179362b72389b961286dff32288e45efad91a01
unzip -p "$build/setup-redist.zip" setup-redist.exe > "$build/setup-redist.exe"
"$compiler" build windows-package-installer "$build/latru.kps" --no-error-reporting \
    --msi "$build/keymandesktop.msi" --exe "$build/setup-redist.exe" \
    --license "$PWD/portable/Keyman-LICENSE.md" --title-image "$PWD/portable/tolk-title.png" --app-name Tolk \
    --out-file "$PWD/release/Tolk-Windows.exe"
