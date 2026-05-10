# Step 2: Event Hubs Setup — Real-Time Ingestion

## Concepts

Azure Event Hubs is a **big data streaming platform** and event ingestion service. Think of it as Azure's equivalent of Apache Kafka.

**Key Interview Concepts:**

- **Partitions**: Parallelism units. More partitions = more throughput. Data within a partition is ordered.
- **Consumer Groups**: Independent readers. Each consumer group gets its own view of the event stream.
- **Throughput Units (TU)**: Capacity units. 1 TU = 1 MB/s ingress, 2 MB/s egress.
- **Event Hub Capture**: Automatic backup of streaming data to ADLS Gen2 (cold path).
- **Checkpointing**: Consumer tracks position in the stream for exactly-once processing.

## 2.1 Event Hub Configuration (Already Provisioned)

The provisioning script created:

- **Namespace**: `evhns-iot-fleet-{suffix}` (Basic tier, 1 TU)
- **Hub**: `evh-vehicle-telemetry` (2 partitions, 1-day retention)
- **Consumer Groups**: `cg-stream-analytics`, `cg-capture`, `cg-functions`

### Why Separate Consumer Groups?

Each downstream consumer gets its own consumer group so they can read independently:

- `cg-stream-analytics` → Stream Analytics (hot path)
- `cg-capture` → Event Hub Capture (cold path to ADLS)
- `cg-functions` → Azure Functions (alert processing)

> **Interview Tip**: Always explain why you'd use separate consumer groups vs sharing one. Answer: Independent offset tracking, no interference between consumers, independent scaling.

## 2.2 Enable Event Hub Capture (Cold Path)

In the Azure Portal:

1. Navigate to your Event Hub: `evh-vehicle-telemetry`
2. Click **Capture** in the left menu
3. Configure:
   - **Capture**: On
   - **Time window**: 5 minutes (or 300 seconds)
   - **Size window**: 300 MB
   - **Capture Provider**: Azure Data Lake Storage Gen2
   - **Storage Account**: Your ADLS Gen2 account
   - **Container**: `raw`
   - **Folder path**: `telemetry/{Year}/{Month}/{Day}/{Hour}/{Minute}`
   - **File format**: Avro

Or via CLI:

```bash
source setup/variables.sh

az eventhubs eventhub update \
    --resource-group $RESOURCE_GROUP \
    --namespace-name $EVENTHUB_NAMESPACE \
    --name $EVENTHUB_NAME \
    --enable-capture true \
    --capture-interval 300 \
    --capture-size-limit 314572800 \
    --destination-name "EventHubArchive.AzureBlockBlob" \
    --storage-account "/subscriptions/$SUBSCRIPTION_ID/resourceGroups/$RESOURCE_GROUP/providers/Microsoft.Storage/storageAccounts/$STORAGE_ACCOUNT" \
    --blob-container "raw" \
    --archive-name-format "telemetry/{Year}/{Month}/{Day}/{Hour}/{Minute}/{Namespace}_{EventHub}_{PartitionId}_{Year}_{Month}_{Day}_{Hour}_{Minute}_{Second}"
```

> **Interview Tip**: Event Hub Capture is the easiest way to implement a cold path. Zero code — Avro files land automatically in ADLS. Databricks can read Avro natively.

## 2.3 Get Connection Strings

```bash
# Get the connection string for the Send policy (for the simulator)
SEND_CONN=$(az eventhubs eventhub authorization-rule keys list \
    --resource-group $RESOURCE_GROUP \
    --namespace-name $EVENTHUB_NAMESPACE \
    --eventhub-name $EVENTHUB_NAME \
    --name "SendPolicy" \
    --query primaryConnectionString -o tsv)

echo "Send Connection String: $SEND_CONN"

# Store in Key Vault
az keyvault secret set \
    --vault-name $KEYVAULT_NAME \
    --name "evh-send-connection-string" \
    --value "$SEND_CONN"
```

## 2.4 Install Python Dependencies

```bash
cd event_hubs/simulator
pip install -r requirements.txt
```

## 2.5 Run the Vehicle Telemetry Simulator

```bash
# Set the connection string as environment variable
export EVENT_HUB_CONNECTION_STRING="<your-send-connection-string>"
export EVENT_HUB_NAME="evh-vehicle-telemetry"

# Run with 10 vehicles, sending events every 5 seconds
python vehicle_telemetry_producer.py --vehicles 10 --interval 5
```

You should see output like:

```
[2025-03-12 10:30:00] Sent event: VH-001 | Speed: 72 km/h | Lat: 40.7128 | Lon: -74.0060
[2025-03-12 10:30:00] Sent event: VH-002 | Speed: 95 km/h | Lat: 41.8781 | Lon: -87.6298
...
[2025-03-12 10:30:05] Batch of 10 events sent successfully
```

### Understanding the Simulator

The simulator (`vehicle_telemetry_producer.py`):

- Generates realistic GPS coordinates along predefined routes
- Simulates speed variations (including occasional speeding events)
- Produces engine temperature anomalies randomly (~5% of events)
- Sends events as JSON to Event Hubs using the `azure-eventhub` SDK
- Supports configurable fleet size and send interval

## 2.6 Monitor Events in Portal

1. Navigate to your Event Hub in the Azure Portal
2. Click **Overview** → Check the **Messages** chart
3. You should see incoming message count increasing

## 2.7 Verify Capture is Working (after 5 minutes)

```bash
# Check if Avro files are landing in ADLS
az storage blob list \
    --account-name $STORAGE_ACCOUNT \
    --container-name "raw" \
    --prefix "telemetry/" \
    --auth-mode login \
    --output table
```

You should see Avro files appearing in the time-partitioned folder structure.

## Key Takeaways for Interviews

1. **Event Hubs ≠ Event Grid**: Event Hubs is for high-volume streaming; Event Grid is for reactive events
2. **Partitions are the unit of parallelism**: More partitions → more consumers can read in parallel
3. **Consumer Groups provide isolation**: Each downstream system should use its own consumer group
4. **Capture = free cold path**: No code needed, automatic Avro backup to storage
5. **Connection strings have policies**: Use least-privilege (Send-only for producers, Listen-only for consumers)

## What's Next?

Proceed to [03_stream_analytics.md](03_stream_analytics.md) to process these events in real-time.
