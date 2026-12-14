#!/bin/bash
# Checks that the notch's letters are easy to read on its glass: every Text on glass choice and
# Dark glow, every text style and every theme's label colour, over bright pictures, measured
# against WCAG AA (4.5:1, or 3:1 for large text). Uses the app's own numbers (GlassSpec).
#
# Usage: Scripts/check-readability.sh
set -euo pipefail
project_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

swiftc -parse-as-library -O \
    "$project_dir/TisaDynamicIsland/features/Themes/Readability.swift" \
    "$project_dir/Scripts/readability/ReadabilityCheck.swift" \
    -o "$tmp/readability-check"
"$tmp/readability-check"
