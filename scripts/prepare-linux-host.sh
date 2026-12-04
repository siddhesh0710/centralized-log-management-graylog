#!/usr/bin/env bash
set -Eeuo pipefail

SYSCTL_FILE=/etc/sysctl.d/99-graylog-opensearch.conf
if [[ "${EUID}" -ne 0 ]]; then
  echo "Run with sudo: sudo $0" >&2
  exit 1
fi

cat > "$SYSCTL_FILE" <<'SYSCTL'
# Required by OpenSearch for memory-mapped files.
vm.max_map_count=262144
SYSCTL
sysctl --system >/dev/null

current="$(sysctl -n vm.max_map_count)"
if [[ "$current" -lt 262144 ]]; then
  echo "vm.max_map_count did not reach 262144 (current: $current)." >&2
  exit 1
fi

echo "Configured vm.max_map_count=$current in $SYSCTL_FILE."
echo "OpenSearch host prerequisite is ready."
