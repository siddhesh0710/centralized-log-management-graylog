# One-year live log retention and NAS snapshots

This project uses two separate retention controls. They are related, but they are not the same thing.

## A. Live searchable log retention in Graylog

Configure the Graylog default index set under **System → Indices → Default index set → Edit → Rotation and Retention**:

- Select Data Tiering.
- Set the maximum retention age to **365 days**.
- Delete data when that maximum age is reached.

Graylog owns the rotation and deletion of its managed indices. Do not independently delete `graylog_*` indices with an OpenSearch ISM policy or shell command.

## B. NAS-backed OpenSearch snapshots

This lab also creates a daily OpenSearch snapshot of `graylog_*` indices into a filesystem repository mounted at `/mnt/snapshots` inside the OpenSearch container. On the Linux host, that path is backed by the NAS directory configured as `NAS_SNAPSHOT_PATH` in `.env`.

The Compose stack does not expose OpenSearch to the network. Its HTTP API is published only on `127.0.0.1:9200` so local Linux backup scripts can call it.

### 1. Mount and permission the NAS path

Example host mount: `/mnt/nas/graylog-snapshots`.

The OpenSearch process runs as UID 1000 in the container. Configure the NAS export/ACL so UID 1000 can create files. A normal local filesystem may use:

```bash
sudo chown 1000:1000 /mnt/nas/graylog-snapshots
sudo chmod 0770 /mnt/nas/graylog-snapshots
```

For NFS with root squashing, set ownership/ACL on the NAS side; a client-side `chown` may be denied.

### 2. Point Compose to the NAS

Edit `.env`:

```dotenv
NAS_SNAPSHOT_PATH=/mnt/nas/graylog-snapshots
SNAPSHOT_RETENTION_DAYS=365
```

The NAS must be mounted before Compose starts. Check with `findmnt /mnt/nas/graylog-snapshots`.

Verify the NAS mount is visible to the container and writable by its service UID:

```bash
docker compose up -d opensearch
docker exec --user 1000 graylog-opensearch sh -c 'touch /mnt/snapshots/.write-test && rm /mnt/snapshots/.write-test'
```

If the `touch` command fails, fix the NAS export ownership/ACL before continuing.

### 3. Register the snapshot repository

```bash
./scripts/register-snapshot-repository.sh
```

Verify:

```bash
curl -fsS http://127.0.0.1:9200/_snapshot/graylog-nas-repository?pretty
```

### 4. Create and inspect a snapshot

```bash
./scripts/take-snapshot.sh
curl -fsS http://127.0.0.1:9200/_snapshot/graylog-nas-repository/_all?pretty
```

A successful snapshot should report `SUCCESS`.

### 5. Schedule daily snapshot and cleanup

```bash
sudo ./scripts/install-snapshot-timer.sh
systemctl list-timers graylog-daily-snapshot.timer
```

The timer runs daily at 02:00 host time, with up to five minutes of randomized delay. It creates a snapshot and deletes snapshots whose **snapshot creation time** is older than 365 days.

Run a dry-run cleanup manually before enabling or changing retention:

```bash
./scripts/remove-expired-snapshots.sh --dry-run
```

The destructive mode is only used by the scheduled script:

```bash
./scripts/remove-expired-snapshots.sh --apply
```

### 6. Restore a snapshot for inspection

List the snapshot names, then run:

```bash
./scripts/restore-snapshot.sh graylog-YYYYMMDDTHHMMSSZ
```

The script restores the Graylog indices with a `recovered_` prefix. This is for inspection only. It does **not** restore MongoDB metadata or reconnect those indices to Graylog's current aliases. A full disaster recovery plan must back up MongoDB metadata and test a coordinated restore of Graylog and OpenSearch.

## Important retention semantics

- Graylog's 365-day Data Tiering limit controls the live searchable index data.
- NAS snapshot cleanup controls how long each snapshot backup is retained after its creation date.
- Snapshots are not directly searchable like live Graylog indices; they must be restored before querying.
- A snapshot created shortly before an index expires can preserve that data in the backup repository for a further period. Therefore, **live searchable retention is 365 days**, while the backup repository has its own 365-day snapshot-age policy. This should not be described as a strict 365-day maximum age for all copies of every event.
- OpenSearch snapshots are incremental. Do not manually delete files from the snapshot repository; use the OpenSearch snapshot DELETE API through the supplied script.
- A snapshot on the same NAS is not a substitute for an independent off-site backup or tested disaster-recovery plan.

## Graylog Enterprise note

Graylog's built-in Archive feature is Enterprise-only. This project does not claim to use Graylog Archive. It uses OpenSearch snapshots as a backup mechanism. Archived/snapshot data requires restoration to become searchable again.
