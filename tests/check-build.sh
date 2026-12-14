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
# Poppler can report missing CMap data on stderr even with exit status 0.
# Keep diagnostics separate from the data and reject either kind of failure.
diagnostics="$(mktemp)"
trap 'rm -f -- "$diagnostics"' EXIT
inspect_pdf() {
    if ! LC_ALL=C "$@" 2>"$diagnostics" || [[ -s "$diagnostics" ]]; then
        cat "$diagnostics" >&2
        echo "$1 failed: $engine" >&2
        return 1
    fi
}

fonts="$(inspect_pdf pdffonts "$out/main.pdf")"
# Type names have variable widths; read emb/sub/uni and object ID from the end.
printf '%s\n' "$fonts"
if ! awk '
    NR > 2 && NF {
        count++
        if (NF < 8 || $(NF-4) != "yes") {
            print "Invalid or non-embedded font: " $0 > "/dev/stderr"
            failed = 1
        }
        if ($1 ~ /(^|\+)HaranoAjiMincho-/) mincho = 1
        if ($1 ~ /(^|\+)HaranoAjiGothic-/) gothic = 1
    }
    END {
        if (!count || !mincho || !gothic) {
            print "Expected embedded Harano Aji Mincho and Gothic fonts" > "/dev/stderr"
            failed = 1
        }
        exit failed
    }
' <<< "$fonts"; then
    echo "Font verification failed: $engine" >&2
    exit 1
fi
# Check representative Japanese body text and both font families' text.
extracted="$(inspect_pdf pdftotext -enc UTF-8 "$out/main.pdf" -)"
for phrase in '日本語の本文と英語の混在を確認する' 'ゴシック体の確認'; do
    if ! grep -Fq "$phrase" <<< "$extracted"; then
        echo "Japanese text extraction failed: $engine ($phrase)" >&2
        exit 1
    fi
done
echo "Passed: $engine"
