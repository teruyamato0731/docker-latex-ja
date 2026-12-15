#!/usr/bin/env bash
set -euo pipefail
build_image="${1:?Usage: bash tests/smoke-parallel.sh BUILD_IMAGE DEV_IMAGE OUTPUT_ROOT}"
dev_image="${2:?Expected Dev Container image}"
out="${3:?Expected output root}"
root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
logs="$out/latex-ja-smoke-logs"
mkdir -p -- "$logs"

# Keep the existing tests in independent shells, including their EXIT traps.
(
    TIMEFORMAT='Build-only elapsed: %3R s'
    time bash "$root/smoke.sh" "$build_image" "$out/latex-ja-samples"
) >"$logs/build.log" 2>&1 &
build_pid=$!
(
    TIMEFORMAT='Dev Container elapsed: %3R s'
    time bash "$root/devcontainer-smoke.sh" "$dev_image" "$out/latex-ja-devcontainer-samples"
) >"$logs/devcontainer.log" 2>&1 &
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
