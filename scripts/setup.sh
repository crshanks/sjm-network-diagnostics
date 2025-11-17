#!/bin/bash
################################################################################
# New Relic Synthetics Job Manager - Setup Script
#
# This script helps you set up the test environment quickly.
#
# Usage: ./setup.sh
################################################################################

set -e

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

echo "================================================================================"
echo "New Relic Synthetics Job Manager - Test Environment Setup"
echo "================================================================================"
echo ""

# Check if running on macOS
if [[ "$OSTYPE" != "darwin"* ]]; then
    echo -e "${YELLOW}⚠ Warning: This script is designed for macOS${NC}"
    echo "It may work on other platforms but has not been tested."
    read -p "Continue anyway? (y/n) " -n 1 -r
    echo
    if [[ ! $REPLY =~ ^[Yy]$ ]]; then
        exit 1
    fi
fi

# Check if Docker is installed
echo "Checking prerequisites..."
if ! command -v docker &> /dev/null; then
    echo -e "${RED}✗ Docker not found${NC}"
    echo "Please install Rancher Desktop or Docker Desktop first."
    echo "Rancher Desktop: https://rancherdesktop.io/"
    exit 1
else
    echo -e "${GREEN}✓ Docker found${NC}"
    echo "  Version: $(docker --version)"
fi

# Check if Docker is running
if ! docker ps &> /dev/null; then
    echo -e "${RED}✗ Docker is not running${NC}"
    echo "Please start Rancher Desktop or Docker Desktop."
    exit 1
else
    echo -e "${GREEN}✓ Docker is running${NC}"
fi

# Check Docker runtime
DOCKER_RUNTIME=$(docker info --format '{{.DriverStatus}}' 2>/dev/null | grep -i runtime || echo "unknown")
echo "  Runtime: $DOCKER_RUNTIME"

echo ""

# Check if sjm.env exists
if [ -f "config/sjm.env" ]; then
    echo -e "${GREEN}✓ config/sjm.env file found${NC}"

    # Check if PRIVATE_LOCATION_KEY is set
    if grep -q "PRIVATE_LOCATION_KEY=your_private_location_key_here" config/sjm.env; then
        echo -e "${YELLOW}⚠ Warning: config/sjm.env still has placeholder values${NC}"
        echo ""
        echo "You need to update config/sjm.env with your actual New Relic private location key."
        echo ""
        echo "Steps to get your private location key:"
        echo "1. Log into New Relic One"
        echo "2. Go to Synthetics → Private Locations"
        echo "3. Create a new private location (or select existing)"
        echo "4. Copy the private location key"
        echo ""
        read -p "Do you want to edit config/sjm.env now? (y/n) " -n 1 -r
        echo
        if [[ $REPLY =~ ^[Yy]$ ]]; then
            ${EDITOR:-nano} config/sjm.env
        else
            echo "Please edit config/sjm.env manually before starting the environment."
            echo "Command: nano config/sjm.env"
            exit 1
        fi
    else
        echo -e "${GREEN}✓ PRIVATE_LOCATION_KEY appears to be configured${NC}"
    fi
else
    echo -e "${YELLOW}⚠ config/sjm.env not found${NC}"

    if [ ! -f "config/sjm.env.template" ]; then
        echo -e "${RED}✗ config/sjm.env.template not found${NC}"
        echo "Cannot create config/sjm.env file."
        exit 1
    fi

    echo "Creating config/sjm.env from template..."
    cp config/sjm.env.template config/sjm.env
    echo -e "${GREEN}✓ Created config/sjm.env${NC}"
    echo ""
    echo "You need to edit config/sjm.env and add your New Relic private location key."
    echo ""
    read -p "Do you want to edit config/sjm.env now? (y/n) " -n 1 -r
    echo
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        ${EDITOR:-nano} config/sjm.env
    else
        echo "Please edit config/sjm.env before continuing."
        echo "Command: nano config/sjm.env"
        exit 1
    fi
fi

echo ""
echo "================================================================================"
echo "Ready to start the environment"
echo "================================================================================"
echo ""
echo "This will:"
echo "  1. Pull the New Relic Synthetics Job Manager image"
echo "  2. Build the TCP test server image"
echo "  3. Start all services (SJM, TCP server, HTTP server)"
echo "  4. Create a Docker network for testing"
echo ""
read -p "Continue? (y/n) " -n 1 -r
echo
if [[ ! $REPLY =~ ^[Yy]$ ]]; then
    echo "Setup cancelled."
    exit 0
fi

echo ""
echo "Starting services..."
echo ""

# Pull and start services
if command -v docker-compose &> /dev/null; then
    COMPOSE_CMD="docker-compose"
elif docker compose version &> /dev/null; then
    COMPOSE_CMD="docker compose"
else
    echo -e "${RED}✗ Docker Compose not found${NC}"
    echo "Please install Docker Compose."
    exit 1
fi

echo "Using: $COMPOSE_CMD"
echo ""

# Start services
$COMPOSE_CMD -f config/docker-compose.yml up -d

echo ""
echo "================================================================================"
echo "Verifying services..."
echo "================================================================================"
echo ""

# Wait a moment for containers to start
sleep 3

# Check services
echo "Service status:"
$COMPOSE_CMD -f config/docker-compose.yml ps

echo ""
echo "Checking SJM logs..."
echo "---"
docker logs --tail 20 synthetics-job-manager

echo ""
echo "================================================================================"
echo "Setup Complete!"
echo "================================================================================"
echo ""

# Check if SJM is connecting
if docker logs synthetics-job-manager 2>&1 | grep -qi "connected"; then
    echo -e "${GREEN}✓ SJM appears to be connected to New Relic${NC}"
else
    echo -e "${YELLOW}⚠ SJM may not be connected yet (or logs not showing connection)${NC}"
    echo "Check logs with: docker logs -f synthetics-job-manager"
fi

echo ""
echo "Next steps:"
echo ""
echo "1. Create a Scripted API monitor in New Relic:"
echo "   - Go to: New Relic One → Synthetics → Create monitor"
echo "   - Type: Scripted API"
echo "   - Location: Select your private location"
echo "   - Script: Use tcp-check-monitor.js"
echo ""
echo "2. Monitor the environment:"
echo "   - View logs: docker-compose -f config/docker-compose.yml logs -f"
echo "   - View SJM logs: docker logs -f synthetics-job-manager"
echo "   - Watch for monitors: docker ps -a | grep synthetics"
echo ""
echo "3. Run diagnostics:"
echo "   - Make executable: chmod +x sjm-diagnostics.sh"
echo "   - Run: ./sjm-diagnostics.sh"
echo ""
echo "4. Test connectivity:"
echo "   - Internal: docker exec synthetics-job-manager nc -zv tcp-test-server 9999"
echo "   - External: docker exec synthetics-job-manager nc -zv google.com 443"
echo ""
echo "For detailed instructions, see README.md"
echo "For troubleshooting help, see TROUBLESHOOTING.md"
echo ""
echo "================================================================================"
