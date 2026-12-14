#!/bin/bash
# Runs the HUD rule and brightness queue tests without launching the app or changing hardware.
#
# Usage: Scripts/test-huds.sh [--probe]
# --probe also prints aggregate counts from read-only Core Audio process metadata.
set -euo pipefail
project_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

swiftc -parse-as-library -D HUD_PROCESS_PROTOTYPE \
    "$project_dir/TisaDynamicIsland/features/HUD/HUDProcessRules.swift" \
    "$project_dir/TisaDynamicIsland/features/HUD/HUDProcessProbe.swift" \
    "$project_dir/TisaDynamicIsland/features/HUD/HUDBrightnessQueue.swift" \
    "$project_dir/TisaDynamicIsland/features/HUD/HUDRules.swift" \
    "$project_dir/TisaDynamicIsland/features/HUD/HUDLogic.swift" \
    "$project_dir/Scripts/tests/HUDTests.swift" \
    -o "$tmp/hud-tests"
"$tmp/hud-tests" "$@"
