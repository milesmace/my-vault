# Docker Compose Configuration Guide

This deployment uses multiple Docker Compose files for different environments.

---

## File Overview

### `docker-compose.yml` (Production)
**Purpose:** Core production configuration  
**Contains:**
- Vaultwarden service
- Caddy reverse proxy
- Production-ready settings
- Health checks
- Resource limits

**Usage:**
```bash
# Production deployment
docker compose up -d
```

### `docker-compose.dev.yml` (Development Only)
**Purpose:** Development overrides and additional services  
**Contains:**
- Mailcatcher SMTP server (catches emails for testing)
- Debug logging enabled
- Signups enabled by default
- Development-friendly settings

**Usage:**
```bash
# Local development (combines both files)
docker compose -f docker-compose.yml -f docker-compose.dev.yml up -d

# Or use the helper script
./start-local.sh
```

---

## Environment Comparison

| Feature | Production | Development |
|---------|-----------|-------------|
| **Compose File** | `docker-compose.yml` | `docker-compose.yml` + `docker-compose.dev.yml` |
| **Domain** | Real domain/DuckDNS | `localhost` |
| **HTTPS** | Let's Encrypt | Self-signed |
| **SMTP** | Real SMTP (optional) | Mailcatcher |
| **Email Testing** | Real emails sent | Caught in web UI |
| **Signups** | Disabled after setup | Enabled |
| **Logging** | INFO level | DEBUG level |
| **Mail UI** | None | http://localhost:1080 |

---

## Production Deployment

**On your VPS:**

```bash
cd ~/vaultwarden

# Create production .env
cp env.example .env
nano .env  # Configure DOMAIN, EMAIL, ADMIN_TOKEN, etc.

# Start production services (only docker-compose.yml)
docker compose up -d

# Check status
docker compose ps
docker compose logs -f
```

**Important:** Do NOT use `-f docker-compose.dev.yml` in production!

---

## Local Development

**On your laptop/desktop:**

```bash
cd ~/vaultwarden

# Option 1: Use helper script (recommended)
./start-local.sh

# Option 2: Manual start
docker compose -f docker-compose.yml -f docker-compose.dev.yml up -d

# View logs
docker compose -f docker-compose.yml -f docker-compose.dev.yml logs -f

# Stop
./stop-local.sh
# or
docker compose -f docker-compose.yml -f docker-compose.dev.yml down
```

---

## Development Features

### Mailcatcher SMTP Server

**What it does:**
- Catches all outgoing emails (none actually sent)
- Provides web UI to view emails
- Perfect for testing password resets, invitations, etc.

**Access:**
- Web UI: http://localhost:1080
- SMTP: localhost:1025 (used internally by Vaultwarden)

**Testing email features:**
1. Start local environment: `./start-local.sh`
2. Create account in web vault
3. Try "Forgot Master Password" (if SMTP configured)
4. Check http://localhost:1080 to see the email
5. No real emails are sent!

### Debug Logging

Development mode enables `LOG_LEVEL=debug` for detailed logs:

```bash
# View debug logs
docker compose -f docker-compose.yml -f docker-compose.dev.yml logs -f vaultwarden
```

### Automatic Signups

Development mode sets `SIGNUPS_ALLOWED=true` by default:
- Create test accounts without admin intervention
- No need to manually enable/disable for testing

---

## Docker Compose Override Mechanism

Docker Compose merges configurations in order:

```bash
docker compose -f docker-compose.yml -f docker-compose.dev.yml up
```

**How it works:**
1. Reads `docker-compose.yml` (base configuration)
2. Reads `docker-compose.dev.yml` (overrides)
3. Merges configurations:
   - New services are added (mail service)
   - Existing services are overridden (vaultwarden environment)
   - Arrays are merged, scalars are replaced

**Example:**

**docker-compose.yml:**
```yaml
vaultwarden:
  environment:
    LOG_LEVEL: "info"
```

**docker-compose.dev.yml:**
```yaml
vaultwarden:
  environment:
    LOG_LEVEL: "debug"
    SIGNUPS_ALLOWED: "true"
```

**Result:**
```yaml
vaultwarden:
  environment:
    LOG_LEVEL: "debug"        # Overridden
    SIGNUPS_ALLOWED: "true"   # Added
```

---

## Common Commands

### Production

```bash
# Start
docker compose up -d

# Stop
docker compose down

# Restart
docker compose restart

# Logs
docker compose logs -f

# Update
docker compose pull
docker compose up -d
```

### Development

```bash
# Start (with mail server)
./start-local.sh
# or
docker compose -f docker-compose.yml -f docker-compose.dev.yml up -d

# Stop
./stop-local.sh
# or
docker compose -f docker-compose.yml -f docker-compose.dev.yml down

# Restart
docker compose -f docker-compose.yml -f docker-compose.dev.yml restart

# Logs
docker compose -f docker-compose.yml -f docker-compose.dev.yml logs -f

# View mail UI
open http://localhost:1080  # macOS
xdg-open http://localhost:1080  # Linux
```

---

## Troubleshooting

### Wrong compose file used in production

**Symptom:** Mail container running on VPS, port 1080 exposed

**Fix:**
```bash
# Stop all services
docker compose down

# Start with correct file
docker compose up -d  # Only uses docker-compose.yml
```

### Dev services not starting locally

**Symptom:** Mail service missing when running `./start-local.sh`

**Check:**
```bash
# Verify docker-compose.dev.yml exists
ls -la docker-compose.dev.yml

# Try manual start
docker compose -f docker-compose.yml -f docker-compose.dev.yml up -d
```

### Mailcatcher not working

**Symptom:** Emails not appearing in http://localhost:1080

**Check:**
```bash
# Verify mail container is running
docker compose -f docker-compose.yml -f docker-compose.dev.yml ps mail

# Check mail container logs
docker compose -f docker-compose.yml -f docker-compose.dev.yml logs mail

# Verify vaultwarden SMTP config
docker compose -f docker-compose.yml -f docker-compose.dev.yml exec vaultwarden env | grep SMTP
```

---

## Best Practices

### ✅ Do

- Use `docker-compose.yml` only in production
- Use both compose files for local testing
- Use helper scripts (`start-local.sh`, `stop-local.sh`)
- Test email features locally before production
- Keep production and dev configs in sync

### ❌ Don't

- Don't use `docker-compose.dev.yml` in production
- Don't expose mailcatcher ports publicly
- Don't rely on debug logging in production
- Don't commit `.env` files
- Don't mix production and dev environments

---

## Migration Notes

### Upgrading from single compose file

If you previously had everything in `docker-compose.yml`:

**Old setup:**
```yaml
# docker-compose.yml (everything)
services:
  vaultwarden: ...
  caddy: ...
  mail: ...  # Development only
```

**New setup:**
```yaml
# docker-compose.yml (production only)
services:
  vaultwarden: ...
  caddy: ...

# docker-compose.dev.yml (development additions)
services:
  mail: ...
  vaultwarden:  # Overrides for dev
    environment:
      LOG_LEVEL: "debug"
```

**No migration needed** - just separate concerns properly.

---

## Additional Resources

- **Docker Compose Docs:** https://docs.docker.com/compose/multiple-compose-files/
- **Mailcatcher:** https://mailcatcher.me/
- **Production Guide:** [DEPLOYMENT.md](DEPLOYMENT.md)
- **Local Testing:** [LOCAL_TESTING.md](LOCAL_TESTING.md)

---

**Remember:** Production uses ONE file, Development uses TWO files!

