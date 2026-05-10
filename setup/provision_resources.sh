#!/bin/bash
# ============================================================
# Provision Azure Resources — IoT Real-Time Fleet Analytics
# ============================================================
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/variables.sh"

echo "============================================"
echo "Provisioning IoT Fleet Analytics Resources"
echo "============================================"

# ---------- Resource Group ----------
echo "[1/8] Creating Resource Group..."
az group create \
    --name $RESOURCE_GROUP \
    --location $LOCATION \
    --tags environment=$TAG_ENVIRONMENT project=$TAG_PROJECT

# ---------- ADLS Gen2 Storage ----------
echo "[2/8] Creating ADLS Gen2 Storage Account..."
az storage account create \
    --name $STORAGE_ACCOUNT \
    --resource-group $RESOURCE_GROUP \
    --location $LOCATION \
    --sku Standard_LRS \
    --kind StorageV2 \
    --hns true \
    --tags environment=$TAG_ENVIRONMENT project=$TAG_PROJECT

# Create containers
for container in raw processed curated reference; do
    az storage container create \
        --name $container \
        --account-name $STORAGE_ACCOUNT \
        --auth-mode login 2>/dev/null || true
done

# ---------- Key Vault ----------
echo "[3/8] Creating Key Vault..."
az keyvault create \
    --name $KEYVAULT_NAME \
    --resource-group $RESOURCE_GROUP \
    --location $LOCATION \
    --tags environment=$TAG_ENVIRONMENT project=$TAG_PROJECT

# ---------- Event Hubs ----------
echo "[4/8] Creating Event Hubs Namespace and Hub..."
az eventhubs namespace create \
    --name $EVENTHUB_NAMESPACE \
    --resource-group $RESOURCE_GROUP \
    --location $LOCATION \
    --sku Basic \
    --capacity 1 \
    --tags environment=$TAG_ENVIRONMENT project=$TAG_PROJECT

az eventhubs eventhub create \
    --name $EVENTHUB_NAME \
    --namespace-name $EVENTHUB_NAMESPACE \
    --resource-group $RESOURCE_GROUP \
    --partition-count 2 \
    --message-retention 1

# Create consumer groups
for cg in cg-stream-analytics cg-capture cg-functions; do
    az eventhubs eventhub consumer-group create \
        --name $cg \
        --eventhub-name $EVENTHUB_NAME \
        --namespace-name $EVENTHUB_NAMESPACE \
        --resource-group $RESOURCE_GROUP 2>/dev/null || true
done

# Create authorization rules
az eventhubs eventhub authorization-rule create \
    --name "SendPolicy" \
    --eventhub-name $EVENTHUB_NAME \
    --namespace-name $EVENTHUB_NAMESPACE \
    --resource-group $RESOURCE_GROUP \
    --rights Send

az eventhubs eventhub authorization-rule create \
    --name "ListenPolicy" \
    --eventhub-name $EVENTHUB_NAME \
    --namespace-name $EVENTHUB_NAMESPACE \
    --resource-group $RESOURCE_GROUP \
    --rights Listen

# ---------- Cosmos DB (Serverless) ----------
echo "[5/8] Creating Cosmos DB Account (Serverless)..."
az cosmosdb create \
    --name $COSMOS_ACCOUNT \
    --resource-group $RESOURCE_GROUP \
    --locations regionName=$LOCATION failoverPriority=0 \
    --capabilities EnableServerless \
    --default-consistency-level Session \
    --tags environment=$TAG_ENVIRONMENT project=$TAG_PROJECT

# ---------- Function App Storage ----------
echo "[6/8] Creating Function App..."
az storage account create \
    --name $FUNCTION_STORAGE \
    --resource-group $RESOURCE_GROUP \
    --location $LOCATION \
    --sku Standard_LRS \
    --tags environment=$TAG_ENVIRONMENT project=$TAG_PROJECT

az functionapp create \
    --name $FUNCTION_APP_NAME \
    --resource-group $RESOURCE_GROUP \
    --storage-account $FUNCTION_STORAGE \
    --consumption-plan-location $LOCATION \
    --runtime python \
    --runtime-version 3.9 \
    --functions-version 4 \
    --os-type Linux \
    --tags environment=$TAG_ENVIRONMENT project=$TAG_PROJECT

# ---------- Stream Analytics (Created STOPPED) ----------
echo "[7/8] Creating Stream Analytics Job (stopped)..."
az stream-analytics job create \
    --resource-group $RESOURCE_GROUP \
    --job-name $ASA_JOB_NAME \
    --location $LOCATION \
    --compatibility-level "1.2" \
    --data-locale "en-US" \
    --output-start-mode CustomTime \
    --tags environment=$TAG_ENVIRONMENT project=$TAG_PROJECT

# ---------- Store Connection Strings in Key Vault ----------
echo "[8/8] Storing secrets in Key Vault..."

STORAGE_KEY=$(az storage account keys list \
    --account-name $STORAGE_ACCOUNT \
    --resource-group $RESOURCE_GROUP \
    --query "[0].value" -o tsv)

EVH_SEND_CONN=$(az eventhubs eventhub authorization-rule keys list \
    --resource-group $RESOURCE_GROUP \
    --namespace-name $EVENTHUB_NAMESPACE \
    --eventhub-name $EVENTHUB_NAME \
    --name "SendPolicy" \
    --query primaryConnectionString -o tsv)

COSMOS_KEY=$(az cosmosdb keys list \
    --name $COSMOS_ACCOUNT \
    --resource-group $RESOURCE_GROUP \
    --query primaryMasterKey -o tsv)

az keyvault secret set --vault-name $KEYVAULT_NAME --name "storage-access-key" --value "$STORAGE_KEY" > /dev/null
az keyvault secret set --vault-name $KEYVAULT_NAME --name "evh-send-connection-string" --value "$EVH_SEND_CONN" > /dev/null
az keyvault secret set --vault-name $KEYVAULT_NAME --name "cosmos-primary-key" --value "$COSMOS_KEY" > /dev/null

echo ""
echo "============================================"
echo "✅ All resources provisioned successfully!"
echo "============================================"
echo ""
echo "Resource Group:     $RESOURCE_GROUP"
echo "Storage Account:    $STORAGE_ACCOUNT"
echo "Event Hub:          $EVENTHUB_NAMESPACE/$EVENTHUB_NAME"
echo "Cosmos DB:          $COSMOS_ACCOUNT"
echo "Function App:       $FUNCTION_APP_NAME"
echo "Stream Analytics:   $ASA_JOB_NAME (STOPPED — start when ready)"
echo "Key Vault:          $KEYVAULT_NAME"
echo ""
echo "💰 Cost Note: Stream Analytics is STOPPED. Start it only when testing."
echo "   To start: az stream-analytics job start --resource-group $RESOURCE_GROUP --job-name $ASA_JOB_NAME --output-start-mode Now"
