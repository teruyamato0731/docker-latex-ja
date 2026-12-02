# Build guide

[Back to README](../README.md)

Use the build-only image for one-shot PDF generation or CI. All examples
use v0.2.0; see [Releases](https://github.com/teruyamato0731/docker-latex-ja/releases)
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
The development version seeds the default temporary LuaLaTeX cache from
a pre-generated font database and common font caches at first invocation.
The v0.2.0 examples still generate caches at runtime. Changes to runtime
caches are discarded when the container is removed. Use trusted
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
