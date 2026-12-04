#!/usr/bin/env bash
set -Eeuo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
ENV_FILE="$ROOT_DIR/.env"

if [[ -f "$ENV_FILE" ]] && ! grep -q 'GENERATE_WITH_SCRIPT' "$ENV_FILE"; then
  echo "A configured .env already exists. Refusing to overwrite credentials." >&2
  echo "Back it up and remove it only if you intentionally want to rotate secrets." >&2
  exit 1
fi

command -v openssl >/dev/null || { echo "openssl is required. Install it with: sudo apt install openssl" >&2; exit 1; }
command -v sha256sum >/dev/null || { echo "sha256sum is required." >&2; exit 1; }

read -r -p "Graylog server IP/DNS for browser access [127.0.0.1]: " PUBLIC_HOST
PUBLIC_HOST="${PUBLIC_HOST:-127.0.0.1}"
read -r -p "NAS snapshot path mounted on this Linux server [./data/snapshots]: " SNAPSHOT_PATH
SNAPSHOT_PATH="${SNAPSHOT_PATH:-./data/snapshots}"
read -r -s -p "Choose Graylog admin password (minimum 12 characters): " ADMIN_PASSWORD
echo
if (( ${#ADMIN_PASSWORD} < 12 )); then
  echo "Password must be at least 12 characters." >&2
  exit 1
fi

PASSWORD_HASH="$(printf '%s' "$ADMIN_PASSWORD" | sha256sum | awk '{print $1}')"
PASSWORD_SECRET="$(openssl rand -hex 48)"
unset ADMIN_PASSWORD

cat > "$ENV_FILE" <<ENV
GRAYLOG_PASSWORD_SECRET=$PASSWORD_SECRET
GRAYLOG_ROOT_PASSWORD_SHA2=$PASSWORD_HASH
GRAYLOG_HTTP_EXTERNAL_URI=http://$PUBLIC_HOST:9000/
GRAYLOG_HTTP_PUBLISH_URI=http://graylog:9000/
GRAYLOG_PUBLISHED_IP=0.0.0.0
NAS_SNAPSHOT_PATH=$SNAPSHOT_PATH
SNAPSHOT_RETENTION_DAYS=365
OPENSEARCH_JAVA_OPTS=-Xms1g -Xmx1g
ENV
chmod 600 "$ENV_FILE"

if [[ "$SNAPSHOT_PATH" == "./data/snapshots" ]]; then
  mkdir -p "$ROOT_DIR/data/snapshots"
  chmod 755 "$ROOT_DIR/data"
  chmod 750 "$ROOT_DIR/data/snapshots"
  # The official OpenSearch container runs as UID 1000 and must write snapshots.
  if command -v sudo >/dev/null 2>&1; then
    sudo chown 1000:1000 "$ROOT_DIR/data/snapshots" || true
  fi
fi

echo "Created $ENV_FILE with restrictive permissions (0600)."
echo "Graylog admin username: admin"
echo "Keep the admin password you entered safe; it is not stored in plaintext."
echo "Do not commit .env. It is excluded by .gitignore."
