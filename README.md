# Van Nav for TerraMaster TOS 7

Docker application package that installs **[Van Nav](https://github.com/Mereithhh/van-nav)** from the TOS 7 App Center.

Van Nav is a lightweight navigation start page with a built-in admin panel. Collect the links to your NAS services and favourite sites, group them into categories and find them with instant search. Everything is stored in one small SQLite file.

Van Nav 是一个轻量的导航站，自带后台管理。把 NAS 上的各种服务和常用网站收集到一个页面，按分类整理，支持即时搜索和快捷键，所有数据保存在一个很小的 SQLite 文件里。

## What is in the package

| Item | Value |
|---|---|
| App ID | `yyy-van-nav` |
| Package version | 1.12.1 |
| Container image | `mereith/van-nav:v1.12.1` (official upstream image on Docker Hub, pinned tag) |
| Architectures | x86_64 and aarch64 (one package each) |
| Runs as | UID:GID `1000:1000` (non-root), no privileged mode, bridge network |
| Web UI | `http://<NAS-IP>:16412` |

### Ports

| NAS port | Container port | Purpose |
|---|---|---|
| 16412 | 6412/tcp | Web UI |

### Data

| Folder on the NAS | Path in the container | Content |
|---|---|---|
| `/Volume1/DockerAppData/yyy-van-nav/data` | `/app/data` | SQLite database |

Uninstalling keeps these folders unless "delete data" is ticked.

## First start

The start page opens directly. Add /admin to the address to reach the admin panel, sign in with admin / admin, change the password, then add your categories and links.

导航页可以直接打开。在地址后加 /admin 进入后台，用 admin / admin 登录并修改密码，然后添加分类和链接。

## Repository layout

```
package/x86_64/     the four files of the x86_64 package
package/aarch64/    the four files of the aarch64 package
ci/verify.sh        builds the archives and starts the app the way the App Center does
```

Each package is a `.tar.gz` with exactly four files: `config.ini`, `yyy-van-nav.lang`, `yyy-van-nav.svg`, `docker-compose.yml`.
The archives attached to the [Releases](https://github.com/yxh-123666/tos7-van-nav/releases) are built by the workflow in `.github/workflows/verify.yml`, which also starts the container on x86_64 and arm64 and waits for it to become healthy before anything is published.

## Upstream, license, support

- Upstream project: https://github.com/Mereithhh/van-nav (license: MIT)
- This repository contains packaging files only (MIT license, see `LICENSE`). The software itself is pulled from the upstream image and stays under its own license. This package is not affiliated with or endorsed by the upstream project; names and logos belong to their owners. The icon is original artwork made for this package.
- Problems with the package (install, start, ports, data folders): [open an issue here](https://github.com/yxh-123666/tos7-van-nav/issues).
- Problems with the software itself: https://github.com/Mereithhh/van-nav
