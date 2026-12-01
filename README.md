# docker-latex-ja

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
