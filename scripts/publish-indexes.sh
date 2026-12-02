#!/usr/bin/env bash
set -euo pipefail

dir="${1:?Usage: bash scripts/publish-indexes.sh DIGEST_DIR}"
: "${IMAGE:?}" "${GITHUB_SHA:?}" "${GITHUB_RUN_ID:?}"

amd="$dir/image-digests-amd64/digests.json"
arm="$dir/image-digests-arm64/digests.json"

validate() {
    local file="$1" arch="$2"
    jq -e --arg image "$IMAGE" --arg arch "$arch" \
        --arg commit "$GITHUB_SHA" --arg run "$GITHUB_RUN_ID" '
        .image == $image and .arch == $arch and .commit == $commit and .run == $run
        and (.build | test("^sha256:[a-f0-9]{64}$"))
        and (.dev | test("^sha256:[a-f0-9]{64}$"))
        and (.tags | type == "array" and length > 0)
        and (.dev_tags | type == "array" and length > 0)
        and (all(.tags[], .dev_tags[]; startswith($image + ":")))
    ' "$file" >/dev/null
}

validate "$amd" amd64
validate "$arm" arm64
# Both matrix jobs must agree on the public tag set.
diff -u <(jq -S '{tags, dev_tags}' "$amd") <(jq -S '{tags, dev_tags}' "$arm")

publish_variant() {
    local field="$1" tag_field="$2" amd_digest arm_digest tag raw
    local -a args=() tags=()
    amd_digest="$(jq -er --arg field "$field" '.[$field]' "$amd")"
    arm_digest="$(jq -er --arg field "$field" '.[$field]' "$arm")"
    mapfile -t tags < <(jq -er --arg field "$tag_field" '.[$field][]' "$amd")
    (("${#tags[@]}" > 0))
    for tag in "${tags[@]}"; do
        args+=(--tag "$tag")
    done

    # Ensure the sources are individual image manifests, not nested indexes.
    for digest in "$amd_digest" "$arm_digest"; do
        docker buildx imagetools inspect --raw "$IMAGE@$digest" |
            jq -e 'has("config") and has("layers") and (has("manifests") | not)' >/dev/null
    done

    docker buildx imagetools create "${args[@]}" "$IMAGE@$amd_digest" "$IMAGE@$arm_digest"

    # Verify each published tag points to precisely the two tested platforms.
    for tag in "${tags[@]}"; do
        raw="$(docker buildx imagetools inspect --raw "$tag")"
        jq -e --arg amd "$amd_digest" --arg arm "$arm_digest" '
            (.manifests | length == 2)
            and any(.manifests[]; .digest == $amd and .platform.os == "linux" and .platform.architecture == "amd64")
            and any(.manifests[]; .digest == $arm and .platform.os == "linux" and .platform.architecture == "arm64")
        ' <<< "$raw" >/dev/null
        docker buildx imagetools inspect "$tag"
    done
}

publish_variant build tags
publish_variant dev dev_tags
