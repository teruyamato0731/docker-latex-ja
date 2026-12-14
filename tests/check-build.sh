#!/usr/bin/env bash
set -euo pipefail
out="${1:?Usage: bash tests/check-build.sh BUILD_DIR ENGINE [haranoaji|ipaex]}"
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
if ! awk -v mincho_name="$mincho" -v gothic_name="$gothic" '
    NR == 1 {
        if ($0 !~ /^name +type +encoding +emb +sub +uni +object ID *$/) failed = 1
        next
    }
    NR == 2 {
        if ($0 !~ /^-+( +-+)+ *$/) failed = 1
        next
    }
    NF {
        if (NF < 8 || $(NF-4) !~ /^(yes|no)$/ ||
            $(NF-3) !~ /^(yes|no)$/ || $(NF-2) !~ /^(yes|no)$/ ||
            $(NF-1) !~ /^[0-9]+$/ || $NF !~ /^[0-9]+$/) {
            print "Invalid font row: " $0 > "/dev/stderr"
            failed = 1
            next
        }
        count++
        if ($(NF-4) != "yes") {
            print "Font not embedded: " $1 > "/dev/stderr"
            failed = 1
        }
        name = $1
        sub(/^[A-Z]+\+/, "", name)
        if (name == mincho_name || index(name, mincho_name "-") == 1) mincho = 1
        if (name == gothic_name || index(name, gothic_name "-") == 1) gothic = 1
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
extracted="$(inspect_pdf pdftotext -enc UTF-8 "$out/main.pdf" -)"
for phrase in '日本語の本文と英語の混在を確認する' 'ゴシック体の確認'; do
    if ! grep -Fq "$phrase" <<< "$extracted"; then
        echo "Japanese text extraction failed: $engine ($phrase)" >&2
        exit 1
    fi
done
echo "Passed: $engine"
