# Vaultwarden Backup & Restore Guide

Your Vaultwarden instance contains **critical data** - your passwords, notes, and 2FA secrets. Regular backups are **mandatory** for production use.

---

## What to Backup

Vaultwarden stores all data in the persistent volume. Key files:

```
vaultwarden-data/
├── db.sqlite3           # Main database (CRITICAL)
├── db.sqlite3-shm       # Shared memory file (active transactions)
├── db.sqlite3-wal       # Write-ahead log (active transactions)
├── attachments/         # File attachments
├── sends/               # Bitwarden Send files
├── config.json          # Runtime configuration
├── rsa_key.pem         # RSA private key
├── rsa_key.pub.pem     # RSA public key
└── vaultwarden.log     # Application logs
```

**Most Critical:** `db.sqlite3` - Contains all passwords, usernames, notes, TOTP secrets

---

## Backup Strategies

### Strategy 1: Manual Backup (Quick Start)

Best for: Learning, testing, occasional backups

### Strategy 2: Automated Backup Script

Best for: Production use, scheduled backups

### Strategy 3: Offsite Backup

Best for: Maximum security, disaster recovery

---

## Manual Backup

### Create Backup

```bash
cd ~/vaultwarden

# Create backup directory
mkdir -p backups

# Backup database (proper SQLite backup)
docker compose exec -T vaultwarden sqlite3 /data/db.sqlite3 ".backup '/data/db-$(date +%Y%m%d-%H%M%S).sqlite3'"

# Copy backup out of container
docker compose cp vaultwarden:/data/db-$(date +%Y%m%d-%H%M%S).sqlite3 ./backups/

# Or backup entire data directory
docker compose cp vaultwarden:/data ./backups/vaultwarden-data-$(date +%Y%m%d-%H%M%S)
```

### Quick One-Liner

```bash
# Backup database only (recommended)
docker compose exec -T vaultwarden sqlite3 /data/db.sqlite3 ".backup '/data/backup.sqlite3'" && \
docker compose cp vaultwarden:/data/backup.sqlite3 ./backups/db-$(date +%Y%m%d-%H%M%S).sqlite3

# Verify backup
ls -lh backups/
```

---

## Automated Backup Script

### 1. Create Backup Script

```bash
nano ~/vaultwarden/backup.sh
```

**Paste this script:**

```bash
#!/bin/bash
#
# Vaultwarden Automated Backup Script
# Run as: ./backup.sh or via cron
#

set -e  # Exit on error

# Configuration
VAULTWARDEN_DIR="$HOME/vaultwarden"
BACKUP_DIR="$HOME/vaultwarden-backups"
RETENTION_DAYS=30
DATE=$(date +%Y%m%d-%H%M%S)
BACKUP_NAME="vaultwarden-backup-$DATE"

# Create backup directory
mkdir -p "$BACKUP_DIR"

echo "[$(date)] Starting Vaultwarden backup..."

# Navigate to vaultwarden directory
cd "$VAULTWARDEN_DIR"

# Create SQLite backup (proper way - not just copy)
echo "[$(date)] Creating database backup..."
docker compose exec -T vaultwarden sqlite3 /data/db.sqlite3 ".backup '/data/backup-temp.sqlite3'"

# Create backup archive
echo "[$(date)] Creating backup archive..."
mkdir -p /tmp/$BACKUP_NAME
docker compose cp vaultwarden:/data/backup-temp.sqlite3 /tmp/$BACKUP_NAME/db.sqlite3
docker compose cp vaultwarden:/data/attachments /tmp/$BACKUP_NAME/ 2>/dev/null || echo "No attachments"
docker compose cp vaultwarden:/data/sends /tmp/$BACKUP_NAME/ 2>/dev/null || echo "No sends"
docker compose cp vaultwarden:/data/rsa_key.pem /tmp/$BACKUP_NAME/ 2>/dev/null || true
docker compose cp vaultwarden:/data/rsa_key.pub.pem /tmp/$BACKUP_NAME/ 2>/dev/null || true
docker compose cp vaultwarden:/data/config.json /tmp/$BACKUP_NAME/ 2>/dev/null || true

# Compress backup
echo "[$(date)] Compressing backup..."
tar -czf "$BACKUP_DIR/$BACKUP_NAME.tar.gz" -C /tmp "$BACKUP_NAME"

# Cleanup temp files
rm -rf /tmp/$BACKUP_NAME
docker compose exec -T vaultwarden rm -f /data/backup-temp.sqlite3

# Calculate size
BACKUP_SIZE=$(du -h "$BACKUP_DIR/$BACKUP_NAME.tar.gz" | cut -f1)
echo "[$(date)] Backup created: $BACKUP_NAME.tar.gz ($BACKUP_SIZE)"

# Delete old backups
echo "[$(date)] Cleaning up old backups (older than $RETENTION_DAYS days)..."
find "$BACKUP_DIR" -name "vaultwarden-backup-*.tar.gz" -mtime +$RETENTION_DAYS -delete

# List recent backups
echo "[$(date)] Recent backups:"
ls -lh "$BACKUP_DIR" | tail -5

echo "[$(date)] Backup completed successfully!"
```

