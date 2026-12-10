# syntax=docker/dockerfile:1
#
# Agentic devbox: a container you work in, with AI coding agents.
# The image holds system tools only and is disposable; your work lives on the
# home volume (see compose.yaml). Builds natively on linux/arm64 (Raspberry Pi)
# and linux/amd64 from the same file.

# uv ships as a tiny image; copying its binaries is the pinned, arch-aware way in.
FROM ghcr.io/astral-sh/uv:0.13.14 AS uv

FROM ubuntu:24.04

ARG TARGETARCH
ARG USERNAME=dev
ARG NODE_MAJOR=24
ARG INSTALL_TAILSCALE=true
# Pinned versions. The "# renovate:" lines let Renovate propose bumps.
# renovate: datasource=github-releases depName=neovim/neovim
ARG NVIM_VERSION=v0.13.0
# renovate: datasource=github-releases depName=cli/cli extractVersion=^v(?<version>.+)$
ARG GH_VERSION=2.106.1
# renovate: datasource=github-releases depName=tailscale/tailscale extractVersion=^v(?<version>.+)$
ARG TAILSCALE_VERSION=1.106.4

ENV DEBIAN_FRONTEND=noninteractive \
    LANG=en_US.UTF-8 \
    LC_ALL=en_US.UTF-8 \
    TZ=Etc/UTC

SHELL ["/bin/bash", "-o", "pipefail", "-c"]

# System packages. bubblewrap + socat are what Claude Code's sandbox needs.
# tini becomes PID 1 (see ENTRYPOINT). Ubuntu names fd "fdfind"; link the usual name.
RUN apt-get update && apt-get install -y --no-install-recommends \
        ca-certificates curl gnupg git less unzip xz-utils sudo tini \
        locales tzdata bash-completion openssh-client \
        tmux jq fzf htop ripgrep fd-find tree file \
        build-essential python3 python3-venv \
        bubblewrap socat \
    && locale-gen en_US.UTF-8 \
    && printf 'export LANG=en_US.UTF-8\nexport LC_ALL=en_US.UTF-8\n' > /etc/profile.d/00-locale.sh \
    && ln -s /usr/bin/fdfind /usr/local/bin/fd \
    && rm -rf /var/lib/apt/lists/*

# Your user at UID/GID 1000 with passwordless sudo (inside the container only).
# Ubuntu 24.04 ships a default "ubuntu" user at UID 1000; remove it first.
RUN userdel -r ubuntu 2>/dev/null || true \
    && groupadd -g 1000 "$USERNAME" \
    && useradd -m -u 1000 -g 1000 -s /bin/bash "$USERNAME" \
    && echo "$USERNAME ALL=(ALL) NOPASSWD:ALL" > "/etc/sudoers.d/$USERNAME" \
    && chmod 0440 "/etc/sudoers.d/$USERNAME"

# Node.js LTS (agents and many MCP servers run on it).
RUN curl -fsSL "https://deb.nodesource.com/setup_${NODE_MAJOR}.x" | bash - \
    && apt-get install -y --no-install-recommends nodejs \
    && rm -rf /var/lib/apt/lists/*

# Python package manager.
COPY --from=uv /uv /uvx /usr/local/bin/

# Release binaries. Projects name architectures differently, so map per tool.
RUN case "$TARGETARCH" in \
        amd64) NVIM_ARCH=x86_64; GH_ARCH=amd64 ;; \
        arm64) NVIM_ARCH=arm64;  GH_ARCH=arm64 ;; \
        *) echo "unsupported arch: $TARGETARCH" >&2; exit 1 ;; \
    esac \
    && curl -fsSL "https://github.com/neovim/neovim/releases/download/${NVIM_VERSION}/nvim-linux-${NVIM_ARCH}.tar.gz" \
        | tar -xz -C /usr/local --strip-components=1 \
    && curl -fsSL "https://github.com/cli/cli/releases/download/v${GH_VERSION}/gh_${GH_VERSION}_linux_${GH_ARCH}.tar.gz" \
        | tar -xz -C /usr/local --strip-components=1 --wildcards '*/bin/gh'

# Tailscale (optional, started only when DEVBOX_TAILSCALE=true). Pinned from the
# official apt repo. Build with --build-arg INSTALL_TAILSCALE=false to leave it out.
# hadolint ignore=SC1091
RUN if [ "$INSTALL_TAILSCALE" = "true" ]; then \
        . /etc/os-release \
        && curl -fsSL "https://pkgs.tailscale.com/stable/ubuntu/${VERSION_CODENAME}.noarmor.gpg" \
            -o /usr/share/keyrings/tailscale-archive-keyring.gpg \
        && curl -fsSL "https://pkgs.tailscale.com/stable/ubuntu/${VERSION_CODENAME}.tailscale-keyring.list" \
            -o /etc/apt/sources.list.d/tailscale.list \
        && apt-get update \
        && apt-get install -y --no-install-recommends "tailscale=${TAILSCALE_VERSION}" \
        && rm -rf /var/lib/apt/lists/*; \
    fi

# Default dotfiles, copied into your home on first start only (never overwritten).
COPY skel/ /etc/skel/
COPY entrypoint.sh smoke-test.sh devbox-drift /usr/local/bin/

# Keep LAST: record what the image ships, so `devbox-drift` can list anything
# installed later by hand (lost on recreate unless it moves into this file).
RUN chmod 0755 /usr/local/bin/entrypoint.sh /usr/local/bin/smoke-test.sh /usr/local/bin/devbox-drift \
    && mkdir -p /usr/share/devbox \
    && apt-mark showmanual | sort -u > /usr/share/devbox/apt-manual \
    && find /usr/local/bin -maxdepth 1 | sort -u > /usr/share/devbox/local-bin \
    && { npm ls -g --depth=0 --parseable 2>/dev/null | sort -u || true; } > /usr/share/devbox/npm-global

USER $USERNAME
WORKDIR /home/$USERNAME
# ~/.local/bin first: Claude Code and your own tools install there, on the volume.
ENV HOME=/home/$USERNAME \
    PATH=/home/$USERNAME/.local/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin

# tini reaps orphaned processes. Without a reaping PID 1, zombies pile up until
# the pids limit is hit, and then every new command fails with no output.
ENTRYPOINT ["/usr/bin/tini", "--", "/usr/local/bin/entrypoint.sh"]
CMD ["sleep", "infinity"]
