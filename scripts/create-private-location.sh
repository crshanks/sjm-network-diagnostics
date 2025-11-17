#!/bin/bash
################################################################################
# New Relic Private Location Creation Script
#
# This script creates a private location in New Relic using the NerdGraph API
# and optionally updates your config/sjm.env file with the generated key.
#
# Usage: ./create-private-location.sh
################################################################################

set -e

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

echo "================================================================================"
echo "New Relic Private Location Creation"
echo "================================================================================"
echo ""

# Check if jq is available for JSON parsing
if ! command -v jq &> /dev/null; then
    echo -e "${YELLOW}⚠ Warning: 'jq' not found. JSON output will not be formatted.${NC}"
    echo "To install jq:"
    echo "  macOS: brew install jq"
    echo "  Linux: apt-get install jq or yum install jq"
    echo ""
    HAS_JQ=false
else
    HAS_JQ=true
fi

# Prompt for User API Key
echo "You need a New Relic User API Key to create a private location."
echo "Get one from: https://one.newrelic.com/api-keys"
echo ""
read -sp "Enter your New Relic User API Key (NRAK-...): " USER_API_KEY
echo ""

if [ -z "$USER_API_KEY" ]; then
    echo -e "${RED}✗ User API Key is required${NC}"
    exit 1
fi

# Validate API key format
if [[ ! "$USER_API_KEY" =~ ^NRAK- ]]; then
    echo -e "${YELLOW}⚠ Warning: API key doesn't start with 'NRAK-'${NC}"
    echo "Make sure you're using a User API Key, not an Ingest or License key."
    read -p "Continue anyway? (y/n) " -n 1 -r
    echo
    if [[ ! $REPLY =~ ^[Yy]$ ]]; then
        exit 1
    fi
fi

# Prompt for Account ID
echo ""
echo "Enter your New Relic Account ID."
echo "Find it at: https://one.newrelic.com/admin-portal or in the URL when logged in"
echo ""
read -p "Account ID: " ACCOUNT_ID

if [ -z "$ACCOUNT_ID" ]; then
    echo -e "${RED}✗ Account ID is required${NC}"
    exit 1
fi

# Validate Account ID is a number
if ! [[ "$ACCOUNT_ID" =~ ^[0-9]+$ ]]; then
    echo -e "${RED}✗ Account ID must be a number${NC}"
    exit 1
fi

# Prompt for location name
echo ""
read -p "Enter a name for your private location (e.g., 'Test-macOS-Local'): " LOCATION_NAME

if [ -z "$LOCATION_NAME" ]; then
    echo -e "${RED}✗ Location name is required${NC}"
    exit 1
fi

# Prompt for description
echo ""
read -p "Enter a description (optional): " LOCATION_DESCRIPTION

if [ -z "$LOCATION_DESCRIPTION" ]; then
    LOCATION_DESCRIPTION="Created for SJM testing on $(date +%Y-%m-%d)"
fi

# Prompt for VSE
echo ""
echo "Enable Verified Script Execution (VSE)?"
echo "  VSE adds security by requiring script approval before execution"
echo "  Recommended: 'n' for testing, 'y' for production"
read -p "Enable VSE? (y/n): " -n 1 -r
echo
if [[ $REPLY =~ ^[Yy]$ ]]; then
    VSE="true"
    VSE_ENABLED="Yes"
else
    VSE="false"
    VSE_ENABLED="No"
fi

# Confirm settings
echo ""
echo "================================================================================"
echo "Configuration Summary"
echo "================================================================================"
echo "Account ID:           $ACCOUNT_ID"
echo "Location Name:        $LOCATION_NAME"
echo "Description:          $LOCATION_DESCRIPTION"
echo "VSE Enabled:          $VSE_ENABLED"
echo "================================================================================"
echo ""
read -p "Create this private location? (y/n) " -n 1 -r
echo
if [[ ! $REPLY =~ ^[Yy]$ ]]; then
    echo "Cancelled."
    exit 0
fi

# Escape quotes in strings for JSON
LOCATION_NAME_ESCAPED=$(echo "$LOCATION_NAME" | sed 's/"/\\"/g')
LOCATION_DESCRIPTION_ESCAPED=$(echo "$LOCATION_DESCRIPTION" | sed 's/"/\\"/g')

# Create the GraphQL mutation
GRAPHQL_QUERY=$(cat <<EOF
{
  "query": "mutation { syntheticsCreatePrivateLocation(accountId: ${ACCOUNT_ID}, name: \"${LOCATION_NAME_ESCAPED}\", description: \"${LOCATION_DESCRIPTION_ESCAPED}\", verifiedScriptExecution: ${VSE}) { guid key errors { description type } } }"
}
EOF
)

echo ""
echo "Creating private location..."
echo ""

# Make the API request
RESPONSE=$(curl -s -X POST https://api.newrelic.com/graphql \
  -H "Content-Type: application/json" \
  -H "API-Key: ${USER_API_KEY}" \
  -d "$GRAPHQL_QUERY")

# Check for errors in response
# Note: "errors": null is success, we need to check for actual error content
if [ "$HAS_JQ" = true ]; then
    # Check if errors field has actual error objects (not null)
    ERROR_CHECK=$(echo "$RESPONSE" | jq -r '.data.syntheticsCreatePrivateLocation.errors')
    if [ "$ERROR_CHECK" != "null" ] && [ -n "$ERROR_CHECK" ]; then
        echo -e "${RED}✗ Error creating private location${NC}"
        echo ""
        echo "$RESPONSE" | jq '.'
        exit 1
    fi
    # Also check for top-level GraphQL errors
    if echo "$RESPONSE" | jq -e '.errors' > /dev/null 2>&1; then
        echo -e "${RED}✗ GraphQL error${NC}"
        echo ""
        echo "$RESPONSE" | jq '.'
        exit 1
    fi
