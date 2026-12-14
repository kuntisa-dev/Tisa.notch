#!/bin/bash
# Runs the readability maths tests without Xcode: WCAG luminance and contrast, lifting a theme
# colour until it reads, blending tints, and when the Text on glass choice applies.
#
# Usage: Scripts/test-readability.sh
set -euo pipefail
project_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

swiftc -parse-as-library \
    "$project_dir/TisaDynamicIsland/features/Themes/Readability.swift" \
    "$project_dir/Scripts/tests/ReadabilityTests.swift" \
    -o "$tmp/readability-tests"
"$tmp/readability-tests"
