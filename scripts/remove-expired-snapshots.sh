#!/usr/bin/env bash
set -Eeuo pipefail
OS_URL="${OPENSEARCH_URL:-http://127.0.0.1:9200}"
RETENTION_DAYS="${RETENTION_DAYS:-365}"
MODE="${1:---dry-run}"
[[ "$MODE" == "--dry-run" || "$MODE" == "--apply" ]] || { echo "Usage: $0 [--dry-run|--apply]" >&2; exit 2; }
[[ "$RETENTION_DAYS" =~ ^[0-9]+$ ]] || { echo "RETENTION_DAYS must be a positive integer." >&2; exit 2; }

CUTOFF_MS="$(( $(date -u +%s) - RETENTION_DAYS * 86400 ))000"
export CUTOFF_MS
JSON="$(curl --fail --silent --show-error "$OS_URL/_snapshot/graylog-nas-repository/_all")"
mapfile -t EXPIRED < <(printf '%s' "$JSON" | python3 -c '
import json,sys,os
cutoff=int(os.environ["CUTOFF_MS"])
obj=json.load(sys.stdin)
for snap in obj.get("snapshots", []):
    if int(snap.get("start_time_in_millis", 0)) < cutoff:
        print(snap["snapshot"])
')

if (( ${#EXPIRED[@]} == 0 )); then
  echo "No snapshots older than $RETENTION_DAYS days."
  exit 0
fi
for name in "${EXPIRED[@]}"; do
  if [[ "$MODE" == "--dry-run" ]]; then
    echo "Would delete expired snapshot: $name"
  else
    curl --fail --silent --show-error -X DELETE "$OS_URL/_snapshot/graylog-nas-repository/$name" >/dev/null
    echo "Deleted expired snapshot: $name"
  fi
done
