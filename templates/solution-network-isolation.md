# Template: Solution Email for Network Isolation Issues

> Use this template when the root cause is determined to be Docker network isolation (monitor containers cannot access services on custom networks)

---

**Subject:** Resolution for Synthetics Job Manager TCP Port Check Timeout Issues

---

Hi [Name],

I've identified the root cause of the TCP port check timeout issue you've been experiencing with your Synthetics Job Manager (SJM) deployment. Here's what's happening and how to fix it.

## Root Cause Identified

The issue occurs when monitor containers spawned by SJM cannot access services on your custom Docker networks. This is the **#1 cause** of "ENOTFOUND" and timeout errors when checking internal services with private locations.

**Why this happens:**
- SJM automatically creates a Docker network called `newrelic-synthetics`
- All monitor containers run on this `newrelic-synthetics` network by default
- Services on your custom Docker networks are isolated from this network
- Monitor containers cannot resolve hostnames or connect to services on other networks

## The Solution

Your services being monitored must be connected to the `newrelic-synthetics` network that SJM creates.

### Quick Fix (For Running Containers)

Connect your service containers to the `newrelic-synthetics` network:

```bash
# Find the network name SJM created
docker network ls | grep synthetics

# Connect your service to it (repeat for each service)
docker network connect newrelic-synthetics your-service-container-name
```

### Permanent Fix (Docker Compose)

Update your `docker-compose.yml` to connect services to both your custom network AND the `newrelic-synthetics` network:

```yaml
version: '3.8'

services:
  your-service:
    image: your-image
    ports:
      - "9999:9999"
    networks:
      - your-custom-network
      - newrelic-synthetics  # Add this line
    restart: unless-stopped

networks:
  your-custom-network:
    name: your-custom-network
    driver: bridge

  # Declare SJM's network as external
  newrelic-synthetics:
    external: true
    name: newrelic-synthetics
```

Then restart your services:

```bash
docker-compose down
docker-compose up -d
```

### Permanent Fix (Docker Run Commands)

If you're using `docker run` commands, add the network connection:

```bash
docker run -d \
  --name your-service \
  --network newrelic-synthetics \
  -p 9999:9999 \
  your-image
```

## Verification Steps

After applying the fix:

1. **Verify network connection:**
   ```bash
   docker inspect your-service-container | grep -A 5 Networks
   ```

   You should see both your custom network and `newrelic-synthetics` listed.

2. **Test from SJM container:**
   ```bash
   # Find your SJM container name first:
   docker ps | grep synthetics

   # Then test (replace YOUR_SJM_CONTAINER with actual name):
   docker exec YOUR_SJM_CONTAINER curl -v telnet://your-service:port --max-time 5
   ```

   This should connect successfully.

3. **Re-run your monitor** in the New Relic UI

   Your TCP port checks should now succeed.

## Important Note About MINION_DOCKER_RUNNER_NETWORK_MODE

During testing, we discovered that the `MINION_DOCKER_RUNNER_NETWORK_MODE` environment variable **does NOT override** SJM's default network behavior. Monitor containers will always use the `newrelic-synthetics` network regardless of this setting.

**This means:**
- Setting `MINION_DOCKER_RUNNER_NETWORK_MODE=your-network` will NOT work
- The correct approach is to connect your services to the `newrelic-synthetics` network
- This has been verified through comprehensive testing

## Expected Results

After implementing this fix:

✅ Internal service checks will succeed (hostname resolution works)
✅ External service checks continue to work (internet access maintained)
✅ Both TCP and HTTP checks will function correctly
✅ No timeout or ENOTFOUND errors for internal services

## Network Security Considerations

**Question:** Does this expose my services?

**Answer:** No. Connecting your service to the `newrelic-synthetics` network only allows:
- Monitor containers to access your service (which is the intended behavior)
- The network is local to your Docker host
- No external access is granted

If you have multiple services and want to limit which services monitors can access, you can:
1. Only connect monitored services to `newrelic-synthetics`
2. Use Docker network policies to restrict access
3. Create separate SJM instances with separate private locations for different security zones

## Why This Happens

This behavior is intentional Docker network isolation for security:
- Monitor containers run in an isolated network by default
- Services on custom networks are not accessible unless explicitly connected
- This is standard Docker networking behavior, not a bug
- The fix is a simple network configuration change

## Alternative Scenarios

**For Kubernetes environments:**
Similar network isolation may occur. Services need to be accessible from the namespace/network where SJM runs. The solution principle is the same: ensure network connectivity between SJM's monitor containers and your services.

**For Docker Swarm:**
Services on overlay networks need to be on the same overlay network as SJM, or use service discovery that works across networks.

## Test Environment Available

I've created a complete test environment that reproduces your exact scenario:
- SJM running in Docker
- Test TCP and HTTP servers
- Comprehensive monitor scripts that test both internal and external connectivity
- Diagnostic tools

This environment confirmed the issue and validated the solution. If you'd like, I can share this test environment with you for your own validation.

## Summary

**The fix is straightforward:**
```bash
docker network connect newrelic-synthetics your-service-container
```

Or update your docker-compose.yml to include the `newrelic-synthetics` network for services being monitored.

This resolves the vast majority of timeout and ENOTFOUND issues with SJM monitoring internal Docker services.

## Next Steps

1. Apply the network configuration fix to your environment
2. Restart your monitored services
3. Re-run your synthetic monitors
4. Verify monitors are passing

If you continue to experience issues after applying this fix, please let me know and I can help troubleshoot further.

## Additional Resources

I've documented this finding extensively, including:
- Step-by-step troubleshooting guide
- Network configuration examples
- Diagnostic commands
- Test scripts

Let me know if you need any clarification or assistance implementing this solution.

Best regards,
[Your Name]

---

## Technical Details (Optional - for reference)

**Test Results:**

Before fix (services only on custom network):
```
✗ Internal TCP Server: ENOTFOUND
✗ Internal HTTP Server: ENOTFOUND
✓ External HTTPS: Success
✓ External DNS: Success
```

After fix (services on both networks):
```
✓ Internal TCP Server: Success (17ms)
✓ Internal HTTP Server: Success (3ms)
✓ External HTTPS: Success (24ms)
✓ External DNS: Success (21ms)
```

This definitively proves the network connection is the required solution.
