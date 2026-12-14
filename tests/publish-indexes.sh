#!/usr/bin/env bash
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
export IMAGE=ghcr.io/example/test TAGS=ghcr.io/example/test:stable DEV_TAGS=ghcr.io/example/test:dev
export MOCK_LOG="$work/log" MOCK_STATE="$work/state"
mkdir -p "$work/bin" "$work/digests"/image-digests-{amd64,arm64}
for spec in 'amd64 build a' 'arm64 build b' 'amd64 dev c' 'arm64 dev d'; do
    read -r arch variant letter <<< "$spec"
    printf 'sha256:%064s\n' '' | tr ' ' "$letter" > "$work/digests/image-digests-$arch/$variant"
done
cat > "$work/bin/docker" <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
shift 2
case "$1" in
    create)
        shift
        if [[ "$1" == --dry-run ]]; then
            shift
            mode=preview
        else
            mode=publish
            tags=()
            while [[ "$1" == --tag ]]; do tags+=("$2"); shift 2; done
        fi
        amd="${1#*@}"; arm="${2#*@}"
        platform=arm64
        if [[ "${MOCK_BAD_PREVIEW:-}" == "$arm" ]]; then platform=amd64; fi
        raw="$(jq -n --arg amd "$amd" --arg arm "$arm" --arg platform "$platform" \
            '{schemaVersion:2,manifests:[{digest:$amd,platform:{os:"linux",architecture:"amd64"}},{digest:$arm,platform:{os:"linux",architecture:$platform}}]}')"
        if [[ "$mode" == preview ]]; then printf '%s\n' "$raw"; else
            echo publish >> "$MOCK_LOG"
            for tag in "${tags[@]}"; do printf '%s\n' "$raw" > "$MOCK_STATE-${tag##*:}"; done
        fi
        ;;
    inspect) cat "$MOCK_STATE-${3##*:}" ;;
    *) exit 1 ;;
esac
MOCK
chmod +x "$work/bin/docker"
export PATH="$work/bin:$PATH"
run() { bash "$root/scripts/publish-indexes.sh" "$work/digests"; }
run
test "$(wc -l < "$MOCK_LOG")" -eq 2
# A retry must use the same digests, not a new build.
run
test "$(wc -l < "$MOCK_LOG")" -eq 4
fail_before_publish() {
    : > "$MOCK_LOG"
    if run; then echo 'Expected failure' >&2; exit 1; fi
    test ! -s "$MOCK_LOG"
}
file="$work/digests/image-digests-arm64/dev"
cp "$file" "$work/saved"
export MOCK_BAD_PREVIEW="$(cat "$file")"
fail_before_publish
unset MOCK_BAD_PREVIEW
printf 'invalid\n' > "$file"
fail_before_publish
rm "$file"
fail_before_publish
cp "$work/saved" "$file"
cp "$work/digests/image-digests-amd64/dev" "$file"
fail_before_publish
echo 'Publication regression tests passed'
