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

The [workflow](../.github/workflows/ci.yml) builds and tests both variants
on pull requests, main pushes, stable version tag pushes and manual dispatch.
Pull requests changing only `README.md`, `docs/**` or `LICENSE` skip
the workflow. Changes to the Dockerfile, CI, tests, repository Dev Container
configuration, or any other files still trigger it. Main and release pushes
always build, preserving the SHA-tag and stable-tag publication policy.
Superseded PR runs are cancelled; main, tag and manual runs are independent.
The build matrix uses native runners (`ubuntu-26.04` for linux/amd64 and
`ubuntu-26.04-arm` for linux/arm64), with no QEMU setup. Each job checks
the runner, Docker daemon and both image architectures and reports image
sizes in bytes from Docker image inspection (not compressed download sizes).
Both matrix jobs run the same tests, including the Composite Action.

If branch protection is configured in the future, avoid requiring a check
from a path-filtered workflow: GitHub can leave skipped checks pending.
Use a lightweight always-running required check if needed.

### Docker Engine and image store

CI uses the [Docker driver](https://docs.docker.com/build/builders/drivers/docker/)
with the [containerd image store](https://docs.docker.com/engine/storage/containerd/).
The official setup-docker Action enables the containerd snapshotter; the
setup-buildx Action selects the Docker Engine's integrated BuildKit.
The workflow verifies both settings before building. This also supports
the [GitHub Actions cache backend](https://docs.docker.com/build/cache/backends/gha/).

Both build targets are tagged directly in the local image store by the
Docker driver, without an explicit Docker tar export/load. Smoke tests
and publication use these local images as before. Provenance and SBOM
attestations are explicitly disabled to preserve the existing publication
format rather than introducing an attestation index as a side effect of
changing the image store.

This configuration applies only to CI; users and maintainers do not need
to change their local Docker Engine settings. Compare total job time,
including Docker setup, cache transfer and tests, to evaluate the benefit.

### Build cache

| Trigger | Persistent BuildKit cache | Publication |
| --- | --- | --- |
| Pull request | Import and export | No |
| Main push | Import and export | SHA tags |
| Stable version tag | Disabled | Stable tags |
| Manual dispatch | Disabled | No |

PR and main builds import the GitHub Actions cache with the architecture
scopes `latex-ja-linux-amd64` and `latex-ja-linux-arm64`. Only the Dev
Container target exports its architecture-specific cache
(`mode=max`): this target includes the shared builder stage, so one
export covers both variants. GitHub's normal branch cache-access rules
apply. Export failures are non-fatal, with a two-minute export timeout.

All builds still pull the base image and run both smoke tests. Cache hits
can reuse APT installation layers even when newer packages exist. Release
and manual runs import no persistent cache and build the first target
with `no-cache: true`; the second target reuses the freshly constructed
common layers from the same Buildx builder, with no persistent cache
import or export. This refreshes APT installation steps without building
the shared environment twice. APT dependencies are not pinned.

The first cached run may take longer to populate the cache. Compare warm
runs with the previous timings, including cache import/export and image
loading, before judging the improvement.

### Test artifacts and publication

Sample PDFs are saved for 30 days as four artifacts:
`latex-ja-samples-amd64`, `latex-ja-samples-arm64`,
`latex-ja-devcontainer-samples-amd64`, and
`latex-ja-devcontainer-samples-arm64`. Each contains both engines' PDFs.
Download the desired artifact from the workflow run page or use
`gh run download RUN_ID --name latex-ja-samples-arm64`.
The earlier workflows through v0.4.0 used unsuffixed artifact names.

Only main pushes and stable version tag pushes publish to GHCR. Each matrix
job pushes its two locally tested platform images (not the UID/GID-adjusted
Dev Container derivative) to staging tags containing the run ID, run
attempt and architecture. It records their immutable manifest digests,
public tag sets and workflow identity in a per-architecture artifact.
After both jobs succeed, the publish job validates both records, verifies
the source manifests and previews both indexes before writing public tags.
It creates indexes from the immutable digests without rebuilding, then
checks that every published tag contains exactly the two expected Linux
platforms and their digests.

A failed architecture may leave staging images but cannot start the index
job. Staging tags are not user-facing and are not automatically removed.
A failed-job rerun can reuse the successful architecture's record from an
earlier attempt in the same run; a rebuilt architecture overwrites its
record and uses a new staging tag. A publish-only retry reuses the records.
Do not rerun older releases after a newer release or reuse stable version
tags: floating aliases can move backwards, and rebuilding can change
unpinned APT dependencies. Publish one stable version at a time. The two
indexes and their aliases cannot be updated atomically; a partial registry
failure requires inspection and retry before announcing a release.

Main pushes produce `sha-<full-commit-sha>` and
`sha-<full-commit-sha>-devcontainer`. Stable tags produce the release,
minor series and latest tags listed in the [README](../README.md#image-tags).
Existing releases through v0.4.0 remain amd64-only. Registry publication
is not exercised by PR workflows; Mac VS Code GUI integration is not
covered by native Linux CI.

## Release

After successful main CI and applicable manual editor checks, publish a new stable
release tag (replace the version with the new release):

```sh
git switch main
git pull --ff-only
git tag -a v0.4.0 -m "Release v0.4.0"
git push origin v0.4.0
```

Verify the tag workflow and both published indexes (including native pulls
on available Linux amd64/arm64 hosts) before creating the GitHub Release. Update the Action default image and versioned documentation
examples before creating a new release tag. Publish stable tags in increasing order and never reuse them.

GHCR packages start private by default; maintainers must ensure the package
is public to allow anonymous pulls. The repository's visibility is separate.
APT versions are intentionally not pinned; rebuilds of the same commit can
differ. Use image digests for exact image references.

### Attach sample PDFs

For a multi-platform release, download the two Build-only artifacts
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
