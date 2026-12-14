# Build guide

[Back to README](../README.md)

Use the build-only image for one-shot PDF generation or CI. Examples use
v0.5.0; see [Releases](https://github.com/teruyamato0731/docker-latex-ja/releases)
for availability.

## Docker

Starting with v0.5.0, both image variants are multi-platform images for
`linux/amd64` and `linux/arm64`. Docker selects the native Linux image
on either architecture, including Docker Desktop on Apple Silicon.
No QEMU setup or explicit platform flag is needed for these tags.
Releases through v0.4.0 are amd64-only and require emulation on ARM hosts
(for example, add `--platform linux/amd64` to `docker run`).

From the document root:

```sh
docker run --rm --network none \
  --user "$(id -u):$(id -g)" \
  --volume "$PWD:/work" \
  ghcr.io/teruyamato0731/latex-ja:0.5.0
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

## Japanese fonts

Both sample documents use Harano Aji fonts, provided by TeX Live's Japanese
language packages. The image also retains IPAex and Noto CJK fonts for
existing documents. Font selection belongs to the document; the image does
not override the system font maps.

For LuaLaTeX, select the Japanese fonts in the preamble:

```latex
\usepackage[haranoaji,no-math]{luatexja-preset}
```

For upLaTeX, the sample uses document-local font selection with:

```latex
\usepackage[haranoaji]{pxchfon}
```

For an existing upLaTeX template that does not specify a conflicting font
map, an alternative is to select the map in `.latexmkrc` without editing
the TeX source:

```perl
$dvipdf = 'dvipdfmx %O -f uptex-haranoaji.map -o %D %S';
```

These are alternative ways to select the Japanese fonts for upLaTeX.
When using the map option, omit the pxchfon font selection. The sample
keeps pxchfon so font selection travels with the TeX source.

## PDF inspection

Starting with v0.4.0, both image variants include Poppler tools and Japanese mapping data
(`poppler-utils` and `poppler-data`). No Poppler installation is needed on
the Docker or CI host. Run the tools inside a Dev Container, in the
Composite Action's `run` input, or through Docker as shown below.

```sh
pdffonts build/main.pdf
pdftotext build/main.pdf -
pdfinfo build/main.pdf
```

For example, from the document root on the host, use the release image:

```sh
docker run --rm --network none \
  --user "$(id -u):$(id -g)" \
  --volume "$PWD:/work" \
  ghcr.io/teruyamato0731/latex-ja:0.5.0 pdffonts build/main.pdf
```

The `emb` column of `pdffonts` should be `yes` for
every listed font. The sample tests also check both Harano Aji font
families and representative Japanese text extraction.

For GitHub Actions, see the [GitHub Action guide](action.md).

## Other commands

```sh
docker run --rm ghcr.io/teruyamato0731/latex-ja:0.5.0 lualatex --version
docker run --rm ghcr.io/teruyamato0731/latex-ja:0.5.0 uplatex --version
```

Pin an image digest for stricter environment reproducibility. APT package
versions are not individually pinned, and a rebuild of the same commit may
differ. This does not imply byte-for-byte reproducible PDFs.
