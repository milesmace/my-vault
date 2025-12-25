# Local Testing Guide

Run Vaultwarden locally before deploying to production VPS.

---

## Quick Start (5 minutes)

### 1. Install Docker Desktop

**Windows/Mac:**
- Download Docker Desktop: https://www.docker.com/products/docker-desktop
- Install and start Docker Desktop
- Verify: `docker --version` and `docker compose version`

**Linux:**
```bash
# Ubuntu/Debian
curl -fsSL https://get.docker.com | sh
sudo usermod -aG docker $USER
newgrp docker
```

### 2. Clone/Copy Files to Local Machine

```bash
# Create local directory
mkdir -p ~/vaultwarden-local
cd ~/vaultwarden-local

# Copy all files from this repository
# OR download the files manually
```

### 3. Create Local Configuration

```bash
# Copy environment template
cp env.example .env.local

# Edit for local use
nano .env.local
```

**Paste this local configuration:**

```bash
# LOCAL DEVELOPMENT CONFIGURATION
# This is for testing only - NOT for production!

# Use localhost (Caddy will generate self-signed cert)
DOMAIN=localhost

# Any email (not validated locally)
ACME_EMAIL=test@localhost

# Generate admin token
ADMIN_TOKEN=test-admin-token-change-me-in-production

# Enable signups for testing
SIGNUPS_ALLOWED=true
INVITATIONS_ALLOWED=false

# Logging
LOG_LEVEL=debug

# SMTP - Leave empty for local testing
SMTP_HOST=
SMTP_FROM=
SMTP_PORT=587
SMTP_SECURITY=starttls
SMTP_USERNAME=
SMTP_PASSWORD=
```

### 4. Create Local Docker Compose Override

```bash
nano docker-compose.local.yml
```

**Paste:**

```yaml
version: '3.8'

# Local development overrides
# Usage: docker compose -f docker-compose.yml -f docker-compose.local.yml up

services:
  vaultwarden:
    environment:
      # Override for local development
      DOMAIN: "https://localhost"
      LOG_LEVEL: "debug"
      SIGNUPS_ALLOWED: "true"
    ports:
      # Expose directly for debugging (optional)
      - "8080:80"
  
  caddy:
    environment:
      DOMAIN: "localhost"
      EMAIL: "test@localhost"
    # Caddy will auto-generate self-signed cert for localhost
```

### 5. Create Local Caddyfile

```bash
nano Caddyfile.local
```

**Paste:**

```caddyfile
{
    # Local development
    admin off
    local_certs  # Generate self-signed certificates
}

localhost {
    # Self-signed TLS
    tls internal
    
    # Security headers (same as production)
    header {
        Strict-Transport-Security "max-age=31536000; includeSubDomains"
        X-Frame-Options "SAMEORIGIN"
        X-Content-Type-Options "nosniff"
        X-XSS-Protection "1; mode=block"
        Referrer-Policy "same-origin"
        Content-Security-Policy "default-src 'self'; script-src 'self' 'wasm-unsafe-eval'; style-src 'self' 'unsafe-inline'; img-src 'self' data: https://haveibeenpwned.com; connect-src 'self' https://api.pwnedpasswords.com https://2fa.directory; frame-ancestors 'self'; base-uri 'self'; form-action 'self';"
        -Server
        -X-Powered-By
    }
    
    # Logging
    log {
        output stdout
        format console
    }
    
    # Enable gzip
    encode gzip
    
    # Reverse proxy to Vaultwarden
    reverse_proxy vaultwarden:80 {
        header_up X-Real-IP {remote_host}
        header_up X-Forwarded-For {remote_host}
        header_up X-Forwarded-Proto {scheme}
    }
    
    # Health check
    handle /health {
        respond "OK" 200
    }
}
```

### 6. Start Local Environment

**Option A: Using start script (recommended)**

```bash
# Simplest - uses docker-compose.yml + docker-compose.dev.yml
./start-local.sh

# View logs
docker compose -f docker-compose.yml -f docker-compose.dev.yml logs -f
```

**Option B: Manual start with dev compose**

```bash
# Start with both compose files
docker compose -f docker-compose.yml -f docker-compose.dev.yml up -d

# View logs
docker compose -f docker-compose.yml -f docker-compose.dev.yml logs -f
```

**Option C: Simpler approach - modify main files temporarily**

```bash
# Just use localhost in .env
echo "DOMAIN=localhost" > .env
echo "ACME_EMAIL=test@localhost" >> .env
echo "ADMIN_TOKEN=$(openssl rand -base64 48)" >> .env
echo "SIGNUPS_ALLOWED=true" >> .env
echo "LOG_LEVEL=debug" >> .env

# Replace Caddyfile temporarily
cp Caddyfile Caddyfile.backup
cp Caddyfile.local Caddyfile

# Start
docker compose up -d

# View logs
docker compose logs -f
```

