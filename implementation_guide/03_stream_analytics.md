# Step 3: Azure Stream Analytics — Hot Path Processing

## Concepts

Azure Stream Analytics (ASA) is a **real-time analytics service** that uses SQL-like queries to process streaming data. It's the fastest way to get from Event Hubs to actionable insights.

**Key Interview Concepts:**

- **Streaming Units (SU)**: Processing capacity. 1 SU = baseline. Scale up for more throughput.
- **Windowed Aggregations**: Group events by time windows (tumbling, hopping, sliding, session).
- **Watermarks**: Handle late-arriving data by defining how long to wait.
- **Reference Data**: Static lookup data joined with streaming data.
- **Temporal Joins**: Join two streams or a stream with reference data using time constraints.

## 3.1 Stream Analytics Job (Already Provisioned)

The job was created stopped. You'll configure inputs, outputs, and queries before starting.

## 3.2 Configure Input — Event Hub

**In Azure Portal:**

1. Open your Stream Analytics job
2. Go to **Inputs** → **+ Add stream input** → **Event Hub**
3. Configure:
   - **Alias**: `vehicle-telemetry`
   - **Subscription**: Your subscription
   - **Event Hub namespace**: `evhns-iot-fleet-{suffix}`
   - **Event Hub name**: `evh-vehicle-telemetry`
   - **Consumer group**: `cg-stream-analytics`
   - **Event serialization format**: JSON
   - **Encoding**: UTF-8

## 3.3 Configure Reference Input — Vehicle Lookup

1. Upload `data/reference/vehicles.csv` to ADLS Gen2 `reference/vehicles.csv`
2. In Stream Analytics → **Inputs** → **+ Add reference input** → **Blob storage/ADLS Gen2**
3. Configure:
   - **Alias**: `vehicle-reference`
   - **Storage Account**: Your ADLS Gen2
   - **Container**: `reference`
   - **Path Pattern**: `vehicles.csv`
   - **Event serialization format**: CSV (with header)

## 3.4 Configure Outputs

### Output 1: Cosmos DB (Real-Time State)

1. **Outputs** → **+ Add** → **Cosmos DB**
   - **Alias**: `cosmos-vehicle-state`
   - **Account**: Your Cosmos DB account
   - **Database**: `fleet-analytics`
   - **Container**: `vehicle-current-state`
   - **Document ID**: `vehicleId`

### Output 2: Cosmos DB (Speed Alerts)

1. **Outputs** → **+ Add** → **Cosmos DB**
   - **Alias**: `cosmos-speed-alerts`
   - **Database**: `fleet-analytics`
   - **Container**: `alerts`
   - **Document ID**: (auto-generate)

### Output 3: Power BI (Optional — Real-Time Dashboard)

1. **Outputs** → **+ Add** → **Power BI**
   - **Alias**: `pbi-fleet-dashboard`
   - **Workspace**: Your Power BI workspace
   - **Dataset Name**: `FleetRealtimeMetrics`
   - **Table Name**: `fleet_aggregations`

## 3.5 Write Stream Analytics Queries

### Understanding Window Types

```
TUMBLING WINDOW: Fixed, non-overlapping time blocks
|──── 1 min ────|──── 1 min ────|──── 1 min ────|

HOPPING WINDOW: Fixed windows that overlap (hop < window size)
|──── 5 min ──────|
    |──── 5 min ──────|
        |──── 5 min ──────|
(hop = 1 min)

SLIDING WINDOW: Window triggered by each event, looking back N seconds
Every event creates a window of the last N seconds

SESSION WINDOW: Dynamic windows based on activity gaps
|── events ──|  gap  |── events ──|  gap  |── events ──|
```

### Query 1: Real-Time Vehicle State (Latest Position)

Go to **Query** and enter this. This updates each vehicle's current state in Cosmos DB.

