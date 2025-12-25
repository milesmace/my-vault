# Vaultwarden Security Hardening Guide

This guide provides **additional security measures** beyond the base deployment. These steps are **highly recommended** for production use.

---

## Table of Contents

1. [Fail2ban Protection](#fail2ban-protection)
2. [SSH Hardening](#ssh-hardening)
3. [Automatic Security Updates](#automatic-security-updates)
4. [Admin Panel IP Whitelisting](#admin-panel-ip-whitelisting)
5. [DDoS Protection](#ddos-protection)
6. [Monitoring & Alerting](#monitoring--alerting)
7. [Security Audit Checklist](#security-audit-checklist)
8. [Incident Response](#incident-response)

---

## Fail2ban Protection

Fail2ban monitors logs and automatically bans IPs with failed login attempts.

### 1. Install Fail2ban

```bash
sudo apt install -y fail2ban
```

### 2. Create Vaultwarden Filter

```bash
sudo nano /etc/fail2ban/filter.d/vaultwarden.conf
```

**Paste:**

```ini
[INCLUDES]
before = common.conf

[Definition]
failregex = ^.*Username or password is incorrect\. Try again\. IP: <ADDR>\. Username:.*$
            ^.*Unauthorized Error: Invalid admin token\. IP: <ADDR>.*$
ignoreregex =
```

**Save and exit**

### 3. Create Fail2ban Jail

```bash
sudo nano /etc/fail2ban/jail.d/vaultwarden.local
```

**Paste:**

```ini
[vaultwarden]
enabled = true
port = 80,443
filter = vaultwarden
action = iptables-allports[name=vaultwarden]
logpath = /home/ubuntu/vaultwarden/vaultwarden-data/vaultwarden.log
maxretry = 3
bantime = 3600
findtime = 600
```

**Configuration explained:**
- `maxretry = 3`: Ban after 3 failed attempts
- `bantime = 3600`: Ban for 1 hour (3600 seconds)
- `findtime = 600`: Within 10 minutes window

**Save and exit**

### 4. Update Log Path

Fail2ban needs access to logs. Two options:

**Option A: Bind mount log (Recommended)**

Edit `docker-compose.yml`:

```yaml
vaultwarden:
  volumes:
    - vaultwarden-data:/data
    - ./vaultwarden-data:/logs  # Add this line
  environment:
    LOG_FILE: "/logs/vaultwarden.log"  # Update this
```

Then update fail2ban config:

```bash
sudo nano /etc/fail2ban/jail.d/vaultwarden.local
```

Change:
```ini
logpath = /home/ubuntu/vaultwarden/vaultwarden-data/vaultwarden.log
```

**Option B: Log to syslog**

```yaml
vaultwarden:
  logging:
    driver: "syslog"
    options:
      tag: "vaultwarden"
```

Update fail2ban:
```ini
logpath = /var/log/syslog
```

### 5. Restart Services

```bash
# Restart Vaultwarden with new logging
cd ~/vaultwarden
docker compose down && docker compose up -d

# Restart fail2ban
sudo systemctl restart fail2ban
sudo systemctl enable fail2ban
```

### 6. Test Fail2ban

```bash
# Check status
sudo fail2ban-client status vaultwarden

# Simulate failed login (from another IP)
# Try logging in with wrong password 3 times

# Check banned IPs
sudo fail2ban-client status vaultwarden

# Unban IP (for testing)
sudo fail2ban-client set vaultwarden unbanip YOUR.IP.ADDRESS
```

### 7. Monitor Fail2ban Logs

```bash
sudo tail -f /var/log/fail2ban.log
```

---

## SSH Hardening

Protect SSH access to your VPS.

### 1. Create SSH Key (If Not Already)

**On your local machine:**

```bash
# Generate ed25519 key (most secure)
ssh-keygen -t ed25519 -C "your_email@example.com"

# Or RSA 4096 if ed25519 not supported
ssh-keygen -t rsa -b 4096 -C "your_email@example.com"

# Copy to VPS
ssh-copy-id user@your-vps-ip
```

### 2. Harden SSH Configuration

**On VPS:**

```bash
sudo nano /etc/ssh/sshd_config
```

**Update these settings:**

```bash
# Disable root login
PermitRootLogin no

# Disable password authentication (use keys only)
PasswordAuthentication no
PubkeyAuthentication yes

# Disable empty passwords
PermitEmptyPasswords no

# Disable challenge-response
ChallengeResponseAuthentication no

# Disable X11 forwarding
X11Forwarding no

# Limit users (optional - replace 'ubuntu' with your username)
AllowUsers ubuntu

# Use strong key exchange algorithms
KexAlgorithms curve25519-sha256,curve25519-sha256@libssh.org,diffie-hellman-group-exchange-sha256

# Use strong ciphers
Ciphers chacha20-poly1305@openssh.com,aes256-gcm@openssh.com,aes128-gcm@openssh.com,aes256-ctr,aes192-ctr,aes128-ctr

# Use strong MACs
MACs hmac-sha2-512-etm@openssh.com,hmac-sha2-256-etm@openssh.com,hmac-sha2-512,hmac-sha2-256

# Change SSH port (optional - adds security through obscurity)
# Port 2222

# Reduce login grace time
LoginGraceTime 30

# Max authentication attempts
MaxAuthTries 3

# Session timeout
ClientAliveInterval 300
ClientAliveCountMax 2
```

**Save and exit**

### 3. Test SSH Config

```bash
# Test configuration
sudo sshd -t

# If no errors, restart SSH
sudo systemctl restart sshd
```

**IMPORTANT:** Keep current SSH session open and test login in new terminal!

```bash
# From local machine in NEW terminal
ssh user@your-vps-ip

# If works, you're good. If not, fix in original session.
```

### 4. Fail2ban for SSH

```bash
sudo nano /etc/fail2ban/jail.local
```

**Add:**

```ini
[sshd]
enabled = true
port = ssh
logpath = /var/log/auth.log
maxretry = 3
bantime = 3600
findtime = 600
```

```bash
sudo systemctl restart fail2ban
```

---

## Automatic Security Updates

Keep your system patched automatically.

### 1. Install Unattended Upgrades

```bash
sudo apt install -y unattended-upgrades apt-listchanges
```

### 2. Configure Auto Updates

```bash
sudo nano /etc/apt/apt.conf.d/50unattended-upgrades
```

**Ensure these are enabled:**

```bash
Unattended-Upgrade::Allowed-Origins {
    "${distro_id}:${distro_codename}-security";
    "${distro_id}ESMApps:${distro_codename}-apps-security";
    "${distro_id}ESM:${distro_codename}-infra-security";
};

Unattended-Upgrade::AutoFixInterruptedDpkg "true";
Unattended-Upgrade::MinimalSteps "true";
Unattended-Upgrade::Remove-Unused-Kernel-Packages "true";
Unattended-Upgrade::Remove-Unused-Dependencies "true";
Unattended-Upgrade::Automatic-Reboot "false";  # Set to "true" if you want auto-reboots
Unattended-Upgrade::Automatic-Reboot-Time "02:00";  # Reboot at 2 AM if needed

# Email notifications (optional)
// Unattended-Upgrade::Mail "your-email@example.com";
// Unattended-Upgrade::MailReport "on-change";
```

**Save and exit**

### 3. Enable Auto Updates

```bash
sudo nano /etc/apt/apt.conf.d/20auto-upgrades
```

**Paste:**

```bash
APT::Periodic::Update-Package-Lists "1";
APT::Periodic::Unattended-Upgrade "1";
APT::Periodic::AutocleanInterval "7";
APT::Periodic::Download-Upgradeable-Packages "1";
```

**Save and exit**

### 4. Test Configuration

```bash
# Dry run
sudo unattended-upgrades --dry-run --debug

# Check status
sudo systemctl status unattended-upgrades
```

### 5. Docker Updates (Manual)

```bash
# Add to crontab for weekly Docker updates
crontab -e
```

**Add:**

```cron
# Update Docker containers every Sunday at 3 AM
0 3 * * 0 cd /home/ubuntu/vaultwarden && docker compose pull && docker compose up -d && docker image prune -af
```

---

## Admin Panel IP Whitelisting

Restrict admin panel access to specific IPs.

### Option 1: Caddy Configuration

Edit `Caddyfile`:

```bash
nano ~/vaultwarden/Caddyfile
```

**Add before the reverse_proxy block:**

```caddyfile
# Admin panel IP whitelist
@admin {
    path /admin*
    not remote_ip 1.2.3.4 5.6.7.8  # Replace with your IPs
}

# Block non-whitelisted IPs
handle @admin {
    respond "Access Denied" 403
}
```

Restart:
```bash
docker compose restart caddy
```

### Option 2: Disable Admin Panel After Setup

If you only need admin panel once:

```bash
nano ~/vaultwarden/.env
```

**Add:**

```bash
ADMIN_TOKEN=  # Remove the token (leave empty)
```

Or comment it out:
```bash
# ADMIN_TOKEN=your-token-here
```

Re-enable when needed by uncommenting.

### Option 3: Firewall Rules

```bash
# Allow admin panel only from your home IP
sudo ufw allow from YOUR.HOME.IP to any port 443 comment 'Home access'

# Or use SSH tunnel
ssh -L 8443:localhost:443 user@your-vps-ip
# Then access: https://localhost:8443/admin
```

---

## DDoS Protection

### Cloudflare (Free Tier)

**Pros:**
- Free DDoS protection
- CDN for faster access
- Web Application Firewall (WAF)
- Analytics

**Setup:**

1. Create Cloudflare account
2. Add your domain
3. Update nameservers at your registrar
4. Set SSL/TLS to "Full (strict)"
5. Enable "Always Use HTTPS"
6. Enable "Automatic HTTPS Rewrites"

**For DuckDNS users:** Cloudflare won't work (can't change nameservers)

### Rate Limiting in Caddy

Edit `Caddyfile`:

```caddyfile
# Add rate limiting
rate_limit {
    zone dynamic {
        key {remote_host}
        events 100
        window 1m
    }
    
    zone static {
        key {remote_host}
        events 20
        window 1m
    }
}

# Apply to API endpoints
@api {
    path /api/* /identity/*
}
route @api {
    rate_limit dynamic
    reverse_proxy vaultwarden:80
}

# Apply to static files
@static {
    path /web-vault/* /app-id.json /404.html /502.html
}
route @static {
    rate_limit static
    reverse_proxy vaultwarden:80
}
```

### Connection Limits

```bash
# Limit connections per IP
sudo nano /etc/sysctl.conf
```

**Add:**

```bash
# SYN flood protection
net.ipv4.tcp_syncookies = 1
net.ipv4.tcp_syn_retries = 2
net.ipv4.tcp_synack_retries = 2
net.ipv4.tcp_max_syn_backlog = 4096

# IP spoofing protection
net.ipv4.conf.all.rp_filter = 1
net.ipv4.conf.default.rp_filter = 1

# Ignore ICMP redirects
net.ipv4.conf.all.accept_redirects = 0
net.ipv6.conf.all.accept_redirects = 0

# Ignore send redirects
net.ipv4.conf.all.send_redirects = 0

# Disable source packet routing
net.ipv4.conf.all.accept_source_route = 0
net.ipv6.conf.all.accept_source_route = 0

# Log Martians
net.ipv4.conf.all.log_martians = 1
```

Apply:
```bash
sudo sysctl -p
```

---

## Monitoring & Alerting

### 1. Uptime Monitoring

**UptimeRobot (Free tier: 50 monitors)**

1. Sign up at https://uptimerobot.com
2. Add HTTP(s) monitor
3. URL: `https://your-domain.com/alive`
4. Interval: 5 minutes
5. Add email/SMS alert

**Alternatives:**
- Healthchecks.io
- Cronitor
- StatusCake

### 2. Log Monitoring

```bash
# Monitor Vaultwarden logs
docker compose logs -f vaultwarden | grep -i error

# Monitor failed logins
docker compose logs vaultwarden | grep "Username or password is incorrect"

# Monitor admin access attempts
docker compose logs vaultwarden | grep "admin"
```

### 3. System Resource Monitoring

```bash
# Install monitoring tools
sudo apt install -y htop iotop nethogs

# Check current resources
htop  # CPU and memory
docker stats  # Container stats
df -h  # Disk usage
```

### 4. Automated Monitoring Script

```bash
nano ~/vaultwarden/monitor.sh
```

```bash
#!/bin/bash
# Vaultwarden Health Check

set -e

DOMAIN="your-domain.com"
EXPECTED_HTTP_CODE=200

# Check if containers are running
if ! docker compose -f ~/vaultwarden/docker-compose.yml ps | grep -q "Up"; then
    echo "ALERT: Vaultwarden containers are down!"
    exit 1
fi

# Check HTTPS endpoint
HTTP_CODE=$(curl -s -o /dev/null -w "%{http_code}" https://$DOMAIN/alive)
if [ "$HTTP_CODE" != "$EXPECTED_HTTP_CODE" ]; then
    echo "ALERT: HTTPS check failed! HTTP code: $HTTP_CODE"
    exit 1
fi

# Check disk space (alert if >80%)
DISK_USAGE=$(df -h / | awk 'NR==2 {print $5}' | sed 's/%//')
if [ "$DISK_USAGE" -gt 80 ]; then
    echo "WARNING: Disk usage at ${DISK_USAGE}%"
fi

# Check memory
FREE_MEM=$(free -m | awk 'NR==2{print $4}')
if [ "$FREE_MEM" -lt 200 ]; then
    echo "WARNING: Low memory: ${FREE_MEM}MB free"
fi

echo "All checks passed"
```

```bash
chmod +x ~/vaultwarden/monitor.sh
```

**Schedule:**

```cron
# Monitor every 5 minutes
*/5 * * * * /home/ubuntu/vaultwarden/monitor.sh >> /home/ubuntu/vaultwarden/monitor.log 2>&1
```

---

## Security Audit Checklist

Run this checklist quarterly:

### System Security

- [ ] All system packages up to date
- [ ] No unnecessary services running
- [ ] Firewall rules reviewed and minimal
- [ ] SSH hardened (keys only, no root)
- [ ] Fail2ban active and working
- [ ] No default passwords anywhere

### Vaultwarden Security

- [ ] Latest Vaultwarden version deployed
- [ ] SIGNUPS_ALLOWED=false
- [ ] Strong admin token (48+ bytes)
- [ ] HTTPS working with valid certificate
- [ ] Security headers present (check securityheaders.com)
- [ ] No exposed ports except 80, 443, 22
- [ ] Logs show no suspicious activity
- [ ] Admin panel access restricted or disabled

### Backup Security

- [ ] Automated backups running
- [ ] Offsite backups configured
- [ ] Backup restoration tested this quarter
- [ ] Backups encrypted
- [ ] Backup access restricted

### Monitoring

- [ ] Uptime monitoring active
- [ ] Backup monitoring active
- [ ] Resource usage acceptable
- [ ] Alerts working and delivered

### Compliance

- [ ] Access logs reviewed
- [ ] Failed login attempts reviewed
- [ ] Banned IPs reviewed
- [ ] Certificate expiry checked (Caddy auto-renews)

---

## Incident Response

### Suspected Compromise

**Immediate actions:**

1. **Isolate system**
   ```bash
   # Block all incoming except SSH
   sudo ufw default deny incoming
   ```

2. **Capture evidence**
   ```bash
   # Copy logs before they're overwritten
   docker compose logs > /tmp/incident-logs.txt
   cp /var/log/auth.log /tmp/
   cp /var/log/fail2ban.log /tmp/
   ```

3. **Check for indicators**
   ```bash
   # Unusual processes
   ps aux | grep -v '\[.*\]'
   
   # Active connections
   sudo netstat -tulpn | grep ESTABLISHED
   
   # Recently modified files
   find /home/ubuntu/vaultwarden -mtime -1 -type f
   
   # Check for rootkits
   sudo apt install -y rkhunter
   sudo rkhunter --check
   ```

4. **Rotate credentials**
   ```bash
   # Generate new admin token
   openssl rand -base64 48
   
   # Update .env
   nano ~/vaultwarden/.env
   
   # Restart
   docker compose restart vaultwarden
   ```

5. **Force all users to re-login**
   ```bash
   # Clear sessions by restarting
   docker compose restart vaultwarden
   ```

6. **Review and rebuild**
   - Check for unauthorized users in admin panel
   - Review audit logs
   - Consider rebuilding VPS from scratch
   - Restore from known-good backup

### Failed Login Flood

```bash
# Check fail2ban status
sudo fail2ban-client status vaultwarden

# Temporarily increase ban time
sudo nano /etc/fail2ban/jail.d/vaultwarden.local
# Set: bantime = 86400 (24 hours)

sudo systemctl restart fail2ban
```

### Certificate Issues

```bash
# Check certificate
openssl s_client -connect your-domain.com:443 -servername your-domain.com

# Force renewal (if needed)
docker compose restart caddy
docker compose logs caddy

# Check Caddy data
sudo ls -la ~/vaultwarden/caddy-data/caddy/certificates/
```

### Out of Memory

```bash
# Check what's using memory
docker stats --no-stream

# Reduce Vaultwarden limit in docker-compose.yml
# From 512M to 256M

# Add swap if not present
sudo fallocate -l 2G /swapfile
sudo chmod 600 /swapfile
sudo mkswap /swapfile
sudo swapon /swapfile
echo '/swapfile none swap sw 0 0' | sudo tee -a /etc/fstab
```

---

## Additional Hardening Resources

- **CIS Docker Benchmark:** https://www.cisecurity.org/benchmark/docker
- **OWASP Top 10:** https://owasp.org/www-project-top-ten/
- **Vaultwarden Security Wiki:** https://github.com/dani-garcia/vaultwarden/wiki
- **Docker Security Best Practices:** https://cheatsheetseries.owasp.org/cheatsheets/Docker_Security_Cheat_Sheet.html

---

## Security Mindset

**Remember:**

1. **Security is a process, not a product** - stay informed about new threats
2. **Defense in depth** - multiple layers of security
3. **Principle of least privilege** - minimal access required
4. **Assume breach** - have detection and response plans
5. **Keep learning** - security landscape changes constantly

**Stay Updated:**

- Subscribe to Vaultwarden releases: https://github.com/dani-garcia/vaultwarden/releases
- Docker security advisories: https://www.docker.com/blog/tag/security/
- Ubuntu security notices: https://ubuntu.com/security/notices

---

**Security is not a one-time setup - it requires ongoing vigilance and maintenance.**

