#!/usr/bin/env bash
# Builds the package archive for one platform, then installs and starts it the way the
# TOS 7 App Center does (pull -> down -> create -> start) and waits until it is healthy.
#
#   bash ci/verify.sh x86_64
#   bash ci/verify.sh aarch64
#
# Needs Linux with Docker and sudo. The container part runs when the machine architecture
# matches the platform; EMULATE=1 runs the other architecture through QEMU (binfmt).
# CLEAN_DATA=1 first deletes /Volume1/DockerAppData/<app id> (test machines only).
set -euo pipefail

PLATFORM="${1:?usage: verify.sh <x86_64|aarch64>}"
cd "$(dirname "$0")/.."
# shellcheck disable=SC1091
. ci/app.env

SRC="package/${PLATFORM}"
OUT="dist"
PKG="${OUT}/${APP_ID}_${PLATFORM}.tar.gz"
mkdir -p "$OUT"

echo "::group::Static checks"
expected="$(printf '%s\n' config.ini docker-compose.yml "${APP_ID}.lang" "${APP_ID}.svg" | sort | tr '\n' ' ')"
actual="$(ls -A "$SRC" | sort | tr '\n' ' ')"
if [ "$expected" != "$actual" ]; then echo "package must hold exactly: $expected (found: $actual)"; exit 1; fi
python3 -m json.tool "$SRC/config.ini" > /dev/null
if grep -rIl $'\r' "$SRC"; then echo "CRLF line endings found in the files above"; exit 1; fi
cfg_platform="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["platform"])' "$SRC/config.ini")"
cfg_id="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["id"])' "$SRC/config.ini")"
[ "$cfg_platform" = "$PLATFORM" ] || { echo "config.ini platform is $cfg_platform"; exit 1; }
[ "$cfg_id" = "$APP_ID" ] || { echo "config.ini id is $cfg_id"; exit 1; }
echo "static checks passed"
echo "::endgroup::"

echo "::group::Build archive"
tar --sort=name --owner=0 --group=0 --numeric-owner --mode=0644 --mtime='2026-01-01 00:00:00Z' \
  -C "$SRC" -cf - config.ini "${APP_ID}.lang" "${APP_ID}.svg" docker-compose.yml | gzip -n -9 > "$PKG"
(cd "$OUT" && sha256sum "$(basename "$PKG")" > "$(basename "$PKG").sha256")
tar -tzvf "$PKG"
cat "$PKG.sha256"
echo "::endgroup::"

HOST_ARCH="$(uname -m)"
if [ "$HOST_ARCH" != "$PLATFORM" ]; then
  if [ "${EMULATE:-0}" != 1 ]; then
    echo "host architecture is $HOST_ARCH: archive built, container test skipped for $PLATFORM (EMULATE=1 runs it under emulation)"
    exit 0
  fi
  case "$PLATFORM" in
    aarch64) export DOCKER_DEFAULT_PLATFORM=linux/arm64 ;;
    x86_64) export DOCKER_DEFAULT_PLATFORM=linux/amd64 ;;
  esac
  HEALTH_TIMEOUT=$(( HEALTH_TIMEOUT * 3 ))
  echo "running the $PLATFORM package under emulation on $HOST_ARCH"
fi

WORK="$(mktemp -d)"
tar -xzf "$PKG" -C "$WORK"
compose() { docker compose -p "$APP_ID" -f "$WORK/docker-compose.yml" "$@"; }

SELFTEST=passed
echo "::group::TOSAppSelfTestingTool -c"
TOOL_ARCH=amd64
[ "$PLATFORM" = aarch64 ] && TOOL_ARCH=arm64
if curl -fsSL --retry 3 -o "$WORK/selftest" "https://github.com/terramaster-tos/tos-app-pkg-tools/releases/download/v1.0.3-beta/TOSAppSelfTestingTool_${TOOL_ARCH}"; then
  chmod +x "$WORK/selftest"
  "$WORK/selftest" -v || true
  set +e
  "$WORK/selftest" -c "$PKG"
  rc=$?
  set -e
  echo "self-test exit code: $rc"
  [ "$rc" -eq 0 ] || SELFTEST="exit $rc"
else
  SELFTEST="not downloaded"
  echo "self-test tool could not be downloaded"
fi
echo "::endgroup::"