**Save and exit:** `Ctrl+X`, `Y`, `Enter`

### 2. Make Script Executable

```bash
chmod +x ~/vaultwarden/backup.sh
```

### 3. Test Backup Script

```bash
~/vaultwarden/backup.sh
```

Expected output:
```
[timestamp] Starting Vaultwarden backup...
[timestamp] Creating database backup...
[timestamp] Creating backup archive...
[timestamp] Compressing backup...
[timestamp] Backup created: vaultwarden-backup-20240101-120000.tar.gz (2.3M)
[timestamp] Recent backups:
...
[timestamp] Backup completed successfully!
```

### 4. Schedule Automated Backups

```bash
# Edit crontab
crontab -e
```

**Add one of these schedules:**

```cron
# Daily at 3 AM
0 3 * * * /home/ubuntu/vaultwarden/backup.sh >> /home/ubuntu/vaultwarden/backup.log 2>&1

# Every 6 hours
0 */6 * * * /home/ubuntu/vaultwarden/backup.sh >> /home/ubuntu/vaultwarden/backup.log 2>&1

# Every 12 hours (Recommended for production)
0 */12 * * * /home/ubuntu/vaultwarden/backup.sh >> /home/ubuntu/vaultwarden/backup.log 2>&1

# Weekly on Sunday at 2 AM
0 2 * * 0 /home/ubuntu/vaultwarden/backup.sh >> /home/ubuntu/vaultwarden/backup.log 2>&1
```

**Save and exit**

Verify cron job:
```bash
crontab -l
```

---

## Offsite Backup (Recommended)

Never store backups only on the same VPS. If the VPS is compromised or deleted, you lose everything.

### Option 1: Rclone to Cloud Storage

**Supports:** Google Drive, Dropbox, S3, OneDrive, Backblaze B2, etc.

#### Install Rclone

```bash
curl https://rclone.org/install.sh | sudo bash
```

#### Configure Cloud Storage

```bash
rclone config
```

Follow prompts for your cloud provider. Example for Backblaze B2:
1. Choose "n" for new remote
2. Name: `b2-backup`
3. Storage: `4` (Backblaze B2)
4. Enter application key ID and key
5. Test connection

#### Create Offsite Backup Script

```bash
nano ~/vaultwarden/offsite-backup.sh
```

```bash
#!/bin/bash
#
# Offsite Backup Script
#

set -e

BACKUP_DIR="$HOME/vaultwarden-backups"
REMOTE_NAME="b2-backup"  # Change to your rclone remote name
REMOTE_PATH="vaultwarden-backups"

# Run local backup first
$HOME/vaultwarden/backup.sh

# Sync to cloud
echo "[$(date)] Syncing to offsite storage..."
rclone sync "$BACKUP_DIR" "$REMOTE_NAME:$REMOTE_PATH" \
  --transfers 4 \
  --checkers 8 \
  --contimeout 60s \
  --timeout 300s \
  --retries 3 \
  --low-level-retries 10 \
  --stats 1s

echo "[$(date)] Offsite backup completed!"
```

