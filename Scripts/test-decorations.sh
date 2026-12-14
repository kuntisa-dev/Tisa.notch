#!/bin/bash
# Runs the seasonal decorations' logic tests without Xcode: the season dates and which season
# wins, the levels, where the scene stands on the cards, the visits, flights, farewells and
# cooldowns, for the holidays and Avengers (with its walking heroes and portraits).
#
# Usage: Scripts/test-decorations.sh
set -euo pipefail
project_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
themes="$project_dir/TisaDynamicIsland/features/Themes"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

swiftc -parse-as-library \
    "$themes/SeasonalLogic.swift" \
    "$themes/AvengersLogic.swift" \
    "$themes/AvengersWalkers.swift" \
    "$themes/ChristmasLogic.swift" \
    "$themes/HalloweenLogic.swift" \
    "$themes/KhmerNewYearLogic.swift" \
    "$project_dir/Scripts/tests/DecorationTestsMain.swift" \
    "$project_dir/Scripts/tests/ChristmasLogicTests.swift" \
    "$project_dir/Scripts/tests/HalloweenLogicTests.swift" \
    "$project_dir/Scripts/tests/KhmerNewYearLogicTests.swift" \
    -o "$tmp/decoration-tests"
"$tmp/decoration-tests"
# Again on a Mac set to the Persian calendar: the season dates must stay Gregorian.
"$tmp/decoration-tests" -AppleLocale "fa_IR@calendar=persian"
