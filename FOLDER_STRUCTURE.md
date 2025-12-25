# Vaultwarden Folder Structure

This document explains the folder structure of your Vaultwarden deployment.

## Directory Layout

```
/home/ubuntu/vaultwarden/                    # Main application directory
│
├── docker-compose.yml                        # Docker Compose orchestration
├── Caddyfile                                 # Caddy reverse proxy configuration
├── .env                                      # Environment variables (SECRETS - not in git)
├── env.example                               # Environment template (safe to commit)
├── .gitignore                                # Git exclusions (protects secrets)
│
├── DEPLOYMENT.md                             # Step-by-step deployment guide
├── BACKUP.md                                 # Backup and restore procedures
├── HARDENING.md                              # Security hardening guide
├── FOLDER_STRUCTURE.md                       # This file
│
├── backup.sh                                 # Automated backup script (created during setup)
├── offsite-backup.sh                         # Offsite backup script (optional)
├── monitor.sh                                # Health monitoring script (optional)
│
├── backup.log                                # Backup execution logs
├── offsite-backup.log                        # Offsite backup logs
├── monitor.log                               # Monitoring logs
│
├── vaultwarden-data/                         # Vaultwarden persistent data (Docker volume mount)
│   ├── db.sqlite3                           # Main database (CRITICAL)
│   ├── db.sqlite3-shm                       # SQLite shared memory
│   ├── db.sqlite3-wal                       # SQLite write-ahead log
│   ├── attachments/                         # File attachments from vault items
│   ├── sends/                               # Bitwarden Send temporary files
│   ├── config.json                          # Runtime configuration
│   ├── rsa_key.pem                          # RSA private key (SENSITIVE)
│   ├── rsa_key.pub.pem                      # RSA public key
│   └── vaultwarden.log                      # Application logs
│
├── caddy-data/                               # Caddy persistent data (Docker volume)
│   ├── caddy/
│   │   ├── certificates/                    # Let's Encrypt SSL certificates
│   │   │   └── acme-v02.api.letsencrypt.org-directory/
│   │   │       └── your-domain.com/
│   │   │           ├── your-domain.com.crt  # SSL certificate
│   │   │           └── your-domain.com.key  # SSL private key
│   │   └── locks/                           # Certificate renewal locks
│   └── access.log                           # Caddy access logs (JSON format)
│
├── caddy-config/                             # Caddy configuration cache (Docker volume)
│   └── autosave.json                        # Caddy runtime config
│
└── backups/                                  # Local backup storage (created by backup script)
    ├── vaultwarden-backup-20240101-030000.tar.gz
    ├── vaultwarden-backup-20240102-030000.tar.gz
    └── ...
```

## File Descriptions

### Configuration Files

| File | Purpose | Contains Secrets? | Commit to Git? |
|------|---------|-------------------|----------------|
| `docker-compose.yml` | Container orchestration | No | ✅ Yes |
| `Caddyfile` | Reverse proxy config | No | ✅ Yes |
| `.env` | Environment variables | **YES** | ❌ NO |
| `env.example` | Environment template | No | ✅ Yes |
| `.gitignore` | Git exclusions | No | ✅ Yes |

### Documentation Files

| File | Purpose |
|------|---------|
| `DEPLOYMENT.md` | Complete deployment walkthrough |
| `BACKUP.md` | Backup and restore instructions |
| `HARDENING.md` | Security hardening measures |
| `FOLDER_STRUCTURE.md` | This file - directory layout |

### Script Files

| File | Purpose | When Created |
|------|---------|--------------|
| `backup.sh` | Automated backup script | During setup |
| `offsite-backup.sh` | Cloud backup script | Optional setup |
| `monitor.sh` | Health check script | Optional setup |

### Data Directories

#### vaultwarden-data/

**Contains:** All Vaultwarden application data

**Critical Files:**
- `db.sqlite3` - Your passwords, TOTP secrets, notes, etc.
- `rsa_key.pem` - Used for encrypting data

**Backup:** ✅ MUST backup regularly
**Permissions:** Owned by container user (UID 1000)
**Size:** Typically 5-50 MB depending on usage

#### caddy-data/

**Contains:** SSL certificates and Caddy persistent data

**Critical Files:**
- `certificates/*/your-domain.com.crt` - SSL certificate
- `certificates/*/your-domain.com.key` - SSL private key

**Backup:** Optional (can be regenerated automatically)
**Permissions:** Owned by root
**Size:** <10 MB

#### caddy-config/

**Contains:** Caddy runtime configuration cache

**Backup:** Not necessary (runtime cache)
**Permissions:** Owned by root
**Size:** <1 MB

## Important Notes

### What MUST Be Backed Up

