# Linux deployment guide (Ubuntu Server)

This guide deploys the complete platform on Linux. Windows is used only to edit the repository and push it to GitHub.

## 1. Prepare Ubuntu

Tested design target: Ubuntu Server 22.04/24.04, x86-64.

```bash
sudo apt update
sudo apt install -y ca-certificates curl gnupg git openssl jq python3
```

Install Docker Engine and the Compose plugin from Docker's official apt repository. Follow the official guide rather than using an outdated third-party install script:

<https://docs.docker.com/engine/install/ubuntu/>

Confirm Docker is running:

```bash
sudo systemctl enable --now docker
docker --version
docker compose version
```

If you add your login user to the `docker` group, remember that membership grants root-equivalent privileges. Log out/in after the group change.

## 2. Set OpenSearch host kernel parameter

From the repository root:

```bash
sudo ./scripts/prepare-linux-host.sh
sysctl vm.max_map_count
```

Expected value: `vm.max_map_count = 262144`.

## 3. Clone the repository to Linux

```bash
cd /opt
sudo git clone https://github.com/YOUR_GITHUB_USERNAME/centralized-log-management-graylog-linux.git
sudo chown -R "$USER":"$USER" /opt/centralized-log-management-graylog-linux
cd /opt/centralized-log-management-graylog-linux
chmod +x scripts/*.sh
```

If the repository is private, configure SSH keys or Git credential access on the Linux host. Do not put GitHub tokens in shell history or remote URLs.

## 4. Optional: mount NAS storage using NFS

Create a mount point:

```bash
sudo mkdir -p /mnt/nas/graylog-snapshots
```

Example NFS mount (replace the NAS address and export path with your real values):

```bash
sudo mount -t nfs4 NAS_IP:/export/graylog /mnt/nas/graylog-snapshots
findmnt /mnt/nas/graylog-snapshots
```

For a persistent mount, configure `/etc/fstab` using your NAS vendor's recommended NFS options. Do not copy the example literally without replacing `NAS_IP` and the export path. Verify the share is mounted after reboot before starting the Compose stack.

OpenSearch runs as UID 1000 in the container. The mounted directory must be writable by that UID. Check NAS UID/GID mapping and ACLs with your storage administrator. A typical Linux filesystem example is:

```bash
sudo chown 1000:1000 /mnt/nas/graylog-snapshots
sudo chmod 0770 /mnt/nas/graylog-snapshots
```

This `chown` example may not work on NFS exports with root squashing; configure ownership/ACLs on the NAS itself when required.

## 5. Initialize and deploy

```bash
./scripts/init-linux.sh
```

Enter the IP/FQDN you will use in the browser, the snapshot path (for example `/mnt/nas/graylog-snapshots`), and a strong admin password.

Check `.env` without printing secrets:

```bash
grep -E '^(GRAYLOG_HTTP_EXTERNAL_URI|GRAYLOG_PUBLISHED_IP|NAS_SNAPSHOT_PATH|SNAPSHOT_RETENTION_DAYS)=' .env
```

Review the security group/firewall plan before publishing ports. Then:

```bash
./scripts/deploy.sh
docker compose ps
docker compose logs -f graylog
```

The host-published ports are:

| Port | Protocol | Purpose | Source restriction |
|---:|---|---|---|
| 9000 | TCP | Graylog web UI/API | Admin workstation/VPN only |
| 5044 | TCP | Beats input | Approved Filebeat source hosts |
| 5140 | UDP | Syslog input | Approved network devices/subnets |
| 5140 | TCP | Optional Syslog input | Approved network devices/subnets |
| 9200 | TCP | OpenSearch snapshot API | Linux loopback only (`127.0.0.1`) |

MongoDB 27017 and OpenSearch transport 9300 are not published to the host.

Docker-published ports can bypass basic UFW filtering in some configurations. Apply source restrictions in the cloud/network firewall and a Docker-aware host filtering policy. Verify with an external port scan from an untrusted network.

## 6. Configure Graylog inputs

Follow [GRAYLOG-CONFIGURATION.md](GRAYLOG-CONFIGURATION.md) to create Beats 5044 and Syslog UDP/TCP 5140 inputs, then streams, dashboard and alert.

## 7. Install Filebeat on other Linux source servers

The project includes `filebeat/filebeat-linux.yml.example`. Use the official Elastic 8.x apt repository on each Debian/Ubuntu source host:

```bash
curl -fsSL https://artifacts.elastic.co/GPG-KEY-elasticsearch \
  | sudo gpg --dearmor -o /usr/share/keyrings/elastic-archive-keyring.gpg
sudo apt-get install -y apt-transport-https

echo "deb [signed-by=/usr/share/keyrings/elastic-archive-keyring.gpg] https://artifacts.elastic.co/packages/8.x/apt stable main" \
  | sudo tee /etc/apt/sources.list.d/elastic-8.x.list

sudo apt-get update
sudo apt-get install -y filebeat
```

Copy and edit the example:

```bash
sudo cp filebeat/filebeat-linux.yml.example /etc/filebeat/filebeat.yml
sudo sed -i 's/GRAYLOG_SERVER_IP/10.0.0.20/' /etc/filebeat/filebeat.yml
sudo chown root:root /etc/filebeat/filebeat.yml
sudo chmod go-w /etc/filebeat/filebeat.yml
sudo filebeat test config -e
sudo filebeat test output -e
sudo systemctl enable --now filebeat
sudo systemctl status filebeat --no-pager
```

Change `10.0.0.20` to your Graylog server address. Review log paths for the Linux distribution. For RHEL/AlmaLinux, for example, system logs commonly use `/var/log/messages` and `/var/log/secure` instead of `/var/log/syslog` and `/var/log/auth.log`.

For JSON application files, place the logs under `/var/log/myapp/*.jsonl` or adjust the path. Ensure Filebeat can read the files and the Graylog Beats input is running.

## 8. Optional rsyslog forwarding from Linux

Add a forwarding rule to `/etc/rsyslog.d/60-graylog.conf`:

```text
*.* @GRAYLOG_SERVER_IP:5140
```

`@` means UDP; `@@` means TCP. Then validate and restart:

```bash
sudo rsyslogd -N1
sudo systemctl restart rsyslog
```

Do not forward logs back into the same source's rsyslog pipeline in a loop.

## 9. Test and troubleshoot

```bash
./scripts/test-stack.sh
docker compose ps
docker compose logs --tail=100 graylog opensearch filebeat-demo log-generator
```

Filebeat source host:

```bash
sudo filebeat test config -e
sudo filebeat test output -e
sudo journalctl -u filebeat -n 100 --no-pager
```

See the troubleshooting section in the root README for typical causes: kernel map count, file permissions, wrong Graylog external URI, missing input, blocked firewall ports or incorrect NAS UID mapping.
