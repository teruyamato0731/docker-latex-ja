#!/usr/bin/env bash
set -euo pipefail

: "${GITHUB_WORKSPACE:?}" "${LATEX_IMAGE:?}"
if [[ "$LATEX_IMAGE" == -* ]]; then
    echo "Invalid image reference: $LATEX_IMAGE" >&2
    exit 1
fi
workspace="$(realpath -e -- "$GITHUB_WORKSPACE")"
directory="${LATEX_WORKING_DIRECTORY:-.}"
if [[ "$directory" == /* ]]; then
    echo 'working-directory must be relative to the workspace' >&2
    exit 1
fi
workdir="$(realpath -e -- "$workspace/$directory")"
if [[ ! -d "$workdir" ]]; then
    echo "Not a directory: $directory" >&2
    exit 1
fi
case "$workdir" in
    "$workspace") container_workdir=/work ;;
    "$workspace"/*) container_workdir="/work/${workdir#"$workspace"/}" ;;
    *) echo 'working-directory must stay inside the workspace' >&2; exit 1 ;;
esac

args=()
while IFS= read -r arg; do
    if [[ -n "$arg" ]]; then
        args+=("$arg")
    fi
done <<< "${LATEX_ARGS:-}"

# A floating latest tag should refresh even on a persistent runner.
pull=()
if [[ "$LATEX_IMAGE" == *:latest ]]; then
    pull=(--pull always)
fi

exec docker run --rm --network none "${pull[@]}" \
    --user "$(id -u):$(id -g)" \
    --volume "$workspace:/work" \
    --workdir "$container_workdir" \
    "$LATEX_IMAGE" latexmk "${args[@]}"
