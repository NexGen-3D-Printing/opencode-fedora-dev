# opencode-fedora-dev: Fedora 45 + full dev toolchain + OpenCode CLI
# Built by GitHub Actions, pulled from GHCR by TrueNAS.
# To add a tool: edit the dnf install line below, push, and the image rebuilds.

ARG OPENCODE_VERSION=2.5.0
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
# Package groups (all in one layer, cleaned in the same RUN):
#   base utilities | build tools | languages/runtimes | containers | dev libs
#   ROCm/HIP (llama.cpp HIP builds, gfx1200/RDNA4) | Vulkan (llama.cpp Vulkan) | Android (adb/fastboot)
#   C/C++ toolchain (clang/lld/autotools/gdb/lldb) | profiling + GPU/C++ dev libs
#   CPU BLAS + Fortran | DB servers | dev QoL (tmux/gh/linters/git) | network debugging
# Notes:
#   - rocm-clang provides /usr/lib64/rocm/llvm/bin/clang++ (amdgcn offload) that hipcc drives.
#   - system clang/lld live under /usr/lib64/llvm*; lld registers /usr/bin/ld at
#     priority 1 so the default linker stays binutils' ld.bfd (priority 50). Use
#     -fuse-ld=lld explicitly. gcc remains the default cc/c++.
#   - rocm-runtime-static provides the hsakmt cmake config; rocm-runtime bundles libhsa-runtime64.
#   - pkgconf provides pkgconf-pkg-config; gcc-c++ pulls libstdc++-devel/glibc-devel.
#   - postgresql/mysql are the DB *servers* (client dev libs are already above);
#     services don't autostart in the container, they're there for local dev/testing.
#   - Android SDK (cmdline-tools/platform-tools/build-tools) is installed in the next layer.
RUN dnf -y install \
      git git-lfs curl wget jq yq ripgrep fd-find bat eza fzf tree less file \
      tar xz zstd unzip zip p7zip rsync \
      which time diffutils patch sed grep findutils coreutils util-linux \
      vim nano htop strace lsof iproute net-tools bind-utils \
      gcc gcc-c++ make cmake ninja-build ccache pkgconf \
      python3 python3-pip python3-devel uv \
      nodejs npm pnpm \
      golang rust cargo rustup clippy rustfmt rust-analyzer \
      java-25-openjdk-devel maven \
      php php-cli php-common ruby \
      docker podman skopeo buildah \
      openssh-clients sshpass \
      openssl-devel libffi-devel zlib-devel bzip2-devel xz-devel sqlite-devel \
      libpq-devel postgresql-devel mysql-devel libcurl-devel \
      rocm-hip-devel hipcc rocm-clang \
      rocblas-devel hipblas-devel rocblas hipblas \
      rocm-device-libs rocm-comgr rocm-comgr-devel \
      rocm-runtime rocm-runtime-devel rocm-runtime-static \
      rocm-core rocm-smi rocminfo \
      rccl rocwmma-devel roctracer \
      vulkan-loader-devel vulkan-loader vulkan-headers vulkan-tools \
      glslc glslang mesa-vulkan-drivers \
      android-tools \
      autoconf automake libtool nasm \
      clang lld clang-tools-extra gdb lldb \
      valgrind vulkan-validation-layers spirv-tools gtest-devel \
      libdrm-devel elfutils-libelf-devel numactl numactl-devel \
      protobuf-compiler protobuf-devel \
      openblas openblas-devel gcc-gfortran \
      postgresql mysql \
      tmux gh ShellCheck hadolint neovim btop lazygit git-delta rclone podman-compose yarnpkg \
      socat nmap-ncat tcpdump iputils \
      && dnf -y clean all

# ---- Android SDK (cmdline-tools + platform-tools + build-tools + platform 36) ----
# sdkmanager needs Java (java-25-openjdk-devel installed above). Licenses are
# pre-accepted so Gradle/AGP can auto-install additional platforms later.
ENV ANDROID_HOME=/opt/android-sdk
ENV ANDROID_SDK_ROOT=/opt/android-sdk
RUN set -e; \
    mkdir -p "$ANDROID_HOME/cmdline-tools"; \
    curl -fsSL -o /tmp/cmdline-tools.zip \
      "https://dl.google.com/android/repository/commandlinetools-linux-15859902_latest.zip"; \
    echo "4e4c464f145a7512b57d088ac6c278c03c9eea610886b35a5e0804e74eedf583  /tmp/cmdline-tools.zip" | sha256sum -c -; \
    unzip -q /tmp/cmdline-tools.zip -d /tmp/cmdline-tools; \
    mv /tmp/cmdline-tools/cmdline-tools "$ANDROID_HOME/cmdline-tools/latest"; \
    rm -rf /tmp/cmdline-tools /tmp/cmdline-tools.zip; \
    yes 2>/dev/null | "$ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager" --licenses >/dev/null 2>&1 || true; \
    "$ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager" "platform-tools" || true; \
    "$ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager" "build-tools;36.0.0" "platforms;android-36" \
      || echo "WARN: build-tools/platforms install failed; run sdkmanager later"; \
    rm -rf "$ANDROID_HOME/.android" /tmp/* 2>/dev/null || true
ENV PATH="$ANDROID_HOME/cmdline-tools/latest/bin:$ANDROID_HOME/platform-tools:$PATH"

# ---- run as root so data paths match the TrueNAS compose mounts under /root/... ----
# The TrueNAS app mounts config/session/auth at /root/.config/opencode,
# /root/.local/share/opencode, etc. OpenCode resolves its global config from
# $HOME/.config/opencode (or $XDG_CONFIG_HOME/opencode), so HOME must be /root
# or the process looks in an empty home and sees no sessions/endpoints/auth.
USER root
ENV HOME=/root
WORKDIR /workspace

CMD ["opencode", "serve", "--hostname", "0.0.0.0", "--port", "4096"]