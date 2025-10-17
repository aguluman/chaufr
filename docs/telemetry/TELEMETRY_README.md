# Chaufr Telemetry & Observability Setup

This directory contains the complete OpenTelemetry configuration for Chaufr, integrating with Grafana, Jaeger, and Azure Monitor for comprehensive observability.

## 📊 Overview

The telemetry system provides:
- **Distributed Tracing** via Jaeger
- **Metrics Collection** via Prometheus/Grafana
- **Structured Logging** with OpenTelemetry integration
- **Azure Application Insights** support for production

## 🏗️ Architecture

```
┌─────────────┐
│   Chaufr    │
│ Application │
└──────┬──────┘
       │ OpenTelemetry
       ▼
┌──────────────────┐
│ OTEL Collector   │◄── Aggregates & Routes
└─────┬────────────┘
      │
      ├──► Jaeger (Traces)      → Port 16686 (UI)
      ├──► Prometheus (Metrics) → Port 9090
      ├──► Grafana (Dashboards) → Port 3000
      └──► Azure Monitor (Prod)
```

## 🚀 Quick Start

### 1. Start Observability Stack

```bash
# Start all services (PostgreSQL, Jaeger, Prometheus, Grafana, OTEL Collector)
docker-compose up -d

# Check service health
docker-compose ps
```

### 2. Access Dashboards

- **Grafana**: http://localhost:3000 (admin/admin)
  - Pre-configured dashboards in "Chaufr" folder
  - Datasources: Prometheus & Jaeger auto-configured

- **Jaeger UI**: http://localhost:16686
  - View distributed traces
  - Search by service, operation, tags

- **Prometheus**: http://localhost:9090
  - Raw metrics queries
  - Target health status

- **OTEL Collector**: http://localhost:13133
  - Health check endpoint

### 3. Configure Application

Copy environment variables:
```bash
cp .env.example .env
```

Key telemetry variables in `.env`:
```bash
# Enable/disable telemetry
OTEL_ENABLED=true

# Service identification
OTEL_SERVICE_NAME=chaufr
OTEL_SERVICE_VERSION=1.0.0
ENVIRONMENT=development

# Backend endpoints
OTEL_EXPORTER_JAEGER_ENDPOINT=http://localhost:14268/api/traces
OTEL_EXPORTER_PROMETHEUS_ENDPOINT=http://localhost:9090
OTEL_EXPORTER_OTLP_ENDPOINT=http://localhost:4318

# Azure (production only)
APPLICATIONINSIGHTS_CONNECTION_STRING=InstrumentationKey=...
```

## 📁 Configuration Files

### `telemetry.ml`
Core OCaml module with:
- Environment-specific configurations
- Jaeger, Grafana, Azure Monitor settings
- Sampling strategies
- Resource attributes
- Logging configuration

### `prometheus.yml`
Prometheus scrape configuration:
- OTEL Collector metrics
- Application metrics
- Jaeger internal metrics
- PostgreSQL exporter (optional)

### `otel-collector-config.yaml`
OpenTelemetry Collector configuration:
- OTLP receivers (gRPC & HTTP)
- Processors (batch, memory limiter, resource)
- Exporters (Jaeger, Prometheus, logging)
- Service pipelines (traces, metrics, logs)

