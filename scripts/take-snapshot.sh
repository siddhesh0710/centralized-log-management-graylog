#!/usr/bin/env bash
set -Eeuo pipefail
OS_URL="${OPENSEARCH_URL:-http://127.0.0.1:9200}"
SNAPSHOT_NAME="graylog-$(date -u +%Y%m%dT%H%M%SZ)"
RESPONSE="$(curl --fail --silent --show-error \
  -X PUT "$OS_URL/_snapshot/graylog-nas-repository/$SNAPSHOT_NAME?wait_for_completion=true" \
  -H 'Content-Type: application/json' \
  -d '{"indices":"graylog_*","ignore_unavailable":true,"include_global_state":false}')"
printf '%s\n' "$RESPONSE" | python3 -c 'import json,sys; d=json.load(sys.stdin); s=d.get("snapshot",{}); print("Snapshot:",s.get("snapshot")); print("State:",s.get("state")); print("Indices:",s.get("indices")); sys.exit(0 if s.get("state")=="SUCCESS" else 1)'
