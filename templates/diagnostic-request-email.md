# Template: Diagnostic Request Email for TCP Timeout Issues

> Use this template when helping customers diagnose TCP port check timeout issues with Synthetics Job Manager

---

**Subject:** Diagnostic Information Needed - TCP Port Check Timeout Issues

---

Hi [Name],

Thank you for reporting the TCP port check timeout issue with your Synthetics Job Manager. I'd like to gather some additional diagnostic information to identify the root cause and provide you with the correct solution.

## Background

You mentioned that:
- TCP port checks from your monitors are timing out
- Connectivity tests from the SJM host itself are successful
- Only the synthetic monitor executions are experiencing failures

This pattern suggests a difference in network configuration or connectivity between the host environment and the monitor container execution environment.

## Diagnostic Information Needed

To properly diagnose this issue, please provide the following information:

### 1. Target Service Location

**Where is the service you're trying to monitor located?**

- [ ] Docker container on the same host as Synthetics Job Manager
- [ ] Process running directly on the SJM host (not containerized)
- [ ] Different physical or virtual server
- [ ] External service on the internet
- [ ] Kubernetes cluster
- [ ] Other (please describe)

### 2. Target Service Details

**What hostname or IP address is your monitor using to connect?**

Please provide the exact value used in your monitor script:
- Hostname: `_________________________`
- Port: `_________________________`

### 3. Connectivity Test from SJM Container

**First, find your SJM container name:**

```bash
docker ps | grep synthetics
```

**Then run this connectivity test from within the SJM container:**

```bash
docker exec YOUR_SJM_CONTAINER_NAME curl -v telnet://YOUR_TARGET_HOST:PORT --max-time 5
```

Replace:
- `YOUR_SJM_CONTAINER_NAME` with your actual SJM container name
- `YOUR_TARGET_HOST:PORT` with your actual target

**Example:**
```bash
# If your container is named "synthetics-job-manager":
docker exec synthetics-job-manager curl -v telnet://myservice:9999 --max-time 5
```

**Result:**
- [ ] Successful (please share the output)
- [ ] Failed (please share the error message)

### 4. DNS Resolution Test

**Please test DNS resolution from within the SJM container:**

```bash
docker exec YOUR_SJM_CONTAINER_NAME nslookup YOUR_TARGET_HOST
```

**Example:**
```bash
docker exec synthetics-job-manager nslookup myservice
```

**Result:**
- [ ] Successfully resolved (please share the IP address)
- [ ] Failed to resolve (please share the error)

### 5. Monitor Error Details

**What exact error message appears in your monitor execution logs?**

Please copy/paste the relevant error output from the New Relic UI:

```
[Paste error output here]
```

**Common error codes:**
- ENOTFOUND - DNS resolution failure
- ETIMEDOUT - Connection timeout
- ECONNREFUSED - Connection refused
- Other - (please specify)

### 6. Network Configuration (If Target is Docker Container)

**If your target service is a Docker container, please provide:**

```bash
# First, list your containers to find the names:
docker ps

# What network is your target service on?
docker inspect YOUR_TARGET_CONTAINER | grep -A 10 Networks

# What network is SJM on?
docker inspect YOUR_SJM_CONTAINER_NAME | grep -A 10 Networks
```

**Example:**
```bash
docker inspect myservice-container | grep -A 10 Networks
docker inspect synthetics-job-manager | grep -A 10 Networks
```

**Result:**
```
[Paste output here]
```

## Why This Information is Important

The specific answers will help determine if this is:
- A Docker network isolation issue
- A DNS resolution problem
- A firewall or routing issue
- A proxy configuration requirement
- Something else

Each scenario has a different solution, so it's important to identify the exact root cause before proceeding.

## Next Steps

Once I receive this diagnostic information, I'll be able to:
1. Identify the specific root cause of your timeout issues
2. Provide you with the correct configuration changes needed
3. Help you verify the fix works in your environment

Please reply with the requested information at your earliest convenience, and I'll follow up with a detailed solution.

Thank you for your patience.

Best regards,
[Your Name]

---

## Optional: Additional Diagnostic Commands

If you'd like to provide more detailed information, these additional commands can be helpful:

### Check Monitor Container Network (requires quick action)
```bash
# Trigger a monitor run in New Relic UI, then immediately run:
docker ps -a | grep -i synthetics

# Then inspect the most recent monitor container:
docker inspect [MONITOR_CONTAINER_ID] | grep -A 10 Networks
```

### Check Docker Network List
```bash
docker network ls
```

### Check SJM Logs
```bash
# Replace with your actual SJM container name:
docker logs --tail 50 YOUR_SJM_CONTAINER_NAME
```

**Example:**
```bash
docker logs --tail 50 synthetics-job-manager
```

Any additional information you can provide will help speed up the diagnosis.

---

**Note:** In all commands above, replace `YOUR_SJM_CONTAINER_NAME` with your actual Synthetics Job Manager container name. You can find it by running `docker ps | grep synthetics`.
