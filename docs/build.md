# Build guide

[Back to README](../README.md)

Use the build-only image for one-shot PDF generation or CI. Examples use
v0.3.0; see [Releases](https://github.com/teruyamato0731/docker-latex-ja/releases)
for availability.

## Docker

From the document root:

```sh
docker run --rm --network none \
  --user "$(id -u):$(id -g)" \
  --volume "$PWD:/work" \
  ghcr.io/teruyamato0731/latex-ja:0.3.0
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

For GitHub Actions, see the [GitHub Action guide](action.md).

## Other commands

```sh
docker run --rm ghcr.io/teruyamato0731/latex-ja:0.3.0 lualatex --version
docker run --rm ghcr.io/teruyamato0731/latex-ja:0.3.0 uplatex --version
```

Pin an image digest for stricter environment reproducibility. APT package
versions are not individually pinned, and a rebuild of the same commit may
differ. This does not imply byte-for-byte reproducible PDFs.
