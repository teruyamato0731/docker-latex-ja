# Dev Container guide

[Back to README](../README.md)

The Dev Container variant extends the build-only image with the existing
Ubuntu `ubuntu` user, passwordless sudo, Git, SSH, Japanese locale, VS Code
Server prerequisites, and the `latexindent` formatter. LuaLaTeX caches are
stored in the user's home directory for the lifetime of the container.

## Getting started

Prerequisites: Docker, VS Code, and the
[Dev Containers extension](https://marketplace.visualstudio.com/items?itemName=ms-vscode-remote.remote-containers)
on the host. Both image variants are tested on native amd64 and arm64
Linux runners on the current development branch. For Apple Silicon,
use Docker Desktop and a published multi-platform release when available;
Docker selects the arm64 image automatically. Releases through v0.4.0
are amd64-only and require emulation on ARM hosts (for example, add
`"runArgs": ["--platform", "linux/amd64"]` to the configuration below).

Create `.devcontainer/devcontainer.json` in your document repository:

```json
{
  "name": "Japanese LaTeX",
  "image": "ghcr.io/teruyamato0731/latex-ja:0.4.0-devcontainer"
}
```

The Dev Container variant is available starting with v0.2.0; see
[Releases](https://github.com/teruyamato0731/docker-latex-ja/releases).
The unversioned `devcontainer` tag follows the latest stable release.

Run **Dev Containers: Reopen in Container** in VS Code. No additional
Dockerfile or user setup is needed. The image metadata is intended to
select the `ubuntu` user, enable Linux UID/GID adjustment, and request
installation of LaTeX Workshop with the project's latexmk configuration.
Extension installation requires access to the extension marketplace.

## LaTeX Workshop

Use a [project .latexmkrc](build.md#latexmk-configuration) to select the
TeX engine. Build from the terminal with `latexmk`, or select
**latexmk (project configuration)** from LaTeX Workshop's recipes.
The recipe deliberately does not force a TeX engine.

Set the PDF output path in your project's `.vscode/settings.json` to
match `.latexmkrc`. For the build guide examples:

```json
{
  "latex-workshop.latex.outDir": "%DIR%/build"
}
```

The image does not force an output directory, auto-build timing, or editor
theme. Use the extension's PDF viewer and SyncTeX support as desired.

## Troubleshooting

If LaTeX Workshop is not automatically installed or the intended recipe is
missing, explicitly include the following settings in your
`.devcontainer/devcontainer.json` alongside the `name` and `image` fields:

```json
{
  "name": "Japanese LaTeX",
  "image": "ghcr.io/teruyamato0731/latex-ja:0.4.0-devcontainer",
  "customizations": {
    "vscode": {
      "extensions": ["James-Yu.latex-workshop"],
      "settings": {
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

Then run **Dev Containers: Rebuild Container**. In particular, builds from
a Dockerfile can lose Dockerfile-declared metadata during Dev Container CLI
metadata composition ([upstream issue](https://github.com/devcontainers/spec/issues/739)).
The repository's own development configuration explicitly supplies these
settings for that reason.

If formatting fails, check `latexindent --version` inside the container.
The formatter is included in the Dev Container variant, not part of the
build-only image's tested contract.

CI validates image-based startup using the Dev Container CLI, UID/GID,
permissions, locale, formatting and compilation with both engines.
VS Code Server, extension installation, PDF preview and SyncTeX are not
covered by automated CI. The repository's Dockerfile-based VS Code
configuration has been manually exercised; image-only editor integration
still needs separate manual verification. VS Code GUI integration on an
Apple Silicon Mac has not been tested.
