# OpenTelemetry Integration - Usage Guide

This guide shows you how to use the OpenTelemetry integration in Chaufr.

## Quick Start

### 1. Initialize Telemetry

In your main.ml or application entry point:

```ocaml
let () =
  (* Load configuration from environment variables *)
  let telemetry_config = Config.Telemetry.load_exn () in
  
  (* Initialize the telemetry system (async) *)
  Lwt_main.run (Config.Telemetry.initialize_async telemetry_config);
  
  (* Your application code *)
  ...
```

### 2. Environment Variables

Configure telemetry via environment variables:

```bash
# Enable/disable telemetry
OTEL_ENABLED=true

# Service identification
OTEL_SERVICE_NAME=chaufr
OTEL_SERVICE_VERSION=1.0.0

# Environment
ENVIRONMENT=development  # or staging, production, test

# Jaeger tracing
OTEL_EXPORTER_JAEGER_ENDPOINT=http://localhost:14268/api/traces

# Prometheus metrics
OTEL_EXPORTER_PROMETHEUS_ENDPOINT=http://localhost:9090

# OTLP collector
OTEL_EXPORTER_OTLP_ENDPOINT=http://localhost:4318

# Azure Application Insights
APPLICATIONINSIGHTS_CONNECTION_STRING=InstrumentationKey=...

# Logging
LOG_LEVEL=debug  # trace, debug, info, warning, error, fatal
```

## Structured Logging

### Create a Log Source

```ocaml
let src = Config.Telemetry.src_of_string "chaufr.rides"
```

### Log Messages

```ocaml
(* Different log levels *)
Config.Telemetry.Log.debug src (fun m -> m "Detailed debug information");
Config.Telemetry.Log.info src (fun m -> m "Informational message");
Config.Telemetry.Log.warn src (fun m -> m "Warning message");
Config.Telemetry.Log.error src (fun m -> m "Error occurred: %s" error_msg);

(* Log with trace context *)
Config.Telemetry.Log.info_with_trace trace_id span_id src 
  "Processing request for user %s" user_id;
```

## Distributed Tracing

### Basic Span Creation

```ocaml
let process_ride_request request_data =
  let open Lwt.Syntax in
  let* result = Config.Telemetry.Trace.with_span
    ~name:"process_ride_request"
    ~attributes:[
      ("ride.type", "standard");
      ("user.id", request_data.user_id);
      ("pickup.location", request_data.pickup);
    ]
    (fun () ->
      (* Your business logic here *)
      let* driver = find_available_driver () in
      let* ride = create_ride request_data driver in
      Lwt.return ride
    )
  in
  Lwt.return result
```

### Adding Events to Spans

```ocaml
Config.Telemetry.Trace.add_event 
  ~name:"driver_found" 
  ~attributes:[("driver.id", driver_id)] 
  ();

Config.Telemetry.Trace.add_event 
  ~name:"payment_processed" 
  ~attributes:[("amount", "25.50"); ("currency", "GBP")] 
  ();
```

### Setting Span Attributes

```ocaml
Config.Telemetry.Trace.set_attribute 
  ~key:"ride.status" 
  ~value:"completed" 
  ();

Config.Telemetry.Trace.set_attribute 
  ~key:"driver.rating" 
  ~value:"4.8" 
  ();
```

### Recording Exceptions

```ocaml
let handle_request request =
  let open Lwt.Syntax in
  Lwt.catch
    (fun () ->
      (* Process request *)
      process_ride_request request
    )
    (fun exn ->
      (* Record the exception in the current span *)
      Config.Telemetry.Trace.record_exception exn;
      Lwt.fail exn
    )
```

## Metrics Collection

### Create Metrics

```ocaml
(* Counter - for incrementing values *)
let ride_requests_counter = Config.Telemetry.Metrics.create_counter
  ~name:"chaufr.rides.requests"
  ~description:"Total number of ride requests"
  ()

(* Histogram - for distributions (latencies, sizes) *)
let ride_duration_histogram = Config.Telemetry.Metrics.create_histogram
  ~name:"chaufr.rides.duration"
  ~description:"Ride duration in seconds"
  ~boundaries:[60.0; 300.0; 600.0; 1200.0; 1800.0; 3600.0]
  ()

(* Gauge - for current values *)
let active_rides_gauge = Config.Telemetry.Metrics.create_gauge
  ~name:"chaufr.rides.active"
  ~description:"Number of currently active rides"
  ()
```

### Record Metric Values

```ocaml
(* Increment counter *)
Config.Telemetry.Metrics.counter_add ride_requests_counter
  ~value:1.0
  ~attributes:[
    ("pickup.city", "London");
    ("ride.type", "standard");
  ];

(* Record histogram value *)
Config.Telemetry.Metrics.histogram_record ride_duration_histogram
  ~value:duration_seconds
  ~attributes:[
    ("driver.id", driver_id);
    ("success", "true");
  ];

(* Set gauge value *)
Config.Telemetry.Metrics.gauge_set active_rides_gauge
  ~value:(float_of_int active_count)
  ~attributes:[("city", "London")];
```

## HTTP Request Instrumentation

### Automatic Tracing Middleware

Add tracing to all HTTP requests:

```ocaml
let app =
  Dream.logger
  @@ Config.Telemetry.Http.tracing_middleware
  @@ Dream.router routes
```

### Combined Tracing and Metrics

