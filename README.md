# Van Nav for TerraMaster TOS 7

## Overview

Van Nav is a lightweight navigation start page with a built-in admin panel. Collect the links to your NAS services and favourite sites, group them into categories and find them with instant search. Everything is stored in one small SQLite file.

Van Nav 是一个轻量的导航站，自带后台管理。把 NAS 上的各种服务和常用网站收集到一个页面，按分类整理，支持即时搜索和快捷键，所有数据保存在一个很小的 SQLite 文件里。

This repository holds the TOS 7 App Center package (Docker application) of [Van Nav](https://github.com/Mereithhh/van-nav): App ID `yyy-van-nav`, package version 1.12.1, for x86_64 and aarch64.

## Features

- Start page with categories, instant search (including pinyin matching) and keyboard navigation
- Built-in admin panel at /admin for links, categories, site title and logo
- Light and dark theme
- Import and export of the whole link collection

## Installation

1. Requirements: TOS 7.0 or later on an x86_64 or aarch64 TNAS. Docker Engine is required; the App Center installs it automatically as a dependency.
2. Install **Van Nav** from the TOS App Center.
3. Initial configuration: The start page opens directly. Add /admin to the address to reach the admin panel, sign in with admin / admin, change the password, then add your categories and links.

导航页可以直接打开。在地址后加 /admin 进入后台，用 admin / admin 登录并修改密码，然后添加分类和链接。

## Usage

1. Access URL: `http://<your-nas-ip>:16412` (the App Center icon opens it in a new browser tab).
2. Default credentials: user `admin`, password `admin`, for the admin panel at `/admin`. Change the password right after the first login.
3. Key settings: see [Configuration](#configuration).

## Permissions

| Permission | Rationale |
|---|---|
| Network: port 16412/tcp | Serves the web UI to browsers on the local network |
| File system: `/Volume1/DockerAppData/yyy-van-nav/data` | SQLite database (mounted at `/app/data` in the container) |
| User: UID:GID `1000:1000` inside the container | Non-root execution. No privileged mode, no host network, no added capabilities, no access to other NAS folders |

## Configuration

| Setting | Value | Notes |
|---|---|---|
| Time zone | `TZ`, default `Asia/Shanghai` | Taken from the NAS when it provides one |
| Web port | `16412` | Fixed by the package; the App Center icon opens it in a new browser tab |
| Data location | `/Volume1/DockerAppData/yyy-van-nav/` | Kept when the app is uninstalled, unless "delete data" is selected |
| Container image | `mereith/van-nav:v1.12.1` | Official upstream image on Docker Hub, pinned tag |

## Ports

| Port | Protocol | Purpose |
|---|---|---|
| 16412 | TCP | Web UI (HTTP) |

## Runtime files

Everything the application writes on the NAS stays inside its own data folder. The table lists every file and directory it creates there.

| Path (relative to `/Volume1/DockerAppData/yyy-van-nav/` unless noted) | Purpose | Format | Created When | Growth Bound / Rotation | Lifecycle |
|---|---|---|---|---|---|
| `data/nav.db` | Links, categories, site settings and the admin account | SQLite database | On first start | Grows with the number of links and their icons; usually below 10 MB | Persistent — survives restart and reinstall |

Files written inside the container outside these mounts (for example under its own `/tmp`) are discarded when the container is removed. Nothing is written to the NAS outside `/Volume1/DockerAppData/yyy-van-nav/`.

## Package and verification

```
package/x86_64/     the four files of the x86_64 package
package/aarch64/    the four files of the aarch64 package
ci/verify.sh        builds the archives and installs them the way the App Center does
```

Each package is a `.tar.gz` with exactly four files: `config.ini`, `yyy-van-nav.lang`, `yyy-van-nav.svg`, `docker-compose.yml`.
The archives attached to the [Releases](https://github.com/yxh-123666/tos7-van-nav/releases) are built by `ci/verify.sh`. Before every release it is run for both architectures (aarch64 through QEMU emulation): it checks the archive with the official TOSAppSelfTestingTool, installs it the way the App Center does (pull, down, create, start), waits until the container reports healthy, requests the web UI, restarts it, then uninstalls and reinstalls it on top of the kept data.

## Support

- Issue tracker for this package (installation, start-up, ports, data folders): https://github.com/yxh-123666/tos7-van-nav/issues
- Documentation of Van Nav: https://github.com/Mereithhh/van-nav
- Upstream project: https://github.com/Mereithhh/van-nav

## Changelog

### v1.12.1 (2026-12-09)

- Initial release for TOS 7: Van Nav 1.12.1, x86_64 and aarch64.

## License

The packaging files in this repository are released under the MIT license (see `LICENSE`). Van Nav itself is pulled from the upstream container image and stays under its own license, MIT; the full text is in `UPSTREAM-LICENSE`. This package is not affiliated with or endorsed by the upstream project. Names and logos belong to their owners; the icon is original artwork made for this package.