### 7. Access Vaultwarden Locally

**Web Vault:**
```
https://localhost
```

**Your browser will show a security warning** (self-signed certificate):
- Chrome: Click "Advanced" → "Proceed to localhost (unsafe)"
- Firefox: Click "Advanced" → "Accept the Risk and Continue"
- Safari: Click "Show Details" → "visit this website"

This is **normal for local testing** with self-signed certificates.

### 8. Create Test Account

1. Go to https://localhost
2. Click "Create Account"
3. Email: `test@example.com` (any email)
4. Master password: `TestPassword123!` (for testing only)
5. Click Submit

### 9. Test Admin Panel

```
https://localhost/admin
```

Enter your `ADMIN_TOKEN` from `.env` file.

---

## What Works Locally

✅ **Web Vault** - Full functionality
✅ **Desktop App** - Works (ignore certificate warning)
✅ **Browser Extension** - Works (after accepting cert)
✅ **Password storage** - Full functionality
✅ **TOTP generation** - Full functionality
✅ **File attachments** - Works
✅ **Bitwarden Send** - Works

---

## What Doesn't Work Locally

❌ **Mobile Apps (iOS/Android)** - Require valid HTTPS certificate
❌ **Real email notifications** - No SMTP configured
❌ **Let's Encrypt certificates** - Only works with real domain
❌ **Cross-device sync** - Only works on same machine

---

## Testing with Mobile Apps Locally

If you need to test mobile apps, use one of these:

### Option 1: ngrok (Temporary Public URL)

```bash
# Install ngrok
brew install ngrok  # macOS
# or download from https://ngrok.com

# Start Vaultwarden locally on port 443
# Then tunnel it
ngrok http https://localhost:443

# Use the ngrok URL (e.g., https://abc123.ngrok.io) in mobile app
```

### Option 2: Local Network Access

```bash
# Find your local IP
ip addr show | grep inet  # Linux
ifconfig | grep inet      # macOS
ipconfig                  # Windows

# Your local IP might be: 192.168.1.100

# Update Caddyfile.local to use your local IP
nano Caddyfile.local
# Change: localhost to 192.168.1.100

# Restart
docker compose restart

# Access from mobile on same WiFi:
# https://192.168.1.100
# (Still needs certificate acceptance)
```

### Option 3: mDNS (macOS/Linux)

```bash
# Use .local domain
# Update Caddyfile to use: vaultwarden.local
# Add to /etc/hosts:
echo "127.0.0.1 vaultwarden.local" | sudo tee -a /etc/hosts

# Access at: https://vaultwarden.local
```

---

## Useful Local Commands

```bash
# Start services
docker compose up -d

# View logs (follow)
docker compose logs -f

# View specific service logs
docker compose logs vaultwarden
docker compose logs caddy

# Restart specific service
docker compose restart vaultwarden

# Stop everything
docker compose down

# Stop and remove volumes (clean slate)
docker compose down -v

# Check running containers
docker compose ps

# Access container shell
docker compose exec vaultwarden sh
docker compose exec caddy sh

# Check disk usage
docker system df

# View Vaultwarden data
docker compose exec vaultwarden ls -la /data
```

---

## Troubleshooting Local Setup

### Port Already in Use

```bash
# Check what's using port 443
sudo lsof -i :443  # Linux/macOS
netstat -ano | findstr :443  # Windows

# Change ports in docker-compose.yml
ports:
  - "8080:80"   # HTTP
  - "8443:443"  # HTTPS

# Access at: https://localhost:8443
```

### Can't Access localhost

```bash
# Check if containers are running
docker compose ps

# Check logs for errors
docker compose logs

# Try accessing with IP instead
https://127.0.0.1
```

### Certificate Not Trusted

This is **expected** with self-signed certificates. Options:

1. **Accept the warning** each time (easiest)
2. **Trust the certificate** in your OS
3. **Use production** with real domain for valid certs

**Trust Caddy's local certificate (Advanced):**

```bash
# Export Caddy's root CA
docker compose cp caddy:/data/caddy/pki/authorities/local/root.crt ./caddy-root.crt

# macOS: Add to Keychain
sudo security add-trusted-cert -d -r trustRoot -k /Library/Keychains/System.keychain caddy-root.crt

# Linux: Add to trusted certificates
sudo cp caddy-root.crt /usr/local/share/ca-certificates/
sudo update-ca-certificates

# Windows: Double-click and install to "Trusted Root Certificate Authorities"
```

### Database Locked Error

```bash
# Stop all containers
docker compose down

# Start again
docker compose up -d
```

### Out of Memory

```bash
# Increase Docker Desktop memory limit
# Docker Desktop → Settings → Resources → Memory: 4GB+

# Or reduce container limits in docker-compose.yml
```

