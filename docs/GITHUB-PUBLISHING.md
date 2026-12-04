# Publish from Windows VS Code to GitHub; deploy from Linux

Your Windows workstation is the development machine. The Linux server is the runtime/deployment host.

## 1. Prepare GitHub repository

On GitHub, create an empty repository named `centralized-log-management-graylog-linux`. Do not initialize it with a README, license or `.gitignore` because those files are already present.

## 2. Push from Windows VS Code

1. Extract the project ZIP on Windows.
2. Open the `centralized-log-management-graylog-linux` folder in VS Code.
3. Open **Terminal → New Terminal** and use PowerShell.
4. Confirm Git for Windows is installed: `git --version`.

Run from the project root:

```powershell
git init
git add .
# Preserve Linux executable permissions for shell deployment scripts.
git add --chmod=+x scripts/*.sh
git status
```

Review the staged files. Make sure `.env`, `data/`, snapshots, real log files and credentials are not staged. Then:

```powershell
git commit -m "Build Linux centralized log management lab with Graylog and Docker"
git branch -M main
git remote add origin https://github.com/YOUR_GITHUB_USERNAME/centralized-log-management-graylog-linux.git
git push -u origin main
```

Replace `YOUR_GITHUB_USERNAME`. Git Credential Manager should open a browser sign-in if required. Do not put a PAT directly into the Git remote URL or a committed file.

## 3. Clone and deploy on Linux

SSH to the Linux server, then:

```bash
cd /opt
sudo git clone https://github.com/YOUR_GITHUB_USERNAME/centralized-log-management-graylog-linux.git
sudo chown -R "$USER":"$USER" /opt/centralized-log-management-graylog-linux
cd /opt/centralized-log-management-graylog-linux
```

Continue with `docs/LINUX-DEPLOYMENT.md`.

If the repository is private, authenticate the Linux host using SSH keys or Git Credential Manager. Keep credentials outside the repository.

## 4. Push later changes from Windows

```powershell
git status
git add .
git status
git commit -m "Document Graylog retention and dashboards"
git push
```

On GitHub, you can verify shell script file modes show as executable (`100755`) in the file history. The `.gitattributes` file keeps shell scripts with LF line endings.

Then update the Linux deployment:

```bash
cd /opt/centralized-log-management-graylog-linux
git pull --ff-only
docker compose pull
docker compose up -d --build
```

Read release notes before upgrading version pins. Do not automatically upgrade Graylog/OpenSearch/MongoDB in a working environment without a backup and compatibility review.

## 5. Secret hygiene

```powershell
git check-ignore -v .env
```

The repository `.gitignore` excludes `.env`, local snapshot data, logs and Python cache files. If a secret is ever committed, rotate it immediately. Removing it in a later commit does not make the old leaked value safe.
