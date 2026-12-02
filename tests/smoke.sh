#!/usr/bin/env bash
set -euo pipefail
image="${1:?Usage: bash tests/smoke.sh IMAGE [PDF_OUTPUT_DIR]}"
pdf_output_dir="${2:-}"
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
        "$image" 2>&1 | tee "$work/$engine-console.log"
    out="$work/$engine/build"
    bash "$root/check-build.sh" "$out" "$engine"
    if [[ "$engine" == lualatex ]]; then
        bash "$root/check-font-cache.sh" "$work/$engine-console.log"
    fi
done

# Check that a numeric UID without a passwd entry can own and update its seed.
docker run --rm --network none --user 12345:12345 "$image" sh -ec '
    lualatex --version
    test -w "$TEXMFCACHE/luatex-cache/generic/names"
    index="$(find "$TEXMFCACHE/luatex-cache" -name "luaotfload-names.*" -type f -print -quit)"
    test -n "$index"
    test -O "$index"
    test -w "$index"
'

# Export only PDFs from a successful run; auxiliary files stay temporary.
if [[ -n "$pdf_output_dir" ]]; then
    mkdir -p -- "$pdf_output_dir"
    for engine in lualatex uplatex; do
        cp -- "$work/$engine/build/main.pdf" "$pdf_output_dir/$engine.pdf"
    done
fi
