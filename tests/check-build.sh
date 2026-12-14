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
# pdffonts has variable-width type names (e.g. CID Type 0C).
# Count fields from the end: emb, sub, uni, object number, generation.
fonts="$(LC_ALL=C pdffonts "$out/main.pdf")"
printf '%s\n' "$fonts"
if ! awk '
    NR > 2 && NF {
        count++
        if ($(NF-4) != "yes") {
            print "Font not embedded: " $1 > "/dev/stderr"
            failed = 1
        }
        if ($1 ~ /HaranoAjiMincho/) mincho = 1
        if ($1 ~ /HaranoAjiGothic/) gothic = 1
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
echo "Passed: $engine"
