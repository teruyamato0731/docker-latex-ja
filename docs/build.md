# Build guide

[Back to README](../README.md)

Use the build-only image for one-shot PDF generation or CI. Docker examples
use v0.2.0; the Action examples require the upcoming v0.3.0 release. See [Releases](https://github.com/teruyamato0731/docker-latex-ja/releases)
for availability.

## Docker

From the document root:

```sh
docker run --rm --network none \
  --user "$(id -u):$(id -g)" \
  --volume "$PWD:/work" \
  ghcr.io/teruyamato0731/latex-ja:0.2.0
```

The default working directory is `/work` and the default command is
`latexmk`. Docker automatically pulls the image when it is not present
locally. The command assumes a POSIX shell on Linux/macOS or WSL; adapt
the mount and user options on other shells. The numeric user option prevents
root-owned output on Linux. The build writes into the mounted project.
Temporary LuaTeX caches are recreated for each container. Use trusted
TeX sources; `--network none` disables container networking during the build.

## latexmk configuration

Keep engine selection, output directory and entry point in the document's
`.latexmkrc`. A compatible native TeX Live installation can use the same file.

### LuaLaTeX

```perl
$pdf_mode = 4;
$lualatex = 'lualatex %O -interaction=nonstopmode -halt-on-error -file-line-error -synctex=1 %S';
$out_dir = 'build';
@default_files = ('main.tex');
```

See [the LuaLaTeX sample](../tests/lualatex/).

### upLaTeX

```perl
$pdf_mode = 3;
$latex = 'uplatex %O -interaction=nonstopmode -halt-on-error -file-line-error -synctex=1 %S';
$dvipdf = 'dvipdfmx %O -o %D %S';
$bibtex = 'upbibtex %O %B';
$makeindex = 'mendex %O -o %D %S';
$out_dir = 'build';
@default_files = ('main.tex');
```

See [the upLaTeX sample](../tests/uplatex/).

Both examples produce `build/main.pdf`. The image is not a full
`texlive-full` installation; other engines and packages are outside the
tested contract.

## GitHub Actions

The Composite Action (available starting with v0.3.0) runs latexmk in the
build-only image on a Linux runner with Docker and Bash. Checkout the
document first. Engine selection, entry point and output directory remain
in the project's `.latexmkrc`. The Action mounts the checked-out workspace
at `/work`, runs as the runner's UID/GID, disables container networking,
and propagates the build's exit status. It does not upload artifacts.

```yaml
- uses: actions/checkout@v7
- uses: teruyamato0731/docker-latex-ja@v0.3.0
  with:
    working-directory: docs/thesis
    args: |
      -Werror
      main.tex
- uses: actions/upload-artifact@v7
  with:
    name: thesis
    path: docs/thesis/build/main.pdf
```

| Input | Default | Description |
| --- | --- | --- |
| `image` | `ghcr.io/teruyamato0731/latex-ja:0.3.0` | Build-only image reference; accepts a tag or digest |
| `working-directory` | `.` | Existing directory relative to the workspace (must resolve inside it) |
| `args` | Empty | Additional latexmk arguments, one literal argument per line |

Omit all inputs to run `latexmk` in the workspace root. A single argument
can be written as `args: -Werror`. For multiple arguments use the YAML
literal block (`|`), not a space-separated command string or folded block.
Blank lines are ignored; spaces within each argument are preserved. Do not
add shell quotes around filenames with spaces. No shell expansion, JSON
parsing or arbitrary shell commands are performed by the Action. For more
general commands, use Docker directly.

The default image is pinned to the Action's release. To opt into the newest
stable build environment, set:

```yaml
- uses: teruyamato0731/docker-latex-ja@v0.3.0
  with:
    image: ghcr.io/teruyamato0731/latex-ja:latest
```

Explicit `:latest` references are pulled on every invocation; other image
references use Docker's default pull-if-missing policy (including local
test images). Use a digest for stricter reproducibility. Only trusted
document sources and images should be built; network isolation is not a
complete security sandbox.

### Direct Docker workflow

For a document project using either configuration above, create
`.github/workflows/pdf.yml`:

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
            ghcr.io/teruyamato0731/latex-ja:0.2.0

      - uses: actions/upload-artifact@v7
        with:
          name: document
          path: build/main.pdf
          if-no-files-found: error
```

Adjust the artifact path if your document uses a different output filename.
No TeX Live setup or registry authentication is needed for the public image.

## Other commands

```sh
docker run --rm ghcr.io/teruyamato0731/latex-ja:0.2.0 lualatex --version
docker run --rm ghcr.io/teruyamato0731/latex-ja:0.2.0 uplatex --version
```

Pin an image digest for stricter environment reproducibility. APT package
versions are not individually pinned, and a rebuild of the same commit may
differ. This does not imply byte-for-byte reproducible PDFs.
