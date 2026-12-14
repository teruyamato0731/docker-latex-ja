#!/usr/bin/env bash
set -euo pipefail
out="${1:?Usage: bash tests/check-build.sh BUILD_DIR ENGINE}"
engine="${2:?Expected engine name}"
case "${3:-haranoaji}" in
    haranoaji) mincho=HaranoAjiMincho; gothic=HaranoAjiGothic ;;
    ipaex) mincho=IPAexMincho; gothic=IPAexGothic ;;
    *) echo "Unknown expected font family" >&2; exit 1 ;;
esac
test -s "$out/main.pdf"
test -s "$out/main.bbl"
test -s "$out/main.log"
test "$(head -c 5 "$out/main.pdf")" = '%PDF-'
if grep -Ei 'undefined (references|citations)|Citation .* undefined|Reference .* undefined|Missing character:' "$out/main.log"; then
    echo "Unresolved references or missing glyphs: $engine" >&2
    exit 1
fi
# pdffonts has variable-width type names (e.g. CID Type 0C).
# Count fields from the end: emb, sub, uni, object number, generation.
# Treat diagnostics as errors, including missing Adobe-Japan1 mapping data.
fonts="$(LC_ALL=C pdffonts "$out/main.pdf" 2>&1)"
printf '%s\n' "$fonts"
if ! awk -v mincho_name="$mincho" -v gothic_name="$gothic" '
    NR == 1 && $1 != "name" { failed = 1 }
    NR == 2 && $1 !~ /^-+$/ { failed = 1 }
    NR > 2 && NF {
        count++
        if ($(NF-4) != "yes") {
            print "Font not embedded: " $1 > "/dev/stderr"
            failed = 1
        }
        if (index($1, mincho_name)) mincho = 1
        if (index($1, gothic_name)) gothic = 1
    }
    END {
        if (!count || !mincho || !gothic) {
            print "Expected embedded " mincho_name " and " gothic_name " fonts" > "/dev/stderr"
            failed = 1
        }
        exit failed
    }
' <<< "$fonts"; then
    echo "Font verification failed: $engine" >&2
    exit 1
fi
# Check representative Japanese body text and both font families' text.
extracted="$(pdftotext -enc UTF-8 "$out/main.pdf" -)"
for phrase in '日本語の本文と英語の混在を確認する' 'ゴシック体の確認'; do
    if ! grep -Fq "$phrase" <<< "$extracted"; then
        echo "Japanese text extraction failed: $engine ($phrase)" >&2
        exit 1
    fi
done
echo "Passed: $engine"
