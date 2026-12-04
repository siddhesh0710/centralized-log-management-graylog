#!/usr/bin/env bash
set -Eeuo pipefail
ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
if [[ "${EUID}" -ne 0 ]]; then
  echo "Run with sudo: sudo $0" >&2
  exit 1
fi

cat > /etc/systemd/system/graylog-daily-snapshot.service <<UNIT
[Unit]
Description=Create Graylog OpenSearch snapshot and expire old snapshots
Wants=docker.service
After=docker.service network-online.target

[Service]
Type=oneshot
WorkingDirectory=$ROOT_DIR
ExecStart=/bin/bash $ROOT_DIR/scripts/daily-snapshot-and-cleanup.sh
UNIT

cat > /etc/systemd/system/graylog-daily-snapshot.timer <<'TIMER'
[Unit]
Description=Run Graylog OpenSearch snapshot and cleanup daily

[Timer]
OnCalendar=*-*-* 02:00:00
Persistent=true
RandomizedDelaySec=5m

[Install]
WantedBy=timers.target
TIMER

systemctl daemon-reload
systemctl enable --now graylog-daily-snapshot.timer
systemctl list-timers graylog-daily-snapshot.timer --no-pager