wait_healthy() {
  local deadline=$(( $(date +%s) + HEALTH_TIMEOUT ))
  local health=starting state=created
  while [ "$(date +%s)" -lt "$deadline" ]; do
    health="$(docker inspect -f '{{if .State.Health}}{{.State.Health.Status}}{{else}}none{{end}}' "$APP_ID" 2>/dev/null || echo missing)"
    state="$(docker inspect -f '{{.State.Status}}' "$APP_ID" 2>/dev/null || echo missing)"
    echo "$(date +%T) state=$state health=$health"
    [ "$health" = healthy ] && return 0
    [ "$state" = exited ] && return 1
    [ "$(docker inspect -f '{{.RestartCount}}' "$APP_ID" 2>/dev/null || echo 0)" -ge 3 ] && return 1
    sleep 5
  done
  return 1
}

dump() {
  docker ps -a || true
  echo "----- container log -----"
  docker logs --tail 150 "$APP_ID" 2>&1 || true
  echo "----- health log -----"
  docker inspect -f '{{json .State.Health}}' "$APP_ID" 2>/dev/null | head -c 4000 || true
  echo
}

echo "::group::Prepare data folders the way the platform does"
compose config -q
mapfile -t DIRS < <(grep -oE '^ +- /Volume1/DockerAppData/[^:]+' "$WORK/docker-compose.yml" | sed -E 's/^ +- //')
if [ "${CLEAN_DATA:-0}" = 1 ] && [ -n "$APP_ID" ]; then
  compose down > /dev/null 2>&1 || true
  sudo rm -rf "/Volume1/DockerAppData/${APP_ID}"
fi
for d in "${DIRS[@]}"; do sudo mkdir -p "$d"; done
if [ "${#DIRS[@]}" -gt 0 ]; then
  sudo chown -R "${APP_USER%%:*}:0" "/Volume1/DockerAppData/${APP_ID}"
  sudo ls -lan "/Volume1/DockerAppData/${APP_ID}"
fi
echo "::endgroup::"

echo "::group::Install: pull, down, create, start"
compose pull
compose down || true
compose create
compose start
echo "::endgroup::"

echo "::group::Wait until healthy (first start)"
if ! wait_healthy; then dump; echo "::endgroup::"; echo "container did not become healthy"; exit 1; fi
dump
echo "::endgroup::"

echo "::group::Runtime checks"
run_user="$(docker inspect -f '{{.Config.User}}' "$APP_ID")"
echo "container user: $run_user"
[ "$run_user" = "$APP_USER" ] || { echo "expected user $APP_USER"; exit 1; }
[ "$(docker inspect -f '{{.HostConfig.Privileged}}' "$APP_ID")" = false ] || { echo "container is privileged"; exit 1; }
if [ -n "${WEB_PORT}" ]; then
  code="$(curl -sS -o /dev/null -w '%{http_code}' --max-time 30 "http://127.0.0.1:${WEB_PORT}${WEB_PATH}" || true)"
  echo "GET http://127.0.0.1:${WEB_PORT}${WEB_PATH} -> ${code}"
  case "$code" in 2*|3*) ;; *) echo "web UI did not answer"; exit 1 ;; esac
fi
if [ "${#DIRS[@]}" -gt 0 ]; then sudo ls -lanR "/Volume1/DockerAppData/${APP_ID}" | sed -n '1,80p'; fi
echo "::endgroup::"

echo "::group::Stop and start again"
t0=$(date +%s)
compose stop
echo "stop took $(( $(date +%s) - t0 ))s"
compose start
if ! wait_healthy; then dump; echo "::endgroup::"; echo "container did not become healthy after restart"; exit 1; fi
echo "::endgroup::"

echo "::group::Uninstall, then reinstall on top of the kept data"
compose down
compose create
compose start
if ! wait_healthy; then dump; echo "::endgroup::"; echo "container did not become healthy after reinstalling over existing data"; exit 1; fi
if [ -n "${WEB_PORT}" ]; then
  code="$(curl -sS -o /dev/null -w '%{http_code}' --max-time 30 "http://127.0.0.1:${WEB_PORT}${WEB_PATH}" || true)"
  echo "GET http://127.0.0.1:${WEB_PORT}${WEB_PATH} -> ${code}"
  case "$code" in 2*|3*) ;; *) echo "web UI did not answer after reinstall"; exit 1 ;; esac
fi
echo "----- log lines worth a look (permission or crash messages) -----"
docker logs "$APP_ID" 2>&1 | grep -i -E 'permission denied|EACCES|EPERM|read-only file system|panic:|traceback|segfault' | head -20 || true
echo "----- end of log scan -----"
compose down
echo "::endgroup::"

echo "self-test tool: ${SELFTEST}"
if [ "$SELFTEST" != passed ] && [ "${SELFTEST_STRICT:-1}" = 1 ]; then
  echo "the official self-test tool did not pass (see its group above)"
  exit 1
fi
echo "ALL CHECKS PASSED for ${APP_ID} on ${PLATFORM}"
