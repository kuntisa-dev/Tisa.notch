#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
export CLANG_MODULE_CACHE_PATH="$tmp/cache"
swiftc -parse-as-library TisaDynamicIsland/features/Activation/{ActivationLicense,OnlineActivation}.swift \
    TisaDynamicIsland/features/Activation/ProAccess.swift \
    Scripts/tests/ActivationTests.swift -o "$tmp/test"
if [[ "${1:-}" == "--live" ]]; then
    'Scripts/Issue Super Notch Code.command' --print | "$tmp/test" --live
    exit
fi
"$tmp/test"
if [[ "${1:-}" == "--owner" ]]; then
    'Scripts/Issue Super Notch Code.command' --check
fi
