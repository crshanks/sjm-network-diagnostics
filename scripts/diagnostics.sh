#!/bin/bash
################################################################################
# New Relic Synthetics Job Manager - Diagnostic Script
#
# This script collects diagnostic information about the SJM environment,
# network connectivity, and Docker configuration to help troubleshoot
# TCP port check issues.
#
# Usage: ./sjm-diagnostics.sh [output_file]
################################################################################

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Configuration
SJM_CONTAINER="synthetics-job-manager"
OUTPUT_FILE="${1:-sjm-diagnostics-$(date +%Y%m%d-%H%M%S).log}"

# Helper functions
print_header() {
    echo ""
    echo "============================================================"
    echo "$1"
    echo "============================================================"
}

print_subheader() {
    echo ""
    echo "--- $1 ---"
}

check_command() {
    if ! command -v "$1" &> /dev/null; then
        echo -e "${RED}✗ $1 not found${NC}"
        return 1
    else
        echo -e "${GREEN}✓ $1 found${NC}"
        return 0
    fi
}

run_command() {
    local description="$1"
    shift
    echo ""
    echo -e "${BLUE}Running: $description${NC}"
    echo "Command: $*"
    echo "---"
    if "$@" 2>&1; then
        echo -e "${GREEN}✓ Success${NC}"
    else
        echo -e "${RED}✗ Failed (exit code: $?)${NC}"
    fi
}

