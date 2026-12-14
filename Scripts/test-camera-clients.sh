#!/bin/bash
# Exercises the shared Photo Booth lifecycle without requesting camera access.
set -euo pipefail
cd "$(dirname "$0")/.."
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
swiftc -parse-as-library TisaDynamicIsland/features/PhotoBooth/CameraClients.swift \
    Scripts/tests/CameraClientsTests.swift -o "$tmp/camera-clients"
"$tmp/camera-clients"
