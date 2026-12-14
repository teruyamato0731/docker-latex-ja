#!/usr/bin/env bash
set -euo pipefail
image="${1:?Usage: bash tests/uplatex-font-smoke.sh IMAGE [PDF_OUTPUT_DIR]}"
pdf_output_dir="${2:-}"
root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
work="$(mktemp -d)"
trap 'rm -rf -- "$work"' EXIT
cp "$root/shared-content.tex" "$work/"
for mode in pxchfon map ipaex; do
    cp -R "$root/uplatex" "$work/$mode"
    rm -rf -- "$work/$mode/build"
done
# Each variant uses a fresh workspace and only one font-selection method.
sed -i '/^\\usepackage\[haranoaji\]{pxchfon}$/d' "$work/map/main.tex"
sed -i 's/dvipdfmx %O -o/dvipdfmx %O -f uptex-haranoaji.map -o/' "$work/map/.latexmkrc"
sed -i 's/\\usepackage\[haranoaji\]{pxchfon}/\\usepackage[ipaex]{pxchfon}/' "$work/ipaex/main.tex"

docker run --rm --network none \
    --user "$(id -u):$(id -g)" \
    --mount "type=bind,source=$work,target=/work" \
    --workdir /work "$image" bash -euc '
        for file in HaranoAjiMincho-Regular.otf HaranoAjiGothic-Medium.otf uptex-haranoaji.map pxchfon.sty ipaexm.ttf ipaexg.ttf; do
            kpsewhich "$file"
        done
        kanji-config-updmap status
        cat "$(kpsewhich uptex-haranoaji.map)"
        for mode in pxchfon map ipaex; do
            echo "=== $mode ==="
            (
                cd "$mode"
                latexmk -Werror
                if [[ $mode == map ]]; then
                    dvipdfmx -vv -f uptex-haranoaji.map -o build/detail.pdf build/main.dvi
                else
                    dvipdfmx -vv -o build/detail.pdf build/main.dvi
                fi
            )
        done
    '

for mode in pxchfon map ipaex; do
    family=haranoaji
    if [[ $mode == ipaex ]]; then family=ipaex; fi
    out="$work/$mode/build"
    bash "$root/check-build.sh" "$out" "uplatex-$mode" "$family"
    pdftotext -layout -enc UTF-8 "$out/main.pdf" "$out/text.txt"
    pdftoppm -r 100 -png "$out/main.pdf" "$out/page"
done
cmp "$work/pxchfon/build/text.txt" "$work/map/build/text.txt"
for page in "$work/pxchfon/build"/page-*.png; do
    cmp "$page" "$work/map/build/$(basename "$page")"
done
echo "Harano Aji methods: extracted text and rendered pages match"

if [[ -n "$pdf_output_dir" ]]; then
    mkdir -p -- "$pdf_output_dir"
    cp "$work/map/build/main.pdf" "$pdf_output_dir/uplatex-map.pdf"
    cp "$work/ipaex/build/main.pdf" "$pdf_output_dir/uplatex-ipaex.pdf"
fi
