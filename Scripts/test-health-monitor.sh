#!/bin/bash
# Runs the Health Monitor's logic tests without Xcode: the shared monitor samples only while
# something shows it, keeps a minute of history, starts fresh after a pause, and the CPU, RAM
# and GPU numbers are written the same way everywhere.
#
# Usage: Scripts/test-health-monitor.sh
set -euo pipefail
project_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
health="$project_dir/TisaDynamicIsland/features/HealthMonitor"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

swiftc -parse-as-library \
    "$health/SystemUsageSampler.swift" \
    "$health/SystemUsageMonitor.swift" \
    "$project_dir/Scripts/tests/HealthMonitorTests.swift" \
    -o "$tmp/health-monitor-tests"
"$tmp/health-monitor-tests"
