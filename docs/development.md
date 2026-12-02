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
not inside the development container:

```sh
docker build --pull -t latex-ja:dev .
bash tests/smoke.sh latex-ja:dev

# Requires Node.js 20+ and the Dev Container CLI.
npm install --global @devcontainers/cli@0.90.0
docker build --target devcontainer -t latex-ja:devcontainer-local .
bash tests/devcontainer-smoke.sh latex-ja:devcontainer-local
```

Both scripts accept an optional second argument for the PDF output directory.
Tests use fresh temporary workspaces and verify PDF and bibliography
generation, references and glyphs. The build-only smoke tests run offline.
The Dev Container test also checks user identity, UID/GID, permissions,
locale, sudo, Git, cache generation and latexindent formatting.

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

## CI and publication

The [workflow](../.github/workflows/ci.yml) builds and tests both variants
on pull requests, main pushes, stable version tag pushes and manual dispatch.
Pull requests changing only `README.md`, `docs/**` or `LICENSE` skip
the workflow. Changes to the Dockerfile, CI, tests, repository Dev Container
configuration, or any other files still trigger it. Main and release pushes
always build, preserving the SHA-tag and stable-tag publication policy.
Superseded PR runs are cancelled; main, tag and manual runs are independent.

If branch protection is configured in the future, avoid requiring a check
from a path-filtered workflow: GitHub can leave skipped checks pending.
Use a lightweight always-running required check if needed.

### Native platform matrix

Each workflow builds and tests both image variants on native GitHub-hosted
Linux runners: `ubuntu-24.04` for amd64 and `ubuntu-24.04-arm` for arm64.
Both use the same Dockerfile, tests and containerd image store setup.
There is no QEMU emulation or cross-compilation in CI. The workflow checks
the runner architecture and local image platform before testing.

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
Container target on each runner exports its cache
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

Sample PDFs are saved in the `latex-ja-samples-<arch>` and
`latex-ja-devcontainer-samples-<arch>` artifacts for 30 days.

Only main pushes and stable version tag pushes publish to GHCR. Each
matrix job pushes its two original, locally tested platform images under
run-specific staging tags (`staging-<run-id>-<attempt>-<arch>` and its
`-devcontainer` variant) after both local smoke tests pass. It uploads
the registry digests and metadata tag sets as a small artifact. The
Dev Container CLI's temporary UID/GID-adjusted derivative is not published.

The publish job runs only after **both** architecture jobs succeed.
It assembles and verifies the two multi-platform indexes with
`docker buildx imagetools create`, using immutable registry digests rather
than rebuilding or relying on mutable staging tags. Each public tag
must contain exactly the tested linux/amd64 and linux/arm64 manifests.

Staging tags are implementation details and remain visible in the package;
they may exist even if a different architecture fails. Do not use them
as stable releases. Cleanup is deliberately not automated, since deleting
a GHCR image version can also remove manifests referenced by public indexes.
PRs and manual dispatch do not push any image. Failed-job reruns can reuse
the successful architecture's digest artifact from the same workflow run;
full reruns replace both artifacts.

Main pushes produce `sha-<full-commit-sha>` and
`sha-<full-commit-sha>-devcontainer`. Stable tags produce the release,
minor series and latest tags listed in the [README](../README.md#image-tags).

## Release

After successful main CI and manual editor checks, publish a new stable
release tag, for example:

```sh
git switch main
git pull --ff-only
git tag -a v0.3.0 -m "Release v0.3.0"
git push origin v0.3.0
```

Verify the tag workflow and both published image indexes before creating
the GitHub Release:

```sh
docker buildx imagetools inspect ghcr.io/teruyamato0731/latex-ja:0.3.0
docker buildx imagetools inspect ghcr.io/teruyamato0731/latex-ja:0.3.0-devcontainer
```

Both must contain linux/amd64 and linux/arm64. Apple Silicon VS Code
integration still requires a manual editor check. Update the versioned examples in the documentation when releasing
a new version. Publish stable tags in increasing order and never reuse them.

GHCR packages start private by default; maintainers must ensure the package
is public to allow anonymous pulls. The repository's visibility is separate.
APT versions are intentionally not pinned; rebuilds of the same commit can
differ. Use image digests for exact image references.

## Licensing

Repository-owned code is MIT-licensed. Ubuntu, TeX Live, fonts and other
installed components retain their own licenses. Package copyright files
are distributed under `/usr/share/doc` subject to Ubuntu's packaging conventions.
