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
not inside the development container. Install Poppler's PDF inspection
tools and Adobe-Japan1 mapping data on the host before running the smoke
tests. On Ubuntu/Debian:

```sh
sudo apt-get update
sudo apt-get install --no-install-recommends poppler-utils poppler-data
```

These are inspection dependencies only; the Docker images do not require them.
Run the standard smoke tests:

```sh
docker build --pull -t latex-ja:dev .
bash tests/smoke.sh latex-ja:dev

# Requires Node.js 20+ and the Dev Container CLI.
npm install --global @devcontainers/cli@0.90.0
docker build --target devcontainer -t latex-ja:devcontainer-local .
bash tests/devcontainer-smoke.sh latex-ja:devcontainer-local
```

Both standard smoke-test scripts accept an optional second argument for the
PDF output directory. Tests use fresh temporary workspaces and verify PDF and bibliography
generation, references and glyphs, as well as embedding of all listed PDF
fonts, the presence of the expected Mincho and Gothic fonts, and Japanese text
extraction. The build-only smoke tests run offline. CI ensures both the
Poppler tools and Adobe-Japan1 data are available on the host; the image
dependencies are unchanged. The standard smoke test builds the Harano Aji samples
with LuaLaTeX and upLaTeX (pxchfon).
The Dev Container test also checks user identity, UID/GID, permissions,
locale, sudo, Git, cache generation and latexindent formatting.

The optional compatibility test independently builds the explicit
dvipdfmx-map alternative and the previous IPAex configuration with the
same PDF verifier. Run it locally when changing TeX Live or font packages:

```sh
bash tests/uplatex-font-smoke.sh latex-ja:dev
```

It also accepts an optional PDF output directory. CI runs it only on stable
release tags and manual workflow dispatch, not on pull requests or main
pushes.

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
upLaTeX sample and a multi-command script. Existing direct Docker smoke tests for both engines and
Dev Container checks remain intact.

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
scope `latex-ja-linux-amd64`. Only the Dev Container target exports it
(`mode=max`): this target includes the shared builder stage, so one
export covers both variants. GitHub's normal branch cache-access rules
apply. Export failures are non-fatal, with a two-minute export timeout.

All builds still pull the base image and run both standard smoke tests.
Stable version tags and manual dispatch also run the optional upLaTeX
font compatibility test. Cache hits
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

Sample PDFs are saved in the `latex-ja-samples` and
`latex-ja-devcontainer-samples` artifacts for 30 days. Release and manual runs also include the
alternative upLaTeX PDFs in `latex-ja-samples`.

Only main pushes and stable version tag pushes publish to GHCR, after both
standard tests pass (and the compatibility test passes for release tags).
Docker official Actions handle building, metadata and login.
The Dev Container CLI starts the local image for testing; its temporary
UID/GID-adjusted derivative is not published.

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

Verify the tag workflow and both published images before creating the GitHub
Release. Update the Action default image and versioned documentation
examples before creating a new release tag. Publish stable tags in increasing order and never reuse them.

GHCR packages start private by default; maintainers must ensure the package
is public to allow anonymous pulls. The repository's visibility is separate.
APT versions are intentionally not pinned; rebuilds of the same commit can
differ. Use image digests for exact image references.

## Licensing

Repository-owned code is MIT-licensed. Ubuntu, TeX Live, fonts and other
installed components retain their own licenses. Package copyright files
are distributed under `/usr/share/doc` subject to Ubuntu's packaging conventions.
