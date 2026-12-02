#!/usr/bin/env bash
set -euo pipefail

: "${IMAGE:?}" "${ARCH:?}" "${TEST_IMAGE:?}" "${DEV_TEST_IMAGE:?}"
: "${TAGS:?}" "${DEV_TAGS:?}" "${RUNNER_TEMP:?}"
: "${GITHUB_RUN_ID:?}" "${GITHUB_RUN_ATTEMPT:?}" "${GITHUB_SHA:?}"

case "$ARCH" in
    amd64|arm64) ;;
    *) echo "Unexpected architecture: $ARCH" >&2; exit 1 ;;
esac

out="$RUNNER_TEMP/image-digests"
mkdir -p "$out"
prefix="staging-$GITHUB_RUN_ID-$GITHUB_RUN_ATTEMPT-$ARCH"

push_image() {
    local image="$1" tag="$2" log="$3" digest
    test "$(docker image inspect --format '{{.Os}}/{{.Architecture}}' "$image")" = "linux/$ARCH"
    docker image tag "$image" "$IMAGE:$tag"
    # Push exactly the tested local platform, not the UID-adjusted derivative.
    docker image push --platform "linux/$ARCH" "$IMAGE:$tag" | tee "$log" >&2
    digest="$(sed -nE 's/.*digest: (sha256:[a-f0-9]{64}) size: .*/\1/p' "$log")"
    [[ "$digest" =~ ^sha256:[a-f0-9]{64}$ ]]
    printf '%s\n' "$digest"
}

build_digest="$(push_image "$TEST_IMAGE" "$prefix" "$out/build-push.log")"
dev_digest="$(push_image "$DEV_TEST_IMAGE" "$prefix-devcontainer" "$out/dev-push.log")"

jq -n \
    --arg image "$IMAGE" --arg arch "$ARCH" \
    --arg commit "$GITHUB_SHA" --arg run "$GITHUB_RUN_ID" \
    --arg build "$build_digest" --arg dev "$dev_digest" \
    --arg tags "$TAGS" --arg dev_tags "$DEV_TAGS" \
    '{image: $image, arch: $arch, commit: $commit, run: $run,
      build: $build, dev: $dev,
      tags: ($tags | split("\n") | map(select(length > 0))),
      dev_tags: ($dev_tags | split("\n") | map(select(length > 0)))}' \
    > "$out/digests.json"
