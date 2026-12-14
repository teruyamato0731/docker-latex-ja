# GitHub Action guide

[Back to README](../README.md)

The Composite Action runs commands in the build-only Docker image on a
Linux runner with Docker and Bash. It is available starting with v0.3.0.
Starting with v0.5.0, the default image supports native `linux/amd64` and
`linux/arm64`, and CI tests the Action on both architectures. Docker selects
the platform automatically. Releases through v0.4.0 use amd64-only images.
By default it runs `latexmk`; configure the TeX engine, entry point and
output directory in the project's [`.latexmkrc`](build.md#latexmk-configuration).

## Quick start

Create `.github/workflows/pdf.yml`:

```yaml
name: Build PDF

on:
  push:
  pull_request:
  workflow_dispatch:

permissions:
  contents: read

jobs:
  build:
    runs-on: ubuntu-26.04
    steps:
      - uses: actions/checkout@v7
        with:
          persist-credentials: false

      - uses: teruyamato0731/docker-latex-ja@v0.5.0

      - uses: actions/upload-artifact@v7
        with:
          name: document
          path: build/main.pdf
          if-no-files-found: error
```

Use `ubuntu-26.04-arm` instead of `ubuntu-26.04` for a native ARM64 runner.
Adjust the artifact path to match the document configuration. The Action
does not upload artifacts or require registry authentication for the
public image.

## Inputs

| Input | Default | Description |
| --- | --- | --- |
| `image` | `ghcr.io/teruyamato0731/latex-ja:0.5.0` | Build-only Docker image (tag or digest) |
| `working-directory` | `.` | Existing directory relative to the checked-out workspace |
| `run` | `latexmk` | Nonempty Bash script executed inside the container |

The Action mounts the entire checked-out workspace at `/work` and runs
as the runner's UID/GID. The working directory must resolve inside the
workspace. Container networking is disabled, and the script's exit
status determines the step result. The Action has no outputs.

## Custom commands

```yaml
- uses: teruyamato0731/docker-latex-ja@v0.5.0
  with:
    working-directory: docs/thesis
    run: latexmk -Werror main.tex
```

Multiple commands use normal Bash syntax:

```yaml
- uses: teruyamato0731/docker-latex-ja@v0.5.0
  with:
    run: |
      lualatex --version
      latexmk -Werror
```

The script runs with `bash --noprofile --norc -e -o pipefail -c` inside the
container. Use standard Bash quoting for filenames with spaces. The
host shell does not evaluate the script. Runner environment variables
are not forwarded automatically; paths refer to the container filesystem.
Only commands and tools installed in the selected image are available.

Use trusted images, document sources and scripts. Do not interpolate
untrusted GitHub expression values into the script. Network isolation is
not a complete security sandbox.

## Image versions

The default image is pinned to the Action's release. To follow the
newest stable image instead, explicitly use:

```yaml
- uses: teruyamato0731/docker-latex-ja@v0.5.0
  with:
    image: ghcr.io/teruyamato0731/latex-ja:latest
```

Explicit `:latest` references are pulled on every invocation. Other
references use Docker's default pull-if-missing policy, including local
test images. For stricter reproducibility, pin an image digest.

## Direct Docker alternative

The Action is optional. The same build can be performed directly on a
Linux Docker runner:

```yaml
- name: Build PDF
  run: |
    docker run --rm --network none \
      --user "$(id -u):$(id -g)" \
      --volume "$GITHUB_WORKSPACE:/work" \
      ghcr.io/teruyamato0731/latex-ja:0.5.0
```

See the [build guide](build.md) for details.
