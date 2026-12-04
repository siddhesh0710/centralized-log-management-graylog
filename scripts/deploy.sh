#!/usr/bin/env bash
set -Eeuo pipefail
ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

./scripts/preflight-linux.sh
docker compose pull
docker compose build --pull
docker compose up -d

echo
echo "Services started. Check progress with: docker compose ps"
echo "Follow Graylog startup with: docker compose logs -f graylog"
echo "After Graylog starts, create the Beats and Syslog inputs using docs/GRAYLOG-CONFIGURATION.md."
