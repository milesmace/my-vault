# Production-Grade Vaultwarden Deployment

A secure, production-ready, self-hosted Bitwarden-compatible password manager using Vaultwarden, Docker, and Caddy with automatic HTTPS.

**Perfect for:** Single users or small teams running on a cheap VPS (1GB RAM minimum)

---

## 🧪 Test Locally First (Recommended!)

**Try it on your laptop/desktop before deploying to a VPS:**

```bash
# One-command setup
./start-local.sh

# Access at: https://localhost
# (Accept the certificate warning - it's expected for local testing)
```

**See [LOCAL_TESTING.md](LOCAL_TESTING.md) for detailed local setup guide.**

---

## 🚀 Quick Start (Production VPS)

**Time to deploy:** 30-45 minutes

1. **Get a domain/subdomain**
   - Free option: [DuckDNS](https://www.duckdns.org) (e.g., `vault-yourname.duckdns.org`)
   - Or use your own domain

2. **Set up VPS**
   - Ubuntu 22.04 with 1GB+ RAM
   - Install Docker and configure firewall
   - See: [DEPLOYMENT.md](DEPLOYMENT.md)

3. **Deploy Vaultwarden**
   ```bash
   cd ~/vaultwarden
   cp env.example .env
   nano .env  # Configure DOMAIN, EMAIL, ADMIN_TOKEN
   docker compose up -d
   ```

4. **Create your account** at `https://your-domain.com`

5. **Harden security**
   - Disable signups: Set `SIGNUPS_ALLOWED=false` in `.env`
   - Set up backups: See [BACKUP.md](BACKUP.md)
   - Additional security: See [HARDENING.md](HARDENING.md)

---

## 📋 What's Included

### Core Services
- **Vaultwarden** - Lightweight Bitwarden-compatible server
- **Caddy** - Automatic HTTPS reverse proxy with Let's Encrypt

### Security Features
- ✅ HTTPS-only with automatic certificate renewal
- ✅ Strong security headers (HSTS, CSP, X-Frame-Options)
- ✅ Admin panel protection with token authentication
- ✅ User registration disabled after setup
- ✅ Rate limiting ready
- ✅ No secrets in version control
- ✅ Production logging (no debug leaks)
- ✅ Resource limits for 1GB RAM VPS
- ✅ Docker security hardening

### Compatible Clients
- ✅ Web vault (browser access)
- ✅ Desktop apps (Windows, macOS, Linux)
- ✅ Mobile apps (iOS, Android)
- ✅ Browser extensions (Chrome, Firefox, Edge, Safari)
- ✅ CLI tools

### Built-in Features
- ✅ TOTP/2FA generator (no premium required!)
- ✅ Password generator
- ✅ Secure notes
- ✅ File attachments
- ✅ Password sharing (Sends)
- ✅ Collections and folders
- ✅ Organizations (multi-user)

---

## 📚 Documentation

| Document | Description |
|----------|-------------|
| **[LOCAL_TESTING.md](LOCAL_TESTING.md)** | Test locally before production deployment |
| **[DEPLOYMENT.md](DEPLOYMENT.md)** | Complete step-by-step deployment guide |
| **[DOCKER_COMPOSE.md](DOCKER_COMPOSE.md)** | Production vs Development configuration guide |
| **[BACKUP.md](BACKUP.md)** | Backup and restore procedures |
| **[HARDENING.md](HARDENING.md)** | Additional security measures |
| **[FOLDER_STRUCTURE.md](FOLDER_STRUCTURE.md)** | Directory layout and file descriptions |

---

## 🏗️ Architecture

```
┌──────────────────────────────────────────┐
│           Internet (HTTPS)               │
└────────────────┬─────────────────────────┘
                 │ Port 443
                 ▼
        ┌────────────────┐
        │  Caddy Proxy   │ ← Let's Encrypt (auto SSL)
        │  + Firewall    │ ← Security headers
        └────────┬───────┘
                 │ HTTP/80 (internal)
                 ▼
        ┌────────────────┐
        │  Vaultwarden   │
        │   Container    │
        └────────┬───────┘
                 │
                 ▼
        ┌────────────────┐
        │ SQLite Database│
        │  + Attachments │
        └────────────────┘
```

**Docker Network:** Isolated bridge network (172.28.0.0/16)
**Exposed Ports:** 80, 443 only (22 for SSH)
**Storage:** Docker named volumes (persistent)

---

## 🔒 Security Model

### Threat Protection

| Threat | Protection |
|--------|-----------|
| MITM attacks | HTTPS-only with HSTS |
| Brute force | Rate limiting + Fail2ban |
| Unauthorized access | Admin token + registration disabled |
| Account enumeration | Signups disabled |
| Privilege escalation | Non-root containers + dropped capabilities |
| Data exposure | No debug logging + .gitignore secrets |
| DDoS | Rate limiting + Cloudflare (optional) |
| Container breakout | Security hardening + resource limits |

### Security Layers

1. **Network:** Firewall (UFW) with minimal ports
2. **Transport:** TLS 1.2/1.3 only, automatic cert renewal
3. **Application:** Strong tokens, disabled signups, rate limiting
4. **Container:** Resource limits, security policies, health checks
5. **Data:** Encrypted at rest, regular backups
6. **Access:** SSH keys only, fail2ban protection

---

## 📦 File Structure

```
vaultwarden/
├── docker-compose.yml          # Production container orchestration
├── docker-compose.dev.yml      # Development overrides (mail server, etc.)
├── Caddyfile                   # Reverse proxy config
├── .env                        # Secrets (NOT in git)
├── env.example                 # Template
├── .gitignore                  # Protect secrets
│
├── start-local.sh              # Quick local setup script
├── stop-local.sh               # Stop local environment
│
├── README.md                   # This file
├── LOCAL_TESTING.md            # Local testing guide
├── DEPLOYMENT.md               # Production deployment guide
├── BACKUP.md                   # Backup guide
├── HARDENING.md                # Security guide
├── FOLDER_STRUCTURE.md         # Directory layout
│
├── backup.sh                   # Backup script (create during setup)
└── backups/                    # Backup storage (created automatically)
```

---

## ⚙️ Configuration

### Minimal Configuration (.env)

```bash
# Domain (no https:// prefix)
DOMAIN=vault-yourname.duckdns.org

# Email for Let's Encrypt
ACME_EMAIL=your-email@example.com

# Admin panel token (generate with: openssl rand -base64 48)
ADMIN_TOKEN=<your-generated-token>

# Disable signups after creating your account
SIGNUPS_ALLOWED=false
```

### Optional SMTP (for password resets)

```bash
SMTP_HOST=smtp.gmail.com
SMTP_FROM=your-email@gmail.com
SMTP_PORT=587
SMTP_SECURITY=starttls
SMTP_USERNAME=your-email@gmail.com
SMTP_PASSWORD=your-app-password
```

See `env.example` for all options.

---

## 🛠️ Common Commands

```bash
# Start services
docker compose up -d

# View logs
docker compose logs -f

# Restart service
docker compose restart vaultwarden

# Update containers
docker compose pull
docker compose up -d

# Stop services
docker compose down

# Check status
docker compose ps

# Run backup
./backup.sh

# Check disk space
df -h && docker system df
```

---

## ✅ Testing Checklist

After deployment:

- [ ] HTTPS works: `https://your-domain.com` (green padlock)
- [ ] Security headers present (test at [securityheaders.com](https://securityheaders.com))
- [ ] Web vault accessible
- [ ] Account creation works
- [ ] Registration disabled after setup
- [ ] Admin panel requires token (`/admin`)
- [ ] Desktop client connects
- [ ] Mobile app connects
- [ ] Browser extension connects
- [ ] TOTP generator works
- [ ] Backups run automatically
- [ ] Logs show no errors

---

## 🐛 Troubleshooting

### Can't access web vault

```bash
# Check containers
docker compose ps

# Check logs
docker compose logs caddy
docker compose logs vaultwarden

# Verify DNS
nslookup your-domain.com
```

### HTTPS certificate error

- Wait 5-10 minutes for DNS propagation
- Ensure ports 80 and 443 are open in firewall
- Check Caddy logs: `docker compose logs caddy`

### "Registration is disabled" but I haven't created account

- Set `SIGNUPS_ALLOWED=true` in `.env`
- Restart: `docker compose restart vaultwarden`

### Admin panel won't accept token

- Verify token in `.env` (no extra spaces/quotes)
- Copy-paste exactly from `.env` file
- Regenerate if needed: `openssl rand -base64 48`

**Full troubleshooting:** See [DEPLOYMENT.md](DEPLOYMENT.md#troubleshooting)

---

## 📊 Resource Requirements

### Minimum VPS Specs

- **CPU:** 1 vCPU
- **RAM:** 1GB (2GB recommended)
- **Disk:** 10GB SSD
- **Bandwidth:** 1TB/month
- **OS:** Ubuntu 22.04 LTS

### Actual Resource Usage

- **Vaultwarden:** ~100-200 MB RAM
- **Caddy:** ~30-50 MB RAM
- **Database:** 5-50 MB disk (depends on usage)
- **Docker overhead:** ~100 MB RAM

**Total:** ~300-400 MB RAM, plenty of room on 1GB VPS

### Recommended VPS Providers

- **DigitalOcean** - $6/month (1GB RAM)
- **Hetzner** - €4.5/month (2GB RAM)
- **Vultr** - $6/month (1GB RAM)
- **Linode** - $5/month (1GB RAM)
- **Oracle Cloud** - Free tier (1GB RAM)

---

## 🔄 Maintenance

### Daily (Automated)
- ✅ Backups run automatically (via cron)
- ✅ Certificates renew automatically (Caddy)
- ✅ Security updates install automatically (unattended-upgrades)

### Weekly
- Check backup logs
- Review access logs for suspicious activity
- Verify services are healthy

### Monthly
- Update Docker containers: `docker compose pull && docker compose up -d`
- Test backup restore procedure
- Review disk space usage

### Quarterly
- Review [HARDENING.md](HARDENING.md) for new security measures
- Update documentation if you made changes
- Audit security settings

---

## 🆘 Support & Resources

### Official Documentation
- **Vaultwarden Wiki:** https://github.com/dani-garcia/vaultwarden/wiki
- **Bitwarden Help:** https://bitwarden.com/help/
- **Caddy Docs:** https://caddyserver.com/docs/
- **Docker Compose:** https://docs.docker.com/compose/

### Community
- **Vaultwarden Discussions:** https://github.com/dani-garcia/vaultwarden/discussions
- **Reddit:** r/Bitwarden, r/selfhosted

### Security
- **Report Vaultwarden issues:** https://github.com/dani-garcia/vaultwarden/security
- **Bitwarden Security:** https://bitwarden.com/help/security/

---

## ⚠️ Important Notes

### About Vaultwarden vs Bitwarden

- **Vaultwarden** is an unofficial, lightweight Bitwarden server implementation
- **Compatible** with all official Bitwarden clients
- **No premium license needed** for TOTP, attachments, etc.
- **Not affiliated** with Bitwarden Inc.
- **Use official Bitwarden** if you need enterprise features or official support

### Master Password Security

- **Cannot be reset** without SMTP configured
- **Write it down** and store securely offline
- **Use a strong passphrase** (4+ random words or 16+ characters)
- **Never share** your master password with anyone

### Backup Importance

- **Your VPS can fail** - backups are mandatory
- **Test restores monthly** - untested backups are useless
- **Store offsite** - don't keep backups only on VPS
- **Encrypt backups** - they contain your passwords

### No Domain? No Problem!

Use **DuckDNS** (free subdomain):
1. Go to https://www.duckdns.org
2. Create subdomain like `vault-yourname.duckdns.org`
3. Point to your VPS IP
4. Caddy handles HTTPS automatically

---

## 📜 License

This deployment configuration is provided as-is for educational and production use.

- **Vaultwarden:** GPL-3.0 License
- **Caddy:** Apache 2.0 License
- **Bitwarden clients:** Various (see respective repositories)

---

## 🎯 Why This Setup?

### Production-Grade
- Follows security best practices
- Resource-efficient (runs on 1GB VPS)
- Automatic HTTPS with zero config
- Comprehensive documentation

### Battle-Tested
- Based on official Vaultwarden recommendations
- Uses stable Docker images (not :latest)
- Security headers match OWASP guidelines
- Firewall rules follow principle of least privilege

### Cost-Effective
- ~$5-6/month VPS
- No premium license needed
- Free domain option (DuckDNS)
- Free SSL certificates (Let's Encrypt)

### Maintenance-Friendly
- Automated backups
- Automatic SSL renewal
- Auto security updates
- Clear documentation

---

## 🙏 Acknowledgments

- **Vaultwarden Project:** https://github.com/dani-garcia/vaultwarden
- **Bitwarden:** https://bitwarden.com
- **Caddy Web Server:** https://caddyserver.com
- **Docker:** https://docker.com
- **Let's Encrypt:** https://letsencrypt.org

---

## 📝 TODO After Deployment

- [ ] Deploy to VPS following [DEPLOYMENT.md](DEPLOYMENT.md)
- [ ] Create your account
- [ ] Disable signups (`SIGNUPS_ALLOWED=false`)
- [ ] Set up automated backups ([BACKUP.md](BACKUP.md))
- [ ] Configure SMTP for password resets (optional)
- [ ] Install Bitwarden clients on all devices
- [ ] Import existing passwords
- [ ] Enable TOTP on important accounts
- [ ] Set up Fail2ban ([HARDENING.md](HARDENING.md))
- [ ] Configure offsite backups
- [ ] Test restore procedure
- [ ] Add uptime monitoring (UptimeRobot, etc.)
- [ ] Store admin token in vault
- [ ] Document any customizations you make

---

**Ready to deploy?** Start with [DEPLOYMENT.md](DEPLOYMENT.md)

**Questions?** Check the troubleshooting sections in each guide

**Secure your passwords. Own your data.** 🔐

