# ShieldWAF — Troubleshooting Guide

## Common Issues

### 1. Port Already in Use

**Error:** `bind: address already in use`

**Fix:**
```bash
# Find what's using port 80
sudo ss -tlnp | grep :80

# Stop Apache/Nginx if running
sudo systemctl stop apache2
sudo systemctl stop nginx

# Then restart ShieldWAF
docker compose restart mario
```

---

### 2. Dashboard Not Loading at :9443

**Fix:**
```bash
# Check if container is running
docker ps | grep shieldwaf-mgt

# Check logs for errors
docker logs shieldwaf-mgt --tail 50

# Restart management service
docker compose restart mgt
```

---

### 3. Network Subnet Conflict

**Error:** `Error response from daemon: Pool overlaps`

**Fix:** Edit `.env` and change `SUBNET_PREFIX` to a different value:
```env
SUBNET_PREFIX=172.23.100    # Change from default 172.22.222
```
Then:
```bash
docker compose down
docker network rm safeline-ce
docker compose up -d
```

---

### 4. Forgot Admin Password

```bash
docker exec shieldwaf-mgt /app/mgt-cli reset-admin --once
```

---

### 5. Website Not Getting Protected (Traffic Bypassing WAF)

Make sure:
1. Your domain DNS points to THIS server's IP
2. The website is added in the dashboard (or via `add-website.sh`)
3. ShieldWAF's mario container is listening on port 80/443:
```bash
curl -v http://YOUR_SERVER_IP
# Should show response proxied through ShieldWAF
```

---

### 6. Check All Container Health

```bash
docker compose ps
# All should show "healthy" status

# Check individual service
docker inspect --format='{{.State.Health.Status}}' shieldwaf-mgt
```

---

### 7. Update ShieldWAF

```bash
cd /data/shieldwaf
docker compose pull
docker compose up -d
```

---

## Useful Debug Commands

```bash
# Real-time logs from all services
docker compose logs -f

# Only WAF proxy logs (shows all incoming requests)
docker compose logs -f mario

# Check network
docker network inspect safeline-ce

# Test API health
curl -sk https://localhost:9443/api/open/health
```
