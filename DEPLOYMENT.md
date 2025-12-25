# Vaultwarden Production Deployment Guide

This guide walks you through deploying a production-grade Vaultwarden instance on a Ubuntu 22.04 VPS with 1GB RAM.

**Expected time:** 30-45 minutes for first-time setup

---

## Table of Contents

1. [Prerequisites](#prerequisites)
2. [VPS Preparation](#vps-preparation)
3. [Domain Setup](#domain-setup)
4. [Docker Installation](#docker-installation)
5. [Firewall Configuration](#firewall-configuration)
6. [Application Deployment](#application-deployment)
7. [First-Time Setup](#first-time-setup)
8. [Security Hardening](#security-hardening)
9. [Verification](#verification)
10. [Troubleshooting](#troubleshooting)

---

## Prerequisites

- Ubuntu 22.04 VPS with at least 1GB RAM (2GB recommended)
- SSH access with sudo privileges
- A domain name or free subdomain (see Domain Setup)
- Email address for Let's Encrypt notifications

---

## VPS Preparation

### 1. Update System

```bash
sudo apt update && sudo apt upgrade -y
```

### 2. Install Basic Tools

```bash
sudo apt install -y curl wget git htop
```

### 3. Set System Timezone (Optional)

```bash
sudo timedatectl set-timezone America/New_York  # Change to your timezone
timedatectl  # Verify
```

### 4. Create Application Directory

```bash
mkdir -p ~/vaultwarden
cd ~/vaultwarden
```

---

## Domain Setup

Vaultwarden **requires HTTPS** to work with Bitwarden clients. You have two options:

### Option 1: Free Subdomain (Recommended if you don't own a domain)

**DuckDNS** - Free and reliable

1. Go to [https://www.duckdns.org](https://www.duckdns.org)
2. Sign in with any of the providers (Google, GitHub, etc.)
3. Create a subdomain (e.g., `vault-yourname`)
4. Your domain will be: `vault-yourname.duckdns.org`
5. Set the IP address to your VPS public IP
6. Click "Update IP" - keep this page open for later

**Verification:**
```bash
# Replace with your subdomain
nslookup vault-yourname.duckdns.org

# Should return your VPS IP address
```

### Option 2: Custom Domain (If you own one)

1. Log into your domain registrar
2. Add an **A record**:
   - Name: `vault` (or `@` for root domain)
   - Type: `A`
   - Value: Your VPS public IP
   - TTL: 300 (5 minutes)
3. Wait for DNS propagation (5-30 minutes)

**Verification:**
```bash
nslookup vault.yourdomain.com
# Should return your VPS IP
```

---

## Docker Installation

### 1. Remove Old Docker Versions (if any)

```bash
sudo apt remove -y docker docker-engine docker.io containerd runc
```

### 2. Install Docker

```bash
# Add Docker's official GPG key
sudo apt install -y ca-certificates curl gnupg
sudo install -m 0755 -d /etc/apt/keyrings
curl -fsSL https://download.docker.com/linux/ubuntu/gpg | sudo gpg --dearmor -o /etc/apt/keyrings/docker.gpg
sudo chmod a+r /etc/apt/keyrings/docker.gpg

# Add Docker repository
echo \
  "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/ubuntu \
  $(. /etc/os-release && echo "$VERSION_CODENAME") stable" | \
  sudo tee /etc/apt/sources.list.d/docker.list > /dev/null

# Install Docker Engine
sudo apt update
sudo apt install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
```

### 3. Add User to Docker Group

```bash
sudo usermod -aG docker $USER

# Log out and back in, or run:
newgrp docker

# Verify (should work without sudo)
docker --version
docker compose version
```

### 4. Enable Docker Service

```bash
sudo systemctl enable docker
sudo systemctl start docker
```

---

## Firewall Configuration

### Setup UFW (Uncomplicated Firewall)

```bash
# Install UFW if not present
sudo apt install -y ufw

# Deny all incoming by default
sudo ufw default deny incoming
sudo ufw default allow outgoing

# Allow SSH (CRITICAL - don't lock yourself out!)
sudo ufw allow 22/tcp comment 'SSH'

# Allow HTTP (required for Let's Encrypt challenge)
sudo ufw allow 80/tcp comment 'HTTP'

# Allow HTTPS
sudo ufw allow 443/tcp comment 'HTTPS'

# Allow HTTP/3 (QUIC)
sudo ufw allow 443/udp comment 'HTTP/3'

# Enable firewall
sudo ufw --force enable

# Verify rules
sudo ufw status verbose
```

**Expected output:**
```
Status: active

To                         Action      From
--                         ------      ----
22/tcp                     ALLOW       Anywhere                  # SSH
80/tcp                     ALLOW       Anywhere                  # HTTP
443/tcp                    ALLOW       Anywhere                  # HTTPS
443/udp                    ALLOW       Anywhere                  # HTTP/3
```

---

## Application Deployment

### 1. Download Configuration Files

If you have the files locally, upload them to the VPS:

```bash
# From your local machine
scp -r /path/to/vaultwarden/* user@your-vps-ip:~/vaultwarden/
```

Or clone from Git (if using version control):

```bash
cd ~/vaultwarden
# git clone your-repo-url .
```

Or create them manually by copying from this repository.

### 2. Create Environment File

```bash
cd ~/vaultwarden
cp env.example .env
```

### 3. Configure Environment Variables

Edit the `.env` file:

```bash
nano .env
```

**Required Configuration:**

```bash
# Your domain (no https:// prefix)
DOMAIN=vault-yourname.duckdns.org

# Your email for Let's Encrypt
ACME_EMAIL=your-email@example.com

# Generate admin token
ADMIN_TOKEN=<paste generated token here>

# Allow signups initially (we'll disable after creating your account)
SIGNUPS_ALLOWED=true
```

**Generate Admin Token:**

```bash
openssl rand -base64 48
```

**Copy the output** and paste it as the `ADMIN_TOKEN` value in `.env`

**Save and exit:** `Ctrl+X`, then `Y`, then `Enter`

### 4. Verify File Structure

```bash
ls -la ~/vaultwarden
```

Expected files:
- `docker-compose.yml` (production config)
- `docker-compose.dev.yml` (development only - not needed for production)
- `Caddyfile`
- `.env` (not env.example)
- `DEPLOYMENT.md` (this file)
- `BACKUP.md`
- `HARDENING.md`

**Note:** The `docker-compose.dev.yml` file is only for local testing and should NOT be used in production.

### 5. Start Services

```bash
cd ~/vaultwarden
docker compose up -d
```

### 6. Monitor Startup

```bash
# Watch logs (Ctrl+C to exit)
docker compose logs -f

# Check running containers
docker compose ps
```

**Wait for:**
- Caddy: "Certificate obtained successfully"
- Vaultwarden: "Rocket has launched"

This may take 2-3 minutes on first startup.

---

## First-Time Setup

### 1. Access Web Vault

Open your browser and go to:
```
https://vault-yourname.duckdns.org
```

**Expected:** HTTPS with valid certificate (green padlock)

### 2. Create Your Account

1. Click "Create Account"
2. Enter your email address
3. Create a **strong master password**
   - Minimum 12 characters
   - Mix of letters, numbers, symbols
   - **CRITICAL:** You cannot recover this password!
   - **Store it securely** - write it down offline
4. Enter password hint (optional but recommended)
5. Click "Submit"

### 3. Log In

1. Enter your email and master password
2. You should see an empty vault

### 4. Test TOTP Support

1. Go to "Settings" → "Security" → "Two-step Login"
2. Enable "Authenticator App"
3. Scan QR code with authenticator app
4. Verify it works

---

## Security Hardening

### 1. Disable User Registration

**CRITICAL:** Do this after creating your account!

```bash
cd ~/vaultwarden
nano .env
```

Change:
```bash
SIGNUPS_ALLOWED=false
```

Save and restart:
```bash
docker compose restart vaultwarden
```

Verify registration is disabled:
- Go to `https://your-domain.com`
- Click "Create Account" button
- Should see: "Registration is disabled"

### 2. Access Admin Panel

Go to:
```
https://vault-yourname.duckdns.org/admin
```

Enter your `ADMIN_TOKEN` (from `.env` file)

**In Admin Panel:**
- Verify your user is listed
- Check "Diagnostics" tab - all should be green
- Set up SMTP if needed (see SMTP Configuration below)

### 3. Store Admin Token Securely

```bash
# Display your admin token
grep ADMIN_TOKEN ~/vaultwarden/.env

# Store this in your Vaultwarden vault itself:
# 1. Create new entry in vault
# 2. Name: "Vaultwarden Admin Panel"
# 3. Username: admin
# 4. Password: <paste your ADMIN_TOKEN>
# 5. URI: https://vault-yourname.duckdns.org/admin
```

### 4. SMTP Configuration (Optional but Recommended)

Without SMTP, you **cannot reset your master password**.

Edit `.env`:
```bash
nano .env
```

Example for Gmail:
```bash
SMTP_HOST=smtp.gmail.com
SMTP_FROM=your-email@gmail.com
SMTP_PORT=587
SMTP_SECURITY=starttls
SMTP_USERNAME=your-email@gmail.com
SMTP_PASSWORD=your-app-password  # Not your regular password!
```

**Gmail App Password:**
1. Enable 2FA on Google account
2. Go to: https://myaccount.google.com/apppasswords
3. Generate app password for "Mail"
4. Use this password in `.env`

Restart services:
```bash
docker compose restart vaultwarden
```

Test in Admin Panel:
- Go to `/admin` → SMTP Test
- Enter your email
- Click "Send Test Email"

---

## Verification

### 1. Security Headers Check

```bash
curl -I https://vault-yourname.duckdns.org
```

Should see:
- `Strict-Transport-Security: max-age=31536000`
- `X-Frame-Options: SAMEORIGIN`
- `X-Content-Type-Options: nosniff`

Or use: https://securityheaders.com

### 2. SSL Certificate Check

```bash
openssl s_client -connect vault-yourname.duckdns.org:443 -servername vault-yourname.duckdns.org < /dev/null | grep 'Verify return code'
```

Should show: `Verify return code: 0 (ok)`

Or use: https://www.ssllabs.com/ssltest/

### 3. Test Bitwarden Clients

**Desktop:**
1. Download from: https://bitwarden.com/download/
2. Install and open
3. Click settings gear → Self-hosted
4. Server URL: `https://vault-yourname.duckdns.org`
5. Save and log in

**Mobile (iOS/Android):**
1. Install Bitwarden app from App Store / Play Store
2. Before logging in, tap settings gear (top left)
3. Enter server URL: `https://vault-yourname.duckdns.org`
4. Save and log in

**Browser Extension:**
1. Install from Chrome/Firefox/Edge extension store
2. Click extension icon → Settings gear
3. Self-hosted: `https://vault-yourname.duckdns.org`
4. Save and log in

### 4. Verify Data Persistence

```bash
# Create a test entry in vault
# Restart containers
docker compose restart

# Log back in - your data should still be there
```

---

## Troubleshooting

### Can't Access Web Vault

**Check if services are running:**
```bash
docker compose ps
# Both should show "Up" and "healthy"
```

**Check logs:**
```bash
docker compose logs caddy
docker compose logs vaultwarden
```

**Verify DNS:**
```bash
nslookup your-domain.com
# Should return your VPS IP
```

### Certificate Error / HTTPS Not Working

**Common causes:**
1. DNS not pointing to VPS IP (wait up to 30 minutes)
2. Firewall blocking ports 80/443
3. Domain not accessible from internet

**Check Caddy logs:**
```bash
docker compose logs caddy | grep -i error
```

**Manual certificate test:**
```bash
# From another machine
curl -v https://vault-yourname.duckdns.org
```

### "Registration is disabled" on Fresh Install

**Fix:**
```bash
nano .env
# Set: SIGNUPS_ALLOWED=true
docker compose restart vaultwarden
```

### Admin Panel Won't Accept Token

**Verify token in .env:**
```bash
grep ADMIN_TOKEN .env
# Copy EXACTLY (no spaces, no quotes)
```

**Try regenerating:**
```bash
openssl rand -base64 48
# Update .env with new token
docker compose restart vaultwarden
```

### Mobile App Can't Connect

**Verify HTTPS is working:**
- Mobile apps **require valid HTTPS**
- Self-signed certificates **will not work**
- Test on desktop/browser first

**Check server URL:**
- Must include `https://`
- No trailing slash
- Example: `https://vault-yourname.duckdns.org`

### Out of Memory / VPS Crashes

**Check memory usage:**
```bash
free -h
docker stats --no-stream
```

**Reduce Vaultwarden memory limit:**
```yaml
# In docker-compose.yml
deploy:
  resources:
    limits:
      memory: 256M  # Reduce from 512M
```

**Enable swap:**
```bash
sudo fallocate -l 2G /swapfile
sudo chmod 600 /swapfile
sudo mkswap /swapfile
sudo swapon /swapfile
echo '/swapfile none swap sw 0 0' | sudo tee -a /etc/fstab
```

### View Container Logs

```bash
# All logs
docker compose logs

# Follow logs (Ctrl+C to exit)
docker compose logs -f

# Last 100 lines
docker compose logs --tail=100

# Specific service
docker compose logs vaultwarden
docker compose logs caddy
```

---

## Maintenance

### Update Containers

```bash
cd ~/vaultwarden

# Pull latest images
docker compose pull

# Recreate containers
docker compose up -d

# Clean old images
docker image prune -a
```

### View Disk Usage

```bash
# Check volumes
docker system df -v

# Check application data
du -sh ~/vaultwarden/
```

### Restart Services

```bash
# Restart all
docker compose restart

# Restart specific service
docker compose restart vaultwarden
docker compose restart caddy
```

### Stop Services

```bash
docker compose stop
```

### Start Services

```bash
docker compose start
```

---

## Next Steps

1. ✅ **Set up backups** - See [BACKUP.md](BACKUP.md)
2. ✅ **Additional hardening** - See [HARDENING.md](HARDENING.md)
3. ✅ **Test all clients** - Desktop, mobile, browser extension
4. ✅ **Import existing passwords** - From other password managers
5. ✅ **Enable 2FA** - In vault settings

---

## Support

- **Vaultwarden Wiki:** https://github.com/dani-garcia/vaultwarden/wiki
- **Bitwarden Help:** https://bitwarden.com/help/
- **Docker Compose Docs:** https://docs.docker.com/compose/

---

**Security Note:** This deployment follows production best practices, but security is an ongoing process. Regularly update containers, review logs, and follow security news for Docker and Vaultwarden.

