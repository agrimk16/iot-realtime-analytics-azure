# Step 6: Cold Path Analytics — Databricks Batch Processing

## Concepts

The **cold path** processes historical data that Event Hub Capture stored as Avro files in ADLS Gen2. Databricks provides batch analytics with PySpark for deeper insights that real-time processing can't do (ML, trend analysis, complex joins).

## 6.1 Mount ADLS Gen2 in Databricks

Use the same Databricks workspace pattern from your E-Commerce Lakehouse project.

```python
# In Databricks notebook: setup/mount_storage.py

# Recommended: Use service principal or Unity Catalog for production
# For learning: use access key from Key Vault

storage_account = dbutils.secrets.get(scope="iot-fleet", key="storage-account-name")
access_key = dbutils.secrets.get(scope="iot-fleet", key="storage-access-key")

configs = {
    f"fs.azure.account.key.{storage_account}.dfs.core.windows.net": access_key
}

# Mount raw data (Event Hub Capture Avro files)
dbutils.fs.mount(
    source=f"abfss://raw@{storage_account}.dfs.core.windows.net/",
    mount_point="/mnt/iot-fleet/raw",
    extra_configs=configs
)

# Mount processed data
dbutils.fs.mount(
    source=f"abfss://processed@{storage_account}.dfs.core.windows.net/",
    mount_point="/mnt/iot-fleet/processed",
    extra_configs=configs
)

# Mount curated data
dbutils.fs.mount(
    source=f"abfss://curated@{storage_account}.dfs.core.windows.net/",
    mount_point="/mnt/iot-fleet/curated",
    extra_configs=configs
)
```

## 6.2 Read Event Hub Capture (Avro → Delta)

```python
# In Databricks notebook: batch_analytics/ingest_capture_data.py

from pyspark.sql.functions import *
from pyspark.sql.types import *

# ----- Step 1: Read Avro files from Event Hub Capture -----
raw_avro = spark.read.format("avro").load("/mnt/iot-fleet/raw/telemetry/")

# Event Hub Capture wraps the actual event body in an Avro envelope
# The 'Body' field contains our JSON telemetry data as bytes
raw_events = raw_avro.select(
    col("Body").cast("string").alias("json_body"),
    col("EnqueuedTimeUtc").alias("enqueued_time"),
    col("SequenceNumber").alias("sequence_number")
)

# ----- Step 2: Parse JSON body into structured columns -----
telemetry_schema = StructType([
    StructField("vehicleId", StringType(), False),
    StructField("timestamp", TimestampType(), False),
    StructField("latitude", DoubleType(), True),
    StructField("longitude", DoubleType(), True),
    StructField("speed_kmh", IntegerType(), True),
    StructField("fuel_level_pct", DoubleType(), True),
    StructField("engine_temp_c", IntegerType(), True),
    StructField("tire_pressure_psi", IntegerType(), True),
    StructField("odometer_km", LongType(), True),
    StructField("driver_id", StringType(), True),
    StructField("route_id", StringType(), True),
    StructField("event_type", StringType(), True),
])

parsed_events = raw_events.select(
    from_json("json_body", telemetry_schema).alias("data"),
    "enqueued_time"
).select("data.*", "enqueued_time")

# ----- Step 3: Deduplicate (events may be replayed) -----
deduped_events = parsed_events.dropDuplicates(["vehicleId", "timestamp"])

# ----- Step 4: Add processing metadata -----
final_events = deduped_events.withColumn(
    "processing_date", current_date()
).withColumn(
    "ingestion_timestamp", current_timestamp()
)

# ----- Step 5: Write to Delta Lake (partitioned by date) -----
final_events.write \
    .format("delta") \
    .mode("append") \
    .partitionBy("processing_date") \
    .save("/mnt/iot-fleet/processed/telemetry")

print(f"Processed {final_events.count()} telemetry events")
```

## 6.3 Historical Fleet Analysis

