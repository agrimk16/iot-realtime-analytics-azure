#!/bin/bash
# ============================================================
# Teardown Azure Resources — IoT Real-Time Fleet Analytics
# ============================================================
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/variables.sh"

echo "============================================"
echo "⚠️  TEARDOWN: IoT Fleet Analytics Resources"
echo "============================================"
echo ""
echo "This will DELETE the resource group and ALL resources in it:"
echo "  Resource Group: $RESOURCE_GROUP"
echo ""
read -p "Are you sure? (yes/no): " CONFIRM

if [ "$CONFIRM" != "yes" ]; then
    echo "Teardown cancelled."
    exit 0
fi

echo "Deleting resource group $RESOURCE_GROUP..."
az group delete \
    --name $RESOURCE_GROUP \
    --yes \
    --no-wait

echo ""
echo "✅ Resource group deletion initiated (runs in background)."
echo "   Check status: az group show --name $RESOURCE_GROUP"
