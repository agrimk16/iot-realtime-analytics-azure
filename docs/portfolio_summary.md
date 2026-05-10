# IoT Real-Time Fleet Analytics — Portfolio Summary

## Project Title

**Real-Time IoT Fleet Analytics Platform on Azure**

## One-Line Summary

End-to-end Lambda Architecture processing vehicle telemetry in real-time using Event Hubs, Stream Analytics, Cosmos DB, and Azure Functions, with batch analytics via Databricks.

## Business Problem

A fleet management company needs to:

- Track 100+ vehicles in real-time across the country
- Detect speeding violations and engine anomalies instantly
- Provide historical analytics for route optimization and driver safety scoring
- Alert fleet managers to critical events within seconds

## Technical Highlights

| Component       | Technology                                 | Pattern                                                         |
| --------------- | ------------------------------------------ | --------------------------------------------------------------- |
| **Ingestion**   | Azure Event Hubs                           | Partitioned streaming with consumer groups                      |
| **Hot Path**    | Azure Stream Analytics                     | Tumbling/sliding windows, real-time alerts                      |
| **State Store** | Azure Cosmos DB (Serverless)               | Partition key design, TTL, Change Feed                          |
| **Serverless**  | Azure Functions                            | Cosmos DB trigger, HTTP API                                     |
| **Cold Path**   | Event Hub Capture → ADLS Gen2 → Databricks | Avro → Delta Lake batch processing                              |
| **Analytics**   | PySpark                                    | Driver scoring, anomaly detection (Z-score), route optimization |
| **Monitoring**  | Azure Monitor + Log Analytics              | KQL queries, metric alerts                                      |
| **Dashboard**   | Power BI                                   | Real-time streaming dataset                                     |

## Architecture Pattern

**Lambda Architecture** — Separate hot path (real-time, low-latency) and cold path (batch, comprehensive), unified through a serving layer.

## Key Interview Discussion Points

1. **Why Lambda over Kappa?** Different processing requirements for hot vs. cold paths
2. **Cosmos DB partition key choice**: vehicleId for even distribution and single-partition reads
3. **Stream Analytics window types**: When to use tumbling vs. sliding vs. session windows
4. **Event Hub Capture**: Zero-code cold path — Avro files automatically land in ADLS
5. **Serverless trade-offs**: Cold start latency vs. cost savings on the Functions consumption plan
6. **Exactly-once semantics**: Checkpointing in Event Hubs + idempotent writes to Cosmos DB

## Skills Demonstrated

- [x] Real-time stream processing
- [x] Event-driven architecture
- [x] NoSQL data modeling (Cosmos DB)
- [x] Serverless computing (Azure Functions)
- [x] Lambda Architecture (hot + cold paths)
- [x] PySpark batch analytics
- [x] Delta Lake
- [x] Monitoring & alerting (KQL, Azure Monitor)
- [x] Infrastructure provisioning (Azure CLI)
- [x] Cost optimization (serverless, auto-terminate, stop-when-idle)
