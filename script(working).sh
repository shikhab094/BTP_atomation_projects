#!/bin/bash

# Define the service name you are looking for
ALERT_SERVICE_NAME="alert-notification" # **<- Adjust this name if needed (e.g., 'sap-alert-notification')**

echo "--- Checking for Service: '$ALERT_SERVICE_NAME' in all spaces ---"
echo ""

# Initialize lists
SPACES_WITH_INSTANCE=""
SPACES_WITHOUT_INSTANCE=""
TOTAL_SPACES=0
SPACES_FILE="/tmp/cf_spaces_list_$$" # Unique temp file name

# --- ULTIMATE ROBUST SPACE GATHERING & LOOPING FIX ---
# Primary Method: Use cf curl and jq to get space names from the V3 API. 
# This is the ONLY reliable way to handle space names with whitespace.

# Check if 'jq' exists and if the V3 API call is successful
if command -v jq &> /dev/null && \
   cf curl /v3/spaces 2>/dev/null | jq -r '.resources[].name' 2>/dev/null > "$SPACES_FILE"; then

    # V3 API and jq succeeded.
    echo "Using robust V3 API / jq method to list spaces."

else
    # Fallback Method: Use legacy 'cf spaces' parsing. 
    # NOTE: This fallback WILL break for space names with internal whitespace.
    echo "ERROR: V3 API / jq method failed or 'jq' not installed." >&2
    echo "Falling back to legacy 'cf spaces' parsing (may fail with space names containing whitespace)." >&2

    # Get space names from the first column of the human-readable table, skipping status and header lines.
    cf spaces | tail -n +3 | awk '{$1=$1; print $1}' | grep -v '^$' > "$SPACES_FILE"
fi

# Check if the spaces file contains any content
if [ ! -s "$SPACES_FILE" ]; then
    echo "FATAL: Could not retrieve any space names from either method. Cannot continue." >&2
    rm -f "$SPACES_FILE" 2>/dev/null
    exit 1
fi

# Loop over the generated list of spaces from the most successful method
# We use '< "$SPACES_FILE"' to feed the file contents line-by-line into the loop.
while read -r SPACE; do
    
    # Check if the space variable is empty (shouldn't happen with our filtering)
    if [ -z "$SPACE" ]; then
        continue
    fi

    TOTAL_SPACES=$((TOTAL_SPACES + 1))
    
    # 1. Target the space
    # Double quotes around "$SPACE" are essential for multi-word space names.
    cf target -s "$SPACE" > /dev/null 2>&1
    
    # 2. Check for the service instance
    SERVICE_OUTPUT=$(cf services | grep -w "$ALERT_SERVICE_NAME" | wc -l)

    if [ "$SERVICE_OUTPUT" -gt 0 ]; then
        SPACES_WITH_INSTANCE+="$SPACE, "
    else
        SPACES_WITHOUT_INSTANCE+="$SPACE, "
    fi
done < "$SPACES_FILE"

# Clean up the temporary file
rm -f "$SPACES_FILE" 2>/dev/null


echo "------------------------------------------------------------------"

# Final Report
echo "Total Spaces Checked: $TOTAL_SPACES"
echo ""

# Spaces WITH the Alert Notification Service Instance
if [ -n "$SPACES_WITH_INSTANCE" ]; then
    echo "✅ Spaces WITH '$ALERT_SERVICE_NAME' Instance:"
    # Remove the trailing comma and space
    echo "    ${SPACES_WITH_INSTANCE%, *}"
else
    echo "❌ No spaces found with a '$ALERT_SERVICE_NAME' instance."
fi
echo ""

# Spaces WITHOUT the Alert Notification Notification Service Instance
if [ -n "$SPACES_WITHOUT_INSTANCE" ]; then
    echo "⚠️ Spaces WITHOUT '$ALERT_SERVICE_NAME' Instance:"
    # Remove the trailing comma and space
    echo "    ${SPACES_WITHOUT_INSTANCE%, *}"
else
    echo "✅ All checked spaces have an instance of '$ALERT_SERVICE_NAME'."
fi

# Reset target to the first valid space for convenience
FIRST_SPACE=""

# Try V3 API first for the reset
if command -v jq &> /dev/null; then
    FIRST_SPACE=$(cf curl /v3/spaces 2>/dev/null | jq -r '.resources[0].name' 2>/dev/null)
fi

if [ -z "$FIRST_SPACE" ]; then
    # Fallback to legacy parsing if V3 fails
    # Re-extract the first space name using the legacy command
    FIRST_SPACE=$(cf spaces | tail -n +3 | awk '{$1=$1; print $1}' | head -n 1 | grep -v '^$')
fi

if [ -n "$FIRST_SPACE" ]; then
    cf target -s "$FIRST_SPACE" > /dev/null 2>&1
    echo ""
    echo "Target is reset to the first space: $FIRST_SPACE"
else
    echo ""
    echo "Could not reset target; no spaces were found."
fi
