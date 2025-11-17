# Common Issues and Solutions

Quick solutions for frequently encountered problems with Synthetics Job Manager network connectivity.

## Issue #1: Cannot Access Docker Services (ENOTFOUND)

**Symptoms:**
- `getaddrinfo ENOTFOUND service-name`
- Monitor cannot resolve internal Docker service hostnames
- Works from host, fails from monitor

**Cause:** Monitor containers run on isolated `newrelic-synthetics` network.

**Solution:**
```bash
# Connect your service to newrelic-synthetics network
docker network connect newrelic-synthetics your-service-container
```

**Permanent fix (docker-compose.yml):**
```yaml
services:
  your-service:
    networks:
      - your-network
      - newrelic-synthetics

networks:
  newrelic-synthetics:
    external: true
```

**Verification:**
```bash
docker inspect your-service | grep -A 5 Networks
# Should show both networks
```

---

## Issue #2: MINION_DOCKER_RUNNER_NETWORK_MODE Doesn't Work

**Symptoms:**
- Set `MINION_DOCKER_RUNNER_NETWORK_MODE=your-network`
- Restarted SJM
- Monitors still can't access services

**Cause:** This environment variable does NOT override the default `newrelic-synthetics` network behavior.

**Solution:** Don't use `MINION_DOCKER_RUNNER_NETWORK_MODE`. Instead, connect services to `newrelic-synthetics` network (see Issue #1).

**Verified through testing:** This configuration does not work as expected.

---

## Issue #3: External Access Lost After Network Fix

**Symptoms:**
- Fixed internal service access
- Now external services (google.com, etc.) fail
- `ETIMEDOUT` on external hosts

**Cause:** Your custom Docker network doesn't have internet gateway configured.

**Solution A: Use default bridge network**
```yaml
networks:
  newrelic-synthetics:
    external: true
  # Let default bridge provide internet access
```

**Solution B: Configure gateway on custom network**
```yaml
networks:
  your-network:
    driver: bridge
    ipam:
      config:
        - subnet: 172.28.0.0/16
          gateway: 172.28.0.1  # Ensure gateway is set
```

**Solution C: Use comprehensive monitor**
Use `monitors/comprehensive/network-validation.js` to test both internal and external before applying fixes.

---

## Issue #4: Service on Different Host

**Symptoms:**
- Target service is NOT on same Docker host as SJM
- Trying to monitor external server/VM
- Hostname or IP from different network

**This is NOT a network isolation issue.**

**Diagnosis:**
```bash
# Can SJM container reach it?
docker exec YOUR_SJM_CONTAINER curl -v telnet://external-host:port --max-time 5
```

**If fails:**
- **DNS issue:** See Issue #5
- **Firewall:** See Issue #6
- **Routing:** See Issue #7

---

## Issue #5: DNS Resolution Fails for External Hosts

**Symptoms:**
- Cannot resolve external hostnames from containers
- `nslookup google.com` fails from SJM container
- Works from host

**Cause:** Container using different DNS servers than host.

**Diagnosis:**
```bash
# Check container DNS
docker exec YOUR_SJM_CONTAINER cat /etc/resolv.conf

# Check host DNS
cat /etc/resolv.conf

# Test resolution
docker exec YOUR_SJM_CONTAINER nslookup google.com
```

**Solution A: Configure Docker DNS**
Edit `/etc/docker/daemon.json`:
```json
{
  "dns": ["8.8.8.8", "1.1.1.1"]
}
```

Then restart Docker:
```bash
sudo systemctl restart docker
docker-compose -f config/docker-compose.yml restart
```

**Solution B: Use IP instead of hostname**
If possible, use IP address in monitor instead of hostname.

---

## Issue #6: Firewall Blocking Container Traffic

**Symptoms:**
- Connections timeout
- Works from host, fails from container
- External services unreachable

**Diagnosis:**
```bash
# Test from container
docker exec YOUR_SJM_CONTAINER curl -v https://google.com --max-time 5

# Check firewall rules (Linux)
sudo iptables -L -n | grep -i docker

# Check if Docker network has MASQUERADE
sudo iptables -t nat -L -n | grep MASQUERADE
```

**Solution:** Configure firewall to allow Docker network:
```bash
# Example for iptables
sudo iptables -A FORWARD -i docker0 -o eth0 -j ACCEPT
sudo iptables -A FORWARD -i eth0 -o docker0 -j ACCEPT
```

