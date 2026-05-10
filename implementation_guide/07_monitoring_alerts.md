# Step 7: Monitoring & Alerts

## 7.1 Enable Diagnostic Logging

Enable diagnostic logs for all services to Log Analytics:

```bash
source setup/variables.sh

# Create Log Analytics Workspace (if not in provisioning script)
az monitor log-analytics workspace create \
    --resource-group $RESOURCE_GROUP \
    --workspace-name "law-iot-fleet" \
    --location $LOCATION

LAW_ID=$(az monitor log-analytics workspace show \
    --resource-group $RESOURCE_GROUP \
    --workspace-name "law-iot-fleet" \
    --query id -o tsv)

# Enable diagnostics for Event Hub
EVENTHUB_ID=$(az eventhubs namespace show \
    --resource-group $RESOURCE_GROUP \
    --name $EVENTHUB_NAMESPACE \
    --query id -o tsv)

az monitor diagnostic-settings create \
    --name "evh-diagnostics" \
    --resource $EVENTHUB_ID \
    --workspace $LAW_ID \
    --logs '[{"category":"OperationalLogs","enabled":true}]' \
    --metrics '[{"category":"AllMetrics","enabled":true}]'

# Enable diagnostics for Stream Analytics
ASA_ID=$(az stream-analytics job show \
    --resource-group $RESOURCE_GROUP \
    --job-name $ASA_JOB_NAME \
    --query id -o tsv)

az monitor diagnostic-settings create \
    --name "asa-diagnostics" \
    --resource $ASA_ID \
    --workspace $LAW_ID \
    --logs '[{"category":"Execution","enabled":true},{"category":"Authoring","enabled":true}]' \
    --metrics '[{"category":"AllMetrics","enabled":true}]'
```

## 7.2 Key Monitoring Queries (KQL)

### Event Hub Throughput

```kql
AzureMetrics
| where ResourceProvider == "MICROSOFT.EVENTHUB"
| where MetricName == "IncomingMessages"
| summarize TotalMessages = sum(Total) by bin(TimeGenerated, 5m)
| render timechart
```

### Stream Analytics Errors

```kql
AzureDiagnostics
| where ResourceProvider == "MICROSOFT.STREAMANALYTICS"
| where Level == "Error"
| project TimeGenerated, OperationName, ResultDescription
| order by TimeGenerated desc
```

### Stream Analytics Watermark Delay

```kql
AzureMetrics
| where ResourceProvider == "MICROSOFT.STREAMANALYTICS"
| where MetricName == "WatermarkDelay"
| summarize MaxDelay = max(Maximum) by bin(TimeGenerated, 1m)
| render timechart
```

## 7.3 Create Alert Rules

### Alert: Stream Analytics Job Failed

```bash
az monitor metrics alert create \
    --name "asa-job-failure" \
    --resource-group $RESOURCE_GROUP \
    --scopes $ASA_ID \
    --condition "avg DroppedOrAdjustedEvents > 100" \
    --window-size 5m \
    --evaluation-frequency 1m \
    --description "Stream Analytics is dropping events"
```

### Alert: Event Hub Throttling

```bash
az monitor metrics alert create \
    --name "evh-throttling" \
    --resource-group $RESOURCE_GROUP \
    --scopes $EVENTHUB_ID \
    --condition "total ThrottledRequests > 0" \
    --window-size 5m \
    --description "Event Hub is being throttled — consider scaling up TUs"
```

## 7.4 Application Insights (Function App)

The Function App already has Application Insights enabled. View in Portal:

1. Open Function App → **Application Insights**
2. Check **Live Metrics** while the simulator is running
3. View **Failures** tab for any function errors
4. **Performance** tab shows execution duration

## Key Concepts for Interviews

- **Azure Monitor** = umbrella for metrics, logs, alerts across all Azure services
- **Log Analytics** = centralized log store with KQL query language
- **Application Insights** = APM for Functions/Apps (traces, dependencies, errors)
- **KQL** = Kusto Query Language — knowing basics is expected in interviews

## What's Next?

Proceed to [08_dashboard_reporting.md](08_dashboard_reporting.md) to create the real-time dashboard.