# Start diagnostics
{
    echo "################################################################################"
    echo "# New Relic Synthetics Job Manager Diagnostics"
    echo "# Generated: $(date)"
    echo "################################################################################"

    print_header "1. SYSTEM INFORMATION"
    echo "Hostname: $(hostname)"
    echo "OS: $(uname -s)"
    echo "Kernel: $(uname -r)"
    echo "Architecture: $(uname -m)"

    if [[ "$OSTYPE" == "darwin"* ]]; then
        echo "macOS Version: $(sw_vers -productVersion)"
    fi

    print_header "2. DOCKER ENVIRONMENT"

    print_subheader "2.1 Docker Version"
    run_command "Docker version" docker version

    print_subheader "2.2 Docker Info"
    run_command "Docker info" docker info

    print_subheader "2.3 Docker API Version"
    echo "Client API Version: $(docker version --format '{{.Client.APIVersion}}')"
    echo "Server API Version: $(docker version --format '{{.Server.APIVersion}}')"

    print_header "3. SYNTHETICS JOB MANAGER STATUS"

    print_subheader "3.1 Container Status"
    if docker ps -a --filter "name=${SJM_CONTAINER}" --format "table {{.Names}}\t{{.Status}}\t{{.Image}}" | grep -q "${SJM_CONTAINER}"; then
        echo -e "${GREEN}✓ SJM container found${NC}"
        docker ps -a --filter "name=${SJM_CONTAINER}" --format "table {{.Names}}\t{{.Status}}\t{{.Image}}\t{{.Ports}}"
    else
        echo -e "${RED}✗ SJM container not found${NC}"
    fi

    print_subheader "3.2 Container Details"
    if docker ps --filter "name=${SJM_CONTAINER}" --format "{{.Names}}" | grep -q "${SJM_CONTAINER}"; then
        run_command "SJM container inspection" docker inspect "${SJM_CONTAINER}"
    else
        echo "Container is not running - skipping inspection"
    fi

    print_subheader "3.3 SJM Logs (Last 100 lines)"
    if docker ps -a --filter "name=${SJM_CONTAINER}" --format "{{.Names}}" | grep -q "${SJM_CONTAINER}"; then
        run_command "SJM container logs" docker logs --tail 100 -t "${SJM_CONTAINER}"
    else
        echo "Container not found - skipping logs"
    fi

    print_header "4. DOCKER NETWORKING"

    print_subheader "4.1 Docker Networks"
    run_command "List Docker networks" docker network ls

    print_subheader "4.2 Bridge Network Details"
    run_command "Bridge network inspection" docker network inspect bridge

    print_subheader "4.3 Custom Networks"
    if docker network ls --format "{{.Name}}" | grep -q "synthetics-network"; then
        run_command "Synthetics network inspection" docker network inspect synthetics-network
    else
        echo "synthetics-network not found"
    fi

    print_subheader "4.4 SJM Network Configuration"
    if docker ps --filter "name=${SJM_CONTAINER}" --format "{{.Names}}" | grep -q "${SJM_CONTAINER}"; then
        run_command "SJM network settings" docker inspect "${SJM_CONTAINER}" --format '{{json .NetworkSettings}}' | python3 -m json.tool
    else
        echo "Container not running - skipping network config"
    fi

    print_header "5. DOCKER SOCKET ACCESS"

    print_subheader "5.1 Host Docker Socket"
    echo "Docker socket on host:"
    ls -la /var/run/docker.sock || echo "Socket not found or not accessible"

    print_subheader "5.2 Docker Socket in SJM Container"
    if docker ps --filter "name=${SJM_CONTAINER}" --format "{{.Names}}" | grep -q "${SJM_CONTAINER}"; then
        run_command "Check docker socket in container" docker exec "${SJM_CONTAINER}" ls -la /var/run/docker.sock
        run_command "Test docker access from container" docker exec "${SJM_CONTAINER}" docker ps
    else
        echo "Container not running - skipping socket check"
    fi

    print_header "6. MONITOR CONTAINERS"

    print_subheader "6.1 Running Monitor Containers"
    echo "Monitor containers (current):"
    docker ps --filter "label=synthetics" --format "table {{.Names}}\t{{.Status}}\t{{.Image}}" || echo "No monitor containers found"

    print_subheader "6.2 Recent Monitor Containers (including stopped)"
    echo "Recent monitor containers:"
    docker ps -a --filter "label=synthetics" --format "table {{.Names}}\t{{.Status}}\t{{.Image}}" --last 10 || echo "No monitor containers found"

    print_subheader "6.3 Monitor Container Logs (Most Recent)"
    LATEST_MONITOR=$(docker ps -a --filter "label=synthetics" --format "{{.Names}}" --last 1)
    if [ -n "$LATEST_MONITOR" ]; then
        echo "Latest monitor container: $LATEST_MONITOR"
        run_command "Monitor container logs" docker logs --tail 50 "$LATEST_MONITOR"
    else
        echo "No monitor containers found"
    fi

    print_header "7. CONNECTIVITY TESTS"

    print_subheader "7.1 Host Network Tests"
    echo "Testing from host machine:"

    echo "DNS Resolution:"
    run_command "Resolve google.com" nslookup google.com || run_command "Resolve with host" host google.com

    echo "External Connectivity:"
    run_command "Ping 8.8.8.8" ping -c 3 8.8.8.8 || echo "Ping failed (may be blocked)"

    echo "TCP Connection to Public Service:"
    run_command "Test HTTPS to google.com" nc -zv -w 5 google.com 443 || echo "netcat not available or connection failed"

    print_subheader "7.2 Container Network Tests"
    if docker ps --filter "name=${SJM_CONTAINER}" --format "{{.Names}}" | grep -q "${SJM_CONTAINER}"; then
        echo "Testing from SJM container:"

        run_command "Ping from container" docker exec "${SJM_CONTAINER}" ping -c 3 8.8.8.8 || echo "Ping not available in container"

        run_command "DNS from container" docker exec "${SJM_CONTAINER}" nslookup google.com || echo "nslookup not available in container"

        run_command "Test connection from container" docker exec "${SJM_CONTAINER}" nc -zv -w 5 google.com 443 || echo "netcat not available in container"

        # Test internal connectivity
        if docker ps --filter "name=tcp-test-server" --format "{{.Names}}" | grep -q "tcp-test-server"; then
            echo "Testing internal container connectivity:"
            run_command "Connect to test server" docker exec "${SJM_CONTAINER}" nc -zv -w 5 tcp-test-server 9999 || echo "Cannot connect to test server"
        fi
    else
        echo "SJM container not running - skipping container tests"
    fi

    print_header "8. TEST SERVERS STATUS"

    print_subheader "8.1 TCP Test Server"
    if docker ps --filter "name=tcp-test-server" --format "{{.Names}}" | grep -q "tcp-test-server"; then
        echo -e "${GREEN}✓ TCP test server is running${NC}"
        docker ps --filter "name=tcp-test-server" --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}"
        echo ""
        echo "Recent logs:"
        docker logs --tail 20 tcp-test-server
    else
        echo -e "${YELLOW}⚠ TCP test server not running${NC}"
    fi

    print_subheader "8.2 HTTP Test Server"
    if docker ps --filter "name=http-test-server" --format "{{.Names}}" | grep -q "http-test-server"; then
        echo -e "${GREEN}✓ HTTP test server is running${NC}"
        docker ps --filter "name=http-test-server" --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}"
    else
        echo -e "${YELLOW}⚠ HTTP test server not running${NC}"
    fi

    print_header "9. ENVIRONMENT VARIABLES"

    print_subheader "9.1 SJM Environment Variables"
    if docker ps --filter "name=${SJM_CONTAINER}" --format "{{.Names}}" | grep -q "${SJM_CONTAINER}"; then
        echo "Configured environment variables (sensitive values masked):"
        docker inspect "${SJM_CONTAINER}" --format '{{range .Config.Env}}{{println .}}{{end}}' | sed 's/PRIVATE_LOCATION_KEY=.*/PRIVATE_LOCATION_KEY=***MASKED***/g' | sed 's/PROXY_AUTH=.*/PROXY_AUTH=***MASKED***/g'
    else
        echo "Container not running - skipping environment check"
    fi

    print_header "10. DOCKER COMPOSE STATUS"

    if [ -f "config/docker-compose.yml" ]; then
        echo -e "${GREEN}✓ config/docker-compose.yml found${NC}"
        print_subheader "10.1 Compose Services"
        if command -v docker-compose &> /dev/null; then
            run_command "Docker Compose status" docker-compose -f config/docker-compose.yml ps
        elif docker compose version &> /dev/null; then
            run_command "Docker Compose status" docker compose -f config/docker-compose.yml ps
        else
            echo "Docker Compose not available"
        fi
    else
        echo -e "${YELLOW}⚠ config/docker-compose.yml not found${NC}"
    fi

    print_header "11. RECENT DOCKER EVENTS"
    echo "Recent Docker events related to synthetics:"
    docker events --since 1h --until 0s --filter "container=${SJM_CONTAINER}" 2>/dev/null || echo "No recent events or events log not available"

    print_header "DIAGNOSTICS COMPLETE"
    echo "Report generated: $(date)"
    echo "Output saved to: ${OUTPUT_FILE}"

} 2>&1 | tee "$OUTPUT_FILE"

echo ""
echo -e "${GREEN}✓ Diagnostics complete!${NC}"
echo -e "Results saved to: ${BLUE}${OUTPUT_FILE}${NC}"
echo ""
echo "Next steps:"
echo "1. Review the diagnostics output for errors or warnings"
echo "2. Check SJM logs for connection issues"
echo "3. Verify test servers are running and accessible"
echo "4. Test connectivity from SJM container to target hosts"
echo ""
echo "For more information, see TROUBLESHOOTING.md"
