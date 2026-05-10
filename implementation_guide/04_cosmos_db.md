# Step 4: Cosmos DB — Real-Time State Store

## Concepts

Azure Cosmos DB is a **globally distributed, multi-model NoSQL database**. In this project, it serves as the **serving layer** for real-time vehicle state and alerts.

**Key Interview Concepts:**

- **Partition Key**: The single most important design decision. Determines data distribution and query performance.
- **Request Units (RU)**: Throughput currency. 1 RU = reading a 1KB document by ID.
- **Serverless vs. Provisioned**: Serverless = pay per request (great for learning); Provisioned = reserved capacity.
- **Change Feed**: An ordered log of changes to documents — enables reactive patterns.
- **Consistency Levels**: Strong → Bounded Staleness → Session → Consistent Prefix → Eventual.

## 4.1 Cosmos DB Account (Already Provisioned)

The provisioning script created a **Serverless** Cosmos DB account with the SQL (Core) API.

## 4.2 Create Database and Containers

### Via Azure Portal:

1. Navigate to your Cosmos DB account
2. **Data Explorer** → **New Database**: `fleet-analytics`

### Container 1: Vehicle Current State

```
Database:       fleet-analytics
Container:      vehicle-current-state
Partition Key:  /vehicleId
```

**Why `/vehicleId`?**

- Each vehicle updates its own document → writes are evenly distributed
- Most queries are "Get current state for vehicle X" → single partition read (fast!)
- Fleet overview queries use cross-partition reads (acceptable for dashboards)

### Container 2: Alerts

```
Database:       fleet-analytics
Container:      alerts
Partition Key:  /vehicleId
TTL:            604800 (7 days — auto-delete old alerts)
```

**Why TTL?**

- Alerts are time-sensitive; old alerts lose value
- TTL automatically deletes expired documents → no cleanup jobs needed
- Saves storage costs and keeps queries fast

### Container 3: Fleet Aggregations

```
Database:       fleet-analytics
Container:      fleet-aggregations
Partition Key:  /windowEnd
TTL:            86400 (1 day)
```

### Via Azure CLI:

```bash
source setup/variables.sh

# Create database
az cosmosdb sql database create \
    --account-name $COSMOS_ACCOUNT \
    --resource-group $RESOURCE_GROUP \
    --name "fleet-analytics"

# Container: vehicle-current-state
az cosmosdb sql container create \
    --account-name $COSMOS_ACCOUNT \
    --resource-group $RESOURCE_GROUP \
    --database-name "fleet-analytics" \
    --name "vehicle-current-state" \
    --partition-key-path "/vehicleId"

# Container: alerts (with TTL)
az cosmosdb sql container create \
    --account-name $COSMOS_ACCOUNT \
    --resource-group $RESOURCE_GROUP \
    --database-name "fleet-analytics" \
    --name "alerts" \
    --partition-key-path "/vehicleId" \
    --default-ttl 604800

# Container: fleet-aggregations (with TTL)
az cosmosdb sql container create \
    --account-name $COSMOS_ACCOUNT \
    --resource-group $RESOURCE_GROUP \
    --database-name "fleet-analytics" \
    --name "fleet-aggregations" \
    --partition-key-path "/windowEnd" \
    --default-ttl 86400
```

## 4.3 Data Model Design

### Vehicle Current State Document

```json
{
  "id": "VH-001",
  "vehicleId": "VH-001",
  "lastReportTime": "2025-03-12T10:30:05Z",
  "latitude": 40.7128,
  "longitude": -74.006,
  "currentSpeed": 72,
  "fuelLevel": 62.5,
  "engineTemp": 90,
  "driverId": "DRV-042",
  "routeId": "RT-NYC-BOS-01",
  "status": "active",
  "processedAt": "2025-03-12T10:30:06Z"
}
```

**Design Notes:**

- `id` = `vehicleId` → enables point reads (1 RU cost!)
- Stream Analytics UPSERTs this document on every event
- Always reflects the LATEST known state of the vehicle

