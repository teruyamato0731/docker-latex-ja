#!/usr/bin/env bash
set -euo pipefail
image="${1:?Usage: bash tests/smoke.sh IMAGE [PDF_OUTPUT_DIR]}"
pdf_output_dir="${2:-}"
root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# Use a fresh temporary workspace to avoid stale auxiliary files.
work="$(mktemp -d)"
trap 'rm -rf -- "$work"' EXIT
cp -R "$root/." "$work/"
if [[ "$STUDY_FAULT" == build ]]; then
    printf '%s\n' '\errmessage{STUDY deliberate failure}\end' > "$work/lualatex/main.tex"
fi
for engine in lualatex uplatex; do
    rm -rf -- "$work/$engine/build"
    docker run --rm --network none \
        --user "$(id -u):$(id -g)" \
        --mount "type=bind,source=$work,target=/work" \
        --workdir "/work/$engine" \
        "$image"
done

# The two builds above deliberately exercise the image's default CMD.
# Inspect both PDFs in one additional offline container.
docker run --rm --network none \
    --user "$(id -u):$(id -g)" \
    --mount "type=bind,source=$work,target=/work" \
    "$image" bash -euc '
        for engine in lualatex uplatex; do
            bash check-build.sh "$engine/build" "$engine"
        done
    '

# Export only PDFs from a successful run; auxiliary files stay temporary.
if [[ -n "$pdf_output_dir" ]]; then
    mkdir -p -- "$pdf_output_dir"
    for engine in lualatex uplatex; do
        cp -- "$work/$engine/build/main.pdf" "$pdf_output_dir/$engine.pdf"
    done
fi