```bash
chmod +x ~/vaultwarden/offsite-backup.sh
```

#### Test Offsite Backup

```bash
~/vaultwarden/offsite-backup.sh
```

#### Schedule Offsite Backup

```bash
crontab -e
```

```cron
# Daily offsite backup at 4 AM
0 4 * * * /home/ubuntu/vaultwarden/offsite-backup.sh >> /home/ubuntu/vaultwarden/offsite-backup.log 2>&1
```

### Option 2: SCP to Another Server

```bash
# In offsite-backup.sh, add:
scp "$BACKUP_DIR"/vaultwarden-backup-*.tar.gz user@backup-server:/backup/vaultwarden/
```

### Option 3: rsync to NAS

```bash
rsync -avz --delete "$BACKUP_DIR/" user@nas:/volume1/backups/vaultwarden/
```

---

## Backup Verification

**CRITICAL:** Always verify backups work!

### Verify Backup Integrity

```bash
# Test archive extraction
tar -tzf ~/vaultwarden-backups/vaultwarden-backup-YYYYMMDD-HHMMSS.tar.gz | head

# Extract to temp location
mkdir -p /tmp/test-restore
tar -xzf ~/vaultwarden-backups/vaultwarden-backup-YYYYMMDD-HHMMSS.tar.gz -C /tmp/test-restore

# Verify SQLite database
sqlite3 /tmp/test-restore/vaultwarden-backup-*/db.sqlite3 "PRAGMA integrity_check;"
# Expected output: ok

# Cleanup
rm -rf /tmp/test-restore
```

### Monthly Restore Test (Recommended)

Once per month, perform a full restore test on a separate VPS or local Docker to ensure backups are valid.

---

## Restore Procedures

### Restore from Backup

**WARNING:** This will overwrite current data!

#### 1. Stop Vaultwarden

```bash
cd ~/vaultwarden
docker compose stop vaultwarden
```

#### 2. Extract Backup

```bash
# Choose your backup file
BACKUP_FILE=~/vaultwarden-backups/vaultwarden-backup-YYYYMMDD-HHMMSS.tar.gz

# Extract to temp location
mkdir -p /tmp/restore
tar -xzf "$BACKUP_FILE" -C /tmp/restore
```

#### 3. Restore Database

```bash
# Copy database into container
docker compose cp /tmp/restore/vaultwarden-backup-*/db.sqlite3 vaultwarden:/data/db.sqlite3

# Restore other files (if needed)
docker compose cp /tmp/restore/vaultwarden-backup-*/attachments vaultwarden:/data/ 2>/dev/null || true
docker compose cp /tmp/restore/vaultwarden-backup-*/sends vaultwarden:/data/ 2>/dev/null || true
docker compose cp /tmp/restore/vaultwarden-backup-*/rsa_key.pem vaultwarden:/data/ 2>/dev/null || true
docker compose cp /tmp/restore/vaultwarden-backup-*/rsa_key.pub.pem vaultwarden:/data/ 2>/dev/null || true
```

#### 4. Fix Permissions

```bash
docker compose exec vaultwarden chown -R 1000:1000 /data
```

#### 5. Start Vaultwarden

```bash
docker compose start vaultwarden
```

#### 6. Verify Restore

```bash
# Check logs
docker compose logs vaultwarden

# Test login
# Go to https://your-domain.com
# Log in and verify your data is present
```

#### 7. Cleanup

```bash
rm -rf /tmp/restore
```

---

## Disaster Recovery

### Complete VPS Loss

If your VPS is completely lost:

