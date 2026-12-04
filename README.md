# Centralized Log Management System — Graylog on Linux with Docker

A portfolio lab that deploys a centralized logging platform on an **Ubuntu Linux server** using Docker Compose. Your Windows PC is only the development workstation (VS Code + Git); the Graylog stack, log generator, demo Filebeat agent, OpenSearch, and MongoDB all run on Linux.

> **Deployment split:** Windows = edit code and push to GitHub. Linux server = clone the repository and run the complete stack. Do not run the infrastructure deployment commands in Windows PowerShell.

## Project goals

- Centralize application/server logs with Filebeat using the Beats protocol.
- Receive network-device-style events through Syslog UDP/TCP.
- Parse JSON application events into searchable fields.
- Build operational streams, dashboards, and event alerts in Graylog.
- Keep live searchable logs for **365 days** using Graylog index retention.
- Create daily OpenSearch snapshots on a NAS-mounted Linux path and expire snapshots after 365 days from snapshot creation.

## Architecture

```mermaid
flowchart TB
  subgraph SOURCES[Log sources]
    LINUX[Linux servers and applications]
    DEVICES[Firewalls, routers and switches]
    DEMO[Demo log generator]
  end
  FB[Filebeat agents]
  SYS[Syslog UDP/TCP]
  subgraph LINUXHOST[Ubuntu Linux host - Docker Compose]
    GL[Graylog 7.2.3\nInputs / Parsing / Streams / Alerts / Dashboards]
    MONGO[(MongoDB 8.0.38\nMetadata)]
    OS[(OpenSearch 3.7.0\nSearchable indices)]
    DEMOFB[Demo Filebeat container]
  end
  NAS[(NAS-mounted snapshot repository)]
  LINUX --> FB -->|Beats TCP 5044| GL
  DEVICES -->|Syslog 5140 UDP/TCP| SYS --> GL
  DEMO -->|JSON files| DEMOFB -->|Beats TCP 5044| GL
  DEMO -->|Sample UDP syslog| GL
  GL <--> MONGO
  GL <--> OS
  OS -->|Daily snapshots| NAS
```

## Components and pinned versions

| Component | Version / role |
|---|---|
| Graylog Open | `7.2.3` — collection, parsing, search UI, streams and alerts |
| MongoDB | `8.0.38` — Graylog metadata |
| OpenSearch | `3.7.0` — searchable log index backend |
| Filebeat | `8.19.25` — ships JSON and Linux log files |
| Docker Compose | Runs the stack on Linux |
| NAS | Filesystem snapshot repository mounted on the Linux host |

