#!/bin/bash
# Owner only. Register a random, single-use voucher and copy it after confirmation.
set -euo pipefail
cd "$(dirname "$0")/.."
case "${1:-}" in
    ""|--print|--check) ;;
    *) echo 'Double-click to issue a code. No customer information is needed.' >&2; exit 1 ;;
esac
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
if [[ $# -eq 0 ]]; then
    printf 'Super Notch Pro  ·  Choose access duration\n\n1. 1 week\n2. 1 month\n3. Lifetime\n'
    read -r -p 'Enter 1, 2 or 3: ' choice
    case "$choice" in
        1) plan=week ;;
        2) plan=month ;;
        3) plan=lifetime ;;
        *) echo 'Cancelled. No code issued.'; exit 1 ;;
    esac
fi
swiftc -parse-as-library TisaDynamicIsland/features/Activation/{ActivationLicense,OnlineActivation}.swift \
    Scripts/IssueRedeemCode.swift -o "$tmp/issue"
if [[ $# -gt 0 ]]; then
    "$tmp/issue" "$@"
else
    if code="$("$tmp/issue" "$plan")"; then
        printf '\n%s\n' "$code"
        if printf '%s' "$code" | pbcopy; then
            printf '\nCopied. Send this code privately to one customer.\n'
        fi
    fi
    read -r -p 'Press Return to close.' _
fi
