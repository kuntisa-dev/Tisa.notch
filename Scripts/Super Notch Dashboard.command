#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
umask 077
exec node --disable-warning=ExperimentalWarning Scripts/Dashboard/server.mjs "$@"
