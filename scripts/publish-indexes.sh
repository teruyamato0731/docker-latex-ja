#!/usr/bin/env bash
set -euo pipefail
dir="${1:?Usage: $0 DIGEST_DIR}"
: "${IMAGE:?}" "${TAGS:?}" "${DEV_TAGS:?}"

read_digest() {
    local digest
    digest="$(cat "$dir/image-digests-$1/$2")"
    [[ "$digest" =~ ^sha256:[a-f0-9]{64}$ ]] || return 1
    printf '%s\n' "$digest"
}

verify_index() {
    jq -e --arg amd "$1" --arg arm "$2" '
        .schemaVersion == 2 and (.manifests | length == 2)
        and any(.manifests[]; .digest == $amd and .platform.os == "linux" and .platform.architecture == "amd64")
        and any(.manifests[]; .digest == $arm and .platform.os == "linux" and .platform.architecture == "arm64")
    ' >/dev/null
}

preview() {
    test "$1" != "$2"
    docker buildx imagetools create --dry-run "$IMAGE@$1" "$IMAGE@$2" |
        verify_index "$1" "$2"
}

publish() {
    local amd="$1" arm="$2" tag
    local -a tags args=()
    mapfile -t tags <<< "$3"
    for tag in "${tags[@]}"; do
        [[ "$tag" == "$IMAGE:"* && "$tag" != *[[:space:]]* ]] || return 1
        args+=(--tag "$tag")
    done
    docker buildx imagetools create "${args[@]}" "$IMAGE@$amd" "$IMAGE@$arm"
    for tag in "${tags[@]}"; do
        docker buildx imagetools inspect --raw "$tag" | verify_index "$amd" "$arm"
    done
}

amd_build="$(read_digest amd64 build)"
arm_build="$(read_digest arm64 build)"
amd_dev="$(read_digest amd64 dev)"
arm_dev="$(read_digest arm64 dev)"
test "$amd_build" != "$amd_dev"
test "$arm_build" != "$arm_dev"
# Validate both variants before publishing either.
preview "$amd_build" "$arm_build"
preview "$amd_dev" "$arm_dev"
publish "$amd_build" "$arm_build" "$TAGS"
publish "$amd_dev" "$arm_dev" "$DEV_TAGS"