```sql
-- Query 1: Current vehicle state (latest telemetry per vehicle)
-- This uses the LAST() function to get the most recent event per vehicle
SELECT
    vehicleId,
    LAST(timestamp) OVER (PARTITION BY vehicleId LIMIT DURATION(minute, 5)) AS lastReportTime,
    LAST(latitude)  OVER (PARTITION BY vehicleId LIMIT DURATION(minute, 5)) AS latitude,
    LAST(longitude) OVER (PARTITION BY vehicleId LIMIT DURATION(minute, 5)) AS longitude,
    LAST(speed_kmh) OVER (PARTITION BY vehicleId LIMIT DURATION(minute, 5)) AS currentSpeed,
    LAST(fuel_level_pct) OVER (PARTITION BY vehicleId LIMIT DURATION(minute, 5)) AS fuelLevel,
    LAST(engine_temp_c)  OVER (PARTITION BY vehicleId LIMIT DURATION(minute, 5)) AS engineTemp,
    System.Timestamp() AS processedAt
INTO [cosmos-vehicle-state]
FROM [vehicle-telemetry]
GROUP BY vehicleId, SlidingWindow(minute, 5)
```

Copy the full combined query from `stream_analytics/queries/combined_query.asaql` into the Stream Analytics query editor.

## 3.6 Test the Query

1. In the Query editor, click **Test query**
2. Upload sample data from `stream_analytics/sample_data/sample_telemetry.json`
3. Verify results show:
   - Vehicle state updates
   - Speed alerts (for events > 120 km/h)
   - Fleet aggregations (per-minute counts)

## 3.7 Start the Job

```bash
az stream-analytics job start \
    --resource-group $RESOURCE_GROUP \
    --job-name $ASA_JOB_NAME \
    --output-start-mode "Now"
```

> **💰 Cost Warning**: Stream Analytics costs ~$3/day for 1 SU. **Stop the job when not actively testing.**

```bash
# Stop the job when done testing
az stream-analytics job stop \
    --resource-group $RESOURCE_GROUP \
    --job-name $ASA_JOB_NAME
```

## 3.8 End-to-End Test

1. **Start** the Stream Analytics job
2. **Run** the telemetry simulator: `python vehicle_telemetry_producer.py --vehicles 10 --interval 5`
3. **Check** Cosmos DB for real-time vehicle state updates
4. **Check** Cosmos DB alerts container for speed violations
5. **Stop** the Stream Analytics job when done

## Key Concepts for Interviews

### When to use which window type?

| Window       | Use Case                | Example                                          |
| ------------ | ----------------------- | ------------------------------------------------ |
| **Tumbling** | Regular fixed reports   | "Count events every 1 minute"                    |
| **Hopping**  | Overlapping analysis    | "5-minute average, updated every 1 minute"       |
| **Sliding**  | Per-event lookback      | "Alert if 3+ speed violations in last 5 minutes" |
| **Session**  | Activity-based grouping | "Group user clicks until 30s of inactivity"      |

### Stream Analytics vs. Spark Structured Streaming

| Aspect               | Stream Analytics        | Spark Streaming         |
| -------------------- | ----------------------- | ----------------------- |
| **Language**         | SQL-like                | Python/Scala            |
| **Latency**          | Sub-second              | Seconds (micro-batch)   |
| **Complexity**       | Low (managed)           | Medium-High             |
| **Cost**             | Per SU (always running) | Per cluster (can pause) |
| **Best for**         | Simple transformations  | Complex ML, joins       |
| **State management** | Built-in                | Manual checkpointing    |

### Handling Late Data

```sql
-- Allow events up to 10 seconds late
-- Events arriving after the watermark are dropped
TIMESTAMP BY timestamp
-- Configure late arrival tolerance in the job settings
```

In Azure Portal: Job → **Event ordering** → Set "Late arrival tolerance" to the acceptable delay.

## What's Next?

Proceed to [04_cosmos_db.md](04_cosmos_db.md) to set up the real-time state store.
