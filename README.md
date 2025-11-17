# New Relic Synthetics Job Manager - Network Diagnostics Toolkit

> A comprehensive diagnostic toolkit for troubleshooting network connectivity issues with New Relic Synthetics Job Manager in Docker environments

[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](https://opensource.org/licenses/MIT)

---

## 🎯 Purpose

This toolkit helps diagnose and resolve the **#1 cause** of TCP timeout and connection failures when using New Relic Synthetics Job Manager (SJM) to monitor services in Docker environments: **network isolation between monitor containers and target services**.

## 🔍 The Problem

When you deploy SJM in Docker and try to monitor services:
- ✅ Connectivity from the Docker host works
- ✅ Connectivity from the SJM container works
- ❌ **Monitor executions timeout or fail with ENOTFOUND errors**

**Why?** Monitor containers run on an isolated `newrelic-synthetics` network and cannot access services on custom Docker networks.

## ✨ The Solution

**Services being monitored must be connected to the `newrelic-synthetics` network that SJM creates.**

```bash
# Quick fix for running containers:
docker network connect newrelic-synthetics your-service-container

# Or in docker-compose.yml:
services:
  your-service:
    networks:
      - your-custom-network
      - newrelic-synthetics  # Add this

networks:
  newrelic-synthetics:
    external: true
```

## 🚀 Quick Start

### Prerequisites

- Docker or Rancher Desktop
- New Relic account with Synthetics access
- Private location key from New Relic

### 1. Clone and Configure

```bash
git clone <repository-url>
cd sjm-network-diagnostics

# Copy and configure environment
cp config/sjm.env.template config/sjm.env
# Edit config/sjm.env and add your PRIVATE_LOCATION_KEY
```

### 2. Start Test Environment

```bash
# Create the newrelic-synthetics network (required before first start)
docker network create newrelic-synthetics

# Start SJM and test servers
docker-compose -f config/docker-compose.yml up -d

# Verify services are running
docker-compose -f config/docker-compose.yml ps
```

**Note:** The `newrelic-synthetics` network must exist before starting services. SJM normally creates this network, but since our test servers need to connect to it at startup, we create it manually first.

### 3. Run Diagnostics

```bash
# Run comprehensive diagnostic script
./scripts/diagnostics.sh

# Output saved to: sjm-diagnostics-YYYYMMDD-HHMMSS.log
```

### 4. Test with Monitors

1. Create a monitor in New Relic UI (Synthetics → Create monitor → Scripted API)
2. Use `monitors/comprehensive/network-validation.js` for comprehensive testing
3. Or use `monitors/basic/tcp-check-monitor.js` for simple TCP checks
4. Select your private location and save

## 📁 What's Included

```
sjm-network-diagnostics/
├── docs/                                    # Comprehensive guides
│   ├── 01-GETTING-STARTED.md               # Setup and initial configuration
│   ├── 02-DIAGNOSTIC-GUIDE.md              # Step-by-step diagnosis workflow
│   ├── 03-COMMON-ISSUES.md                 # Solutions for typical problems
│   ├── 04-NETWORK-ISOLATION.md             # Deep dive on network isolation
│   └── 05-ADVANCED-SCENARIOS.md            # Kubernetes, Swarm, etc.
├── monitors/                                # Ready-to-use monitor scripts
│   ├── basic/                              # Simple single-target monitors
│   ├── advanced/                           # Multi-target and diagnostic monitors
│   └── comprehensive/                      # Full network validation
├── scripts/                                 # Automation tools
│   ├── create-private-location.sh          # Automated private location creation
│   ├── delete-private-location.sh          # Delete private locations (for cleanup/testing)
│   ├── setup.sh                            # Environment setup
│   └── diagnostics.sh                      # Comprehensive diagnostic tool
├── config/                                  # Configuration files
│   ├── docker-compose.yml                  # Test environment
│   ├── sjm.env.template                    # SJM configuration template
│   └── ...                                 # Test server configs
├── templates/                               # Email templates for customer support
└── test-servers/                            # Test server implementations
```

## 📚 Documentation

### Start Here
1. **[Getting Started](docs/01-GETTING-STARTED.md)** - Initial setup and configuration
2. **[Diagnostic Guide](docs/02-DIAGNOSTIC-GUIDE.md)** - Step-by-step troubleshooting workflow
3. **[Common Issues](docs/03-COMMON-ISSUES.md)** - Quick solutions for typical problems

### Deep Dives
4. **[Network Isolation Deep Dive](docs/04-NETWORK-ISOLATION.md)** - Technical details and testing
5. **[Advanced Scenarios](docs/05-ADVANCED-SCENARIOS.md)** - Kubernetes, Swarm, special cases

## 🔧 Monitor Scripts

### Basic Monitors
- `monitors/basic/tcp-check-monitor.js` - Simple TCP port check

### Advanced Monitors
- `monitors/advanced/tcp-multi-target.js` - Check multiple targets in one monitor
- `monitors/advanced/tcp-external-diagnostics.js` - External service checks with DNS diagnostics

### Comprehensive Testing (Recommended)
- `monitors/comprehensive/network-validation.js` - **Tests both internal AND external connectivity**
  - Validates network configuration is correct
  - Verifies internal Docker services are accessible
  - Confirms external internet access still works
  - Provides automatic network diagnosis

**Use the comprehensive monitor first** to validate your complete network setup!

## 🎓 Key Findings

### Finding #1: MINION_DOCKER_RUNNER_NETWORK_MODE Does Not Work

**Tested and confirmed:** Setting `MINION_DOCKER_RUNNER_NETWORK_MODE=your-network` does **NOT** override SJM's default behavior. Monitor containers always use the `newrelic-synthetics` network regardless of this environment variable.

**The correct approach:** Connect services to the `newrelic-synthetics` network, not try to configure SJM to use custom networks.

### Finding #2: Two Network Approaches

**Approach A: Connect Services to newrelic-synthetics** ✅
```yaml
services:
  your-service:
    networks:
      - your-custom-network
      - newrelic-synthetics

networks:
  newrelic-synthetics:
    external: true
```

**Approach B: Set MINION_DOCKER_RUNNER_NETWORK_MODE** ❌
```bash
# This does NOT work as expected
MINION_DOCKER_RUNNER_NETWORK_MODE=your-network
```

## 🛠️ Diagnostic Tools

### Automated Diagnostics
```bash
./scripts/diagnostics.sh
```

Checks:
- System and Docker configuration
- SJM status and logs
- Network connectivity (internal and external)
- Monitor container status
- DNS resolution

### Manual Diagnostics

**Test from SJM container:**
```bash
# Find your SJM container
docker ps | grep synthetics

# Test TCP connectivity
docker exec YOUR_SJM_CONTAINER curl -v telnet://target-host:port --max-time 5

# Test DNS resolution
docker exec YOUR_SJM_CONTAINER nslookup target-host
```

**Check network configuration:**
```bash
# List Docker networks
docker network ls

# Check service networks
docker inspect your-service | grep -A 10 Networks

# Check SJM networks
docker inspect YOUR_SJM_CONTAINER | grep -A 10 Networks
```

## 📊 Test Results

### Before Fix
```
Monitor: tcp-check-monitor.js
Target: tcp-test-server:9999
Result: ✗ ENOTFOUND - getaddrinfo ENOTFOUND tcp-test-server
```

### After Fix
```
Comprehensive Test Results:
✓ Internal TCP Server (tcp-test-server:9999) - 17ms
✓ Internal HTTP Server (http-test-server:80) - 3ms
✓ External HTTPS (google.com:443) - 24ms
✓ External DNS (1.1.1.1:53) - 21ms

Network configuration is correct!
```

## 🤝 Use Cases

- **Support Engineers:** Diagnose customer timeout issues quickly
- **DevOps Teams:** Validate SJM network configuration
- **Solution Architects:** Design proper network topology for monitoring
- **Developers:** Test synthetic monitors in local Docker environment
- **QA Teams:** Reproduce and verify network-related bugs

## 🎯 Common Scenarios

### Scenario 1: Docker Compose Services
**Problem:** Cannot monitor services defined in docker-compose.yml
**Solution:** [Network Isolation Guide](docs/04-NETWORK-ISOLATION.md#docker-compose)

### Scenario 2: Kubernetes Services
**Problem:** Cannot monitor services in different namespace
**Solution:** [Advanced Scenarios](docs/05-ADVANCED-SCENARIOS.md#kubernetes)

### Scenario 3: External Services
**Problem:** Can monitor external but not internal services
**Solution:** [Common Issues - Mixed Connectivity](docs/03-COMMON-ISSUES.md#mixed-connectivity)

### Scenario 4: Multiple SJM Instances
**Problem:** Need separate monitoring for internal vs external
**Solution:** [Advanced Scenarios](docs/05-ADVANCED-SCENARIOS.md#multiple-instances)

## 🔐 Security Considerations

**Q: Does connecting services to newrelic-synthetics expose them?**
**A:** No. The network is local to your Docker host and only allows monitor containers to access services (which is the intended behavior).

**Q: Can I limit which services monitors can access?**
**A:** Yes. Only connect specific services to the newrelic-synthetics network. Use Docker network policies for fine-grained control.

## 📧 Support Templates

For customer support scenarios, use the email templates in `templates/`:
- `diagnostic-request-email.md` - Request diagnostic information from customers
- `solution-network-isolation.md` - Provide network isolation solution

## 🐛 Troubleshooting

### Issue: Monitor still failing after network fix
**Check:**
1. Service actually on newrelic-synthetics network: `docker inspect service | grep Networks`
2. Service is listening: `docker exec service netstat -tlnp`
3. Hostname matches container name exactly
4. No typos in port number

### Issue: External connectivity lost after fix
**Cause:** Your Docker network may not have internet gateway
**Solution:** See [Common Issues - External Access](docs/03-COMMON-ISSUES.md#external-access)

### Issue: Works in test but not production
**Check:**
1. Network names match (case-sensitive)
2. Docker network drivers are compatible
3. Firewall rules allow container traffic

## 🧹 Cleanup and Teardown

### Complete Environment Teardown

To completely tear down the test environment and start fresh:

```bash
# Option 1: Use the automated deletion script
./scripts/delete-private-location.sh
# This will:
# - List your private locations
# - Delete the selected location from New Relic
# - Optionally stop containers and remove networks

# Option 2: Manual teardown
# Stop and remove containers
docker-compose -f config/docker-compose.yml down

# Remove Docker networks
docker network rm newrelic-synthetics
docker network rm synthetics-network

# Remove config file (optional)
rm config/sjm.env
```

### Partial Cleanup

```bash
# Just stop services (can restart later)
docker-compose -f config/docker-compose.yml stop

# Stop and remove containers (keeps private location)
docker-compose -f config/docker-compose.yml down
```

**Note:** The deletion script requires manual entry of your New Relic User API Key for security. This is different from the PRIVATE_LOCATION_KEY used by SJM.

## 📝 Contributing

Contributions welcome! See [CONTRIBUTING.md](CONTRIBUTING.md) for guidelines.

## 📄 License

MIT License - See [LICENSE](LICENSE)

## 🔗 Resources

- [New Relic Synthetics Documentation](https://docs.newrelic.com/docs/synthetics/)
- [Private Locations Overview](https://docs.newrelic.com/docs/synthetics/synthetic-monitoring/private-locations/)
- [Synthetics Job Manager Configuration](https://docs.newrelic.com/docs/synthetics/synthetic-monitoring/private-locations/job-manager-configuration/)
- [Docker Networking Guide](https://docs.docker.com/network/)

## 🙏 Acknowledgments

This toolkit was developed through extensive testing and diagnosis of real-world customer issues with SJM network connectivity.

---

**Need help?** Check the [documentation](docs/) or open an issue.

**Found this useful?** Star the repository and share with your team!
