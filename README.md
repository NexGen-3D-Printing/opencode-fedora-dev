# opencode-fedora-dev

Prebuilt OpenCode development environment: **Fedora 45 + full toolchain + OpenCode CLI**.

Built by GitHub Actions, published to GHCR. Pull it, run it, develop.

## Quick start

```bash
docker run -it --rm \
  -v $(pwd):/workspace \
  ghcr.io/nexgen-3d-printing/opencode-fedora-dev:latest
```

Or for a persistent dev container:

```bash
docker run -d --name opencode \
  -v ~/projects:/workspace \
  -p 4096:4096 \
  ghcr.io/nexgen-3d-printing/opencode-fedora-dev:latest
```

## What's inside

| Category | Tools |
|----------|-------|
| Languages | Python 3, Node, Go, Rust (+rustup-init, clippy, rustfmt, rust-analyzer), Java 25, PHP, Ruby |
| Build | gcc, g++, make, cmake, ninja, ccache, pkgconf, autoconf, automake, libtool, nasm |
| **C/C++ toolchain** | clang, lld (`-fuse-ld=lld`; default `ld` stays binutils), clangd, clang-format, clang-tidy, gdb, lldb, valgrind, gfortran |
| **ROCm / HIP** | rocm-hip, hipcc, rocm-clang, rocblas, hipblas, rocm-device-libs, rocm-comgr, rocm-runtime, rocm-core, rocm-smi, rocminfo, rccl, rocwmma, roctracer |
| **Vulkan** | vulkan-loader, vulkan-headers, vulkan-tools, vulkan-validation-layers, glslc, glslang, spirv-tools, mesa-vulkan-drivers (RADV) |
| VCS | git, git-lfs, gh (GitHub CLI), lazygit, git-delta |
| Package managers | pip, uv, npm, pnpm, yarn, cargo, maven, dnf |
| Containers | docker, podman, podman-compose, skopeo, buildah |
| Search/Grep | ripgrep, fd, fzf |
| Terminal | bat, eza, tree, less, htop, btop, tmux, strace, lsof, neovim |
| Networking | curl, wget, ssh, net-tools, bind-utils, socat, ncat, tcpdump, iputils (ping) |
| Databases | libpq, postgresql, mysql, libcurl, openssl, zlib (+ postgresql/mysql **servers** for local dev) |
| **Android** | android-tools (adb, fastboot) + Android SDK cmdline-tools, platform-tools, build-tools 36, platform android-36 |
| Linting / QA | ShellCheck, hadolint (Dockerfile), clang-tidy, clang-format |
| Other libs | protobuf (protoc), openblas, numactl, libdrm, elfutils-libelf, gtest, rclone |
| Misc | jq, yq, vim, nano, rsync, zip/unzip, zstd, xz |

OpenCode itself is the official glibc binary, fetched from the upstream release and verified against SHA256SUMS at build time.

### Building llama.cpp with HIP (AMD GPU, gfx1200/RDNA4)

The image ships the full ROCm HIP toolchain. To build llama.cpp with HIP support:

```bash
cmake -B build -DGGML_HIP=ON -DCMAKE_HIP_COMPILER=/usr/lib64/rocm/llvm/bin/clang++ \
      -DCMAKE_BUILD_TYPE=Release
cmake --build build -j
```

`hipcc` (from `rocm-hip`) drives the ROCm clang at `/usr/lib64/rocm/llvm/bin/clang++`. For RDNA4 (gfx1200) target it explicitly:

```bash
cmake -B build -DGGML_HIP=ON -DCMAKE_HIP_ARCHITECTURES=gfx1200 ...
```

> **Note:** ROCm 7.2 (Fedora 45) supports gfx1200 natively, so `HSA_OVERRIDE_GFX_VERSION`
> is usually *not* needed. If your GPU isn't auto-detected, set
> `HSA_OVERRIDE_GFX_VERSION=12.0.0` at runtime. For static rdna-boosts builds
> that hit linker relocation overflow, add `-mcmodel=medium` to your HIP flags.

