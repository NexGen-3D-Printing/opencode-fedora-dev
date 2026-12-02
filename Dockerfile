# opencode-fedora-dev: Fedora 45 + full dev toolchain + OpenCode CLI
# Built by GitHub Actions, pulled from GHCR by TrueNAS.
# To add a tool: edit the dnf install line below, push, and the image rebuilds.

ARG OPENCODE_VERSION=1.19.6
FROM fedora:45
ARG OPENCODE_VERSION

LABEL org.opencontainers.image.title="opencode-fedora-dev"
LABEL org.opencontainers.image.description="OpenCode dev environment: Fedora 45 + full toolchain"
LABEL org.opencontainers.image.source="https://github.com/NexGen-3D-Printing/opencode-fedora-dev"
LABEL dev.opencode.upstream.version="${OPENCODE_VERSION}"

# ---- fetch and verify the official glibc build (curl/tar/xz are in the base image) ----
RUN curl -fsSL "https://github.com/anomalyco/opencode/releases/download/v${OPENCODE_VERSION}/opencode-linux-x64-baseline.tar.gz" -o /tmp/opencode-linux-x64-baseline.tar.gz \
    && curl -fsSL "https://github.com/anomalyco/opencode/releases/download/v${OPENCODE_VERSION}/SHA256SUMS" -o /tmp/SHA256SUMS \
    && cd /tmp && grep "opencode-linux-x64-baseline.tar.gz" SHA256SUMS | sha256sum -c - \
    && tar xzf opencode-linux-x64-baseline.tar.gz \
    && install -m 755 opencode /usr/local/bin/opencode \
    && rm -f /tmp/opencode-linux-x64-baseline.tar.gz /tmp/SHA256SUMS /tmp/opencode

# ---- full dev toolchain (edit this to add/remove tools) ----
RUN dnf -y install \
      git git-lfs curl wget jq yq ripgrep fd-find bat eza fzf tree less file \
      tar xz zstd unzip zip p7zip rsync \
      gcc gcc-c++ make cmake ninja-build ccache pkgconf \
      python3 python3-pip python3-devel uv \
      nodejs npm pnpm \
      golang rust cargo \
      java-25-openjdk-devel maven \
      php php-cli php-common ruby \
      openssl-devel libffi-devel zlib-devel bzip2-devel xz-devel sqlite-devel \
      libpq-devel postgresql-devel mysql-devel \
      docker podman skopeo buildah \
      openssh-clients sshpass \
      vim nano htop strace lsof iproute net-tools bind-utils \
      which time diffutils patch sed grep findutils coreutils util-linux \
      && dnf -y clean all

# ---- run as root so data paths match the TrueNAS compose mounts under /root/... ----
# The TrueNAS app mounts config/session/auth at /root/.config/opencode,
# /root/.local/share/opencode, etc. OpenCode resolves its global config from
# $HOME/.config/opencode (or $XDG_CONFIG_HOME/opencode), so HOME must be /root
# or the process looks in an empty home and sees no sessions/endpoints/auth.
USER root
ENV HOME=/root
WORKDIR /workspace

CMD ["opencode", "serve", "--hostname", "0.0.0.0", "--port", "4096"]