```ocaml
(* Create metrics *)
let request_counter = Config.Telemetry.Metrics.create_counter
  ~name:"http.requests.total"
  ~description:"Total HTTP requests"
  ()

let request_duration = Config.Telemetry.Metrics.create_histogram
  ~name:"http.request.duration"
  ~description:"HTTP request duration in seconds"
  ~boundaries:[0.005; 0.01; 0.025; 0.05; 0.1; 0.25; 0.5; 1.0; 2.5; 5.0]
  ()

(* Apply middleware *)
let app =
  Dream.logger
  @@ Config.Telemetry.Http.telemetry_middleware
       ~request_counter_opt:(Some request_counter)
       ~request_duration_opt:(Some request_duration)
  @@ Dream.router routes
```

## Database Query Instrumentation

### Trace Database Queries

```ocaml
let get_user_by_id user_id =
  let open Lwt.Syntax in
  let query = "SELECT * FROM users WHERE id = ?" in
  
  let* user = Config.Telemetry.Database.with_query_span
    ~query
    ~attributes:[
      ("db.system", "postgresql");
      ("db.name", "chaufr");
      ("db.operation", "SELECT");
      ("db.table", "users");
    ]
    (fun () ->
      (* Execute the actual database query *)
      let* result = Caqti_lwt.Pool.use 
        (fun conn -> execute_query conn user_id) 
        db_pool 
      in
      Lwt.return result
    )
  in
  Lwt.return user
```

## Complete Example

Here's a complete example showing how to instrument a ride request handler:

```ocaml
let handle_ride_request request =
  let open Lwt.Syntax in
  
  (* Create a log source for this module *)
  let src = Config.Telemetry.src_of_string "chaufr.handlers.rides" in
  
  (* Parse request *)
  let* body = Dream.body request in
  let ride_data = parse_ride_request body in
  
  (* Create metrics *)
  let requests_counter = Config.Telemetry.Metrics.create_counter
    ~name:"rides.requests.total"
    ~description:"Total ride requests"
    ()
  in
  
  (* Increment request counter *)
  Config.Telemetry.Metrics.counter_add requests_counter
    ~value:1.0
    ~attributes:[("pickup.city", ride_data.pickup_city)];
  
  (* Trace the entire operation *)
  let* result = Config.Telemetry.Trace.with_span
    ~name:"handle_ride_request"
    ~attributes:[
      ("user.id", ride_data.user_id);
      ("pickup.city", ride_data.pickup_city);
      ("dropoff.city", ride_data.dropoff_city);
    ]
    (fun () ->
      Lwt.catch
        (fun () ->
          (* Log the request *)
          Config.Telemetry.Log.info src (fun m -> 
            m "Processing ride request for user %s" ride_data.user_id);
          
          (* Add event *)
          Config.Telemetry.Trace.add_event 
            ~name:"request_validated" 
            ~attributes:[] ();
          
          (* Find driver with database tracing *)
          let* driver = Config.Telemetry.Database.with_query_span
            ~query:"SELECT * FROM drivers WHERE available = true LIMIT 1"
            ~attributes:[
              ("db.system", "postgresql");
              ("db.table", "drivers");
            ]
            (fun () -> find_available_driver ())
          in
          
          Config.Telemetry.Trace.set_attribute 
            ~key:"driver.id" 
            ~value:driver.id ();
          
          (* Create ride *)
          let* ride = create_ride ride_data driver in
          
          Config.Telemetry.Log.info src (fun m -> 
            m "Ride %s created successfully" ride.id);
          
          Config.Telemetry.Trace.set_attribute 
            ~key:"ride.status" 
            ~value:"created" ();
          
          Lwt.return ride
        )
        (fun exn ->
          (* Record exception *)
          Config.Telemetry.Trace.record_exception exn;
          Config.Telemetry.Log.error src (fun m -> 
            m "Failed to process ride request: %s" (Printexc.to_string exn));
          Lwt.fail exn
        )
    )
  in
  
  (* Return response *)
  Dream.json (Yojson.Basic.to_string (ride_to_json result))
```

## Configuration by Environment

The telemetry system automatically adjusts based on the environment:

### Development
- Log level: Debug
- Sampling: 100% (all traces)
- Endpoints: localhost
- Live metrics: Disabled

### Staging
- Log level: Info
- Sampling: 50%
- Endpoints: Internal collectors
- Live metrics: Enabled

### Production
- Log level: Info
- Sampling: 10%
- Endpoints: Production collectors
- Azure Monitor: Enabled
- Live metrics: Enabled

## Best Practices

1. **Create specific log sources**: Use descriptive names like `"chaufr.handlers.auth"`, `"chaufr.services.payment"`

2. **Add meaningful attributes**: Include business context in spans and metrics
   ```ocaml
   ~attributes:[
     ("user.id", user_id);
     ("tenant.id", tenant_id);
     ("operation.type", "payment");
   ]
   ```

3. **Use appropriate metric types**:
   - **Counters**: Total requests, errors, transactions
   - **Histograms**: Request durations, response sizes
   - **Gauges**: Active connections, queue sizes, current temperature

4. **Don't log sensitive data**: Never log passwords, API keys, or PII in attributes or logs

5. **Handle errors gracefully**: Always record exceptions in spans for debugging

6. **Use consistent naming**: Follow OpenTelemetry semantic conventions
   - HTTP: `http.method`, `http.status_code`, `http.route`
   - DB: `db.system`, `db.name`, `db.operation`, `db.table`
   - Custom: `chaufr.ride.id`, `chaufr.driver.rating`

## Viewing Telemetry Data

### Jaeger (Tracing)
Open http://localhost:16686 to view distributed traces

### Prometheus (Metrics)
Open http://localhost:9090 to query metrics

### Grafana (Dashboards)
Open http://localhost:3000 to view dashboards and visualizations

### Azure Application Insights
Use Azure Portal to view live metrics, traces, and logs
