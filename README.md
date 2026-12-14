# docker-latex-ja

[![CI](https://github.com/teruyamato0731/docker-latex-ja/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/teruyamato0731/docker-latex-ja/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/teruyamato0731/docker-latex-ja)](https://github.com/teruyamato0731/docker-latex-ja/releases)
[![License](https://img.shields.io/github/license/teruyamato0731/docker-latex-ja)](LICENSE)

Ubuntu-based Docker images for Japanese LaTeX documents. Build PDFs with
Docker or a GitHub Action, or edit documents in VS Code Dev Containers.
Use the same project `.latexmkrc` across these environments and native TeX Live.

[Container images on GHCR](https://github.com/users/teruyamato0731/packages/container/package/latex-ja)

## Features

- Ubuntu 26.04 LTS and APT-managed TeX Live
- LuaLaTeX (LuaTeX-ja) and upLaTeX (dvipdfmx)
- latexmk, Biber, BibTeX, upBibTeX, Harano Aji, Noto CJK and IPAex fonts
- Poppler PDF tools (`pdffonts`, `pdftotext`, `pdfinfo`, etc.) with Japanese mapping data
- Composite GitHub Action for running LaTeX commands
- Optional Dev Container with Git, sudo, latexindent and LaTeX Workshop configuration
- CI smoke tests for both engines, including PDF font embedding and Japanese text extraction; [sample PDFs in workflow artifacts](https://github.com/teruyamato0731/docker-latex-ja/actions/workflows/ci.yml)

The current development branch targets native `linux/amd64` and `linux/arm64`
for both image variants. Released images through v0.4.0 are amd64-only;
native ARM64 release images require a subsequent multi-platform release.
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
  ghcr.io/teruyamato0731/latex-ja:0.4.0
```

The default command is `latexmk`. Output is written to the mounted project.
See the [build guide](docs/build.md) for LuaLaTeX/upLaTeX configurations
and Apple Silicon usage. Docker selects the native platform automatically
when using a published multi-platform tag; the v0.4.0 example is amd64-only.

### GitHub Actions

Use the Composite Action on a Linux Docker runner:

```yaml
steps:
  - uses: actions/checkout@v7
  - uses: teruyamato0731/docker-latex-ja@v0.4.0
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
  "image": "ghcr.io/teruyamato0731/latex-ja:0.4.0-devcontainer"
}
```

Install the [Dev Containers extension](https://marketplace.visualstudio.com/items?itemName=ms-vscode-remote.remote-containers)
and run **Dev Containers: Reopen in Container**. See the
[Dev Container guide](docs/devcontainer.md) for editor setup and troubleshooting.

## Image tags

| | Build-only | Dev Container |
| --- | --- | --- |
| Specific release | `0.4.0` | `0.4.0-devcontainer` |
| Minor series | `0.4` | `0.4-devcontainer` |
| Latest stable | `latest` | `devcontainer` |

The Dev Container variant starts with v0.2.0 and the Action with v0.3.0.
The versioned examples above use v0.4.0; see [Releases](https://github.com/teruyamato0731/docker-latex-ja/releases).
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