**For corporate firewalls:** Contact network team to whitelist Docker bridge network subnet.

---

## Issue #7: Timeout on High-Latency Services

**Symptoms:**
- Monitor times out
- Service is slow to respond
- Timeout set too low

**Solution:** Increase timeout in monitor script:
```javascript
const TIMEOUT = 30000;  // Changed from 10000 (10s) to 30000 (30s)
client.setTimeout(TIMEOUT);
```

---

## Issue #8: Service Listening on localhost Only

**Symptoms:**
- `ECONNREFUSED` error
- Service running and port correct
- Can connect from within service container

**Cause:** Service bound to 127.0.0.1 instead of 0.0.0.0

**Diagnosis:**
```bash
docker exec your-service netstat -tlnp | grep PORT

# Bad: 127.0.0.1:9999
# Good: 0.0.0.0:9999
```

**Solution:** Configure service to listen on 0.0.0.0:
```javascript
// Node.js example
server.listen(PORT, '0.0.0.0', () => {
  console.log(`Server listening on 0.0.0.0:${PORT}`);
});
```

---

## Issue #9: Wrong Container Name in Monitor

**Symptoms:**
- `ENOTFOUND` for service
- Service exists and running
- Hostname doesn't match

**Diagnosis:**
```bash
# List all containers
docker ps --format "table {{.Names}}\t{{.Image}}"

# Check exact name
docker ps | grep your-service
```

**Solution:** Use exact container name in monitor:
```javascript
// Must match container name exactly (case-sensitive)
const HOST = 'exact-container-name';
```

---

## Issue #10: Apple Silicon Platform Warning

**Symptoms:**
- Warning: `platform (linux/amd64) does not match detected (linux/arm64)`
- Concerned about compatibility

**This is normal and expected.**

**Explanation:**
- SJM only supports AMD64
- Docker runs it via Rosetta emulation on Apple Silicon
- Fully functional, slightly slower performance

**No action needed.**

---

## Issue #11: Monitor Works in Test, Fails in Production

**Diagnosis checklist:**
- [ ] Network names match (case-sensitive)
- [ ] Container names match
- [ ] Ports match
- [ ] Service actually running in production
- [ ] Firewall rules differ between environments
- [ ] DNS configuration differs

**Solution:** Run diagnostics in both environments and compare results.

---

## Issue #12: Intermittent Failures

**Symptoms:**
- Sometimes works, sometimes fails
- No pattern to failures
- Timeouts inconsistent

**Possible causes:**
- Service performance issues
- Network congestion
- Monitor timeout too tight
- Service restart/health check interference

**Solutions:**
1. Increase monitor timeout
2. Check service logs during failures
3. Monitor service resource usage
4. Add retry logic to monitor

---

## Quick Fixes Checklist

Before diving into deep diagnosis, try these:

- [ ] Restart SJM: `docker restart synthetics-job-manager`
- [ ] Verify service running: `docker ps | grep service`
- [ ] Check service logs: `docker logs service-container`
- [ ] Test basic connectivity: `docker exec SJM curl service:port`
- [ ] Verify network connection: `docker inspect service | grep Networks`
- [ ] Check for typos in hostname/port
- [ ] Verify monitor script syntax
- [ ] Check SJM logs for errors: `docker logs synthetics-job-manager`

---

## Still Having Issues?

1. **Run comprehensive diagnostics:**
   ```bash
   ./scripts/diagnostics.sh
   ```

2. **Test with validation monitor:**
   Use `monitors/comprehensive/network-validation.js` to test both internal and external

3. **Check detailed guides:**
   - [Diagnostic Guide](02-DIAGNOSTIC-GUIDE.md) - Step-by-step workflow
   - [Network Isolation Deep Dive](04-NETWORK-ISOLATION.md) - Technical details
   - [Advanced Scenarios](05-ADVANCED-SCENARIOS.md) - Special cases

4. **Review monitor output carefully:**
   - Exact error message matters
   - DNS vs timeout vs refused are different issues
   - Check which tests pass vs fail

---

**Previous:** [← Diagnostic Guide](02-DIAGNOSTIC-GUIDE.md) | **Next:** [Network Isolation →](04-NETWORK-ISOLATION.md)
