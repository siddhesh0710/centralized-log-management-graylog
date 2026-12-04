#!/usr/bin/env bash
set -Eeuo pipefail
ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"
SNAPSHOT_RETENTION_DAYS="$(grep '^SNAPSHOT_RETENTION_DAYS=' .env | head -n1 | cut -d= -f2-)"
SNAPSHOT_RETENTION_DAYS="${SNAPSHOT_RETENTION_DAYS:-365}"
./scripts/take-snapshot.sh
RETENTION_DAYS="$SNAPSHOT_RETENTION_DAYS" ./scripts/remove-expired-snapshots.sh --apply
