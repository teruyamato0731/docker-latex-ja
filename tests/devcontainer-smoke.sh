#!/usr/bin/env bash
set -euo pipefail
image="${1:?Usage: bash tests/devcontainer-smoke.sh IMAGE [PDF_OUTPUT_DIR]}"
pdf_output_dir="${2:-}"
root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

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

cp -R "$root/." "$work/"
rm -rf -- "$work"/{lualatex,uplatex}/build
mkdir -p "$work/.devcontainer"
printf '{"image":"%s"}\n' "$image" > "$work/.devcontainer/devcontainer.json"

# Test the image as built locally; do not fetch a published replacement.
docker image inspect "$image" >/dev/null
devcontainer up --workspace-folder "$work"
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
    for engine in lualatex uplatex; do
        (cd "$engine" && latexmk)
    done
    index="$(find "$TEXMFCACHE/luatex-cache" -name "luaotfload-names.*" -type f -print -quit)"
    test -n "$index"
    test -O "$index"
    test -w "$index"
    test -w "$TEXMFCACHE/luatex-cache/generic/names"
' -- "$(id -u)" "$(id -g)" 2>&1 | tee "$work/devcontainer-console.log"
bash "$root/check-font-cache.sh" "$work/devcontainer-console.log"

for engine in lualatex uplatex; do
    bash "$root/check-build.sh" "$work/$engine/build" "$engine"
done

if [[ -n "$pdf_output_dir" ]]; then
    mkdir -p -- "$pdf_output_dir"
    for engine in lualatex uplatex; do
        cp -- "$work/$engine/build/main.pdf" "$pdf_output_dir/$engine.pdf"
    done
fi
