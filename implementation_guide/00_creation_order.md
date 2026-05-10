# Creation Order — IoT Real-Time Fleet Analytics

Follow this order to build the project from scratch.

## Phase 1: Foundation

| Step | Guide                                              | What You'll Build                    |
| ---- | -------------------------------------------------- | ------------------------------------ |
| 1    | [01_environment_setup.md](01_environment_setup.md) | Resource Group, ADLS Gen2, Key Vault |

## Phase 2: Real-Time Ingestion

| Step | Guide                                            | What You'll Build                                           |
| ---- | ------------------------------------------------ | ----------------------------------------------------------- |
| 2    | [02_event_hubs_setup.md](02_event_hubs_setup.md) | Event Hub namespace, hub, consumer groups, Python simulator |

## Phase 3: Hot Path Processing

| Step | Guide                                            | What You'll Build                                   |
| ---- | ------------------------------------------------ | --------------------------------------------------- |
| 3    | [03_stream_analytics.md](03_stream_analytics.md) | Stream Analytics job, windowed queries, alert rules |
| 4    | [04_cosmos_db.md](04_cosmos_db.md)               | Cosmos DB account, containers, partition strategy   |
| 5    | [05_azure_functions.md](05_azure_functions.md)   | Alert processor function, Cosmos DB trigger         |

## Phase 4: Cold Path & Analytics

| Step | Guide                                                  | What You'll Build                             |
| ---- | ------------------------------------------------------ | --------------------------------------------- |
| 6    | [06_cold_path_analytics.md](06_cold_path_analytics.md) | Event Hub Capture, Databricks batch analytics |

## Phase 5: Operations

| Step | Guide                                                  | What You'll Build                         |
| ---- | ------------------------------------------------------ | ----------------------------------------- |
| 7    | [07_monitoring_alerts.md](07_monitoring_alerts.md)     | Azure Monitor, Log Analytics, alert rules |
| 8    | [08_dashboard_reporting.md](08_dashboard_reporting.md) | Power BI real-time dashboard              |

## Cost Management Tips

- **Stop Stream Analytics** when not actively learning (~$3/day savings)
- **Cosmos DB Serverless** only charges per request (pennies for learning)
- **Azure Functions Consumption** plan = nearly free
- **Databricks cluster auto-terminate** after 15 minutes of inactivity
- **Run teardown script** when taking breaks longer than a day