**GPU passthrough** (TrueNAS compose): mount the GPU devices and add the render/video groups:
```yaml
devices:
  - /dev/kfd
  - /dev/dri
group_add:
  - "39"   # video (varies by host — check `getent group video render`)
  - "105"  # render
```

### Building llama.cpp with Vulkan

```bash
cmake -B build -DGGML_VULKAN=ON
cmake --build build -j
```

`glslc`/`glslang` compile the shaders; `mesa-vulkan-drivers` (RADV) provides the runtime ICD.

### Android development

The image includes `adb`/`fastboot` (android-tools) plus the Android SDK
cmdline-tools, platform-tools, build-tools 36, and platform android-36 under
`/opt/android-sdk` (`$ANDROID_HOME`). Licenses are pre-accepted, so Gradle/AGP
can auto-install additional platforms. Add extra SDK components anytime:

```bash
sdkmanager "platforms;android-35" "build-tools;35.0.0" "ndk;27.0.12077973"
```

### Rust toolchain

The system Rust toolchain (`rustc`, `cargo`, `clippy`, `rustfmt`, `rust-analyzer`)
is on PATH and ready to use. Note that Fedora's `rustup` package only ships the
**installer** (`rustup-init`) — if you want rustup-managed toolchains (nightly,
pinned versions, extra targets), run `rustup-init` once inside the container.

## Tags

| Tag | Meaning |
|-----|---------|
| `:latest` | Most recent successful build |
| `:2.4.5` | Pinned to an OpenCode version |

## Adding a tool

1. Edit the `dnf install` line in [Dockerfile](Dockerfile)
2. Push to `main` — the Action rebuilds automatically
3. Pull the new `:latest`

## TrueNAS Scale

Install as a **custom app** (Apps → Add Apps → Custom App) with this compose file:

```yaml
services:
  opencode:
    container_name: opencode
    image: ghcr.io/nexgen-3d-printing/opencode-fedora-dev:latest
    pull_policy: missing
    ports:
      - '42000:4096'
    environment:
      OPENCODE_PASSWORD: your-password-here
    extra_hosts:
      - host.docker.internal:host-gateway
    restart: unless-stopped
    volumes:
      - /mnt/Your-Storage-Pool/OpenCode/config:/root/.config/opencode
      - /mnt/Your-Storage-Pool/OpenCode/data:/root/.local/share/opencode
      - /mnt/Your-Storage-Pool/OpenCode/state:/root/.local/state/opencode
      - /mnt/Your-Storage-Pool/OpenCode/cache:/root/.cache
      - /mnt/Your-Storage-Pool/OpenCode/projects:/workspace
      - /mnt/Your-Storage-Pool/OpenCode/ssh:/root/.ssh
    working_dir: /workspace
x-portals:
  - host: 192.168.0.21
    name: OpenCode
    path: /
    port: 42000
    scheme: http
```

### Setup notes

1. **Create the data directories first** (on the NAS, before installing the app):

   ```bash
   mkdir -p /mnt/Your-Storage-Pool/OpenCode/{config,data,state,cache,projects,ssh}
   chmod 700 /mnt/Your-Storage-Pool/OpenCode/ssh
   ```

2. **Running as root:** The examples above run the container as root (the default). If you're on a TrueNAS dataset with `acltype=posix` and need files to be accessible over SMB by a specific user, set `user: '<uid>:<gid>'` in the compose file and adjust the volume targets to match that user's home directory (e.g. `/home/yourname/.config/opencode`). The image works either way — it just needs the target paths to exist and be writable.

3. **Updates:** The GitHub Action pushes new builds to GHCR weekly (and on any Dockerfile change). TrueNAS detects the new digest automatically — you'll see an "update available" badge in Apps → OpenCode. Click **Upgrade** to pull and recreate. No manual rebuilds needed.

4. **Adding tools:** Edit the [Dockerfile](Dockerfile), push to `main`, wait for the build, then upgrade through the GUI.

5. **Rollback:** Change the image tag back to a pinned version (e.g. `:2.4.3`) and redeploy. All previous versions remain on GHCR.

## License

MIT — use it however you want. The OpenCode binary inside is subject to its own license.