else
    # Without jq, check for non-null error patterns
    if echo "$RESPONSE" | grep -q '"errors":\s*\[' || echo "$RESPONSE" | grep -q '"error":\s*{'; then
        echo -e "${RED}✗ Error creating private location${NC}"
        echo ""
        echo "$RESPONSE"
        exit 1
    fi
fi

# Extract the private location key
if [ "$HAS_JQ" = true ]; then
    PRIVATE_LOCATION_KEY=$(echo "$RESPONSE" | jq -r '.data.syntheticsCreatePrivateLocation.key')
    LOCATION_GUID=$(echo "$RESPONSE" | jq -r '.data.syntheticsCreatePrivateLocation.guid')
else
    # Fallback parsing without jq
    PRIVATE_LOCATION_KEY=$(echo "$RESPONSE" | grep -o '"key":"[^"]*"' | cut -d'"' -f4)
    LOCATION_GUID=$(echo "$RESPONSE" | grep -o '"guid":"[^"]*"' | cut -d'"' -f4)
fi

if [ -z "$PRIVATE_LOCATION_KEY" ] || [ "$PRIVATE_LOCATION_KEY" = "null" ]; then
    echo -e "${RED}✗ Failed to extract private location key from response${NC}"
    echo ""
    echo "Response:"
    if [ "$HAS_JQ" = true ]; then
        echo "$RESPONSE" | jq '.'
    else
        echo "$RESPONSE"
    fi
    exit 1
fi

# Success!
echo -e "${GREEN}✓ Private location created successfully!${NC}"
echo ""
echo "================================================================================"
echo "Private Location Details"
echo "================================================================================"
echo "GUID:                 $LOCATION_GUID"
echo "Name:                 $LOCATION_NAME"
echo "Description:          $LOCATION_DESCRIPTION"
echo "VSE Enabled:          $VSE_ENABLED"
echo ""
echo -e "${YELLOW}Private Location Key (save this - you won't see it again!):${NC}"
echo ""
echo "$PRIVATE_LOCATION_KEY"
echo ""
echo "================================================================================"
echo ""

# Ask if user wants to update config/sjm.env
if [ -f "config/sjm.env.template" ]; then
    read -p "Update config/sjm.env with this key? (y/n) " -n 1 -r
    echo
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        # Create or update config/sjm.env
        if [ ! -f "config/sjm.env" ]; then
            echo "Creating config/sjm.env from template..."
            cp config/sjm.env.template config/sjm.env
        fi

        # Update the PRIVATE_LOCATION_KEY
        if grep -q "^PRIVATE_LOCATION_KEY=" config/sjm.env; then
            # Replace existing key
            if [[ "$OSTYPE" == "darwin"* ]]; then
                # macOS
                sed -i '' "s|^PRIVATE_LOCATION_KEY=.*|PRIVATE_LOCATION_KEY=${PRIVATE_LOCATION_KEY}|" config/sjm.env
            else
                # Linux
                sed -i "s|^PRIVATE_LOCATION_KEY=.*|PRIVATE_LOCATION_KEY=${PRIVATE_LOCATION_KEY}|" config/sjm.env
            fi
            echo -e "${GREEN}✓ Updated config/sjm.env${NC}"
        else
            echo "PRIVATE_LOCATION_KEY=${PRIVATE_LOCATION_KEY}" >> config/sjm.env
            echo -e "${GREEN}✓ Added key to config/sjm.env${NC}"
        fi

        # If VSE is enabled, remind about User API Key
        if [ "$VSE" = "true" ]; then
            echo ""
            echo -e "${YELLOW}⚠ VSE is enabled - you must also add your User API Key to config/sjm.env:${NC}"
            echo ""
            echo "Uncomment and update this line in config/sjm.env:"
            echo "MINION_USER_DEFINED_NEW_RELIC_API_KEY=your_user_api_key_here"
            echo ""
            read -p "Add User API Key to config/sjm.env now? (y/n) " -n 1 -r
            echo
            if [[ $REPLY =~ ^[Yy]$ ]]; then
                # Uncomment the line if it exists
                if grep -q "^# MINION_USER_DEFINED_NEW_RELIC_API_KEY=" config/sjm.env; then
                    if [[ "$OSTYPE" == "darwin"* ]]; then
                        sed -i '' "s|^# MINION_USER_DEFINED_NEW_RELIC_API_KEY=.*|MINION_USER_DEFINED_NEW_RELIC_API_KEY=${USER_API_KEY}|" config/sjm.env
                    else
                        sed -i "s|^# MINION_USER_DEFINED_NEW_RELIC_API_KEY=.*|MINION_USER_DEFINED_NEW_RELIC_API_KEY=${USER_API_KEY}|" config/sjm.env
                    fi
                else
                    echo "MINION_USER_DEFINED_NEW_RELIC_API_KEY=${USER_API_KEY}" >> config/sjm.env
                fi
                echo -e "${GREEN}✓ Added User API Key to config/sjm.env${NC}"
            fi
        fi
    fi
fi

echo ""
echo "Next steps:"
echo ""
echo "1. Start the Synthetics Job Manager:"
echo "   docker-compose -f config/docker-compose.yml up -d"
echo ""
echo "2. Check that SJM connects successfully:"
echo "   docker logs -f synthetics-job-manager"
echo ""
echo "3. Verify the private location shows as 'Healthy' in New Relic:"
echo "   https://one.newrelic.com/synthetics/private-location-list"
echo ""
echo "4. Create a monitor and assign it to this private location"
echo ""
echo "For more information, see README.md"
echo ""
