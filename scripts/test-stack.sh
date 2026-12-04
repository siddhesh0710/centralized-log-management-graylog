#!/usr/bin/env bash
set -Eeuo pipefail
ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

echo '=== Docker Compose services ==='
docker compose ps

echo
echo '=== OpenSearch health (host-local API) ==='
curl --fail --silent --show-error http://127.0.0.1:9200/_cluster/health?pretty

echo
echo '=== Graylog web endpoint ==='
curl --fail --silent --show-error --output /dev/null --write-out 'HTTP %{http_code}\n' "http://127.0.0.1:9000/"

echo
echo '=== Recent generator / Filebeat logs ==='
docker compose logs --tail=10 log-generator filebeat-demo
