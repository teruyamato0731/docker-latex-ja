#!/usr/bin/env bash
set -euo pipefail
shopt -s inherit_errexit

: "${IMAGE:?}" "${ARCH:?}" "${TEST_IMAGE:?}" "${DEV_TEST_IMAGE:?}"
: "${TAGS:?}" "${DEV_TAGS:?}" "${RUNNER_TEMP:?}"
: "${GITHUB_RUN_ID:?}" "${GITHUB_RUN_ATTEMPT:?}" "${GITHUB_SHA:?}" "${GITHUB_REF:?}"

case "$ARCH" in
    amd64|arm64) ;;
    *) echo "Unexpected architecture: $ARCH" >&2; exit 1 ;;
esac
[[ "$GITHUB_RUN_ID" =~ ^[0-9]+$ && "$GITHUB_RUN_ATTEMPT" =~ ^[1-9][0-9]*$ ]]
[[ "$GITHUB_SHA" =~ ^[a-f0-9]{40}$ ]]
case "${GITHUB_EVENT_NAME:-}:$GITHUB_REF" in
    push:refs/heads/main|push:refs/tags/v*) ;;
    *) echo 'Publication is only allowed on main or release pushes' >&2; exit 1 ;;
esac

out="$RUNNER_TEMP/image-digests"
mkdir -p "$out"
rm -f "$out/digests.json"
prefix="staging-$GITHUB_RUN_ID-$GITHUB_RUN_ATTEMPT-$ARCH"

push_image() {
    local image="$1" tag="$2" log="$3" digest local_digest raw
    test "$(docker image inspect --format '{{.Os}}/{{.Architecture}}' "$image")" = "linux/$ARCH"
    # With the containerd store, platform-specific inspect returns the
    # selected manifest digest, not the classic store's config digest.
    local_digest="$(docker image inspect --platform "linux/$ARCH" --format '{{.Id}}' "$image")"
    [[ "$local_digest" =~ ^sha256:[a-f0-9]{64}$ ]]
    docker image tag "$image" "$IMAGE:$tag"
    # Push exactly the tested local platform, not the UID-adjusted derivative.
    docker image push --platform "linux/$ARCH" "$IMAGE:$tag" | tee "$log" >&2
    digest="$(sed -nE 's/.*digest: (sha256:[a-f0-9]{64}) size: .*/\1/p' "$log")"
    [[ "$digest" =~ ^sha256:[a-f0-9]{64}$ ]]
    # The platform push must preserve the tested manifest exactly.
    if [[ "$digest" != "$local_digest" ]]; then
        echo "Pushed digest differs from tested manifest: $digest != $local_digest" >&2
        return 1
    fi
    raw="$(docker buildx imagetools inspect --raw "$IMAGE@$digest")"
    jq -e '
        .schemaVersion == 2 and (.config.digest | test("^sha256:[a-f0-9]{64}$"))
        and (.layers | type == "array") and (has("manifests") | not)
    ' <<< "$raw" >/dev/null
    printf '%s\n' "$digest"
}

build_digest="$(push_image "$TEST_IMAGE" "$prefix" "$out/build-push.log")"
dev_digest="$(push_image "$DEV_TEST_IMAGE" "$prefix-devcontainer" "$out/dev-push.log")"
test "$build_digest" != "$dev_digest"

jq -n \
    --arg image "$IMAGE" --arg arch "$ARCH" \
    --arg commit "$GITHUB_SHA" --arg ref "$GITHUB_REF" \
    --arg run "$GITHUB_RUN_ID" --arg attempt "$GITHUB_RUN_ATTEMPT" \
    --arg build "$build_digest" --arg dev "$dev_digest" \
    --arg tags "$TAGS" --arg dev_tags "$DEV_TAGS" \
    '{image: $image, arch: $arch, commit: $commit, ref: $ref, run: $run,
      attempt: ($attempt | tonumber), build: $build, dev: $dev,
      tags: ($tags | split("\n") | map(select(length > 0)) | sort),
      dev_tags: ($dev_tags | split("\n") | map(select(length > 0)) | sort)}' \
    > "$out/digests.json.tmp"
mv "$out/digests.json.tmp" "$out/digests.json"
