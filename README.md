# Real-Time IoT Fleet Analytics on Azure

## Project Overview

An end-to-end **real-time analytics platform** that ingests vehicle telemetry data from a simulated IoT fleet, processes it through hot and cold paths, and delivers real-time alerts and historical insights.

This project demonstrates the **Lambda Architecture** pattern on Azure — combining real-time stream processing with batch analytics for comprehensive fleet management.

## Architecture

```
┌─────────────────┐     ┌──────────────┐     ┌─────────────────┐     ┌───────────────┐
│  IoT Simulator   │────▶│  Event Hubs   │────▶│ Stream Analytics │────▶│   Cosmos DB   │
│ (Python Script)  │     │  (Ingestion)  │     │   (Hot Path)     │     │ (Real-Time DB) │
└─────────────────┘     └──────┬───────┘     └────────┬────────┘     └───────────────┘
                               │                      │
                               │                      ▼
                               │              ┌───────────────┐
                               │              │Azure Functions │
                               │              │  (Alerts)      │
                               │              └───────────────┘
                               ▼
                        ┌──────────────┐     ┌─────────────────┐     ┌───────────────┐
                        │  ADLS Gen2    │────▶│   Databricks    │────▶│  Power BI /    │
                        │ (Cold Path)   │     │(Batch Analytics) │     │  Dashboard     │
                        └──────────────┘     └─────────────────┘     └───────────────┘
```

## Azure Services Used

| Service                    | Purpose                                    | Estimated Cost            |
| -------------------------- | ------------------------------------------ | ------------------------- |
| **Azure Event Hubs**       | Real-time event ingestion (Basic tier)     | ~$11/month                |
| **Azure Stream Analytics** | Hot path: windowed aggregations, alerts    | ~$3/day (stop when idle)  |
| **Azure Cosmos DB**        | Real-time vehicle state store (Serverless) | <$1/month for learning    |
| **Azure Functions**        | Serverless alert processing                | Free tier (1M executions) |
| **Azure Data Lake Gen2**   | Cold path: historical data storage         | <$1/month                 |
| **Azure Databricks**       | Batch analytics on historical data         | ~$3/day (auto-terminate)  |
| **Azure Key Vault**        | Secrets management                         | Free tier                 |
| **Azure Monitor**          | Logging and alerting                       | Free tier                 |

**💰 Total Cost: ~$5-10/day when actively running, <$1/day when paused**

## Key Skills Demonstrated

### Real-Time Processing (Hot Path)

- Event Hubs partitioning and consumer groups
- Stream Analytics SQL: tumbling, hopping, and sliding windows
- Real-time anomaly detection (speeding, geofence violations)
- Exactly-once processing semantics
- Late data handling with watermarks

### Event-Driven Architecture

- Azure Functions triggered by Stream Analytics
- Cosmos DB change feed for reactive patterns
- Event Hub capture for automatic cold path storage

### NoSQL Data Modeling

- Cosmos DB partition key design for high throughput
- Point reads vs. cross-partition queries
- TTL (Time-to-Live) for automatic data expiration

### Batch Analytics (Cold Path)

- Historical fleet analysis with PySpark
- Route optimization insights
- Driver behavior scoring
- Anomaly pattern detection over time

### Lambda Architecture

- Hot path: sub-second latency for alerts
- Cold path: comprehensive historical analysis
- Serving layer: Cosmos DB for real-time + SQL for historical

## Data Model

### Telemetry Event Schema

```json
{
  "vehicleId": "VH-001",
  "timestamp": "2025-03-12T10:30:00Z",
  "latitude": 40.7128,
  "longitude": -74.006,
  "speed_kmh": 85,
  "fuel_level_pct": 62.5,
  "engine_temp_c": 90,
  "tire_pressure_psi": 32,
  "odometer_km": 125430,
  "driver_id": "DRV-042",
  "route_id": "RT-NYC-BOS-01",
  "event_type": "telemetry"
}
```

## Interview Topics Covered

| Topic                                              | Where Demonstrated           |
| -------------------------------------------------- | ---------------------------- |
| Stream processing vs. batch processing             | Hot path vs. Cold path       |
| Windowed aggregations (tumbling, hopping, sliding) | Stream Analytics queries     |
| Late arriving data                                 | Watermark configuration      |
| Exactly-once vs. at-least-once delivery            | Event Hubs + checkpointing   |
| Cosmos DB partition key design                     | Container configuration      |
| Lambda vs. Kappa architecture                      | Overall architecture         |
| Event-driven serverless                            | Azure Functions + triggers   |
| Real-time dashboards                               | Power BI streaming dataset   |
| Cost optimization                                  | Auto-pause, serverless tiers |

## Quick Start

```bash
# 1. Configure variables
cp setup/variables.sh.template setup/variables.sh
vim setup/variables.sh

# 2. Provision Azure resources
bash setup/provision_resources.sh

# 3. Follow the implementation guide
# Start with implementation_guide/00_creation_order.md

# 4. Clean up when done
bash setup/teardown_resources.sh
```

## Implementation Guide

Follow the guides in order:

1. [Environment Setup](implementation_guide/01_environment_setup.md)
2. [Event Hubs Setup](implementation_guide/02_event_hubs_setup.md)
3. [Stream Analytics](implementation_guide/03_stream_analytics.md)
4. [Cosmos DB](implementation_guide/04_cosmos_db.md)
5. [Azure Functions](implementation_guide/05_azure_functions.md)
6. [Cold Path Analytics](implementation_guide/06_cold_path_analytics.md)
7. [Monitoring & Alerts](implementation_guide/07_monitoring_alerts.md)
8. [Dashboard & Reporting](implementation_guide/08_dashboard_reporting.md)
