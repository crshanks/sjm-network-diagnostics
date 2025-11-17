# Getting Started with SJM Network Diagnostics

This guide will help you set up the diagnostic environment and get started troubleshooting network connectivity issues with New Relic Synthetics Job Manager.

## Prerequisites

### Required Software
- **Docker** (version 20.10+) or **Rancher Desktop**
  - For Mac: [Rancher Desktop](https://rancherdesktop.io/) recommended
  - For Linux/Windows: Docker Engine or Docker Desktop
- **Git** for cloning the repository
- **curl** for API operations (optional, for private location creation)
- **jq** for JSON parsing (optional but recommended)

### Required Access
- New Relic account with Synthetics access
- Ability to create private locations in New Relic
- User API Key (for automated private location creation)

### System Requirements
- **RAM:** 4GB minimum, 8GB recommended
- **Disk:** 2GB free space
- **Network:** Internet access for pulling Docker images
- **OS:** macOS, Linux, or Windows with WSL2

## Step 1: Clone the Repository

```bash
git clone <repository-url>
cd sjm-network-diagnostics
```

## Step 2: Create a Private Location

You have two options for creating a private location:

### Option A: Automated Script (Recommended)

```bash
# Run the interactive creation script
./scripts/create-private-location.sh
```

The script will:
1. Prompt for your User API Key
2. Prompt for account ID and location name
3. Create the private location via New Relic API
4. Display the generated PRIVATE_LOCATION_KEY
5. Optionally update your `config/sjm.env` file automatically

### Option B: Manual via New Relic UI

1. Log into [New Relic One](https://one.newrelic.com/)
2. Navigate to **Synthetics → Private Locations**
3. Click **Create private location**
4. Configure:
   - **Name:** `SJM Test Environment` (or your preferred name)
   - **Description:** Testing environment for network diagnostics
   - **Verified script execution:** Optional (enable if you plan to use custom modules)
5. Click **Generate key**
6. Copy the PRIVATE_LOCATION_KEY (starts with `NRPL-`)

## Step 3: Configure Environment

```bash
# Copy the template
cp config/sjm.env.template config/sjm.env

# Edit the configuration
nano config/sjm.env
# or
vim config/sjm.env
```

### Required Configuration

Edit `config/sjm.env` and set:

```bash
# REQUIRED: Your private location key from Step 2
PRIVATE_LOCATION_KEY=NRPL-your-actual-key-here

# REQUIRED: Docker API version (usually 1.40 or 1.41)
DOCKER_API_VERSION=1.40

# REQUIRED: Docker socket
DOCKER_HOST=unix:///var/run/docker.sock
```

### Optional Configuration

```bash
# OPTIONAL: User API Key for VSE (Verified Script Execution)
MINION_USER_DEFINED_NEW_RELIC_API_KEY=NRAK-your-user-api-key

# OPTIONAL: Logging level (DEBUG for verbose output)
MINION_LOG_LEVEL=INFO

# OPTIONAL: Network mode (for testing - see network isolation guide)
MINION_DOCKER_RUNNER_APPARMOR=unconfined
MINION_DOCKER_RUNNER_NETWORK_MODE=synthetics-network
```

## Step 4: Verify Docker Setup

```bash
# Check Docker is running
docker version

# Check Docker Compose is available
docker-compose --version

# Test Docker connectivity
docker run --rm hello-world
```

### For Rancher Desktop Users

1. Open Rancher Desktop
2. Go to **Preferences**
3. Select **dockerd (moby)** as the container runtime
4. Apply and restart if needed

### For Apple Silicon Macs

SJM only supports AMD64 architecture. On Apple Silicon:
- You'll see a platform warning - **this is normal**
- Docker will run SJM via Rosetta emulation
- Performance will be slightly slower but fully functional

## Step 5: Start the Test Environment

```bash
# Create the newrelic-synthetics network (required for first-time setup)
docker network create newrelic-synthetics

# Start all services
docker-compose -f config/docker-compose.yml up -d

# Verify services are running
docker-compose -f config/docker-compose.yml ps
```

**Why create the network manually?**
- SJM normally creates the `newrelic-synthetics` network on first startup
- Our test servers need to connect to this network at startup time
- Creating it manually ensures it exists before docker-compose starts the services
- On subsequent runs, you can skip the network creation (it will already exist)

Expected output:
```
NAME                     STATUS          PORTS
synthetics-job-manager   Up 30 seconds   8080-8082/tcp
tcp-test-server          Up 30 seconds   0.0.0.0:9999->9999/tcp
http-test-server         Up 30 seconds   0.0.0.0:8080->80/tcp
```

## Step 6: Verify SJM is Running

```bash
# Check SJM logs
docker logs synthetics-job-manager

# Look for these key messages:
# ✓ "Connected to New Relic"
# ✓ "Private location registered successfully"
# ✓ "Started oejs.Server"
```

### Troubleshooting SJM Startup

**Issue: "license_key is empty"**
- This is about the optional APM agent monitoring SJM itself
- Not critical - SJM will still function correctly
- Can be safely ignored

**Issue: Platform warning on Apple Silicon**
- Expected behavior
- SJM runs via emulation
- No action needed

**Issue: "Cannot connect to Docker daemon"**
- Verify Docker is running: `docker ps`
- Check DOCKER_HOST in config/sjm.env
- Ensure Docker socket is accessible

## Step 7: Test Network Connectivity

### Test 1: Internal Connectivity
```bash
# Find your SJM container name
docker ps | grep synthetics

# Test connectivity to test servers
docker exec synthetics-job-manager curl -v telnet://tcp-test-server:9999 --max-time 5
docker exec synthetics-job-manager curl -v http://http-test-server --max-time 5
```

**Expected:** Should connect successfully

### Test 2: External Connectivity
```bash
# Test internet access
docker exec synthetics-job-manager curl -v https://google.com --max-time 5
```

**Expected:** Should connect successfully

### Test 3: DNS Resolution
```bash
# Test internal DNS
docker exec synthetics-job-manager nslookup tcp-test-server

# Test external DNS
docker exec synthetics-job-manager nslookup google.com
```

**Expected:** Should resolve both internal and external hostnames

## Step 8: Create Your First Monitor

### Via New Relic UI

1. Log into New Relic One
2. Navigate to **Synthetics → Monitors**
3. Click **Create monitor**
4. Select **Scripted API**
5. Configure:
   - **Name:** "Test - TCP Port Check"
   - **Period:** 1 minute (for testing)
   - **Locations:** Select your private location
6. Paste the contents of `monitors/comprehensive/network-validation.js`
7. Click **Validate** then **Save monitor**

### What This Monitor Tests

The comprehensive validation monitor tests:
- ✅ Internal TCP Server (tcp-test-server:9999)
- ✅ Internal HTTP Server (http-test-server:80)
- ✅ External HTTPS (google.com:443)
- ✅ External DNS (1.1.1.1:53)

And provides automatic diagnosis of network configuration issues.

## Step 9: Verify Monitor Execution

### In New Relic UI

1. Go to your monitor
2. Wait 1-2 minutes for first execution
3. Check the **Results** tab
4. Look for success or failure

### Via Docker

```bash
# Watch for monitor containers
watch -n 2 'docker ps -a | grep -E "synthetics|CONTAINER"'

# Check monitor logs (run this immediately after a monitor execution)
docker logs $(docker ps -a --filter "label=com.newrelic.synthetics" --format "{{.Names}}" --last 1)
```

## Expected Results

### If Everything Works ✅

**Monitor output should show:**
```
✓ PASS [CRITICAL] Internal TCP Server: tcp-test-server:9999 - 17ms
✓ PASS [CRITICAL] Internal HTTP Server: http-test-server:80 - 3ms
✓ PASS [CRITICAL] External HTTPS (Google): google.com:443 - 24ms
✓ PASS [NON-CRITICAL] External DNS (Cloudflare): 1.1.1.1:53 - 21ms

✓ ALL TESTS PASSED
Network configuration is correct!
```

### If Network Isolation Issue Exists ❌

**Monitor output will show:**
```
✗ FAIL [CRITICAL] Internal TCP Server: tcp-test-server:9999 - ENOTFOUND
✗ FAIL [CRITICAL] Internal HTTP Server: http-test-server:80 - ENOTFOUND
✓ PASS [CRITICAL] External HTTPS (Google): google.com:443 - 24ms
✓ PASS [NON-CRITICAL] External DNS (Cloudflare): 1.1.1.1:53 - 21ms

⚠️ INTERNAL TESTS FAILED, EXTERNAL PASSED
Diagnosis: Monitor containers not on correct Docker network
```

**This means:** You've successfully reproduced the network isolation issue! Proceed to the [Diagnostic Guide](02-DIAGNOSTIC-GUIDE.md) to fix it.

## Step 10: Run Comprehensive Diagnostics

```bash
# Run the diagnostic script
./scripts/diagnostics.sh

# Output will be saved to: sjm-diagnostics-YYYYMMDD-HHMMSS.log
```

The diagnostic script checks:
- System information and Docker version
- Docker network configuration
- SJM container status and logs
- Network connectivity (internal and external)
- DNS resolution
- Monitor container status

## Quick Reference Commands

```bash
# Start environment
docker-compose -f config/docker-compose.yml up -d

# Stop environment
docker-compose -f config/docker-compose.yml down

# View logs
docker logs synthetics-job-manager
docker logs tcp-test-server
docker logs http-test-server

# Restart SJM (after config changes)
docker restart synthetics-job-manager

# Check service status
docker-compose -f config/docker-compose.yml ps

# Run diagnostics
./scripts/diagnostics.sh
```

## Next Steps

Now that your environment is set up:

1. **If monitors are passing:** Great! You have a working baseline.
   - Proceed to [Common Issues](03-COMMON-ISSUES.md) to learn about typical problems

2. **If monitors are failing with ENOTFOUND:** Perfect! You've reproduced the issue.
   - Proceed to [Diagnostic Guide](02-DIAGNOSTIC-GUIDE.md) for step-by-step resolution

3. **Want to understand the technical details?**
   - Read [Network Isolation Deep Dive](04-NETWORK-ISOLATION.md)

4. **Working with Kubernetes or Swarm?**
   - See [Advanced Scenarios](05-ADVANCED-SCENARIOS.md)

## Troubleshooting Setup Issues

### Docker Compose File Not Found
```bash
# Make sure you're using the correct path
docker-compose -f config/docker-compose.yml up -d
```

### Permission Denied on Scripts
```bash
# Make scripts executable
chmod +x scripts/*.sh
```

### Port Conflicts
If ports 8080 or 9999 are already in use:
```bash
# Edit config/docker-compose.yml and change the host ports:
ports:
  - "8081:80"  # Changed from 8080:80
  - "9998:9999"  # Changed from 9999:9999
```

### Can't Pull Docker Images
```bash
# Check internet connectivity
ping 8.8.8.8

# Try pulling images manually
docker pull newrelic/synthetics-job-manager:latest
docker pull nginx:alpine
```

### Network Already Exists Error
If you see "network with name newrelic-synthetics already exists", this is fine:
```bash
# Skip the network creation step, or remove and recreate it
docker network rm newrelic-synthetics
docker network create newrelic-synthetics
```

## Cleanup and Teardown

### Complete Teardown (Start Fresh)
To completely remove the test environment:

```bash
# Option 1: Automated with script
./scripts/delete-private-location.sh
# - Lists your private locations
# - Deletes selected location from New Relic
# - Optionally stops containers and removes networks

# Option 2: Manual cleanup
docker-compose -f config/docker-compose.yml down
docker network rm newrelic-synthetics synthetics-network
rm config/sjm.env  # Optional: remove config file
```

### Partial Stop (Keep Config)
To stop services but keep configuration:

```bash
# Stop services (can restart later)
docker-compose -f config/docker-compose.yml stop

# Or remove containers but keep private location
docker-compose -f config/docker-compose.yml down
```

**Security Note:** The deletion script requires your New Relic User API Key (different from PRIVATE_LOCATION_KEY). For security, this is not stored in files and must be entered manually each time.

## Support

- **Documentation:** See other guides in [docs/](../docs/)
- **Issues:** Check [TROUBLESHOOTING](../TROUBLESHOOTING.md) if it still exists or [Common Issues](03-COMMON-ISSUES.md)
- **Questions:** Open an issue in the repository

---

**Next:** [Diagnostic Guide →](02-DIAGNOSTIC-GUIDE.md)
