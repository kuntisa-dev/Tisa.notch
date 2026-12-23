#!/bin/bash
# Build and retain an isolated local redemption preview. Never distribute this app.
set -euo pipefail
cd "$(dirname "$0")/.."
out="$PWD/build/LocalPreview"
mkdir -p "$out"
if [[ -d "$PWD/build/SourcePackages" && ! -e "$out/SourcePackages" ]]; then
    ln -s "$PWD/build/SourcePackages" "$out/SourcePackages"
fi
project="${1:-$PWD}"
config="$(mktemp)"
trap 'rm -f "$config"' EXIT
printf 'SWIFT_ACTIVE_COMPILATION_CONDITIONS = $(inherited) PRIVATE_ACTIVATION_PREVIEW\n' > "$config"
XCODE_XCCONFIG_FILE="$config" "$project/Scripts/build-release.sh" "$out"
sourceApp="$out/Build/Products/Release/Super Notch.app"
grep -aqF 'http://127.0.0.1:48371/v2/' "$sourceApp/Contents/MacOS/Super Notch"
mkdir -p "$PWD/build/Private"
target="$PWD/build/Private/Super Notch Local Preview.app"
ditto "$sourceApp" "$target"
codesign --verify --deep --strict "$target"
printf 'Local preview ready in %s\n' "$target"
