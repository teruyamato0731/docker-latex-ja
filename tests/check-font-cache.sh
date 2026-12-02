#!/usr/bin/env bash
set -euo pipefail
log="${1:?Usage: bash tests/check-font-cache.sh LOG}"
# Inspect all compiler passes, not only the final main.log.
if grep -F 'Font names database not found, generating new one' "$log"; then
    echo 'LuaLaTeX did not reuse the pre-generated font database' >&2
    exit 1
fi
