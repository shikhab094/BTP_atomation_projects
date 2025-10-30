#!/bin/bash
echo "Running my script in BAS"

# Define the service name you are looking for
ALERT_SERVICE_NAME="alert-notification" # 

# Use the earlier robust method to get the list of space names
SPACES=$(cf spaces | tail -n +2 | awk '{print $1}' | grep -v '^name$' | grep -v '^$')
echo "--- Checking for Service: '$ALERT_SERVICE_NAME' in all spaces ---"
echo ""

# Initialize lists
SPACES_WITH_INSTANCE=""
SPACES_WITHOUT_INSTANCE=""
TOTAL_SPACES=0

# Loop through each space
for SPACE in $SPACES; do
    TOTAL_SPACES=$((TOTAL_SPACES + 1))
    
    # 1. Target the space
    cf target -s "$SPACE" > /dev/null 2>&1
    
    # 2. Check for the service instance
    # The 'cf services' output will contain the service broker/offering name in the 'service' column.
    # We grep for the service name and count the lines.
    
    # Get all service instance names in the space
    # The output format is: NAME  SERVICE  PLAN  BOUND APPS  LAST OPERATION
    SERVICE_OUTPUT=$(cf services | grep -w "$ALERT_SERVICE_NAME" | wc -l)

    if [ "$SERVICE_OUTPUT" -gt 0 ]; then
        SPACES_WITH_INSTANCE+="$SPACE, "
    else
        SPACES_WITHOUT_INSTANCE+="$SPACE, "
    fi
done

echo "------------------------------------------------------------------"

# Final Report
echo "Total Spaces Checked: $TOTAL_SPACES"
echo ""

# Spaces WITH the Alert Notification Service Instance
if [ -n "$SPACES_WITH_INSTANCE" ]; then
    echo "✅ Spaces WITH '$ALERT_SERVICE_NAME' Instance:"
    # Remove the trailing comma and space
    echo "   ${SPACES_WITH_INSTANCE%, *}"
else
    echo "❌ No spaces found with a '$ALERT_SERVICE_NAME' instance."
fi
echo ""

# Spaces WITHOUT the Alert Notification Service Instance
if [ -n "$SPACES_WITHOUT_INSTANCE" ]; then
    echo "⚠️ Spaces WITHOUT '$ALERT_SERVICE_NAME' Instance:"
    # Remove the trailing comma and space
    echo "   ${SPACES_WITHOUT_INSTANCE%, *}"
else
    echo "✅ All checked spaces have an instance of '$ALERT_SERVICE_NAME'."
fi

# Reset target to the first space for convenience
cf target -s "$(echo "$SPACES" | head -n 1)" > /dev/null 2>&1
echo ""
echo "Target is reset to the first space: $(echo "$SPACES" | head -n 1)"