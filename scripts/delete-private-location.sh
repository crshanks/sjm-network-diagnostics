#!/bin/bash
################################################################################
# New Relic Private Location Deletion Script
#
# This script deletes a private location in New Relic using the NerdGraph API
#
# Usage: ./delete-private-location.sh
################################################################################

set -e

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

echo "================================================================================"
echo "New Relic Private Location Deletion"
echo "================================================================================"
echo ""

# Check if jq is available for JSON parsing
if ! command -v jq &> /dev/null; then
    echo -e "${YELLOW}⚠ Warning: 'jq' not found. Install it for better experience.${NC}"
    echo "To install jq:"
    echo "  macOS: brew install jq"
    echo "  Linux: apt-get install jq or yum install jq"
    echo ""
    HAS_JQ=false
else
    HAS_JQ=true
fi

# Prompt for User API Key
echo "You need a New Relic User API Key to delete a private location."
echo "Get one from: https://one.newrelic.com/api-keys"
echo ""
read -sp "Enter your New Relic User API Key (NRAK-...): " USER_API_KEY
echo ""
echo ""

if [ -z "$USER_API_KEY" ]; then
    echo -e "${RED}✗ User API Key is required${NC}"
    exit 1
fi

# Validate API key format
if [[ ! "$USER_API_KEY" =~ ^NRAK- ]]; then
    echo -e "${YELLOW}⚠ Warning: API key doesn't start with NRAK-${NC}"
    echo "Make sure you're using a User API Key, not an Ingest or License key"
    echo ""
fi

# Prompt for Account ID
echo "Enter your New Relic Account ID"
echo "(Find it in New Relic: Click your name → Administration → Access management)"
echo ""
read -p "Account ID: " ACCOUNT_ID
echo ""

if [ -z "$ACCOUNT_ID" ]; then
    echo -e "${RED}✗ Account ID is required${NC}"
    exit 1
fi

# First, list available private locations
echo "Fetching your private locations..."
echo ""

LIST_QUERY='
{
  actor {
    entitySearch(query: "type = '\''PRIVATE_LOCATION'\'' AND accountId = '$ACCOUNT_ID'") {
      results {
        entities {
          guid
          name
          accountId
        }
      }
    }
  }
}
'

NERDGRAPH_URL="https://api.newrelic.com/graphql"

LIST_RESPONSE=$(curl -s -X POST "$NERDGRAPH_URL" \
  -H "Content-Type: application/json" \
  -H "API-Key: $USER_API_KEY" \
  -d "{\"query\": \"$(echo "$LIST_QUERY" | tr '\n' ' ' | sed 's/"/\\"/g')\"}")

# Check for errors
if echo "$LIST_RESPONSE" | grep -q '"errors"'; then
    echo -e "${RED}✗ Error fetching private locations:${NC}"
    if [ "$HAS_JQ" = true ]; then
        echo "$LIST_RESPONSE" | jq -r '.errors[] | .message'
    else
        echo "$LIST_RESPONSE"
    fi
    exit 1
fi

# Display private locations
echo "Available Private Locations:"
echo "----------------------------"
if [ "$HAS_JQ" = true ]; then
    echo "$LIST_RESPONSE" | jq -r '.data.actor.entitySearch.results.entities[] | "Name: \(.name)\nGUID: \(.guid)\n"'
else
    echo "$LIST_RESPONSE"
fi
echo ""

# Prompt for the GUID to delete
read -p "Enter the GUID of the private location to delete: " LOCATION_GUID
echo ""

if [ -z "$LOCATION_GUID" ]; then
    echo -e "${RED}✗ Location GUID is required${NC}"
    exit 1
fi

# Confirm deletion
echo -e "${YELLOW}⚠ WARNING: This will permanently delete the private location!${NC}"
echo "GUID to delete: $LOCATION_GUID"
echo ""
read -p "Are you sure you want to delete this private location? (yes/no): " CONFIRM

if [ "$CONFIRM" != "yes" ]; then
    echo "Deletion cancelled."
    exit 0
fi

echo ""
echo "Deleting private location..."

# Delete mutation - build proper JSON
GRAPHQL_MUTATION=$(cat <<EOF
{
  "query": "mutation { syntheticsDeletePrivateLocation(guid: \"${LOCATION_GUID}\") { errors { description type } } }"
}
EOF
)

DELETE_RESPONSE=$(curl -s -X POST "$NERDGRAPH_URL" \
  -H "Content-Type: application/json" \
  -H "API-Key: $USER_API_KEY" \
  -d "$GRAPHQL_MUTATION")

# Check for GraphQL errors in response (these would indicate API/auth issues)
if echo "$DELETE_RESPONSE" | grep -q '"errors"'; then
    echo -e "${RED}✗ Error deleting private location:${NC}"
    if [ "$HAS_JQ" = true ]; then
        echo "$DELETE_RESPONSE" | jq -r '.errors[]? | .message' 2>/dev/null || echo "$DELETE_RESPONSE"
    else
        echo "$DELETE_RESPONSE"
    fi
    exit 1
fi

# Check for mutation-level errors (these would indicate deletion-specific issues)
if [ "$HAS_JQ" = true ]; then
    # Check if the deletion response has errors array with content
    HAS_MUTATION_ERRORS=$(echo "$DELETE_RESPONSE" | jq -r 'if .data.syntheticsDeletePrivateLocation.errors then (.data.syntheticsDeletePrivateLocation.errors | length) else 0 end' 2>/dev/null)
    if [ "$HAS_MUTATION_ERRORS" -gt 0 ] 2>/dev/null; then
        echo -e "${RED}✗ Error deleting private location:${NC}"
        echo "$DELETE_RESPONSE" | jq -r '.data.syntheticsDeletePrivateLocation.errors[] | .description'
        exit 1
    fi
fi

echo ""
echo "================================================================================"
echo -e "${GREEN}✓ Private Location Deleted Successfully!${NC}"
echo "================================================================================"
echo ""
echo "GUID: $LOCATION_GUID"
echo ""

# Offer to clean up Docker
echo "Next steps:"
echo ""
echo "1. Stop and remove Docker containers:"
echo "   docker-compose -f config/docker-compose.yml down"
echo ""
echo "2. Remove Docker network (if needed):"
echo "   docker network rm newrelic-synthetics"
echo ""
echo "3. Remove config/sjm.env (optional):"
echo "   rm config/sjm.env"
echo ""

read -p "Do you want to run docker-compose down now? (y/n) " -n 1 -r
echo
if [[ $REPLY =~ ^[Yy]$ ]]; then
    if [ -f "config/docker-compose.yml" ]; then
        docker-compose -f config/docker-compose.yml down
        echo -e "${GREEN}✓ Docker containers stopped and removed${NC}"

        # Try to remove the network
        if docker network ls | grep -q newrelic-synthetics; then
            read -p "Remove newrelic-synthetics network? (y/n) " -n 1 -r
            echo
            if [[ $REPLY =~ ^[Yy]$ ]]; then
                docker network rm newrelic-synthetics 2>/dev/null && echo -e "${GREEN}✓ Network removed${NC}" || echo -e "${YELLOW}⚠ Network may be in use or already removed${NC}"
            fi
        fi
    else
        echo -e "${YELLOW}⚠ config/docker-compose.yml not found${NC}"
    fi
fi

echo ""
echo "Cleanup complete! You can now start fresh."
