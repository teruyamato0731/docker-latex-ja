FROM ubuntu:26.04

LABEL org.opencontainers.image.title="latex-ja" \
      org.opencontainers.image.description="Japanese LaTeX build environment with LuaLaTeX, upLaTeX and latexmk" \
      org.opencontainers.image.source="https://github.com/teruyamato0731/docker-latex-ja"

RUN apt-get update \
    && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
        biber \
        fontconfig \
        fonts-ipaexfont-gothic \
        fonts-ipaexfont-mincho \
        fonts-noto-cjk \
        latexmk \
        texlive-bibtex-extra \
        texlive-fonts-recommended \
        texlive-lang-japanese \
        texlive-latex-extra \
        texlive-latex-recommended \
        texlive-luatex \
        texlive-science \
    && rm -rf /var/lib/apt/lists/* \
    && install -d -m 1777 /tmp/texmf-cache

ENV LANG=C.UTF-8 \
    HOME=/tmp \
    TEXMFVAR=/tmp/texmf-cache \
    TEXMFCACHE=/tmp/texmf-cache

WORKDIR /work

CMD ["latexmk"]
