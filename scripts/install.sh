#!/bin/bash
set -euo pipefail

project_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$project_dir"

if [[ "${1:-}" == "--prebuilt" ]]; then
    /usr/bin/codesign --verify --strict Tolk.app
else
    swift build --configuration release --product LatRu
    binary="$(swift build --configuration release --show-bin-path)/LatRu"
fi

input_methods="$HOME/Library/Input Methods"
destination="$input_methods/Tolk.app"
legacy="$input_methods/LatRu.app"
if [[ ! -e "$destination" && -f "$legacy/Contents/Info.plist" ]] &&
    [[ "$(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' "$legacy/Contents/Info.plist")" == org.latru.inputmethod.LatRu ]]; then
    destination="$legacy"
fi
agent_label="org.latru.inputmethod.LatRu.Shortcut"
agents_dir="$HOME/Library/LaunchAgents"
agent_path="$agents_dir/$agent_label.plist"
gui_domain="gui/$(id -u)"
mkdir -p "$input_methods"
staging="$(mktemp -d "$input_methods/.latru.XXXXXXXX")"
backup="$staging/previous.app"

cleanup() {
    if [[ -e "$backup" || -L "$backup" ]] && [[ ! -e "$destination" && ! -L "$destination" ]]; then
        if ! mv "$backup" "$destination"; then
            printf 'Previous installation retained at %s\n' "$backup" >&2
            return
        fi
    fi
    rm -rf "$staging"
}
trap cleanup EXIT

bundle="$staging/Tolk.app"
if [[ "${1:-}" == "--prebuilt" ]]; then
    /usr/bin/ditto Tolk.app "$bundle"
else
    mkdir -p "$bundle/Contents/MacOS" "$bundle/Contents/Resources"
    /usr/bin/install -m 755 "$binary" "$bundle/Contents/MacOS/LatRu"
    /usr/bin/install -m 644 AppBundle/Info.plist "$bundle/Contents/Info.plist"
    /usr/bin/install -m 644 AppBundle/Tolk.tiff "$bundle/Contents/Resources/Tolk.tiff"
    /usr/bin/codesign --force --sign - "$bundle"
fi
/usr/bin/plutil -lint "$bundle/Contents/Info.plist"
/usr/bin/codesign --verify --strict "$bundle"

agent_plist="$staging/$agent_label.plist"
cp AppBundle/ShortcutAgent.plist "$agent_plist"
/usr/bin/plutil -insert ProgramArguments.0 -string "$destination/Contents/MacOS/LatRu" "$agent_plist"
/usr/bin/plutil -lint "$agent_plist"

if [[ -e "$destination" || -L "$destination" ]]; then
    mv "$destination" "$backup"
fi
mv "$bundle" "$destination"
/bin/launchctl bootout "$gui_domain/$agent_label" 2>/dev/null || true
/usr/bin/pkill -u "$(id -u)" -x LatRu || true
# The new running agent will publish its current state.
if [[ -f "$HOME/Library/Application Support/Tolk/shortcut-status" ]]; then
    mv "$HOME/Library/Application Support/Tolk/shortcut-status" "$staging/previous-shortcut-status"
fi

"$destination/Contents/MacOS/LatRu" --register-input-source || true

mkdir -p "$agents_dir"
/usr/bin/install -m 644 "$agent_plist" "$agent_path"
if ! /bin/launchctl bootstrap "$gui_domain" "$agent_path"; then
    printf 'The shortcut agent was installed. If macOS asks, allow Tolk under Login Items & Extensions.\n' >&2
fi

printf 'Installed %s\n\n' "$destination"
printf '%s\n' \
    '1. Open System Settings → Keyboard. Under Text Input, click Edit beside Input Sources.' \
    '2. Click +, choose Russian → Tolk, and click Add. Choose Tolk in the menu bar Input menu to start typing.' \
    '' \
    'If Tolk is missing from the input source list, log out and back in to refresh it.' \
    'For the double Right Shift shortcut, add and enable Tolk in System Settings → Privacy & Security → Input Monitoring.'
