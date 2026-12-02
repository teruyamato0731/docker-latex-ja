# docker-latex-ja

[![CI](https://github.com/teruyamato0731/docker-latex-ja/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/teruyamato0731/docker-latex-ja/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/teruyamato0731/docker-latex-ja)](https://github.com/teruyamato0731/docker-latex-ja/releases)
[![License](https://img.shields.io/github/license/teruyamato0731/docker-latex-ja)](LICENSE)

[Container image on GHCR](https://github.com/users/teruyamato0731/packages/container/package/latex-ja)

Ubuntu-based Docker images for Japanese LaTeX documents with LuaLaTeX,
upLaTeX, and latexmk. Use the build-only image for Docker and CI without
local TeX Live, or the optional Dev Container variant for editing.

## Features

- Ubuntu 26.04 LTS and APT-managed TeX Live
- LuaLaTeX (LuaTeX-ja) and upLaTeX (dvipdfmx)
- latexmk, Biber, BibTeX and upBibTeX
- Noto CJK and IPAex fonts, standard mathematical and academic packages
- `linux/amd64` initially; other architectures are not tested
- CI smoke tests for both engines before publication
- Optional Dev Container variant with a regular Ubuntu user and LaTeX Workshop metadata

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

The Dev Container image extends the same LaTeX environment with the existing
Ubuntu `ubuntu` user, passwordless sudo, Git, SSH client, Japanese locale,
VS Code Server prerequisites, and the `latexindent` formatter
(`texlive-extra-utils`). LuaLaTeX caches are stored in the user's
home directory and reused during the lifetime of the container.

Starting with v0.2.0, create `.devcontainer/devcontainer.json` in your
document repository:

```json
{
  "name": "Japanese LaTeX",
  "image": "ghcr.io/teruyamato0731/latex-ja:0.2.0-devcontainer"
}
```

The `devcontainer` tag tracks the most recent stable Dev Container release.
No local Dockerfile or additional user setup is needed. Install the
[Dev Containers extension](https://marketplace.visualstudio.com/items?itemName=ms-vscode-remote.remote-containers)
on the host and run **Dev Containers: Reopen in Container**. Image metadata
selects the `ubuntu` user, enables Linux UID/GID adjustment, and configures
LaTeX Workshop to be installed when VS Code attaches.

Open the document repository in the container and run `latexmk` from the
document directory or use LaTeX Workshop's recipe. The recipe intentionally
does not force `-pdf` or `-lualatex`, so the project's `.latexmkrc` controls
the engine. For the example `.latexmkrc` above, set the following in your
project's `.vscode/settings.json` so the PDF viewer finds the output:

```json
{
  "latex-workshop.latex.outDir": "%DIR%/build"
}
```

Adjust that setting to match your document's output directory. The image
does not force an output directory, auto-build timing, or editor theme.

CI exercises the Dev Container CLI, Linux user/permission setup, and both
LaTeX engines, as well as `latexindent` formatting. VS Code Server startup,
extension installation, PDF preview,
and SyncTeX are not tested by CI. Only `linux/amd64` is currently tested.
On ARM hosts, an amd64 container requires emulation support.

## Image tags and releases

| Purpose | Build-only | Dev Container (from v0.2.0) |
| --- | --- | --- |
| Specific release | `0.2.0` | `0.2.0-devcontainer` |
| Minor series | `0.2` | `0.2-devcontainer` |
| Latest stable | `latest` | `devcontainer` |
| Main-branch build | `sha-<full-commit-sha>` | `sha-<full-commit-sha>-devcontainer` |

Publish a release by pushing a stable tag such as `v0.2.0` after CI succeeds
on main. Both variants are built and tested before either is published.
Publish stable tags in increasing version order, and do not reuse release tags.
The workflow publishes the locally built images after testing. Dev Container
CLI may create a temporary derived image to adjust UID/GID; the original
portable image is published, not the runner-specific derivative. APT package
versions are intentionally not pinned; rebuilds can differ even at the same
Git commit. Pin an image digest for stricter reproducibility. This does not
imply byte-for-byte reproducible PDFs.

GitHub Packages creates the package as private by default. The maintainer must
change package visibility to public after initial publication to enable
anonymous pulls. The repository itself is public independently of package
visibility.

## Development

### VS Code Dev Containers

This repository includes `.devcontainer/devcontainer.json` for developing and
manually testing the Dev Container image. Open the repository in VS Code and
run **Dev Containers: Reopen in Container**. Unlike the published-image example,
this configuration builds the `devcontainer` target from the checked-out
Dockerfile, so local Dockerfile changes can be tested by rebuilding the container.
The repository configuration explicitly supplies the user and LaTeX Workshop
settings because Dockerfile-based Dev Container builds may replace the image's
metadata label. It also sets the PDF output directory to match the samples.
The published image retains its metadata for image-based configurations.

Open either `tests/lualatex/main.tex` or `tests/uplatex/main.tex` and use
LaTeX Workshop's build recipe and PDF viewer. Alternatively, run from the
repository root inside the container:

```sh
(cd tests/lualatex && latexmk)
(cd tests/uplatex && latexmk)
```

The PDFs are written to `tests/lualatex/build/main.pdf` and
`tests/uplatex/build/main.pdf`. Use **Dev Containers: Rebuild Container** after
changing the Dockerfile. The Docker-based CI checks below run on the host,
not inside this development container.

### Host-side checks

GitHub Actions builds and tests the image on pull requests and pushes to main.
Only main pushes and stable version-tag pushes publish images to GHCR.
Normal users do not need to build the image locally. Maintainers may optionally
run the equivalent checks:

```sh
docker build --pull -t latex-ja:dev .
bash tests/smoke.sh latex-ja:dev

# Requires Node.js 20+ and the Dev Container CLI on the host.
npm install --global @devcontainers/cli@0.90.0
docker build --target devcontainer -t latex-ja:devcontainer-local .
bash tests/devcontainer-smoke.sh latex-ja:devcontainer-local
```

The smoke tests compile independent LuaLaTeX/Biber and upLaTeX/upBibTeX
documents with Japanese text, fonts, math, PDF images, tables, cross-references,
and citations in fresh temporary directories. The build-only smoke tests
run with networking disabled. Both test scripts accept an optional second
argument for exporting PDFs. CI stores the samples as `latex-ja-samples`
and `latex-ja-devcontainer-samples` artifacts.

## License

The Dockerfile, tests, and repository-owned code are MIT-licensed. Ubuntu,
TeX Live, fonts, and all other installed components retain their respective
licenses. The image is distributed with the package copyright files under
`/usr/share/doc` subject to Ubuntu's base-image packaging conventions.
