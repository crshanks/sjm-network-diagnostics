# Diagnostic Guide - Step-by-Step Troubleshooting

This guide provides a systematic approach to diagnosing network connectivity issues with Synthetics Job Manager.

## Quick Diagnosis Flowchart

```
Monitor Failing?
    │
    ├─→ Check Error Type
    │   ├─→ ENOTFOUND: DNS/hostname resolution → Go to Section A
    │   ├─→ ETIMEDOUT: Connection timeout → Go to Section B
    │   └─→ ECONNREFUSED: Connection refused → Go to Section C
    │
    └─→ Test Connectivity
        ├─→ From Host: Works? → Go to Section D
        ├─→ From SJM Container: Works? → Go to Section E
        └─→ From Monitor: Fails? → Go to Section F
```

## Section A: ENOTFOUND - DNS Resolution Failure

### Symptoms
- Monitor logs show: `getaddrinfo ENOTFOUND hostname`
- Cannot resolve service hostname
- **Most common issue for internal Docker services**

### Diagnosis Steps

**Step 1: Verify target service exists**
```bash
docker ps | grep your-service
```

**Step 2: Test DNS from SJM container**
```bash
# Find your SJM container
docker ps | grep synthetics

# Test DNS resolution
docker exec YOUR_SJM_CONTAINER nslookup your-service-hostname
```

