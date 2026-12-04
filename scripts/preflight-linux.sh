#!/usr/bin/env bash
set -Eeuo pipefail
ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"

fail() { echo "ERROR: $*" >&2; exit 1; }
command -v docker >/dev/null || fail "Docker Engine is not installed. See docs/LINUX-DEPLOYMENT.md."
docker compose version >/dev/null 2>&1 || fail "Docker Compose plugin is missing."
docker info >/dev/null 2>&1 || fail "Cannot access Docker Engine. Start Docker or use sudo."
[[ -f "$ROOT_DIR/.env" ]] || fail "Missing .env. Run ./scripts/init-linux.sh first."
[[ "$(sysctl -n vm.max_map_count 2>/dev/null || echo 0)" -ge 262144 ]] || fail "Set vm.max_map_count=262144 using sudo ./scripts/prepare-linux-host.sh."

SNAPSHOT_PATH="$(grep '^NAS_SNAPSHOT_PATH=' "$ROOT_DIR/.env" | head -n1 | cut -d= -f2-)"
[[ -n "$SNAPSHOT_PATH" ]] || fail "NAS_SNAPSHOT_PATH is empty in .env."
if [[ "$SNAPSHOT_PATH" = /* ]]; then
  [[ -d "$SNAPSHOT_PATH" ]] || fail "NAS snapshot directory $SNAPSHOT_PATH does not exist. Mount the NAS before deployment."
else
  mkdir -p "$ROOT_DIR/$SNAPSHOT_PATH"
fi

cd "$ROOT_DIR"
docker compose config --quiet
echo "Preflight passed. Docker, Compose, vm.max_map_count, .env and snapshot path are ready."
