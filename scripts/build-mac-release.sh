#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
version=$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' AppBundle/Info.plist)
mkdir -p .build release
work=$(mktemp -d "$PWD/.build/mac-release.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
setup="$work/Tolk Setup.app"
resources="$setup/Contents/Resources"
keyboard="$resources/Tolk.app"
mkdir -p "$setup/Contents/MacOS" "$keyboard/Contents/MacOS" "$keyboard/Contents/Resources" "$resources/scripts" "$resources/AppBundle"
keyboard_slices=()
setup_slices=()
for arch in arm64 x86_64; do
    target="$arch-apple-macosx13.0"
    swift build -c release --triple "$target" --product LatRu
    path=$(swift build -c release --triple "$target" --show-bin-path)
    cp "$path/LatRu" "$work/LatRu-$arch"
    keyboard_slices+=("$work/LatRu-$arch")
    swiftc -O -parse-as-library -target "$target" -sdk "$(xcrun --show-sdk-path)" \
        -module-cache-path "$work/modules" AppBundle/Setup/main.swift Sources/LatRuCore/ShortcutStatus.swift -o "$work/Setup-$arch"
    setup_slices+=("$work/Setup-$arch")
done
lipo -create "${keyboard_slices[@]}" -output "$keyboard/Contents/MacOS/LatRu"
lipo -create "${setup_slices[@]}" -output "$setup/Contents/MacOS/TolkSetup"
cp AppBundle/Info.plist "$keyboard/Contents"
cp AppBundle/Tolk.tiff "$keyboard/Contents/Resources"
cp AppBundle/Setup/Tolk.icns AppBundle/Setup/GoogleSans-Regular.ttf site/google-sans-OFL.txt "$resources"
cp AppBundle/Setup/Info.plist "$setup/Contents"
cp scripts/install.sh "$resources/scripts"
cp AppBundle/ShortcutAgent.plist "$resources/AppBundle"

# A Developer ID identity can be supplied when producing the public release.
signing=(--force --sign "${LAT_RU_MAC_SIGNING_IDENTITY:--}")
if [[ -n "${LAT_RU_MAC_SIGNING_IDENTITY:-}" ]]; then
    signing+=(--options runtime --timestamp)
fi
codesign "${signing[@]}" "$keyboard"
codesign "${signing[@]}" "$setup"
codesign --verify --deep --strict "$setup"
archive="release/Tolk-macOS-$version.zip"
/usr/bin/ditto -c -k --norsrc --keepParent "$setup" "$archive"
unzip -tq "$archive"
