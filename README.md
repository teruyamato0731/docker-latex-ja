<h1 align="center">docker-latex-ja</h1>

<p align="center">
  <strong>Japanese LaTeX environment for Docker</strong>
</p>

<p align="center">
  <a href="https://github.com/teruyamato0731/docker-latex-ja/actions/workflows/ci.yml"><img src="https://github.com/teruyamato0731/docker-latex-ja/actions/workflows/ci.yml/badge.svg?branch=main" alt="CI"></a>
  <a href="https://github.com/teruyamato0731/docker-latex-ja/releases"><img src="https://img.shields.io/github/v/release/teruyamato0731/docker-latex-ja" alt="Release"></a>
  <a href="LICENSE"><img src="https://img.shields.io/github/license/teruyamato0731/docker-latex-ja" alt="License"></a>
  <a href="https://github.com/users/teruyamato0731/packages/container/package/latex-ja"><img src="https://img.shields.io/badge/GHCR-latex--ja-2496ED?logo=docker&amp;logoColor=white" alt="GHCR: latex-ja"></a>
  <br>
  <img src="https://img.shields.io/badge/Ubuntu-26.04-E95420?logo=ubuntu&amp;logoColor=white" alt="Ubuntu 26.04">
  <img src="https://img.shields.io/badge/platform-amd64%20%7C%20arm64-0078D4" alt="Platforms: amd64 and arm64">
  <img src="https://img.shields.io/badge/LaTeX-LuaLaTeX%20%7C%20upLaTeX-008080?logo=latex&amp;logoColor=white" alt="LuaLaTeX and upLaTeX">
</p>

<p align="center">
  <a href="docs/build.md">Build guide</a> |
  <a href="docs/action.md">GitHub Action</a> |
  <a href="docs/devcontainer.md">Dev Container</a>
</p>

## Features

- Ubuntu 26.04 LTS and APT-managed TeX Live
- LuaLaTeX (LuaTeX-ja) and upLaTeX (dvipdfmx)
- latexmk, Biber, BibTeX, upBibTeX, Harano Aji, Noto CJK and IPAex fonts
- Poppler PDF tools (`pdffonts`, `pdftotext`, `pdfinfo`, etc.) with Japanese mapping data
- Composite GitHub Action for running LaTeX commands
- Optional Dev Container with Git, sudo, latexindent and LaTeX Workshop configuration
- CI smoke tests for both engines, including PDF font embedding and Japanese text extraction; [sample PDFs in workflow artifacts](https://github.com/teruyamato0731/docker-latex-ja/actions/workflows/ci.yml)

Starting with v0.5.0, both image variants support native `linux/amd64` and
`linux/arm64`, including Docker Desktop on Apple Silicon. Releases through
v0.4.0 are amd64-only.
This is not a full `texlive-full` installation.

[Sample PDFs in Releases](https://github.com/teruyamato0731/docker-latex-ja/releases)
show the output of the corresponding release CI.

## Quick start

### Docker

From a document project containing `.latexmkrc`:

```sh
docker run --rm \
  --user "$(id -u):$(id -g)" \
  --volume "$PWD:/work" \
  ghcr.io/teruyamato0731/latex-ja:0.5.0
```

The default command is `latexmk`. Output is written to the mounted project.
See the [build guide](docs/build.md) for LuaLaTeX/upLaTeX configurations
and Apple Silicon usage. Docker automatically selects the native platform
from the multi-platform image.

### GitHub Actions

Use the Composite Action on a Linux Docker runner:

```yaml
steps:
  - uses: actions/checkout@v7
  - uses: teruyamato0731/docker-latex-ja@v0.5.0
  - uses: actions/upload-artifact@v7
    with:
      name: document
      path: build/main.pdf
```

The Action uses the matching release image by default. See the
[GitHub Action guide](docs/action.md) for inputs, custom commands and
optional use of the `latest` image.

### VS Code Dev Containers

Create `.devcontainer/devcontainer.json`:

```json
{
  "name": "Japanese LaTeX",
  "image": "ghcr.io/teruyamato0731/latex-ja:0.5.0-devcontainer"
}
```

Install the [Dev Containers extension](https://marketplace.visualstudio.com/items?itemName=ms-vscode-remote.remote-containers)
and run **Dev Containers: Reopen in Container**. See the
[Dev Container guide](docs/devcontainer.md) for editor setup and troubleshooting.

## Image tags

| | Build-only | Dev Container |
| --- | --- | --- |
| Specific release | `0.5.0` | `0.5.0-devcontainer` |
| Minor series | `0.5` | `0.5-devcontainer` |
| Latest stable | `latest` | `devcontainer` |

The Dev Container variant starts with v0.2.0 and the Action with v0.3.0.
The versioned examples above use v0.5.0; see [Releases](https://github.com/teruyamato0731/docker-latex-ja/releases).
Use a specific release or image digest to avoid unexpected image updates,
or choose `latest` / `devcontainer` to track stable releases.

## Documentation

- [Build guide — Docker and latexmk](docs/build.md)
- [GitHub Action guide — workflow examples and inputs](docs/action.md)
- [Dev Container guide — VS Code, LaTeX Workshop and troubleshooting](docs/devcontainer.md)
- [Development guide — building, testing and releasing the images](docs/development.md)

## License

[MIT](LICENSE) for repository-owned code. Installed software and fonts retain
their respective licenses.