### `grafana/provisioning/`
Auto-provisioned Grafana setup:
- **datasources/**: Prometheus & Jaeger connections
- **dashboards/**: Pre-built Chaufr dashboards
  - Application overview
  - HTTP metrics
  - Database performance
  - Error tracking

## 🔧 Environment-Specific Configurations

### Development
- **Tracing**: AlwaysOn (100% sampling)
- **Metrics**: 15s export interval
- **Logs**: Debug level, plain format
- **Backends**: Local Jaeger & Prometheus

### Staging
- **Tracing**: 50% sampling ratio
- **Metrics**: 30s export interval
- **Logs**: Info level, structured format
- **Backends**: Docker services
- **Azure Monitor**: Enabled (50% sampling)

### Production
- **Tracing**: 10% sampling ratio
- **Metrics**: 60s export interval
- **Logs**: Info level, JSON format
- **Backends**: Cloud endpoints (configured via env vars)
- **Azure Monitor**: Enabled (10% sampling, adaptive)

### Test
- **Tracing**: Disabled
- **Metrics**: Disabled
- **Logs**: Warning level

## 📈 Metrics Collected

### HTTP Metrics
- `chaufr_http_requests_total` - Total HTTP requests
- `chaufr_http_request_duration_seconds` - Request duration histogram
- `chaufr_http_request_size_bytes` - Request body size
- `chaufr_http_response_size_bytes` - Response body size

### Database Metrics
- `chaufr_database_connections_active` - Active connections
- `chaufr_database_connections_idle` - Idle connections
- `chaufr_database_query_duration_seconds` - Query duration
- `chaufr_database_queries_total` - Total queries executed

### Runtime Metrics
- `chaufr_runtime_memory_bytes` - Memory usage
- `chaufr_runtime_gc_collections_total` - GC collections
- `chaufr_runtime_gc_pause_seconds` - GC pause duration

### Business Metrics
- `chaufr_user_registrations_total` - User signups
- `chaufr_rides_requested_total` - Ride requests
- `chaufr_rides_completed_total` - Completed rides
- `chaufr_drivers_online` - Online drivers count

## 🔍 Distributed Tracing

### Trace Context Propagation
Traces automatically propagate through:
- HTTP requests (via W3C Trace Context headers)
- Database queries
- External API calls
- Async operations

### Span Attributes
Each span includes:
- `service.name`, `service.version`
- `deployment.environment`
- `http.method`, `http.route`, `http.status_code`
- `db.system`, `db.statement`, `db.operation`
- Custom business attributes

### Sampling Strategies
- **AlwaysOn**: Sample all traces (dev/test)
- **AlwaysOff**: No sampling (disabled)
- **TraceIdRatioBased**: Percentage-based sampling
- **ParentBased**: Follow parent span decision

## 📝 Structured Logging

### Log Levels
- `Trace` - Detailed debug information
- `Debug` - Developer debugging
- `Info` - Informational messages
- `Warning` - Warning conditions
- `Error` - Error conditions
- `Fatal` - Critical failures

### Log Formats
- **Plain**: Human-readable (development)
- **Structured**: Key-value pairs (staging)
- **JSON**: Machine-parseable (production)

### Trace Context in Logs
Logs include trace IDs and span IDs for correlation:
```json
{
  "timestamp": "2025-10-17T10:30:45Z",
  "level": "info",
  "message": "User login successful",
  "trace_id": "a1b2c3d4e5f6g7h8i9j0",
  "span_id": "x1y2z3w4v5u6",
  "service": "chaufr",
  "environment": "production",
  "user_id": "12345"
}
```

## 🎯 Azure Monitor Integration

### Configuration
Set in `.env` or Azure App Settings:
```bash
APPLICATIONINSIGHTS_CONNECTION_STRING=InstrumentationKey=xxx;IngestionEndpoint=https://xxx.in.applicationinsights.azure.com/
```

### Features
- **Live Metrics**: Real-time telemetry stream
- **Adaptive Sampling**: Intelligent sample rate adjustment
- **Application Map**: Dependency visualization
- **Smart Detection**: Anomaly detection
- **Availability Tests**: Synthetic monitoring

### Resource Attributes
Auto-detected Azure attributes:
- `cloud.provider`: "azure"
- `cloud.region`: Azure region
- `cloud.resource.id`: Resource ID
- `host.type`: "azure-web-app"

## 🔧 Usage in Code

### Load Configuration
```ocaml
(* Load telemetry configuration *)
let config = Config.Telemetry.load_exn ()

(* Check if tracing is enabled *)
if config.tracing.enabled then
  (* Initialize tracing *)
  ...
```

### Environment Variables
```ocaml
(* Get current environment *)
let env = Config.Telemetry.get_environment ()

(* Get service name *)
let service = Sys.getenv_opt "OTEL_SERVICE_NAME" 
  |> Option.value ~default:"chaufr"
```

### Pretty Print Config
```ocaml
(* Debug configuration *)
Format.printf "%a@." Config.Telemetry.pp_config config
```

## 🐛 Troubleshooting

### Traces Not Appearing in Jaeger
1. Check Jaeger is running: `curl http://localhost:14268/api/traces`
2. Verify OTEL_ENABLED=true in .env
3. Check application logs for export errors
4. Ensure sampling strategy is not AlwaysOff

### Metrics Not in Prometheus
1. Check Prometheus targets: http://localhost:9090/targets
2. Verify OTEL Collector is running
3. Check collector health: `curl http://localhost:13133`
4. Review prometheus.yml scrape configs

### Grafana Dashboards Empty
1. Verify datasources configured: Grafana > Configuration > Data Sources
2. Check Prometheus data: http://localhost:9090/graph
3. Ensure metrics are being exported (check OTEL collector logs)
4. Test datasource connection in Grafana

### OTEL Collector Issues
```bash
# View collector logs
docker logs chaufr_otel_collector

# Check config validation
docker exec chaufr_otel_collector otelcol validate --config=/etc/otel-collector-config.yaml

# Restart collector
docker-compose restart otel-collector
```

## 📚 References

- [OpenTelemetry OCaml](https://github.com/imandra-ai/ocaml-opentelemetry)
- [Jaeger Documentation](https://www.jaegertracing.io/docs/)
- [Prometheus Documentation](https://prometheus.io/docs/)
- [Grafana Documentation](https://grafana.com/docs/)
- [Azure Application Insights](https://docs.microsoft.com/en-us/azure/azure-monitor/app/app-insights-overview)
- [OTEL Collector](https://opentelemetry.io/docs/collector/)

## 🎯 Next Steps

1. **Instrument Application Code**
   - Add tracing spans to handlers
   - Emit custom metrics
   - Structured logging integration

2. **Create Custom Dashboards**
   - Business KPIs dashboard
   - User journey analytics
   - Driver performance metrics

3. **Set Up Alerting**
   - Error rate thresholds
   - Latency SLOs
   - Database connection alerts

4. **Production Deployment**
   - Configure Azure Monitor
   - Set up remote OTEL collector
   - Enable adaptive sampling
   - Configure log aggregation

---

**Note**: This observability stack provides production-grade monitoring for Chaufr. Adjust sampling rates and export intervals based on traffic volume and monitoring costs.
