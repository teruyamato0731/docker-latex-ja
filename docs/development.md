# Development guide

[Back to README](../README.md)

This guide is for maintainers of the image, not document authors.

## Image structure

A single [Dockerfile](../Dockerfile) defines three stages:

- `builder`: shared LaTeX environment and build-only defaults.
- `devcontainer`: extends the builder with development utilities, the
  existing `ubuntu` user and image metadata.
- `default`: final stage, inheriting the builder without development utilities.

A plain `docker build` therefore continues to produce the build-only image.

## Develop in VS Code

Open this repository in VS Code and run **Dev Containers: Reopen in Container**.
The repository's [devcontainer.json](../.devcontainer/devcontainer.json)
builds the local `devcontainer` target so Dockerfile changes can be tested
without publishing. It explicitly sets the user and LaTeX Workshop
configuration, since Dockerfile-based Dev Container builds can replace the
metadata label ([upstream issue](https://github.com/devcontainers/spec/issues/739)).
Keep these shared settings consistent with the Dockerfile label.

Open either `tests/lualatex/main.tex` or `tests/uplatex/main.tex`, or run
inside the development container:

```sh
(cd tests/lualatex && latexmk)
(cd tests/uplatex && latexmk)
```

The output PDFs are in the respective `build/` directories. Use
**Dev Containers: Rebuild Container** after Dockerfile changes.
Check extension installation, PDF preview, formatting, SyncTeX and output
ownership manually.

## Host-side tests

Run the following from the repository root on a Linux Docker host,
not inside the development container. Poppler tools and Japanese mapping
data are provided by the images; no host Poppler installation is required.

```sh
docker build --pull -t latex-ja:dev .
bash tests/smoke.sh latex-ja:dev

# Requires Node.js 20+ and the Dev Container CLI.
npm install --global @devcontainers/cli@0.90.0
docker build --target devcontainer -t latex-ja:devcontainer-local .
bash tests/devcontainer-smoke.sh latex-ja:devcontainer-local
```

Both smoke-test scripts accept an optional second argument for the PDF
output directory. Tests use fresh temporary workspaces and verify PDF
and bibliography generation, references, glyphs, embedding of all listed
PDF fonts, Harano Aji Mincho and Gothic, and Japanese text extraction.
PDF checks run inside the images. The build-only smoke test uses the
default image command for both engines and one offline container for
PDF inspection. The Dev Container test also checks user identity, UID/GID,
permissions, locale, sudo, Git, cache generation and latexindent formatting.

To test the public-image configuration in VS Code before release, build
`latex-ja:devcontainer-local` as above. Create a separate temporary document
workspace containing only an image-based Dev Container configuration
(`"image": "latex-ja:devcontainer-local"`), not the repository's build-based
configuration. Reopen it in VS Code and verify that LaTeX Workshop installs
automatically and the project recipe is present. Copy the sample document
and its shared content from `tests/` if needed. Set the viewer output path
as described in the [Dev Container guide](devcontainer.md#latex-workshop).
This checks editor metadata consumption independently of the repository's
explicit settings and the CLI smoke test.

## Composite Action

The repository root contains `action.yml`, which invokes
`scripts/action.sh`. The Action runs a Bash script inside the build-only
image (default: `latexmk`). Inputs are passed as environment variables;
the host shell does not evaluate the script. See the
[GitHub Action guide](action.md) for the public API.

CI exercises the local Action via `uses: ./` with the just-built
`latex-ja:ci` image in a fresh workspace subdirectory, using the short
upLaTeX sample and a multi-command script that also inspects the PDF.
Existing direct Docker smoke tests for both engines and Dev Container
checks remain intact.

The Action default image is pinned to its release version. Update the
default in `action.yml` and the corresponding documentation before tagging
each release; the release validation step checks the tag format and that
the release tag matches the image default.
The Action with default inputs can be used after the release image has
been published. During development use an existing image or a locally
built image via the explicit `image` input.

## CI and publication

The [workflow](../.github/workflows/ci.yml) runs on pull requests, main pushes,
version tag pushes and manual dispatch. PRs changing only README.md,
docs/** or LICENSE skip CI. Superseded PR runs are cancelled.

| Trigger | Persistent BuildKit cache | GHCR publication |
| --- | --- | --- |
| Pull request | Import and export | No |
| Main push | Import and export | No |
| Manual dispatch | Disabled | No |
| Stable release tag push | Disabled | Stable tags |

Only stable release tag pushes in the upstream repository can publish.
SHA-tagged images are no longer generated; existing registry images
are not deleted. Release preparation validates the tag format and
Action default image version and generates tags and OCI labels with
docker/metadata-action. The publication script regression test runs
on all triggers.

### Native builds and cache

Both modes call the same [build workflow](../.github/workflows/build.yml)
on native Ubuntu 26.04 AMD64 and ARM64 runners, without QEMU.
They use the standard runner Docker Engine and the default
`docker-container` driver of [docker/setup-buildx-action](https://github.com/docker/setup-buildx-action).
No custom Docker daemon or image-store configuration is needed.
Local builds load one native image at a time using build-push-action
`load`; release builds use the image exporter and pull the exact
manifest digests. Only the release caller and publication job have
packages write permission. Other callers have contents read permission.

PR and main builds use architecture-specific GHA cache scopes
`latex-ja-linux-amd64` and `latex-ja-linux-arm64`. The first build
imports the cache; both targets share one builder and the Dev Container
target exports the cache once (`mode=max`, non-fatal export errors,
two-minute timeout). Release and manual builds disable persistent
cache and use `no-cache: true` for the first target. The second target
reuses the freshly built common layers. All builds pull the base image;
APT dependencies are not pinned.

### Tests and artifacts

Both variants are built before the tests. Each job verifies the native
runner and both image architectures, installs the Dev Container CLI,
and runs the existing smoke scripts concurrently via
[`tests/smoke-parallel.sh`](../tests/smoke-parallel.sh).
Each script retains sequential engine tests and private workspaces.
The wrapper waits for both workers and reports separate logs and exit
codes. The Composite Action test runs afterwards. See
[study #16](https://github.com/teruyamato0731/docker-latex-ja/pull/16) and
[PR #17](https://github.com/teruyamato0731/docker-latex-ja/pull/17) for the parallelism evaluation.

After all tests pass, the two PDFs per variant are saved for 30 days:
`latex-ja-samples-amd64`, `latex-ja-samples-arm64`,
`latex-ja-devcontainer-samples-amd64` and
`latex-ja-devcontainer-samples-arm64`.
On test failure, the job fails and the separate smoke logs are retained
as `latex-ja-smoke-logs-ARCH` where available. Failed jobs do not upload
release PDFs or digests. Cancellation may interrupt cleanup and log
upload; GitHub-hosted runners are disposable.

### Release publication

Release builds export each single-platform manifest by digest with
push-by-digest and name-canonical enabled, then pull those exact
manifests for testing. Provenance and SBOM attestations remain disabled
to keep single-platform manifests. After all tests succeed, each
architecture uploads `image-digests-ARCH` containing `build` and `dev`
digest files. Only after both native jobs succeed does the publication
job use these same-run artifacts to preview both indexes and publish
the six stable tags listed in the [README](../README.md#image-tags).
Every tag is checked against the expected platform/digest pairs.
See [PR #10](https://github.com/teruyamato0731/docker-latex-ja/pull/10) for the digest publication
validation.

A failed release build or test may leave an untagged manifest in GHCR.
It may already be pullable by digest in a public package; do not
indiscriminately delete untagged manifests because indexes can reference
them. Failed-job reruns can reuse successful jobs' same-run artifacts;
publish-only retries reuse both digest artifacts. Publish stable
releases sequentially, never reuse stable tags or rerun older releases
after newer ones. The two indexes and aliases cannot be updated
atomically.

Starting with v0.5.0, both image variants support native AMD64 and ARM64;
earlier releases remain AMD64-only. Mac VS Code GUI integration is not
covered by native Linux CI.

## Release

After successful main CI and applicable manual editor checks, publish a new stable
release tag (replace the version with the new release):

```sh
git switch main
git pull --ff-only
tag=vMAJOR.MINOR.PATCH  # Replace with the new release version.
git tag -a "$tag" -m "Release $tag"
git push origin "$tag"
```

Verify the tag workflow and both published indexes (including native pulls
on available Linux amd64/arm64 hosts) before creating the GitHub Release. Update the Action default image and versioned documentation
examples before creating a new release tag. Publish stable tags in increasing order and never reuse them.

GHCR packages start private by default; maintainers must ensure the package
is public to allow anonymous pulls. The repository's visibility is separate.
APT versions are intentionally not pinned; rebuilds of the same commit can
differ. Use image digests for exact image references.

### Attach sample PDFs

Starting with v0.5.0, download the two Build-only artifacts
from the successful workflow run triggered by that exact release tag
(not a PR, main push, manual run, or the Dev Container artifacts).
Attach both engines' PDFs for each architecture. Keep the original bytes
and rename only the release assets to
`docker-latex-ja-ENGINE-ARCH-vMAJOR.MINOR.PATCH.pdf`.
For releases through v0.4.0, the existing amd64-only convention is
`docker-latex-ja-ENGINE-vMAJOR.MINOR.PATCH.pdf`.
Download the artifacts before their 30-day retention period expires.

After verifying the tag, run ID, commit and successful conclusion,
use the authenticated GitHub CLI from this repository. Set `tag` and
`run_id` to the new release tag and its successful run ID:

```sh
work="$(mktemp -d)"
for arch in amd64 arm64; do
  gh run download "$run_id" --name "latex-ja-samples-$arch" --dir "$work/$arch"
  for engine in lualatex uplatex; do
    cp "$work/$arch/$engine.pdf" "$work/docker-latex-ja-$engine-$arch-$tag.pdf"
  done
done
gh release upload "$tag" "$work"/docker-latex-ja-*.pdf
```

Alternatively attach the four renamed files when creating the Release
in the editor. Confirm all published files can be downloaded and match
the original bytes:

```sh
gh release download "$tag" --pattern "docker-latex-ja-*.pdf" --dir "$work/verified"
for arch in amd64 arm64; do
  for engine in lualatex uplatex; do
    cmp "$work/$arch/$engine.pdf" "$work/verified/docker-latex-ja-$engine-$arch-$tag.pdf"
  done
done
rm -rf -- "$work"
```

Do not replace existing assets or regenerate PDFs to fill a missing
artifact; investigate any mismatch before proceeding.

## Licensing

Repository-owned code is MIT-licensed. Ubuntu, TeX Live, fonts and other
installed components retain their own licenses. Package copyright files
are distributed under `/usr/share/doc` subject to Ubuntu's packaging conventions.
