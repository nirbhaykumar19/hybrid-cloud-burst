#!/bin/bash
###############################################################################
# GCP Resource Cleanup Script
# Removes all GCP resources to avoid charges
###############################################################################

set -e

PROJECT_ID="app-burst-demo"
ZONE="us-central1-a"
MIG_NAME="app-burst-mig"
TEMPLATE_NAME="app-burst-template"
FIREWALL_RULE="allow-flask-5000"

echo "=========================================="
echo "GCP Resource Cleanup"
echo "=========================================="
echo "⚠️  WARNING: This will delete all resources!"
echo "Project: $PROJECT_ID"
echo "=========================================="
echo ""

read -p "Are you sure you want to continue? (yes/no): " confirmation

if [ "$confirmation" != "yes" ]; then
    echo "Cleanup cancelled."
    exit 0
fi

echo ""
gcloud config set project "$PROJECT_ID"

# Delete Managed Instance Group
echo "Deleting Managed Instance Group..."
if gcloud compute instance-groups managed describe "$MIG_NAME" --zone="$ZONE" &>/dev/null; then
    gcloud compute instance-groups managed delete "$MIG_NAME" \
        --zone="$ZONE" \
        --quiet
    echo "Deleted MIG: $MIG_NAME"
else
    echo "INFO: MIG not found: $MIG_NAME"
fi

# Delete Instance Template
echo "Deleting Instance Template..."
if gcloud compute instance-templates describe "$TEMPLATE_NAME" &>/dev/null; then
    gcloud compute instance-templates delete "$TEMPLATE_NAME" --quiet
    echo "Deleted template: $TEMPLATE_NAME"
else
    echo "INFO: Template not found: $TEMPLATE_NAME"
fi

# Delete Firewall Rule
echo "Deleting Firewall Rule..."
if gcloud compute firewall-rules describe "$FIREWALL_RULE" &>/dev/null; then
    gcloud compute firewall-rules delete "$FIREWALL_RULE" --quiet
    echo "Deleted firewall rule: $FIREWALL_RULE"
else
    echo "INFO: Firewall rule not found: $FIREWALL_RULE"
fi

echo ""
echo "=========================================="
echo "Cleanup Complete!"
echo "=========================================="
echo ""
echo "Remaining resources (if any):"
gcloud compute instances list
echo ""
echo "To delete the project entirely:"
echo "gcloud projects delete $PROJECT_ID"
echo "=========================================="
