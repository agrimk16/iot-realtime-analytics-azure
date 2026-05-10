
# IoT Real-Time Analytics Platform on Azure
 
> Real-time telemetry ingestion pipeline — streaming millions of sensor events through Azure Event Hubs into Spark Structured Streaming, with live windowed aggregations written to Delta Lake.
 
[![Spark Streaming](https://img.shields.io/badge/Spark%20Streaming-E25A1C?style=flat&logo=apache-spark&logoColor=white)](https://spark.apache.org/streaming/)
[![Event Hubs](https://img.shields.io/badge/Azure%20Event%20Hubs-0078D4?style=flat&logo=microsoft-azure&logoColor=white)](https://azure.microsoft.com/en-us/products/event-hubs)
[![Delta Lake](https://img.shields.io/badge/Delta%20Lake-00ADD8?style=flat&logo=databricks&logoColor=white)](https://delta.io)
[![FastAPI](https://img.shields.io/badge/FastAPI-009688?style=flat&logo=fastapi&logoColor=white)](https://fastapi.tiangolo.com)
 
---
 
## 🏗️ Architecture
 
```mermaid
flowchart TD
    A[IoT Devices / Sensors\nDevice Simulator] --> B[Azure Event Hubs\nKafka-compatible · 8 partitions]
    B --> C[Databricks\nSpark Structured Streaming\n30s micro-batch trigger]
    C --> D{Parse & Validate\nSchema enforcement\nNull filtering}
    D --> E[ADLS Gen2\nDelta Lake\nRaw stream archive]
    D --> F[Windowed Aggregations\n5-min · 1-hour tumbling windows\nDevice KPIs: avg temp · error rate]
    F --> G[Azure SQL\nLive Aggregates\nDashboard-ready]
    G --> H[FastAPI\nAlert Service\nThreshold breach notifications]
```
 
---
 
## 📂 Folder Structure
 
```
iot-realtime-analytics-azure/
├── streaming/
│   ├── event_hub_consumer.py       # Spark Structured Streaming reader
│   ├── device_event_parser.py      # Schema enforcement + parsing
│   └── aggregations.py             # Windowed aggregations (5min, 1hr)
├── simulator/
│   └── iot_device_simulator.py     # Generates mock IoT events
├── notebooks/
│   └── streaming_pipeline.py       # Databricks notebook: end-to-end
├── serving/
│   └── alert_api.py                # FastAPI threshold alert endpoint
├── data/
│   └── sample_events.json          # Sample IoT event payloads
├── tests/
│   └── test_parser.py
├── requirements.txt
└── README.md
```
 
---
 
## ✨ Key Features
 
- **Spark Structured Streaming** with 30-second micro-batch trigger intervals
- **Windowed Aggregations** — 5-min and 1-hour tumbling windows for device KPIs
- **Exactly-once semantics** via Delta Lake sink + ADLS checkpointing
- **IoT Simulator** — generates realistic sensor events for local/dev testing
- **FastAPI Alert Service** — fires notifications on threshold breaches
---
 
## 🧠 Design Decisions
 
**Why Spark Structured Streaming over Azure Stream Analytics?**
Stream Analytics has no Python UDFs, no Delta Lake sink, and no reuse of existing PySpark logic. Databricks gives a unified compute layer for both batch and streaming.
 
**Why 30-second micro-batches?**
Business requirement was alerts within 60 seconds. 30s batches give headroom while keeping costs lower than true millisecond streaming.
 
---
 
## 📖 Related Reading
 
- [PySpark Performance Tuning: Practical Lessons](https://medium.com/@agrimk16/pyspark-performance-tuning-practical-lessons-for-data-engineers-602a402b614c)
- [Mastering Delta Lake Performance](https://medium.com/@agrimk16/mastering-delta-lake-performance-z-ordering-vs-liquid-clustering-in-2025-d59023b9c9be)
---
 
## 🔗 More Projects
 
| Repo | Description |
|---|---|
| [ecommerce-data-lakehouse-azure](https://github.com/agrimk16/ecommerce-data-lakehouse-azure) | Medallion lakehouse with ADF + Databricks |
| [retail-dbt-pipeline-azure](https://github.com/agrimk16/retail-dbt-pipeline-azure) | ELT with dbt on Databricks |
| [Portfolio Index](https://github.com/agrimk16/azure-data-engineering-portfolio) | All projects overview |
 
---
 
**Agrim Kumar** · [LinkedIn](https://linkedin.com/in/agrimk) · [Medium](https://medium.com/@agrimk16)
