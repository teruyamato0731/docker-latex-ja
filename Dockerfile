FROM ubuntu:26.04 AS builder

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

# Generate a seed shared by both image variants, not a root-owned user cache.
COPY scripts/warm-lualatex.tex /usr/local/share/latex-ja/warm-lualatex.tex
RUN set -eu; \
    seed=/usr/local/share/latex-ja/font-cache; \
    mkdir -p "$seed"; \
    export TEXMFVAR="$seed" TEXMFCACHE="$seed"; \
    luaotfload-tool --update; \
    work="$(mktemp -d)"; \
    cd "$work"; \
    /usr/bin/lualatex -interaction=nonstopmode -halt-on-error \
        /usr/local/share/latex-ja/warm-lualatex.tex; \
    test -s warm-lualatex.pdf; \
    cd /; \
    rm -rf "$work"; \
    test -n "$(find "$seed/luatex-cache" -name 'luaotfload-names.*' -print -quit)"; \
    chmod -R a+rX,a-w "$seed"; \
    du -sh "$seed"
COPY --chmod=755 scripts/lualatex /usr/local/bin/lualatex

WORKDIR /work

CMD ["latexmk"]

FROM builder AS devcontainer

RUN apt-get update \
    && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
        ca-certificates \
        curl \
        git \
        gnupg \
        language-pack-ja \
        libstdc++6 \
        openssh-client \
        sudo \
        tar \
        texlive-extra-utils \
        unzip \
    && rm -rf /var/lib/apt/lists/* \
    && echo "ubuntu ALL=(ALL) NOPASSWD:ALL" > /etc/sudoers.d/ubuntu \
    && chmod 0440 /etc/sudoers.d/ubuntu \
    && visudo -cf /etc/sudoers.d/ubuntu \
    && install -d -o ubuntu -g ubuntu \
        /home/ubuntu/.texlive \
        /home/ubuntu/.texlive/texmf-var

ENV LANG=ja_JP.UTF-8 \
    HOME=/home/ubuntu \
    TEXMFVAR=/home/ubuntu/.texlive/texmf-var \
    TEXMFCACHE=/home/ubuntu/.texlive/texmf-var

LABEL devcontainer.metadata='[{"remoteUser":"ubuntu","updateRemoteUserUID":true,"overrideCommand":true,"customizations":{"vscode":{"extensions":["James-Yu.latex-workshop"],"settings":{"latex-workshop.latex.tools":[{"name":"latexmk-project","command":"latexmk","args":["%DOC%"]}],"latex-workshop.latex.recipes":[{"name":"latexmk (project configuration)","tools":["latexmk-project"]}]}}}}]'

USER ubuntu
WORKDIR /home/ubuntu
CMD ["/bin/bash"]

# Preserve the original build-only image as the default target.
FROM builder AS default