**Results:**
- ✅ **Resolves successfully**: Problem is with monitor container network (go to Step 3)
- ❌ **Fails to resolve**: Problem is with SJM container network (go to [Common Issues](03-COMMON-ISSUES.md#dns-resolution))

**Step 3: Check if target is Docker container on same host**
```bash
# Check what networks the target is on
docker inspect your-service-container | grep -A 10 Networks
```

**If target is Docker container:**
- → See [Network Isolation Issue](#network-isolation-issue) below

**If target is external service:**
- → See [Common Issues - External Services](03-COMMON-ISSUES.md#external-services)

### Network Isolation Issue (Most Common)

**Root Cause:** Monitor containers run on `newrelic-synthetics` network. Your service is on a different network.

**Solution:**
```bash
# Connect your service to the newrelic-synthetics network
docker network connect newrelic-synthetics your-service-container

# Verify
docker inspect your-service-container | grep -A 10 Networks
# Should show both your custom network AND newrelic-synthetics
```

**For Docker Compose:**
```yaml
services:
  your-service:
    networks:
      - your-custom-network
      - newrelic-synthetics  # Add this

networks:
  newrelic-synthetics:
    external: true
```

**Verify the fix:**
```bash
# Restart your service if needed
docker restart your-service-container

# Re-run your monitor in New Relic UI
# Should now pass
```

## Section B: ETIMEDOUT - Connection Timeout

### Symptoms
- Monitor hangs then times out
- No error about DNS
- Takes full timeout period to fail

### Diagnosis Steps

**Step 1: Verify service is listening**
```bash
docker exec your-service-container netstat -tlnp | grep PORT_NUMBER
```

**Step 2: Test connectivity from SJM container**
```bash
docker exec YOUR_SJM_CONTAINER curl -v telnet://your-service:port --max-time 5
```

**Results:**
- ✅ **Connects**: Problem is with monitor container (check network isolation)
- ❌ **Times out**: Problem is with routing or firewall

**Step 3: Check firewall rules**
```bash
# Check if Docker network has proper routing
docker network inspect your-network

# Look for:
# - Gateway configured
# - IPAM config present
```

**Step 4: Test with IP instead of hostname**
```bash
# Get service IP
docker inspect your-service-container | grep IPAddress

# Test with IP
docker exec YOUR_SJM_CONTAINER curl -v telnet://172.x.x.x:port --max-time 5
```

**Results:**
- ✅ **IP works, hostname fails**: DNS issue
- ❌ **Both fail**: Routing/firewall issue

**Solutions:**
- See [Common Issues - Timeouts](03-COMMON-ISSUES.md#connection-timeouts)
- See [Common Issues - Firewalls](03-COMMON-ISSUES.md#firewall-issues)

## Section C: ECONNREFUSED - Connection Refused

### Symptoms
- Immediate error (no timeout)
- `connect ECONNREFUSED`
- DNS resolution works, but connection is actively refused

### Diagnosis Steps

**Step 1: Verify service is actually running**
```bash
docker ps | grep your-service
# Status should be "Up"
```

**Step 2: Verify port number is correct**
```bash
# Check what ports service is listening on
docker exec your-service-container netstat -tlnp

# Check docker port mapping
docker port your-service-container
```

**Step 3: Verify service is listening on correct interface**
```bash
# Service should listen on 0.0.0.0 or specific IP, NOT 127.0.0.1
docker exec your-service-container netstat -tlnp | grep PORT
```

**Common causes:**
- Wrong port number in monitor script
- Service listening on localhost (127.0.0.1) instead of 0.0.0.0
- Service not fully started yet
- Service crashed or restarting

**Solutions:**
- Correct the port number
- Configure service to listen on 0.0.0.0
- Add startup delay to monitor
- Check service logs for errors

## Section D: Host Works, Monitor Fails

### Symptoms
- Can connect from Docker host
- Monitor from SJM fails
- Different behavior between host and container

### Diagnosis

**This indicates network configuration difference between host and containers.**

**Test:**
```bash
# From host (works)
curl -v telnet://service:port --max-time 5

# From SJM container (test this)
docker exec YOUR_SJM_CONTAINER curl -v telnet://service:port --max-time 5
```

**If SJM container works:**
- Problem is specific to monitor container network
- → Check network isolation (Section A)

**If SJM container fails:**
- Problem is with container networking in general
- → Check DNS, routing, firewall

**Common causes:**
- Host uses different DNS servers than containers
- Host has direct routes containers don't have
- Firewall allows host but blocks container network
- Service bound to host network interface only

## Section E: SJM Container Works, Monitor Fails

### Symptoms
- Host connectivity: ✅ Works
- SJM container connectivity: ✅ Works
- Monitor execution: ❌ Fails

### Diagnosis

**This is the classic network isolation issue.**

**Explanation:**
- SJM container is on your custom network
- Monitor containers are spawned on `newrelic-synthetics` network
- These networks are isolated from each other

**Solution:**
Connect your services to the `newrelic-synthetics` network (see Section A).

**Verification:**
```bash
# Check SJM network
docker inspect YOUR_SJM_CONTAINER | grep -A 10 Networks

# After a monitor runs, check monitor container network
docker ps -a --filter "label=com.newrelic.synthetics" --last 1
docker inspect <monitor-container-id> | grep -A 10 Networks
# Should show: newrelic-synthetics
```

## Section F: Everything Fails

### Symptoms
- Cannot connect from host
- Cannot connect from SJM container
- Monitor obviously fails too

### Diagnosis

**The problem is with the target service itself, not networking.**

**Check:**
```bash
# 1. Service running?
docker ps | grep your-service

# 2. Service healthy?
docker logs your-service-container

# 3. Service listening on port?
docker exec your-service-container netstat -tlnp | grep PORT

# 4. Can service reach itself?
docker exec your-service-container curl localhost:PORT
```

**Common causes:**
- Service crashed or not started
- Service misconfigured
- Port binding failed
- Service in restart loop

**Solutions:**
- Check service logs: `docker logs your-service-container`
- Restart service: `docker restart your-service-container`
- Check service configuration
- Verify no port conflicts

## Comprehensive Diagnostic Script

Use the automated diagnostic script:

```bash
./scripts/diagnostics.sh
```

This script automatically checks:
- ✅ Docker configuration
- ✅ SJM status
- ✅ Network connectivity (internal and external)
- ✅ DNS resolution
- ✅ Service reachability
- ✅ Monitor container status

Output is saved to: `sjm-diagnostics-YYYYMMDD-HHMMSS.log`

## Quick Reference Commands

```bash
# Find SJM container name
docker ps | grep synthetics

# Test DNS
docker exec YOUR_SJM_CONTAINER nslookup hostname

# Test TCP connectivity
docker exec YOUR_SJM_CONTAINER curl -v telnet://host:port --max-time 5

# Check service networks
docker inspect service-container | grep -A 10 Networks

# Check what ports service is listening on
docker exec service-container netstat -tlnp

# Watch for monitor containers
docker ps -a --filter "label=com.newrelic.synthetics"

# Check monitor logs
docker logs $(docker ps -a --filter "label=com.newrelic.synthetics" --last 1 --format "{{.Names}}")

# List Docker networks
docker network ls

# Connect service to newrelic-synthetics
docker network connect newrelic-synthetics service-container
```

## Next Steps

- **Issue resolved?** Great! Document what worked for future reference
- **Still failing?** Check [Common Issues](03-COMMON-ISSUES.md) for specific scenarios
- **Need more detail?** See [Network Isolation Deep Dive](04-NETWORK-ISOLATION.md)
- **Different environment?** See [Advanced Scenarios](05-ADVANCED-SCENARIOS.md)

---

**Previous:** [← Getting Started](01-GETTING-STARTED.md) | **Next:** [Common Issues →](03-COMMON-ISSUES.md)
