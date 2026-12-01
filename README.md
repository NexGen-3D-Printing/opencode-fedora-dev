# opencode-fedora-dev

Prebuilt OpenCode development environment: **Fedora 45 + full toolchain + OpenCode CLI**, running as uid 3001.

Built by GitHub Actions, published to GHCR. Pull it, run it, develop.

## Quick start

```bash
docker run -it --rm \
  -v $(pwd):/workspace \
  ghcr.io/nexgen-3d-printing/opencode-dev:latest
```

Or for a persistent dev container:

```bash
docker run -d --name opencode-dev \
  -v ~/projects:/workspace \
  -p 4096:4096 \
  ghcr.io/nexgen-3d-printing/opencode-dev:latest
```

## What's inside

| Category | Tools |
|----------|-------|
| Languages | Python 3.15, Node 22, Go 1.27, Rust 1.100, Java 25, PHP 8.5, Ruby 4.0 |
| Build | gcc, g++, make, cmake, ninja, ccache, pkgconf |
| VCS | git, git-lfs |
| Package managers | pip, uv, npm, pnpm, cargo, maven, gradle, dnf |
| Containers | docker, podman, skopeo, buildah |
| Search/Grep | ripgrep, fd, fzf |
| Terminal | bat, eza, tree, less, htop, strace, lsof |
| Networking | curl, wget, ssh, net-tools, bind-utils |
| Databases (dev libs) | libpq, postgresql, mysql |
| Misc | jq, yq, vim, nano, rsync, zip/unzip, zstd, xz |

OpenCode itself is the official glibc binary, fetched from the upstream release and verified against SHA256SUMS at build time.

## Tags

| Tag | Meaning |
|-----|---------|
| `:latest` | Most recent successful build |
| `:2.4.3` | Pinned to an OpenCode version |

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
    user: '3001:3001'
    ports:
      - '42000:4096'
    environment:
      HOME: /home/dev
      OPENCODE_PASSWORD: your-password-here
    extra_hosts:
      - host.docker.internal:host-gateway
    restart: unless-stopped
    volumes:
      - /mnt/Media-Storage/App_Data/OpenCode/config:/home/dev/.config/opencode
      - /mnt/Media-Storage/App_Data/OpenCode/data:/home/dev/.local/share/opencode
      - /mnt/Media-Storage/App_Data/OpenCode/state:/home/dev/.local/state/opencode
      - /mnt/Media-Storage/App_Data/OpenCode/cache:/home/dev/.cache
      - /mnt/Media-Storage/App_Data/OpenCode/projects:/workspace
      - /mnt/Media-Storage/App_Data/OpenCode/ssh:/home/dev/.ssh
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
   mkdir -p /mnt/Media-Storage/App_Data/OpenCode/{config,data,state,cache,projects,ssh}
   chown -R 3001:3001 /mnt/Media-Storage/App_Data/OpenCode
   chmod 700 /mnt/Media-Storage/App_Data/OpenCode/ssh
   ```

2. **Why uid 3001?** The image runs as uid/gid 3001. On TrueNAS with `acltype=posix` datasets, POSIX ownership gates SMB/NFS access — files created by the container must be owned by a real user on the dataset. If your username maps to a different uid, change `user:` and the `chown` above to match.

3. **Updates:** The GitHub Action pushes new builds to GHCR weekly (and on any Dockerfile change). TrueNAS detects the new digest automatically — you'll see an "update available" badge in Apps → OpenCode. Click **Upgrade** to pull and recreate. No manual rebuilds needed.

4. **Adding tools:** Edit the [Dockerfile](Dockerfile), push to `main`, wait for the build, then upgrade through the GUI.

5. **Rollback:** Change the image tag back to a pinned version (e.g. `:2.4.3`) and redeploy. All previous versions remain on GHCR.

## License

MIT — use it however you want. The OpenCode binary inside is subject to its own license.