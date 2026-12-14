#!/usr/bin/env bash
set -euo pipefail
image="${1:?Usage: bash tests/uplatex-font-smoke.sh IMAGE [PDF_OUTPUT_DIR]}"
pdf_output_dir="${2:-}"
root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
work="$(mktemp -d)"
trap 'rm -rf -- "$work"' EXIT
cp "$root/shared-content.tex" "$work/"
for mode in map ipaex; do
    cp -R "$root/uplatex" "$work/$mode"
    rm -rf -- "$work/$mode/build"
done
# The standard Harano Aji pxchfon sample is covered by smoke.sh.
# Build only the alternative map and the previous IPAex configuration here.
sed -i '/^\\usepackage\[haranoaji\]{pxchfon}$/d' "$work/map/main.tex"
sed -i 's/dvipdfmx %O -o/dvipdfmx %O -f uptex-haranoaji.map -o/' "$work/map/.latexmkrc"
sed -i 's/\\usepackage\[haranoaji\]{pxchfon}/\\usepackage[ipaex]{pxchfon}/' "$work/ipaex/main.tex"

docker run --rm --network none \
    --user "$(id -u):$(id -g)" \
    --mount "type=bind,source=$work,target=/work" \
    --workdir /work "$image" bash -euc '
        for mode in map ipaex; do
            echo "=== $mode ==="
            (cd "$mode" && latexmk -Werror)
        done
    '

for mode in map ipaex; do
    family=haranoaji
    if [[ $mode == ipaex ]]; then family=ipaex; fi
    out="$work/$mode/build"
    bash "$root/check-build.sh" "$out" "uplatex-$mode" "$family"
done

if [[ -n "$pdf_output_dir" ]]; then
    mkdir -p -- "$pdf_output_dir"
    cp "$work/map/build/main.pdf" "$pdf_output_dir/uplatex-map.pdf"
    cp "$work/ipaex/build/main.pdf" "$pdf_output_dir/uplatex-ipaex.pdf"
fi
