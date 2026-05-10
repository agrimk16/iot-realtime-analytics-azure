# Step 1: Environment Setup

## 1.1 Prerequisites

- Azure CLI installed (`az --version`)
- Python 3.8+ installed
- Azure subscription (Pay-As-You-Go)
- VS Code with Azure extensions

## 1.2 Configure Variables

```bash
cp setup/variables.sh.template setup/variables.sh
```

Edit `setup/variables.sh` with your values:

```bash
vim setup/variables.sh
```

## 1.3 Login to Azure

```bash
az login
az account set --subscription "<YOUR_SUBSCRIPTION_ID>"
```

## 1.4 Run Provisioning Script

```bash
bash setup/provision_resources.sh
```

This creates:

- Resource Group
- Storage Account (ADLS Gen2)
- Key Vault
- Event Hubs Namespace + Hub
- Cosmos DB Account (Serverless)
- Function App
- Stream Analytics Job (Stopped — start manually when ready)

> **💰 Cost Note**: Stream Analytics is created in **Stopped** state. It only costs money when running. Start it only when you're ready to test streaming.

## 1.5 Verify Resources

```bash
source setup/variables.sh
az resource list --resource-group $RESOURCE_GROUP --output table
```

You should see all resources listed.

## 1.6 ADLS Gen2 Container Structure

The provisioning script creates these containers:

```
iot-fleet-datalake/
├── raw/              ← Event Hub Capture lands Avro files here
│   └── telemetry/
├── processed/        ← Databricks writes cleaned Parquet/Delta here
│   ├── telemetry/
│   └── aggregations/
├── curated/          ← Final analytics-ready tables
│   ├── fleet_metrics/
│   └── driver_scores/
└── reference/        ← Static lookup data
    ├── vehicles.csv
    └── routes.csv
```

## 1.7 Upload Reference Data

```bash
# Upload vehicle and route reference data
az storage blob upload-batch \
    --account-name $STORAGE_ACCOUNT \
    --destination "reference" \
    --source data/reference/ \
    --auth-mode login
```

## What's Next?

Proceed to [02_event_hubs_setup.md](02_event_hubs_setup.md) to set up real-time event ingestion.