1. **Provision new VPS** (same specs)
2. **Follow DEPLOYMENT.md** to set up Docker, firewall, etc.
3. **Deploy Vaultwarden** with same domain
4. **Download latest backup** from offsite storage
5. **Restore backup** using steps above
6. **Verify** all data is present

### Corrupted Database

```bash
# Check database integrity
docker compose exec vaultwarden sqlite3 /data/db.sqlite3 "PRAGMA integrity_check;"

# If corrupted, restore from backup immediately
```

### Lost Admin Token

Admin token is in `.env` file. If lost:

```bash
# Generate new token
openssl rand -base64 48

# Update .env
nano ~/vaultwarden/.env
# Set new ADMIN_TOKEN

# Restart
docker compose restart vaultwarden
```

### Lost Master Password

**Cannot be recovered** - this is by design for security.

Options:
1. Use SMTP password reset (if configured)
2. Use password hint
3. Restore from device cache (if auto-logout disabled)
4. **Last resort:** Delete account, create new one

---

## Backup Security

### Encrypt Backups

```bash
# Encrypt backup
gpg --symmetric --cipher-algo AES256 backup.tar.gz

# Decrypt backup
gpg --decrypt backup.tar.gz.gpg > backup.tar.gz
```

### Secure Backup Storage

- **Never** store backups unencrypted on public cloud
- Use cloud provider encryption (e.g., S3 SSE)
- Use rclone crypt for additional encryption
- Limit access to backup storage
- Use separate credentials for backups

---

## Backup Monitoring

### Check Backup Status

```bash
# List recent backups
ls -lh ~/vaultwarden-backups/ | tail -10

# Check backup sizes (should be consistent)
du -sh ~/vaultwarden-backups/*

# View backup log
tail -50 ~/vaultwarden/backup.log
```

### Alerts for Failed Backups

Add to backup script:

```bash
# At end of offsite-backup.sh
if [ $? -eq 0 ]; then
    echo "Backup SUCCESS" | mail -s "Vaultwarden Backup OK" your-email@example.com
else
    echo "Backup FAILED" | mail -s "Vaultwarden Backup FAILED" your-email@example.com
fi
```

Or use a monitoring service like:
- **Healthchecks.io** (free for 20 checks)
- **Cronitor**
- **UptimeRobot**

---

## Backup Checklist

### Initial Setup
- [ ] Test manual backup
- [ ] Create backup script
- [ ] Test backup script
- [ ] Schedule automated backups
- [ ] Set up offsite backups
- [ ] Verify backup integrity
- [ ] Test restore procedure
- [ ] Document backup locations

### Regular Maintenance
- [ ] **Weekly:** Verify backups are running
- [ ] **Monthly:** Test restore procedure
- [ ] **Quarterly:** Review backup retention policy
- [ ] **Yearly:** Update backup scripts and procedures

---

## Common Issues

### "Database is locked"

SQLite database is in use. The backup script uses `.backup` command which handles this safely.

### "No space left on device"

```bash
# Check disk space
df -h

# Clean old backups
rm ~/vaultwarden-backups/vaultwarden-backup-OLDEST.tar.gz

# Reduce retention in backup script
```

### Backup too large

```bash
# Check what's taking space
docker compose exec vaultwarden du -sh /data/*

# Usually attachments - consider excluding large attachments from backups
```

---

## Best Practices

1. **3-2-1 Rule**: 3 copies, 2 different media, 1 offsite
2. **Test restores** monthly - backups are useless if they don't work
3. **Monitor backups** - set up alerts for failures
4. **Encrypt offsite backups** - your passwords are in there
5. **Automate everything** - manual backups will be forgotten
6. **Document procedures** - future you will thank present you
7. **Keep backups immutable** - prevent ransomware deletion

---

## Additional Resources

- **Vaultwarden Backup Wiki:** https://github.com/dani-garcia/vaultwarden/wiki/Backing-up-your-vault
- **SQLite Backup:** https://www.sqlite.org/backup.html
- **Rclone Docs:** https://rclone.org/docs/

---

**Remember:** Your backup is only as good as your last successful restore test!

