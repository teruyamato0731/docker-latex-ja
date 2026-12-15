#!/usr/bin/env bash
set -euo pipefail
build_image="${1:?Usage: bash tests/smoke-parallel.sh BUILD_IMAGE DEV_IMAGE OUTPUT_ROOT}"
dev_image="${2:?Expected Dev Container image}"
out="${3:?Expected output root}"
root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
logs="$out/latex-ja-smoke-logs"
mkdir -p -- "$logs"

# Keep the existing tests in independent shells, including their EXIT traps.
run_smoke() {
    local label="$1" script="$2" image="$3" pdfs="$4"
    local start=$SECONDS rc=0
    bash "$root/$script" "$image" "$pdfs" || rc=$?
    printf '%s elapsed: %s s\n' "$label" "$((SECONDS - start))"
    return "$rc"
}
run_smoke Build-only smoke.sh "$build_image" "$out/latex-ja-samples" >"$logs/build.log" 2>&1 &
build_pid=$!
run_smoke 'Dev Container' devcontainer-smoke.sh "$dev_image" "$out/latex-ja-devcontainer-samples" >"$logs/devcontainer.log" 2>&1 &
dev_pid=$!

build_rc=0
dev_rc=0
wait "$build_pid" || build_rc=$?
wait "$dev_pid" || dev_rc=$?

printf '::group::Build-only smoke test (exit %s)\n' "$build_rc"
cat "$logs/build.log"
echo '::endgroup::'
printf '::group::Dev Container smoke test (exit %s)\n' "$dev_rc"
cat "$logs/devcontainer.log"
echo '::endgroup::'

if (( build_rc != 0 || dev_rc != 0 )); then
    printf 'Smoke tests failed: Build-only=%s Dev Container=%s\n' "$build_rc" "$dev_rc" >&2
    exit 1
fi
echo 'Both smoke tests passed'
