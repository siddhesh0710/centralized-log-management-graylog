#!/usr/bin/env bash
set -Eeuo pipefail
OS_URL="${OPENSEARCH_URL:-http://127.0.0.1:9200}"

curl --fail --silent --show-error \
  -X PUT "$OS_URL/_snapshot/graylog-nas-repository" \
  -H 'Content-Type: application/json' \
  -d '{"type":"fs","settings":{"location":"/mnt/snapshots","compress":true}}'
echo
echo "Registered filesystem snapshot repository at /mnt/snapshots inside the OpenSearch container."
