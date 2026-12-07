#!/usr/bin/env bash
set -euo pipefail
out="${1:?Usage: bash tests/check-build.sh BUILD_DIR ENGINE}"
engine="${2:?Expected engine name}"
test -s "$out/main.pdf"
test -s "$out/main.bbl"
test -s "$out/main.log"
test "$(head -c 5 "$out/main.pdf")" = '%PDF-'
if grep -Ei 'undefined (references|citations)|Citation .* undefined|Reference .* undefined|Missing character:' "$out/main.log"; then
    echo "Unresolved references or missing glyphs: $engine" >&2
    exit 1
fi
echo "Passed: $engine"
