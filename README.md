# docker-latex-ja

[![CI](https://github.com/teruyamato0731/docker-latex-ja/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/teruyamato0731/docker-latex-ja/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/teruyamato0731/docker-latex-ja)](https://github.com/teruyamato0731/docker-latex-ja/releases)
[![License](https://img.shields.io/github/license/teruyamato0731/docker-latex-ja)](LICENSE)

[Container image on GHCR](https://github.com/users/teruyamato0731/packages/container/package/latex-ja)

Ubuntu-based Docker image for Japanese LaTeX documents with LuaLaTeX,
upLaTeX, and latexmk. Use it as a build environment without a Dev Container or
local TeX Live installation.

## Features

- Ubuntu 26.04 LTS and APT-managed TeX Live
- LuaLaTeX (LuaTeX-ja) and upLaTeX (dvipdfmx)
- latexmk, Biber, BibTeX and upBibTeX
- Noto CJK and IPAex fonts, standard mathematical and academic packages
- `linux/amd64` initially; other architectures are not tested
- CI smoke tests for both engines before publication

The image is not a complete `texlive-full` installation. Other TeX engines
and optional packages may be present but are not part of the tested contract.

## Usage

From the root of a LaTeX project containing `.latexmkrc`:

```sh
docker run --rm \
  --user "$(id -u):$(id -g)" \
  --volume "$PWD:/work" \
  ghcr.io/teruyamato0731/latex-ja:0.1.0
```

The command assumes a POSIX shell on Linux/macOS (or WSL). On other shells,
adapt the bind mount and user options. The default working directory is
`/work`; the default command is `latexmk`. Output is written to the mounted
project, not the container. Use only trusted TeX sources; for offline builds,
`--network none` can be added. On Linux the numeric user option prevents
root-owned output. Temporary LuaTeX caches are recreated per container.

### LuaLaTeX

Example `.latexmkrc`:

```perl
$pdf_mode = 4;
$lualatex = 'lualatex %O -interaction=nonstopmode -halt-on-error -file-line-error -synctex=1 %S';
$out_dir = 'build';
@default_files = ('main.tex');
```

### upLaTeX

Example `.latexmkrc`:

```perl
$pdf_mode = 3;
$latex = 'uplatex %O -interaction=nonstopmode -halt-on-error -file-line-error -synctex=1 %S';
$dvipdf = 'dvipdfmx %O -o %D %S';
$bibtex = 'upbibtex %O %B';
$makeindex = 'mendex %O -o %D %S';
$out_dir = 'build';
@default_files = ('main.tex');
```

Both examples produce `build/main.pdf`. The same configuration works with a
compatible native TeX Live installation. See `tests/` for complete documents.

### Other commands

```sh
docker run --rm ghcr.io/teruyamato0731/latex-ja:0.1.0 lualatex --version
docker run --rm ghcr.io/teruyamato0731/latex-ja:0.1.0 uplatex --version
```

## Integration examples

Keep the document's engine, output directory, and entry point in its
`.latexmkrc`. The same source and build configuration can be used with a
compatible native TeX Live installation, a one-shot Docker invocation, or CI.
A Dev Container is optional.

### GitHub Actions

For a document repository with `main.tex` and a `.latexmkrc` like those
above, create `.github/workflows/pdf.yml`:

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
    runs-on: ubuntu-24.04
    steps:
      - uses: actions/checkout@v7
        with:
          persist-credentials: false

      - name: Build PDF
        run: |
          docker run --rm --network none \
            --user "$(id -u):$(id -g)" \
            --volume "$PWD:/work" \
            ghcr.io/teruyamato0731/latex-ja:0.1.0

      - uses: actions/upload-artifact@v7
        with:
          name: document
          path: build/main.pdf
          if-no-files-found: error
```

The image is pulled from GHCR automatically if it is not present locally.
No TeX Live setup or registry authentication is required for the public image.
Adjust the artifact path if your document uses a different output filename.

### VS Code Dev Containers (optional)

The published image is a build environment, not a full development
environment. To use it with VS Code Dev Containers, extend it in your own
document repository with a regular user, a persistent home directory within
the container, and development utilities.

Example `.devcontainer/Dockerfile`:

```dockerfile
FROM ghcr.io/teruyamato0731/latex-ja:0.1.0

USER root
RUN apt-get update \
    && apt-get install -y --no-install-recommends ca-certificates curl git \
    && rm -rf /var/lib/apt/lists/* \
    && useradd --create-home --shell /bin/bash vscode

ENV HOME=/home/vscode
USER vscode
```

Example `.devcontainer/devcontainer.json`:

```json
{
  "name": "Japanese LaTeX",
  "build": {
    "dockerfile": "Dockerfile"
  },
  "remoteUser": "vscode",
  "updateRemoteUserUID": true,
  "overrideCommand": true,
  "customizations": {
    "vscode": {
      "extensions": [
        "James-Yu.latex-workshop"
      ],
      "settings": {
        "latex-workshop.latex.outDir": "%DIR%/build",
        "latex-workshop.latex.tools": [
          {
            "name": "latexmk-project",
            "command": "latexmk",
            "args": ["%DOC%"]
          }
        ],
        "latex-workshop.latex.recipes": [
          {
            "name": "latexmk (project configuration)",
            "tools": ["latexmk-project"]
          }
        ]
      }
    }
  }
}
```

Open the document repository in the container and run `latexmk` from the
document directory or use LaTeX Workshop's recipe. The recipe intentionally
does not force `-pdf` or `-lualatex`, so the project's `.latexmkrc` controls
the engine. Adjust `latex-workshop.latex.outDir` to match that file.

The Dev Container example is provided as a starting point; VS Code Server
startup and extension integration are not covered by this project's CI.
Only `linux/amd64` is currently tested. On ARM hosts, an amd64 container
requires emulation support.

## Image tags and releases

- `sha-<full-commit-sha>`: successful main-branch builds.
- `0.1.0`: a specific release (recommended for documents).
- `0.1`: latest release in the minor series.
- `latest`: most recently published stable release.

The first release is published by pushing `v0.1.0` after CI succeeds on main.
Publish stable tags in increasing version order, and do not reuse release tags.
The workflow builds, tests, then publishes the same local image. APT package
versions are intentionally not pinned; rebuilds can differ even at the same
Git commit. Pin an image digest for stricter reproducibility. This does not
imply byte-for-byte reproducible PDFs.

GitHub Packages creates the package as private by default. The maintainer must
change package visibility to public after initial publication to enable
anonymous pulls. The repository itself is public independently of package
visibility.

## Development

GitHub Actions builds and tests the image on pull requests and pushes to main.
Only main pushes and stable version-tag pushes publish images to GHCR.
Normal users do not need to build the image locally. Maintainers may optionally
run the equivalent checks:

```sh
docker build --pull -t latex-ja:dev .
bash tests/smoke.sh latex-ja:dev
```

The smoke tests compile independent LuaLaTeX/Biber and upLaTeX/upBibTeX
documents with Japanese text, fonts, math, PDF images, tables, cross-references,
and citations in fresh temporary directories with networking disabled.

## License

The Dockerfile, tests, and repository-owned code are MIT-licensed. Ubuntu,
TeX Live, fonts, and all other installed components retain their respective
licenses. The image is distributed with the package copyright files under
`/usr/share/doc` subject to Ubuntu's base-image packaging conventions.
