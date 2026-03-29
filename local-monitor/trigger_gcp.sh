#!/bin/bash
###############################################################################
# GCP Auto-Scaling Trigger Script
# Resizes a Managed Instance Group when local resources are under stress
###############################################################################

# Configuration
PROJECT_ID="app-burst-demo"
ZONE="us-central1-a"
MIG_NAME="app-burst-mig"
TARGET_SIZE=1

echo "=========================================="
echo "GCP Auto-Scaling Trigger"
echo "=========================================="
echo "Project:  $PROJECT_ID"
echo "Zone:     $ZONE"
echo "MIG:      $MIG_NAME"
echo "Target:   $TARGET_SIZE instances"
echo "=========================================="

# Set the active project
echo "Setting active project..."
gcloud config set project "$PROJECT_ID" || {
    echo " Failed to set project"
    exit 1
}

# Check current MIG size
echo "Checking current MIG size..."
CURRENT_SIZE=$(gcloud compute instance-groups managed describe "$MIG_NAME" \
    --zone="$ZONE" \
    --format="value(targetSize)" 2>/dev/null)

if [ -z "$CURRENT_SIZE" ]; then
    echo "Failed to get current MIG size. Does the MIG exist?"
    exit 1
fi

echo "Current MIG size: $CURRENT_SIZE"

if [ "$CURRENT_SIZE" -ge "$TARGET_SIZE" ]; then
    echo "INFO: MIG already at or above target size ($CURRENT_SIZE >= $TARGET_SIZE)"
    echo "No scaling action needed"
    exit 0
fi

# Resize the MIG
echo "Scaling MIG to size ${TARGET_SIZE} ..."
gcloud compute instance-groups managed resize "$MIG_NAME" \
  --zone="$ZONE" \
  --size="$TARGET_SIZE" || {
    echo "ERROR: Failed to resize MIG"
    exit 1
}

echo "Successfully triggered scale-out to $TARGET_SIZE instance(s)"
echo "Waiting for instance to become ready..."

# Wait for instances to be ready (optional monitoring)
sleep 10

# List instances
echo ""
echo "Current instances:"
gcloud compute instance-groups managed list-instances "$MIG_NAME" \
  --zone="$ZONE"

echo ""
echo "=========================================="
echo "Scale-out complete!"
echo "=========================================="