1. **vaultwarden-data/** - Contains all your passwords
2. **.env file** - Contains your configuration (store securely, don't commit)

### What Should NOT Be in Version Control

1. `.env` - Contains secrets (ADMIN_TOKEN, SMTP password, etc.)
2. `vaultwarden-data/` - Contains encrypted passwords
3. `backups/` - Contains backup archives
4. `*.log` - Log files
5. `caddy-data/` - Certificates (can be regenerated)

### Docker Volumes vs Bind Mounts

This deployment uses **named volumes** for better isolation:

```yaml
volumes:
  vaultwarden-data:  # Named volume (managed by Docker)
  caddy-data:        # Named volume
  caddy-config:      # Named volume
```

**Advantages:**
- Better performance
- Automatic permission handling
- Easier to backup with Docker tools
- More portable across systems

**Location of volumes:**
```bash
# Find volume location
docker volume inspect vaultwarden_vaultwarden-data

# Typically at:
/var/lib/docker/volumes/vaultwarden_vaultwarden-data/_data
```

### File Permissions

**Inside Containers:**
- Vaultwarden: Runs as UID 1000, GID 1000
- Caddy: Runs as root (needs port 80/443 binding)

**On Host:**
- Volumes owned by root
- Data within volumes owned by respective container users

**If you need to access volume data directly:**
```bash
# Become root
sudo su

# Navigate to volume
cd /var/lib/docker/volumes/vaultwarden_vaultwarden-data/_data

# View database
sqlite3 db.sqlite3
```

## Disk Space Monitoring

### Check Disk Usage

```bash
# Overall disk usage
df -h

# Docker disk usage
docker system df -v

# Specific volume usage
sudo du -sh /var/lib/docker/volumes/vaultwarden_vaultwarden-data
```

### Expected Sizes

| Component | Typical Size |
|-----------|--------------|
| Vaultwarden image | ~150 MB |
| Caddy image | ~50 MB |
| vaultwarden-data volume | 5-50 MB |
| caddy-data volume | 1-10 MB |
| Single backup | 2-20 MB (compressed) |
| Logs (per month) | 10-100 MB |

### Cleanup Commands

```bash
# Remove old Docker images
docker image prune -a

# Remove old backups (older than 30 days)
find ~/vaultwarden/backups -name "*.tar.gz" -mtime +30 -delete

# Remove old logs (older than 90 days)
find ~/vaultwarden -name "*.log" -mtime +90 -delete

# Clean Docker system
docker system prune -a --volumes
# WARNING: This removes ALL unused volumes!
```

## Security Considerations

### Files with Secrets

**HIGH SENSITIVITY:**
1. `.env` - Admin token, SMTP password
2. `vaultwarden-data/db.sqlite3` - Encrypted vault (but still sensitive)
3. `vaultwarden-data/rsa_key.pem` - Encryption key
4. `caddy-data/certificates/*/private.key` - SSL private key
5. Backup archives (contain all of the above)

**Protect these files:**
- Never commit to version control
- Encrypt before offsite storage
- Restrict filesystem permissions
- Include in backups

### Recommended Permissions

```bash
# .env file (on host)
chmod 600 .env
chown ubuntu:ubuntu .env

# Backup directory
chmod 700 ~/vaultwarden/backups
chown ubuntu:ubuntu ~/vaultwarden/backups

# Backup files
chmod 600 ~/vaultwarden/backups/*.tar.gz
```

## Migration / Moving to New Server

To move your Vaultwarden instance to a new server:

1. **On old server:**
   ```bash
   # Run full backup
   ./backup.sh
   
   # Copy backup and configs
   scp ~/vaultwarden/backups/latest.tar.gz new-server:~
   scp ~/vaultwarden/.env new-server:~
   ```

2. **On new server:**
   ```bash
   # Deploy fresh Vaultwarden (follow DEPLOYMENT.md)
   
   # Stop Vaultwarden
   docker compose stop vaultwarden
   
   # Restore backup (follow BACKUP.md)
   
   # Start Vaultwarden
   docker compose start vaultwarden
   ```

3. **Update DNS** to point to new server IP

## Quick Reference Commands

```bash
# View live logs
docker compose logs -f

# Check container health
docker compose ps

# Restart services
docker compose restart

# Update containers
docker compose pull && docker compose up -d

# Backup now
./backup.sh

# Check disk space
df -h && docker system df

# Access Vaultwarden shell
docker compose exec vaultwarden sh

# Access Caddy shell
docker compose exec caddy sh
```

---

**For detailed procedures, see:**
- Deployment: [DEPLOYMENT.md](DEPLOYMENT.md)
- Backups: [BACKUP.md](BACKUP.md)
- Security: [HARDENING.md](HARDENING.md)

