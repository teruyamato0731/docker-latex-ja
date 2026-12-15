#!/usr/bin/env bash
set -euo pipefail
image="${1:?Usage: bash tests/devcontainer-smoke.sh IMAGE [PDF_OUTPUT_DIR]}"
pdf_output_dir="${2:-}"
root="${STUDY_TEST_ROOT:?}"
parallel="${STUDY_ENGINE_PARALLEL:-0}"

# Exercise the minimal image-based configuration, including image metadata.
# Canonicalize the path for the CLI's workspace label and cleanup.
work="$(mktemp -d)"
work="$(cd -- "$work" && pwd -P)"
cleanup() {
    local container
    while IFS= read -r container; do
        if [[ -n "$container" ]]; then
            docker rm -f "$container" >/dev/null || true
        fi
    done < <(docker ps -aq --filter "label=devcontainer.local_folder=$work")
    rm -rf -- "$work"
}
trap cleanup EXIT
printf "WORKSPACE %s\n" "$work"

cp -R "$root/." "$work/"
rm -rf -- "$work"/{lualatex,uplatex}/build
mkdir -p "$work/.devcontainer"
printf '{"image":"%s"}\n' "$image" > "$work/.devcontainer/devcontainer.json"

# Test the image as built locally; do not fetch a published replacement.
docker image inspect "$image" >/dev/null
TIMEFORMAT="MEASURE dev-start %R"
time devcontainer up --workspace-folder "$work"
devcontainer exec --workspace-folder "$work" bash -euc '
    test "$(id -un)" = ubuntu
    test "$(id -u)" != 0
    test "$(id -u)" = "$1"
    test "$(id -g)" = "$2"
    test "$HOME" = /home/ubuntu
    test -w "$HOME"
    test "$LANG" = ja_JP.UTF-8
    test "$(locale charmap)" = UTF-8
    test "$TEXMFVAR" = "$HOME/.texlive/texmf-var"
    test "$TEXMFCACHE" = "$TEXMFVAR"
    test -w "$TEXMFCACHE"
    sudo -n true
    git --version
    latexindent --version
    # Exercise actual formatting (not only command discovery).
    (
        format_dir="$(mktemp -d)"
        trap '\''rm -rf -- "$format_dir"'\'' EXIT
        cd "$format_dir"
        printf "\\\\begin{document}\\nhello\\n\\\\end{document}\\n" > sample.tex
        latexindent sample.tex > formatted.tex
        test -s formatted.tex
        grep -F "hello" formatted.tex >/dev/null
    )
    run_engine() {
        local engine="$1"
        TIMEFORMAT="MEASURE dev-$engine-build %R"
        time (cd "$engine" && latexmk)
        TIMEFORMAT="MEASURE dev-$engine-check %R"
        time bash check-build.sh "$engine/build" "$engine"
    }
    if [[ "$3" == 1 ]]; then
        # Intentionally keep the same HOME/TEXMFVAR/TEXMFCACHE within this container.
        run_engine lualatex > /tmp/study-lua.log 2>&1 &
        lua=$!
        run_engine uplatex > /tmp/study-up.log 2>&1 &
        up=$!
        rc_lua=0; rc_up=0
        wait "$lua" || rc_lua=$?
        wait "$up" || rc_up=$?
        cat /tmp/study-lua.log /tmp/study-up.log
        echo "STATUS dev-lualatex $rc_lua"
        echo "STATUS dev-uplatex $rc_up"
        (( rc_lua == 0 && rc_up == 0 )) || exit 1
    else
        for engine in lualatex uplatex; do run_engine "$engine"; done
    fi
    test -n "$(find "$TEXMFCACHE" -type f -print -quit)"
    echo "CACHE files=$(find "$TEXMFCACHE" -type f | wc -l) KiB=$(du -sk "$TEXMFCACHE" | cut -f1)"
' -- "$(id -u)" "$(id -g)" "$parallel"

if [[ -n "$pdf_output_dir" ]]; then
    mkdir -p -- "$pdf_output_dir"
    for engine in lualatex uplatex; do
        cp -- "$work/$engine/build/main.pdf" "$pdf_output_dir/$engine.pdf"
    done
fi
