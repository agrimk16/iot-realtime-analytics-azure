# Step 5: Azure Functions — Serverless Alert Processing

## Concepts

Azure Functions is a **serverless compute** service. It runs code in response to events without managing infrastructure.

**Key Interview Concepts:**

- **Triggers**: What starts the function (HTTP, Timer, Cosmos DB Change Feed, Event Hub, Blob)
- **Bindings**: Declarative input/output connections (e.g., read from Cosmos DB, write to Queue)
- **Consumption Plan**: Pay per execution. Scales to zero. Cold start latency.
- **Durable Functions**: Stateful workflows (orchestrator pattern)

## 5.1 Function App (Already Provisioned)

The provisioning script created a Function App with:

- **Runtime**: Python 3.9+
- **Plan**: Consumption (serverless)
- **Application Insights**: Enabled

## 5.2 Alert Processor Function

This function is triggered by Cosmos DB Change Feed. When a new alert document is created in the `alerts` container, this function evaluates severity and can send notifications.

### Project Structure

```
azure_functions/
├── host.json
├── requirements.txt
├── alert_processor/
│   ├── __init__.py
│   └── function.json
└── fleet_status_api/
    ├── __init__.py
    └── function.json
```

### Function 1: Alert Processor (Cosmos DB Trigger)

This function fires whenever a document is created or updated in the `alerts` container.

**function.json** — defines the trigger (Cosmos DB Change Feed) and output (Queue for notifications):

```json
{
  "scriptFile": "__init__.py",
  "bindings": [
    {
      "type": "cosmosDBTrigger",
      "name": "documents",
      "direction": "in",
      "leaseCollectionName": "leases",
      "connectionStringSetting": "CosmosDBConnection",
      "databaseName": "fleet-analytics",
      "collectionName": "alerts",
      "createLeaseCollectionIfNotExists": true,
      "startFromBeginning": false
    }
  ]
}
```

****init**.py** — the function logic:

```python
import json
import logging

def main(documents):
    """
    Triggered by Cosmos DB Change Feed on the 'alerts' container.
    Evaluates alert severity and logs/routes accordingly.
    """
    if documents:
        for document in documents:
            alert = json.loads(document.to_json()) if hasattr(document, 'to_json') else document

            vehicle_id = alert.get('vehicleId', 'UNKNOWN')
            alert_type = alert.get('alertType', 'UNKNOWN')
            severity = alert.get('severity', 'LOW')

            logging.info(
                f"Alert received: Vehicle={vehicle_id}, "
                f"Type={alert_type}, Severity={severity}"
            )

            # Route by severity
            if severity == 'CRITICAL':
                handle_critical_alert(alert)
            elif severity == 'HIGH':
                handle_high_alert(alert)
            else:
                handle_standard_alert(alert)


def handle_critical_alert(alert):
    """Critical: Engine overheating, brake failure — immediate action needed."""
    logging.warning(
        f"🚨 CRITICAL ALERT: Vehicle {alert['vehicleId']} - "
        f"{alert['alertType']} at ({alert['details'].get('latitude')}, "
        f"{alert['details'].get('longitude')})"
    )
    # In production: Send SMS/push notification, create incident ticket


def handle_high_alert(alert):
    """High: Speeding, geofence violation — needs attention."""
    logging.warning(
        f"⚠️ HIGH ALERT: Vehicle {alert['vehicleId']} - "
        f"{alert['alertType']}"
    )
    # In production: Send email notification, update dashboard


def handle_standard_alert(alert):
    """Standard: Low fuel, routine maintenance — informational."""
    logging.info(
        f"ℹ️ STANDARD ALERT: Vehicle {alert['vehicleId']} - "
        f"{alert['alertType']}"
    )
```

### Function 2: Fleet Status API (HTTP Trigger)

A REST API to query fleet status from Cosmos DB.

**function.json**:

```json
{
  "scriptFile": "__init__.py",
  "bindings": [
    {
      "type": "httpTrigger",
      "name": "req",
      "direction": "in",
      "authLevel": "function",
      "methods": ["get"],
      "route": "fleet/status/{vehicleId?}"
    },
    {
      "type": "http",
      "name": "$return",
      "direction": "out"
    }
  ]
}
```

## 5.3 Deploy the Functions

### Option A: Deploy from VS Code

1. Install the **Azure Functions** VS Code extension
2. Open the `azure_functions/` folder
3. Press `F1` → "Azure Functions: Deploy to Function App"
4. Select your Function App

### Option B: Deploy from CLI

```bash
cd azure_functions/

# Install func CLI tools if needed
# npm install -g azure-functions-core-tools@4

# Test locally first
func start

# Deploy to Azure
func azure functionapp publish $FUNCTION_APP_NAME
```

## 5.4 Configure Application Settings

```bash
# Set Cosmos DB connection string
COSMOS_CONN=$(az cosmosdb keys list \
    --name $COSMOS_ACCOUNT \
    --resource-group $RESOURCE_GROUP \
    --type connection-strings \
    --query "connectionStrings[0].connectionString" -o tsv)

az functionapp config appsettings set \
    --name $FUNCTION_APP_NAME \
    --resource-group $RESOURCE_GROUP \
    --settings "CosmosDBConnection=$COSMOS_CONN"
```

## 5.5 Test the Flow

1. Ensure Stream Analytics is running and sending alerts to Cosmos DB
2. Run the simulator with speeding events
3. Check Function App logs:
   ```bash
   az functionapp log tail --name $FUNCTION_APP_NAME --resource-group $RESOURCE_GROUP
   ```
4. You should see alert processing logs

## 5.6 Test the HTTP API

```bash
FUNC_URL=$(az functionapp function show \
    --name $FUNCTION_APP_NAME \
    --resource-group $RESOURCE_GROUP \
    --function-name "fleet_status_api" \
    --query "invokeUrlTemplate" -o tsv)

# Get all vehicles
curl "$FUNC_URL?code=<your-function-key>"

# Get specific vehicle
curl "$FUNC_URL/VH-001?code=<your-function-key>"
```

## Key Concepts for Interviews

### Azure Functions vs. Logic Apps

| Aspect         | Functions                  | Logic Apps                 |
| -------------- | -------------------------- | -------------------------- |
| **Code**       | Write code (Python/C#/JS)  | Visual designer (low-code) |
| **Use case**   | Custom logic, computations | Integrations, workflows    |
| **Pricing**    | Per execution              | Per action + connector     |
| **Cold start** | Yes (Consumption plan)     | No (always-on)             |

### Cosmos DB Change Feed Pattern

```
Document created/updated → Change Feed → Azure Function → Action
```

This is an **event-driven reactive pattern**. The Change Feed:

- Is ordered within a partition
- Guarantees at-least-once delivery
- Does NOT capture deletes (use soft deletes + TTL)

### When to use which trigger?

| Trigger          | Best For                 |
| ---------------- | ------------------------ |
| **HTTP**         | REST APIs, webhooks      |
| **Timer**        | Scheduled jobs (cron)    |
| **Cosmos DB**    | React to data changes    |
| **Event Hub**    | Process streaming events |
| **Blob Storage** | React to file uploads    |
| **Queue**        | Async task processing    |

## What's Next?

Proceed to [06_cold_path_analytics.md](06_cold_path_analytics.md) to build batch analytics on historical data.