---

## Comparing Local vs Production

| Feature | Local | Production |
|---------|-------|------------|
| Certificate | Self-signed | Let's Encrypt (valid) |
| Domain | localhost | Real domain required |
| HTTPS Warning | Yes | No |
| Mobile Apps | No (cert issues) | Yes |
| SMTP | Not configured | Should configure |
| Backups | Not needed | Critical |
| Firewall | Not needed | Required |
| Performance | Same | Same |
| Data Security | Test data only | Real secrets |

---

## Transitioning to Production

Once you've tested locally and are ready for production:

1. **Stop local instance**
   ```bash
   docker compose down
   ```

2. **Follow DEPLOYMENT.md** for VPS setup

3. **Don't reuse test data** - Start fresh in production

4. **Use real domain** (or DuckDNS subdomain)

5. **Generate new admin token** - Don't reuse local one

6. **Set SIGNUPS_ALLOWED=false** after creating your account

7. **Set up backups immediately** - See BACKUP.md

8. **Configure SMTP** for password resets

9. **Follow HARDENING.md** for additional security

---

## Local Development Tips

### Reset Everything

```bash
# Complete reset (removes all data)
docker compose down -v
docker volume prune -f
docker compose up -d

# You'll need to recreate your test account
```

### Quick Restart After Changes

```bash
# After editing Caddyfile or .env
docker compose restart

# Force recreate (if config not loading)
docker compose up -d --force-recreate
```

### Debug Mode

```bash
# Enable verbose logging in .env
LOG_LEVEL=debug

# Restart
docker compose restart vaultwarden

# Watch logs
docker compose logs -f vaultwarden | grep -v "GET /alive"
```

### Test Backup/Restore Locally

```bash
# Create backup
docker compose exec vaultwarden sqlite3 /data/db.sqlite3 ".backup '/data/backup.sqlite3'"

# Copy out
docker compose cp vaultwarden:/data/backup.sqlite3 ./backup.sqlite3

# Test restore (after reset)
docker compose cp ./backup.sqlite3 vaultwarden:/data/db.sqlite3
docker compose restart vaultwarden
```

---

## Sample Test Scenarios

### 1. Basic Functionality Test

- [ ] Create account
- [ ] Log in/out
- [ ] Create folder
- [ ] Add password entry
- [ ] Generate password
- [ ] Add TOTP to entry
- [ ] Test TOTP generation
- [ ] Create secure note
- [ ] Upload attachment
- [ ] Create Bitwarden Send
- [ ] Test search functionality

### 2. Admin Panel Test

- [ ] Access /admin with token
- [ ] View users
- [ ] Check diagnostics
- [ ] Disable/enable features
- [ ] View logs

### 3. Desktop Client Test

- [ ] Install Bitwarden desktop app
- [ ] Configure self-hosted server (https://localhost)
- [ ] Accept certificate warning
- [ ] Log in
- [ ] Sync passwords
- [ ] Add password from desktop
- [ ] Verify syncs to web vault

### 4. Browser Extension Test

- [ ] Install Bitwarden extension
- [ ] Configure self-hosted server
- [ ] Log in
- [ ] Test autofill on website
- [ ] Test password generation
- [ ] Test context menu

---

## Local vs Docker Compose Commands

If you're using the override file:

```bash
# Define alias for convenience
alias dc-local='docker compose -f docker-compose.yml -f docker-compose.local.yml'

# Now use it
dc-local up -d
dc-local logs -f
dc-local down
```

Or set environment variable:

```bash
export COMPOSE_FILE=docker-compose.yml:docker-compose.local.yml

# Now regular commands work
docker compose up -d
docker compose logs -f
```

---

## Security Notes for Local Testing

⚠️ **Local testing is NOT production-ready:**

- Self-signed certificates are not secure
- localhost is not accessible from internet (good for testing)
- Debug logging may expose sensitive data
- Don't use real passwords during testing
- Don't commit `.env` file even for local testing

✅ **Safe practices:**

- Use test data only
- Don't store real passwords
- Reset database before production
- Generate new admin token for production
- Follow DEPLOYMENT.md for production setup

---

## Next Steps

1. ✅ **Test locally** - Verify everything works
2. ✅ **Learn the interface** - Get familiar with Vaultwarden
3. ✅ **Test backup/restore** - Practice procedures
4. ✅ **Read DEPLOYMENT.md** - Understand production setup
5. ✅ **Get DuckDNS subdomain** - Free domain for production
6. ✅ **Deploy to VPS** - Follow production guide
7. ✅ **Set up backups** - Critical for production
8. ✅ **Enable hardening** - Follow HARDENING.md

---

**Happy testing!** 🧪

Once you're comfortable with the local setup, you'll be ready to deploy to production with confidence.