### Alert Document

```json
{
  "id": "ALR-20250312-103005-VH001",
  "vehicleId": "VH-001",
  "alertType": "SPEED_VIOLATION",
  "severity": "HIGH",
  "timestamp": "2025-03-12T10:30:05Z",
  "details": {
    "speed_kmh": 145,
    "speed_limit_kmh": 120,
    "latitude": 40.7589,
    "longitude": -73.9851
  },
  "acknowledged": false,
  "ttl": 604800
}
```

## 4.4 Query Patterns

### Query 1: Get Vehicle Current State (Point Read — 1 RU)

```sql
-- In Cosmos DB Data Explorer:
SELECT * FROM c WHERE c.vehicleId = 'VH-001'
```

This is a **point read** because `vehicleId` is the partition key. Cost: ~1 RU.

### Query 2: All Active Vehicles (Cross-Partition — Higher RU)

```sql
SELECT c.vehicleId, c.latitude, c.longitude, c.currentSpeed, c.status
FROM c
WHERE c.status = 'active'
```

Cross-partition scan. For a dashboard showing all vehicles on a map.

### Query 3: Recent Speed Alerts

```sql
SELECT * FROM c
WHERE c.alertType = 'SPEED_VIOLATION'
  AND c.timestamp > '2025-03-12T00:00:00Z'
ORDER BY c.timestamp DESC
```

### Query 4: Alerts By Vehicle

```sql
SELECT * FROM c
WHERE c.vehicleId = 'VH-001'
ORDER BY c.timestamp DESC
OFFSET 0 LIMIT 20
```

Single partition query — very efficient.

## 4.5 Verify Stream Analytics → Cosmos DB Flow

1. Start the Stream Analytics job (if stopped)
2. Run the simulator for 1 minute
3. In Cosmos DB Data Explorer, query `vehicle-current-state`:
   ```sql
   SELECT * FROM c
   ```
4. You should see documents for each simulated vehicle
5. Check the `alerts` container for any speed violations

## 4.6 Cosmos DB Change Feed (Advanced)

The Change Feed captures all inserts and updates in order. Use it for:

- Triggering Azure Functions when alerts are created
- Syncing data to other systems
- Building materialized views

We'll use this in the next step (Azure Functions) to process alerts.

## Key Concepts for Interviews

### Partition Key Design Rules

1. **High cardinality**: Many distinct values (vehicleId = good, status = bad)
2. **Even distribution**: Data spread evenly across partitions
3. **Query alignment**: Most queries should target a single partition
4. **Avoid hot partitions**: No single partition should get disproportionate traffic

### Consistency Levels (Most Asked Interview Question!)

| Level                 | Guarantee                         | Latency | Use Case                |
| --------------------- | --------------------------------- | ------- | ----------------------- |
| **Strong**            | Linearizable reads                | Highest | Financial transactions  |
| **Bounded Staleness** | Reads lag by K versions or T time | High    | Leaderboards, inventory |
| **Session** (Default) | Read your own writes              | Medium  | Most applications       |
| **Consistent Prefix** | No out-of-order reads             | Low     | Social feeds            |
| **Eventual**          | No ordering guarantee             | Lowest  | Analytics, logging      |

For this project: **Session consistency** — each vehicle reads its own latest state.

### Serverless vs. Provisioned Throughput

| Aspect             | Serverless                | Provisioned                |
| ------------------ | ------------------------- | -------------------------- |
| **Billing**        | Per request (RU consumed) | Per hour (reserved RUs)    |
| **Min cost**       | $0 when idle              | ~$24/month (400 RU/s)      |
| **Max throughput** | 5,000 RU/s                | Unlimited (scale up)       |
| **Best for**       | Dev/test, bursty traffic  | Production, steady traffic |

## What's Next?

Proceed to [05_azure_functions.md](05_azure_functions.md) to build serverless alert processing.