The versions are pinned rather than using `latest`. Graylog 7.2 supports MongoDB 7.x–8.3.x and self-managed OpenSearch through 3.7.x. Check the [Graylog compatibility matrix](https://go2docs.graylog.org/current/downloading_and_installing_graylog/compatibility_matrix.htm) before upgrading any component.

## What runs where?

| Item | Runs on |
|---|---|
| VS Code, Git for Windows, browser | Your Windows workstation |
| GitHub repository | GitHub |
| Docker Engine and Docker Compose | Ubuntu Linux server |
| Graylog, MongoDB, OpenSearch | Linux server containers |
| Demo Filebeat + synthetic log generator | Linux server containers |
| Real Filebeat agents | Each Linux source server |
| Network-device Syslog forwarding | Network devices to Linux Graylog host |
| NAS snapshot directory | NAS mounted on Linux host, then bind-mounted into OpenSearch |

## Requirements for the Linux host

Recommended for this single-node learning lab:

- Ubuntu Server 22.04 or 24.04, x86-64.
- 4 vCPU and 8 GB RAM minimum for a small lab; allocate more for higher ingest rates.
- 40 GB or more of local SSD for the OS, Docker images, MongoDB and active OpenSearch data. Size this from expected ingestion and retention volume.
- A mounted NAS path with enough capacity for snapshots.
- Docker Engine and the Docker Compose plugin.
- Inbound access controlled by a firewall/security group.

This Compose stack is a **single-node lab**, not a highly available production architecture. For production, size the cluster from measured GB/day, use multiple Graylog/OpenSearch nodes where required, secure the interfaces with TLS/authentication, and test backups/restores.

## Deploy on Linux — quick path

All commands in this section run in a shell on the **Ubuntu Linux server**, not Windows PowerShell.

### 1. Install Docker Engine and Compose

Follow Docker's official Ubuntu installation guide: [Install Docker Engine](https://docs.docker.com/engine/install/ubuntu/). Ensure the Compose plugin is installed and working:

```bash
docker --version
docker compose version
sudo systemctl enable --now docker
```

### 2. Prepare the Linux host for OpenSearch

Clone the repository (see [Linux deployment guide](docs/LINUX-DEPLOYMENT.md)), then run:

```bash
cd centralized-log-management-graylog-linux
chmod +x scripts/*.sh
sudo ./scripts/prepare-linux-host.sh
```

This persists `vm.max_map_count=262144` under `/etc/sysctl.d/`.

### 3. Mount your NAS and initialize secrets

For the first run without a NAS, the project uses a local `./data/snapshots` folder. For NAS-backed backups, mount the NAS first, for example at `/mnt/nas/graylog-snapshots`, and ensure the OpenSearch container UID (1000) can write to it.

```bash
./scripts/init-linux.sh
```

The script prompts for the Graylog browser hostname/IP, snapshot path and admin password. It writes a permission-restricted `.env` file. The Graylog admin password is hashed; it is not saved in plaintext.

For a NAS mount, an example NFS mount is documented in [NAS retention and backups](docs/NAS-RETENTION.md). Do not point the Compose bind mount at an unmounted NAS path.

### 4. Start the platform

```bash
./scripts/deploy.sh

docker compose ps
docker compose logs -f graylog
```

Open Graylog from your workstation at `http://LINUX_SERVER_IP:9000/` and sign in as `admin` with the password chosen during initialization.

### 5. Create the Graylog inputs

Create these inputs in **System → Inputs** using [the full configuration walkthrough](docs/GRAYLOG-CONFIGURATION.md):

| Input | Port | Transport |
|---|---:|---|
| Beats | 5044 | TCP |
| Syslog UDP | 5140 | UDP |
| Syslog TCP (optional) | 5140 | TCP |

The demo Filebeat and generator retry/send continuously. Once the inputs are running, the Search page should begin receiving synthetic application and network messages.

### 6. Set 365-day searchable retention and NAS snapshots

- In Graylog, set the default index set's Data Tiering maximum age to **365 days**, with deletion at the maximum age. Do not configure an independent OpenSearch ISM deletion policy for Graylog-managed indices.
- Register the NAS snapshot repository and create an initial snapshot:

```bash
./scripts/register-snapshot-repository.sh
./scripts/take-snapshot.sh
./scripts/remove-expired-snapshots.sh --dry-run
```

- To schedule daily snapshots and cleanup at 02:00 Linux host time:

```bash
sudo ./scripts/install-snapshot-timer.sh
systemctl list-timers graylog-daily-snapshot.timer
```

See [NAS retention and backups](docs/NAS-RETENTION.md) for the important distinction between live index retention and backup snapshot retention.

## Collect logs from real Linux servers

After the Beats input is running:

1. Install Filebeat 8.x on each Linux source host using the Elastic package repository instructions in [Linux deployment guide](docs/LINUX-DEPLOYMENT.md).
2. Copy `filebeat/filebeat-linux.yml.example` to `/etc/filebeat/filebeat.yml` on that source host.
3. Replace `GRAYLOG_SERVER_IP` with the Linux Graylog server IP/DNS name.
4. Review the file paths for the distribution and services installed on that host.
5. Run `sudo filebeat test config -e`, `sudo filebeat test output -e`, then `sudo systemctl enable --now filebeat`.

Only forward logs that you are authorized to collect. Restrict TCP/5044 to approved source IPs.

## Forward network-device Syslog

Configure a firewall/router/switch to send Syslog to `LINUX_SERVER_IP:5140` using UDP (or TCP if supported). The Graylog Syslog input must already be running. Restrict UDP/TCP 5140 to known management subnets or device IPs.

For a Linux rsyslog source, a basic UDP forwarding example is:

```bash
*.* @LINUX_SERVER_IP:5140
```

Use `@@` for TCP. Review local logging policy and avoid creating forwarding loops.

## Useful operations

```bash
# Service status
docker compose ps

# Follow Graylog logs
docker compose logs -f graylog

# Follow all services
docker compose logs -f

# Restart the platform
docker compose restart

# Stop containers (keeps persistent named volumes)
docker compose down

# Check the project health endpoints and logs
./scripts/test-stack.sh

# List configured OpenSearch snapshots
curl -fsS http://127.0.0.1:9200/_snapshot/graylog-nas-repository/_all?pretty

# Preview snapshot cleanup; apply only when the output is reviewed
./scripts/remove-expired-snapshots.sh --dry-run
```

**Destructive reset — deletes MongoDB, Graylog and OpenSearch named volumes:**

```bash
docker compose down -v
```

Do not run this on any environment containing logs you need.

## Security notes

- This lab disables the OpenSearch Security plugin to keep the internal Graylog-to-OpenSearch connection simple. OpenSearch port 9200 is bound only to Linux loopback and is not published publicly.
- Do not expose Graylog UI, Beats, or Syslog ports to the entire internet. Restrict them to trusted management/source networks using your cloud security group and a Docker-aware host firewall. Docker-published ports may bypass simple UFW rules; validate the actual packet filtering path.
- Use HTTPS/TLS and strong authentication before sharing access or collecting real logs.
- Never commit `.env`, credentials, real logs, customer information or internal hostnames.
- The sample generator produces synthetic data only.

## Repository structure

```text
centralized-log-management-graylog-linux/
├── .env.example
├── docker-compose.yml
├── opensearch/opensearch.yml
├── filebeat/
│   ├── filebeat-demo.yml
│   └── filebeat-linux.yml.example
├── log-generator/
│   ├── Dockerfile
│   └── generate_logs.py
├── scripts/
│   ├── init-linux.sh
│   ├── prepare-linux-host.sh
│   ├── preflight-linux.sh
│   ├── deploy.sh
│   ├── test-stack.sh
│   ├── register-snapshot-repository.sh
│   ├── take-snapshot.sh
│   ├── remove-expired-snapshots.sh
│   ├── restore-snapshot.sh
│   ├── daily-snapshot-and-cleanup.sh
│   └── install-snapshot-timer.sh
├── docs/
│   ├── LINUX-DEPLOYMENT.md
│   ├── GRAYLOG-CONFIGURATION.md
│   ├── NAS-RETENTION.md
│   └── GITHUB-PUBLISHING.md
└── .github/workflows/validate.yml
```

## References

- [Graylog 7.2 Docker deployment with self-managed OpenSearch](https://go2docs.graylog.org/current/downloading_and_installing_graylog/docker_installation_os.htm)
- [Graylog compatibility matrix](https://go2docs.graylog.org/current/downloading_and_installing_graylog/compatibility_matrix.htm)
- [Graylog Data Tiering](https://go2docs.graylog.org/current/setting_up_graylog/data_tiering.htm)
- [Graylog Archiving (Enterprise feature)](https://go2docs.graylog.org/current/interacting_with_your_log_data/archiving.html)
- [OpenSearch Docker installation](https://docs.opensearch.org/latest/install-and-configure/install-opensearch/docker/)
- [Docker Engine on Ubuntu](https://docs.docker.com/engine/install/ubuntu/)
- [Filebeat installation](https://www.elastic.co/guide/en/beats/filebeat/current/filebeat-installation-configuration.html)