```python
# In Databricks notebook: batch_analytics/historical_fleet_analysis.py

from pyspark.sql.functions import *
from pyspark.sql.window import Window

# Read processed telemetry from Delta Lake
telemetry = spark.read.format("delta").load("/mnt/iot-fleet/processed/telemetry")

# ----- Analysis 1: Driver Behavior Scoring -----
# Score drivers based on speeding frequency, hard braking, fuel efficiency
driver_scores = telemetry.groupBy("driver_id").agg(
    count("*").alias("total_events"),
    avg("speed_kmh").alias("avg_speed"),
    max("speed_kmh").alias("max_speed"),
    sum(when(col("speed_kmh") > 120, 1).otherwise(0)).alias("speeding_count"),
    avg("fuel_level_pct").alias("avg_fuel_level"),
    sum(when(col("engine_temp_c") > 100, 1).otherwise(0)).alias("overheat_count")
).withColumn(
    "speeding_rate", col("speeding_count") / col("total_events")
).withColumn(
    "safety_score",
    lit(100)
    - (col("speeding_rate") * 40)  # Penalize speeding
    - (col("overheat_count") * 0.5)  # Penalize overheating
).orderBy(col("safety_score").desc())

driver_scores.write \
    .format("delta") \
    .mode("overwrite") \
    .save("/mnt/iot-fleet/curated/driver_scores")

# ----- Analysis 2: Route Performance -----
# Average speed, fuel consumption, and trip duration per route
route_metrics = telemetry.groupBy("route_id").agg(
    countDistinct("vehicleId").alias("vehicles_used"),
    count("*").alias("total_events"),
    avg("speed_kmh").alias("avg_speed"),
    min("fuel_level_pct").alias("min_fuel_observed"),
    avg("engine_temp_c").alias("avg_engine_temp")
)

route_metrics.write \
    .format("delta") \
    .mode("overwrite") \
    .save("/mnt/iot-fleet/curated/route_metrics")

# ----- Analysis 3: Hourly Fleet Activity Heatmap -----
# Show activity patterns by hour of day and day of week
activity_heatmap = telemetry.withColumn(
    "hour_of_day", hour("timestamp")
).withColumn(
    "day_of_week", dayofweek("timestamp")
).groupBy("hour_of_day", "day_of_week").agg(
    countDistinct("vehicleId").alias("active_vehicles"),
    avg("speed_kmh").alias("avg_fleet_speed"),
    count("*").alias("event_count")
)

activity_heatmap.write \
    .format("delta") \
    .mode("overwrite") \
    .save("/mnt/iot-fleet/curated/fleet_activity_heatmap")

# ----- Analysis 4: Anomaly Detection (Z-Score) -----
# Flag events where engine temp is unusually high for that vehicle
vehicle_window = Window.partitionBy("vehicleId")

anomalies = telemetry.withColumn(
    "avg_temp", avg("engine_temp_c").over(vehicle_window)
).withColumn(
    "stddev_temp", stddev("engine_temp_c").over(vehicle_window)
).withColumn(
    "z_score", (col("engine_temp_c") - col("avg_temp")) / col("stddev_temp")
).filter(
    col("z_score") > 2.5  # Flag events > 2.5 standard deviations
).select(
    "vehicleId", "timestamp", "engine_temp_c",
    "z_score", "latitude", "longitude"
)

anomalies.write \
    .format("delta") \
    .mode("overwrite") \
    .save("/mnt/iot-fleet/curated/temperature_anomalies")

print("Historical analysis complete!")
print(f"  Driver scores:   {driver_scores.count()} drivers")
print(f"  Route metrics:   {route_metrics.count()} routes")
print(f"  Anomalies found: {anomalies.count()} events")
```

## 6.4 Delta Lake Optimizations

```python
# Optimize Delta tables for query performance
from delta.tables import DeltaTable

# Z-ORDER: Co-locate data by commonly queried columns
spark.sql("""
    OPTIMIZE delta.`/mnt/iot-fleet/processed/telemetry`
    ZORDER BY (vehicleId, timestamp)
""")

# VACUUM: Remove old versions (free up storage)
# Default retention: 7 days. Never set below 7 days in production.
spark.sql("""
    VACUUM delta.`/mnt/iot-fleet/processed/telemetry`
    RETAIN 168 HOURS
""")

# View Delta table history
spark.sql("""
    DESCRIBE HISTORY delta.`/mnt/iot-fleet/processed/telemetry`
""").show(5, truncate=False)
```

## Key Concepts for Interviews

### Lambda Architecture

```
                    ┌─── Hot Path (Stream Analytics) ──→ Real-time views
Events ──→ Event Hub ─┤
                    └─── Cold Path (Avro → Databricks) ──→ Historical views
                              ↓
                    Serving Layer (Cosmos DB + SQL)
```

**vs. Kappa Architecture** (simpler — cold path replays from the stream):

```
Events ──→ Event Hub / Kafka ──→ Stream Processor ──→ Views
                    ↑
            Replay for reprocessing
```

### When to use Lambda vs. Kappa?

|                  | Lambda                          | Kappa                     |
| ---------------- | ------------------------------- | ------------------------- |
| **Complexity**   | Higher (two code paths)         | Lower (one code path)     |
| **Reprocessing** | Batch job on cold path          | Replay stream from offset |
| **Best for**     | Different hot/cold requirements | Same logic for both       |
| **This project** | ✅ Hot = SQL, Cold = PySpark    |                           |

## What's Next?

Proceed to [07_monitoring_alerts.md](07_monitoring_alerts.md) to set up operational monitoring.
