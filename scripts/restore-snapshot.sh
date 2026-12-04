#!/usr/bin/env bash
set -Eeuo pipefail
OS_URL="${OPENSEARCH_URL:-http://127.0.0.1:9200}"
SNAPSHOT_NAME="${1:-}"
[[ "$SNAPSHOT_NAME" =~ ^[A-Za-z0-9._-]+$ ]] || { echo "Usage: $0 SNAPSHOT_NAME" >&2; exit 2; }

cat <<'WARN'
WARNING: This restores Graylog indices under recovered_* names for inspection.
It does not restore MongoDB metadata or reconnect these indices to Graylog's
existing aliases. Do not overwrite active Graylog indices during a test restore.
WARN

curl --fail --silent --show-error \
  -X POST "$OS_URL/_snapshot/graylog-nas-repository/$SNAPSHOT_NAME/_restore?wait_for_completion=true" \
  -H 'Content-Type: application/json' \
  -d '{"indices":"graylog_*","ignore_unavailable":true,"include_global_state":false,"rename_pattern":"(.+)","rename_replacement":"recovered_$1"}'
echo
