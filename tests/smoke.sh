#!/usr/bin/env bash
set -euo pipefail
image="${1:?Usage: bash tests/smoke.sh IMAGE}"
root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# Use a fresh temporary workspace to avoid stale auxiliary files.
work="$(mktemp -d)"
trap 'rm -rf -- "$work"' EXIT
cp -R "$root/." "$work/"
for engine in lualatex uplatex; do
    rm -rf -- "$work/$engine/build"
    docker run --rm --network none \
        --user "$(id -u):$(id -g)" \
        --mount "type=bind,source=$work,target=/work" \
        --workdir "/work/$engine" \
        "$image"
    out="$work/$engine/build"
    test -s "$out/main.pdf"
    test -s "$out/main.bbl"
    test "$(head -c 5 "$out/main.pdf")" = '%PDF-'
    if grep -Ei 'undefined (references|citations)|Citation .* undefined|Reference .* undefined|Missing character:' "$out/main.log"; then
        echo "Unresolved references or missing glyphs: $engine" >&2
        exit 1
    fi
    echo "Passed: $engine"
done
