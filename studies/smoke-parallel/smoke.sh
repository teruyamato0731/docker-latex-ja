#!/usr/bin/env bash
set -euo pipefail
image="${1:?Usage: bash tests/smoke.sh IMAGE [PDF_OUTPUT_DIR]}"
pdf_output_dir="${2:-}"
root="${STUDY_TEST_ROOT:?}"
parallel="${STUDY_ENGINE_PARALLEL:-0}"
# Use a fresh temporary workspace to avoid stale auxiliary files.
work="$(mktemp -d)"
trap 'rm -rf -- "$work"' EXIT
printf "WORKSPACE %s\n" "$work"
cp -R "$root/." "$work/"
run_engine() {
    local engine="$1"
    rm -rf -- "$work/$engine/build"
    TIMEFORMAT="MEASURE build-$engine %R"
    time docker run --rm --network none \
        --user "$(id -u):$(id -g)" \
        --mount "type=bind,source=$work,target=/work" \
        --workdir "/work/$engine" \
        "$image"
}
if [[ "$parallel" == 1 ]]; then
    run_engine lualatex >"$work/lua.study.log" 2>&1 &
    lua=$!
    run_engine uplatex >"$work/up.study.log" 2>&1 &
    up=$!
    rc_lua=0; rc_up=0
    wait "$lua" || rc_lua=$?
    wait "$up" || rc_up=$?
    cat "$work/lua.study.log" "$work/up.study.log"
    echo "STATUS build-lualatex $rc_lua"
    echo "STATUS build-uplatex $rc_up"
    (( rc_lua == 0 && rc_up == 0 )) || exit 1
else
    for engine in lualatex uplatex; do run_engine "$engine"; done
fi

# The two builds above deliberately exercise the image's default CMD.
# Inspect both PDFs in one additional offline container.
TIMEFORMAT='MEASURE build-check %R'
time docker run --rm --network none \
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
