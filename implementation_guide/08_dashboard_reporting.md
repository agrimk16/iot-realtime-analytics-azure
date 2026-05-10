# Step 8: Dashboard & Reporting

## 8.1 Power BI Real-Time Dashboard

### Option A: Stream Analytics → Power BI (Real-Time Streaming)

If you configured the Power BI output in Stream Analytics:

1. Open **Power BI Service** (app.powerbi.com)
2. Navigate to your workspace
3. Find the dataset: `FleetRealtimeMetrics`
4. Create a **Dashboard** → **+ Add tile** → **Real-time data**
5. Select your streaming dataset
6. Add tiles for:
   - **Card**: Total active vehicles
   - **Map**: Vehicle locations (latitude/longitude)
   - **Gauge**: Average fleet speed
   - **Line chart**: Events per minute over time

### Option B: Cosmos DB → Power BI (Near Real-Time)

1. Open **Power BI Desktop**
2. **Get Data** → **Azure Cosmos DB**
3. Enter your Cosmos DB endpoint and key
4. Select database: `fleet-analytics`
5. Import containers: `vehicle-current-state`, `alerts`
6. Build reports:
   - Vehicle location map
   - Alert timeline
   - Speed distribution histogram

### Option C: Databricks → Power BI (Historical Analytics)

1. In Databricks, create SQL tables from curated Delta data:

   ```sql
   CREATE TABLE IF NOT EXISTS fleet_analytics.driver_scores
   USING DELTA
   LOCATION '/mnt/iot-fleet/curated/driver_scores';

   CREATE TABLE IF NOT EXISTS fleet_analytics.route_metrics
   USING DELTA
   LOCATION '/mnt/iot-fleet/curated/route_metrics';

   CREATE TABLE IF NOT EXISTS fleet_analytics.fleet_activity
   USING DELTA
   LOCATION '/mnt/iot-fleet/curated/fleet_activity_heatmap';
   ```

2. In Power BI Desktop → **Get Data** → **Azure Databricks**
3. Connect using the Databricks workspace URL and token
4. Build historical reports:
   - Driver safety scorecards
   - Route efficiency comparisons
   - Activity heatmap (hour vs. day of week)

## 8.2 Dashboard Design Recommendations

### Real-Time Fleet Operations Page

| Tile              | Type  | Source                    |
| ----------------- | ----- | ------------------------- |
| Active Vehicles   | Card  | Stream Analytics          |
| Vehicle Map       | Map   | Cosmos DB (current state) |
| Current Avg Speed | Gauge | Stream Analytics          |
| Live Event Stream | Table | Stream Analytics          |
| Recent Alerts     | Table | Cosmos DB (alerts)        |

### Historical Analytics Page

| Tile                 | Type         | Source     |
| -------------------- | ------------ | ---------- |
| Driver Safety Scores | Bar chart    | Databricks |
| Route Performance    | Scatter plot | Databricks |
| Activity Heatmap     | Matrix       | Databricks |
| Speed Trend          | Line chart   | Databricks |
| Anomaly Count        | Card         | Databricks |

## 8.3 Project Completion Checklist

- [ ] Event Hubs receiving simulated telemetry
- [ ] Stream Analytics processing events in real-time
- [ ] Cosmos DB storing vehicle state and alerts
- [ ] Azure Functions processing alerts from Change Feed
- [ ] Event Hub Capture storing Avro files in ADLS Gen2
- [ ] Databricks batch analytics producing curated tables
- [ ] Monitoring and alerts configured
- [ ] Dashboard showing real-time and historical views

## 8.4 Clean Up Resources

When you're done learning, tear down to stop all costs:

```bash
bash setup/teardown_resources.sh
```

Or stop individual services:

```bash
# Stop Stream Analytics (biggest cost saver)
az stream-analytics job stop --resource-group $RESOURCE_GROUP --job-name $ASA_JOB_NAME

# Databricks clusters auto-terminate after 15 min of inactivity
```

## Congratulations!

You've built a complete **Lambda Architecture** on Azure with:

- Real-time ingestion (Event Hubs)
- Hot path processing (Stream Analytics → Cosmos DB)
- Serverless event handling (Azure Functions)
- Cold path analytics (Event Hub Capture → ADLS → Databricks)
- Operational monitoring (Azure Monitor + Log Analytics)
- Dashboards (Power BI)
