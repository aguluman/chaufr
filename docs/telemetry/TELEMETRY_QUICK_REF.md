# Chaufr Telemetry - Quick Reference Card

## 🚀 Getting Started (30 seconds)

```bash
# 1. Start observability stack
docker-compose up -d jaeger prometheus grafana otel-collector

# 2. Access dashboards
# Grafana:    http://localhost:3000 (admin/admin)
# Jaeger:     http://localhost:16686
# Prometheus: http://localhost:9090
```

## 📊 Default Ports

| Service          | Port  | Purpose                |
|------------------|-------|------------------------|
| Grafana          | 3000  | Dashboards & UI        |
| Prometheus       | 9090  | Metrics storage        |
| Jaeger UI        | 16686 | Trace visualization    |
| Jaeger Collector | 14268 | Trace ingestion (HTTP) |
| Jaeger Agent     | 6831  | Trace ingestion (UDP)  |
| OTEL Collector   | 4318  | OTLP HTTP endpoint     |
| OTEL Collector   | 4317  | OTLP gRPC endpoint     |
| OTEL Health      | 13133 | Health check           |

## 🔧 Environment Variables

```bash
# Essential
OTEL_ENABLED=true
OTEL_SERVICE_NAME=chaufr
ENVIRONMENT=development

# Backends
OTEL_EXPORTER_JAEGER_ENDPOINT=http://localhost:14268/api/traces
OTEL_EXPORTER_PROMETHEUS_ENDPOINT=http://localhost:9090
OTEL_EXPORTER_OTLP_ENDPOINT=http://localhost:4318

# Azure (production)
APPLICATIONINSIGHTS_CONNECTION_STRING=InstrumentationKey=...

# Logging
LOG_LEVEL=debug  # trace|debug|info|warning|error|fatal
```

## 📈 Key Metrics

```promql
# HTTP Request Rate
rate(chaufr_http_requests_total[5m])

# Request Duration (p95)
histogram_quantile(0.95, rate(chaufr_http_request_duration_seconds_bucket[5m]))

# Error Rate
sum(rate(chaufr_http_requests_total{status=~"5.."}[5m]))

# Database Connections
chaufr_database_connections_active
chaufr_database_connections_idle

# Query Duration (p99)
histogram_quantile(0.99, rate(chaufr_database_query_duration_seconds_bucket[5m]))
```

## 🔍 Trace Search (Jaeger)

```
# Find traces by service
service=chaufr

# Find slow traces
minDuration=1s

# Find traces with errors
tags=error=true

# Find by operation
operation=GET:/api/rides
```

## 🏗️ Configuration Loading (OCaml)

```ocaml
(* Simple load *)
let config = Config.Telemetry.load_exn ()

(* With error handling *)
match Config.Telemetry.load () with
| Ok config -> 
    (* Use config *)
    if config.tracing.enabled then ...
| Error err -> 
    (* Handle error *)
    Printf.eprintf "Config error: %s\n" ...

(* Debug print *)
Format.printf "%a@." Config.Telemetry.pp_config config

(* Get environment *)
let env = Config.Telemetry.get_environment ()
```

## 🎯 Environment Defaults

| Setting              | Dev    | Staging | Production |
|---------------------|--------|---------|------------|
| Trace Sampling      | 100%   | 50%     | 10%        |
| Metrics Interval    | 15s    | 30s     | 60s        |
| Log Level           | Debug  | Info    | Info       |
| Log Format          | Plain  | Struct  | JSON       |
| Azure Monitor       | Off    | On      | On         |
| Local Backends      | Yes    | Docker  | Cloud      |

## 🐛 Troubleshooting

```bash
# Check services running
docker-compose ps

# Check OTEL Collector logs
docker logs chaufr_otel_collector

# Check Collector health
curl http://localhost:13133

# Validate Collector config
docker exec chaufr_otel_collector otelcol validate \
  --config=/etc/otel-collector-config.yaml

# Check Prometheus targets
curl http://localhost:9090/api/v1/targets | jq

# Restart services
docker-compose restart jaeger prometheus grafana otel-collector
```

## 📂 File Locations

```
config/
├── telemetry.ml                    # Main config module
├── prometheus.yml                  # Prometheus scrape config
├── otel-collector-config.yaml      # OTEL Collector config
├── TELEMETRY_README.md             # Full documentation
└── grafana/provisioning/
    ├── datasources/
    │   └── datasources.yml         # Auto-configured datasources
    └── dashboards/
        ├── dashboards.yml          # Dashboard providers
        └── json/
            └── chaufr-overview.json # Pre-built dashboard
```

## 🎨 Grafana Dashboard

**Pre-configured panels:**
- HTTP Request Rate
- Request Duration (p95, p99)
- 5xx Error Rate
- Database Connection Pool
- Database Query Duration

**Access:** Grafana → Dashboards → Chaufr → Application Overview

## 📝 Log Correlation

Logs include trace context for correlation:

```json
{
  "timestamp": "2025-10-17T10:30:45Z",
  "level": "info",
  "message": "Request processed",
  "trace_id": "a1b2c3d4e5f6g7h8",
  "span_id": "x1y2z3w4",
  "service": "chaufr"
}
```

Copy `trace_id` → Paste in Jaeger search → View full trace

## ⚡ Quick Commands

```bash
# Start only telemetry stack (no app)
docker-compose up -d jaeger prometheus grafana otel-collector

# Stop telemetry stack
docker-compose stop jaeger prometheus grafana otel-collector

# Remove and restart (fresh state)
docker-compose down -v
docker-compose up -d

# View all logs
docker-compose logs -f

# View specific service logs
docker-compose logs -f grafana
```

## 🔗 Direct Links

After starting services:
- 📊 [Grafana Dashboards](http://localhost:3000/dashboards)
- 📊 [Grafana Explore](http://localhost:3000/explore)
- 🔍 [Jaeger Search](http://localhost:16686/search)
- 📈 [Prometheus Graph](http://localhost:9090/graph)
- 📈 [Prometheus Targets](http://localhost:9090/targets)
- ✅ [OTEL Health](http://localhost:13133)

## 💡 Tips

1. **Start telemetry stack before app** for immediate data collection
2. **Use Grafana Explore** for ad-hoc metric queries
3. **Check Prometheus targets** if metrics are missing
4. **Search Jaeger by tags** for better trace filtering
5. **Use trace_id from logs** to correlate logs and traces

---

**Need more details?** See `config/TELEMETRY_README.md`
