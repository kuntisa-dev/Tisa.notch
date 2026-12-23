#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
export CLANG_MODULE_CACHE_PATH="$tmp/cache"
swiftc -D PRIVATE_ACTIVATION_PREVIEW -parse-as-library TisaDynamicIsland/features/Activation/{ActivationLicense,OnlineActivation,ProAccess}.swift \
    Scripts/tests/DashboardClient.swift -o "$tmp/client"
node Scripts/tests/dashboard.mjs "$tmp/client"
