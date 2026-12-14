#!/usr/bin/env bash
set -euo pipefail
shopt -s inherit_errexit
dir="${1:?Usage: bash scripts/publish-indexes.sh DIGEST_DIR}"
: "${IMAGE:?}" "${GITHUB_SHA:?}" "${GITHUB_RUN_ID:?}" "${GITHUB_RUN_ATTEMPT:?}" "${GITHUB_REF:?}"
[[ "${GITHUB_EVENT_NAME:-}" == push ]]
[[ "$GITHUB_SHA" =~ ^[a-f0-9]{40}$ && "$GITHUB_RUN_ID" =~ ^[0-9]+$ && "$GITHUB_RUN_ATTEMPT" =~ ^[1-9][0-9]*$ ]]

# Independently derive the allowed destination tags; do not trust artifact tag strings.
case "$GITHUB_REF" in
    refs/heads/main)
        build_tags=("$IMAGE:sha-$GITHUB_SHA")
        dev_tags=("$IMAGE:sha-$GITHUB_SHA-devcontainer")
        ;;
    refs/tags/v*)
        version="${GITHUB_REF#refs/tags/v}"
        [[ "$version" =~ ^(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)$ ]]
        minor="${version%.*}"
        build_tags=("$IMAGE:$version" "$IMAGE:$minor" "$IMAGE:latest")
        dev_tags=("$IMAGE:$version-devcontainer" "$IMAGE:$minor-devcontainer" "$IMAGE:devcontainer")
        ;;
    *) echo 'Unexpected publication ref' >&2; exit 1 ;;
esac
expected_build="$(printf '%s\n' "${build_tags[@]}" | jq -R . | jq -s 'sort')"
expected_dev="$(printf '%s\n' "${dev_tags[@]}" | jq -R . | jq -s 'sort')"
amd="$dir/image-digests-amd64/digests.json"
arm="$dir/image-digests-arm64/digests.json"

validate() {
    local file="$1" arch="$2"
    jq -e --arg image "$IMAGE" --arg arch "$arch" \
        --arg commit "$GITHUB_SHA" --arg ref "$GITHUB_REF" --arg run "$GITHUB_RUN_ID" \
        --argjson attempt "$GITHUB_RUN_ATTEMPT" \
        --argjson tags "$expected_build" --argjson dev_tags "$expected_dev" '
        .image == $image and .arch == $arch and .commit == $commit and .ref == $ref and .run == $run
        and (.attempt | type == "number" and floor == . and . >= 1 and . <= $attempt)
        and (.build | test("^sha256:[a-f0-9]{64}$"))
        and (.dev | test("^sha256:[a-f0-9]{64}$"))
        and .build != .dev
        and .tags == $tags and .dev_tags == $dev_tags
    ' "$file" >/dev/null
}

validate "$amd" amd64
validate "$arm" arm64

verify_index() {
    local amd_digest="$1" arm_digest="$2"
    jq -e --arg amd "$amd_digest" --arg arm "$arm_digest" '
        .schemaVersion == 2 and (.manifests | length == 2)
        and any(.manifests[]; .digest == $amd and .platform.os == "linux" and .platform.architecture == "amd64")
        and any(.manifests[]; .digest == $arm and .platform.os == "linux" and .platform.architecture == "arm64")
    ' >/dev/null
}

# Preflight both variants before writing any public tags.
preview_variant() {
    local amd_digest="$1" arm_digest="$2" digest
    test "$amd_digest" != "$arm_digest"
    for digest in "$amd_digest" "$arm_digest"; do
        docker buildx imagetools inspect --raw "$IMAGE@$digest" |
            jq -e '.schemaVersion == 2 and has("config") and has("layers") and (has("manifests") | not)' >/dev/null
    done
    docker buildx imagetools create --dry-run "$IMAGE@$amd_digest" "$IMAGE@$arm_digest" |
        verify_index "$amd_digest" "$arm_digest"
}

amd_build="$(jq -er '.build' "$amd")"
arm_build="$(jq -er '.build' "$arm")"
amd_dev="$(jq -er '.dev' "$amd")"
arm_dev="$(jq -er '.dev' "$arm")"
preview_variant "$amd_build" "$arm_build"
preview_variant "$amd_dev" "$arm_dev"

publish_variant() {
    local amd_digest="$1" arm_digest="$2" tag raw
    shift 2
    local -a args=()
    for tag in "$@"; do
        args+=(--tag "$tag")
    done

    docker buildx imagetools create "${args[@]}" "$IMAGE@$amd_digest" "$IMAGE@$arm_digest"

    # Verify every public tag, including aliases, against the tested digests.
    for tag in "$@"; do
        raw="$(docker buildx imagetools inspect --raw "$tag")"
        verify_index "$amd_digest" "$arm_digest" <<< "$raw"
        docker buildx imagetools inspect "$tag"
    done
}

publish_variant "$amd_build" "$arm_build" "${build_tags[@]}"
publish_variant "$amd_dev" "$arm_dev" "${dev_tags[@]}"
