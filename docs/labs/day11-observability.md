# Day 11 · Monitoring, Logging & Observability

!!! abstract "Goal"
    Run a full observability stack, instrument a service with all three pillars (**metrics, logs, traces**), build RED/USE views, write alerts that page on *symptoms*, and debug an incident by jumping from a dashboard to logs to a trace.

**Time:** 4 hours · **Where:** Docker Compose on your host · **Files:** [`labs/day11-observability/`](https://github.com/olg200492/devops-interview-prep/tree/main/labs/day11-observability)

```mermaid
flowchart LR
  LG[loadgen] --> APP[shop-api]
  APP -- /metrics scrape --> P[(Prometheus)]
  NE[node-exporter] -- scrape --> P
  P -- alerts --> AM[Alertmanager] -- webhook --> SINK[alert-sink<br/>pretend Slack/PagerDuty]
  APP -- stdout JSON --> AL[Alloy] --> L[(Loki)]
  APP -- OTLP spans --> J[(Jaeger)]
  P & L & J --> G[Grafana]
```

```bash
docker compose -f labs/day11-observability/compose.yaml up -d --build
```

| UI | URL |
|---|---|
| Grafana (dashboards, logs, traces) | <http://localhost:3000> → *Dashboards → Labs → shop-api · RED + USE* |
| Prometheus (PromQL, targets, alerts) | <http://localhost:9090> |
| Alertmanager | <http://localhost:9093> |
| Jaeger (traces) | <http://localhost:16686> |
| The app | <http://localhost:8000/api/orders>, <http://localhost:8000/metrics> |

---

## Concepts: the three pillars

| Pillar | Answers | Strengths | Costs |
|---|---|---|---|
| **Metrics** | *Is something wrong? How much?* | Cheap, aggregatable, great for alerting and trends | Low detail; cardinality limits |
| **Logs** | *What exactly happened?* | Rich detail per event | Volume and cost; hard to aggregate unless structured |
| **Traces** | *Where in the request path is time or failure spent?* | Shows causality across services | Instrumentation effort; sampling |

**RED** (for services): **R**ate, **E**rrors, **D**uration. **USE** (for resources): **U**tilization, **S**aturation, **E**rrors. Google's **four golden signals**: latency, traffic, errors, saturation.

??? success "The instrumented app (`app/app.py`)"
    ```python
    --8<-- "labs/day11-observability/app/app.py"
    ```

---

## Exercise 1 · Metrics & PromQL

- [ ] In Prometheus → *Status → Targets*, confirm all 3 targets are `UP`.
- [ ] Look at raw metrics: `curl -s localhost:8000/metrics | grep -E "^http_"`. Identify a **counter**, a **gauge** and a **histogram**.
- [ ] Run each query in Prometheus → *Graph* and explain it:

```promql
http_requests_total                                              # raw counter: only ever goes up
rate(http_requests_total[1m])                                    # per-second rate (handles counter resets)
sum by (route) (rate(http_requests_total[1m]))                   # RATE per route
sum(rate(http_requests_total{status=~"5.."}[1m])) / sum(rate(http_requests_total[1m]))   # ERROR ratio
histogram_quantile(0.99, sum by (le) (rate(http_request_duration_seconds_bucket{route="/api/orders"}[1m])))  # DURATION p99
http_requests_in_flight                                          # gauge (saturation-ish)
1 - avg(rate(node_cpu_seconds_total{mode="idle"}[1m]))           # USE: CPU utilization
node_load1 / count(node_cpu_seconds_total{mode="idle"})          # USE: CPU saturation
topk(3, sum by (route) (rate(http_request_duration_seconds_sum[5m])))   # where does time go?
```

??? question "Interview: why is `user_id` a terrible metric label?"
    Every unique label combination is a separate **time series**. A label with millions of values (user IDs, request IDs, raw URLs with IDs) causes a **cardinality explosion**: memory blows up and Prometheus falls over. Use the route *template* (`/users/:id`), and keep per-user detail in logs and traces. Notice the app labels `route` from `request.url_rule`, not the raw path.

## Exercise 2 · Dashboards

- [ ] Open the provisioned **shop-api · RED + USE** dashboard. Map each panel to R, E, D or U/S.
- [ ] Add a panel yourself: *requests in flight*. Then export the dashboard JSON. Dashboards should live in Git (it's provisioned from `grafana/dashboards/`).

## Exercise 3 · Structured logging & Loki

- [ ] Compare `docker compose logs app --tail 3` (JSON) with a plain-text log line. Why does JSON win?
- [ ] In Grafana → *Explore → Loki*, run these LogQL queries:

```logql
{service="app"}
{service="app", level="ERROR"}
{service="app"} | json | route="/api/orders" | duration_ms > 100
sum by (route) (count_over_time({service="app"} | json [1m]))          # metrics FROM logs
```

??? question "Interview: structured logging best practices?"
    Log one JSON event per line with consistent field names, a timestamp in UTC/ISO-8601, level, service, a **trace_id/request_id** for correlation, and no secrets or PII. Log to stdout in containers and let the platform ship it (Alloy, Fluent Bit, Fluentd, Vector). Index few fields (labels) and parse the rest at query time. Set retention by value: debug logs for days, audit logs for years.

## Exercise 4 · Distributed tracing

- [ ] In Jaeger, select service `shop-api` → *Find Traces*. Open an `/api/orders` trace and see the `db.query` and `payment.charge` child spans and their timings.
- [ ] Find a **failed** trace (filter by tag `error=true`).
- [ ] **Correlate:** in Grafana's Loki panel, expand an ERROR log line and click its `trace_id` link to jump to that exact trace.

??? question "Interview: how does a trace follow a request across services?"
    The first service creates a **trace ID**. Each unit of work is a **span** (with an ID, parent ID, timings and attributes). The context is **propagated** to downstream calls in headers (W3C `traceparent`). Each service exports its spans (OTLP) to a backend that assembles the tree. **OpenTelemetry** is the vendor-neutral standard for the SDKs, the Collector and the protocol. Sampling (head- or tail-based) controls cost.

## Exercise 5 · Alerting: break it on purpose

=== "prometheus/alerts.yml"
    ```yaml
    --8<-- "labs/day11-observability/prometheus/alerts.yml"
    ```
=== "alertmanager/alertmanager.yml"
    ```yaml
    --8<-- "labs/day11-observability/alertmanager/alertmanager.yml"
    ```

- [ ] Inject failures and latency, then watch the alerts go **inactive → pending → firing** in Prometheus → *Alerts* (takes about 1–2 min because of `for: 1m`).
- [ ] Confirm the routing: the `page` alert went to `/pager` and the `ticket` alert to `/slack`.
- [ ] Recover. Watch the alerts resolve and the "resolved" notifications arrive.
- [ ] Stop the app and confirm `ShopApiDown` **inhibits** the other alerts.

```bash
curl -X POST 'localhost:8000/chaos?error_rate=0.4&latency=0.7'
docker compose -f labs/day11-observability/compose.yaml logs -f alert-sink | grep -E '"path"|alertname'
curl -X POST 'localhost:8000/chaos?error_rate=0.02&latency=0'         # recover
docker compose -f labs/day11-observability/compose.yaml stop app       # ShopApiDown fires
docker compose -f labs/day11-observability/compose.yaml start app
```

??? question "Interview: how do you avoid alert fatigue?"
    - **Alert on symptoms** that users feel (error rate, latency, SLO burn rate), not on causes (CPU 90%). Causes go on dashboards.
    - Every page must be **actionable**, **urgent** and have a **runbook**. Everything else is a ticket or a dashboard.
    - Use `for:` durations and multi-window burn-rate alerts to avoid flapping.
    - **Group**, **deduplicate**, **inhibit** (no 50 pages for one outage) and route by severity and team.
    - Review alerts after incidents. Delete the ones nobody acts on.

## Exercise 6 · SLOs (whiteboard)

- [ ] Define an SLO for `/api/orders`: "99.5% of requests succeed and 99% complete in < 300 ms, over 30 days". Compute the **error budget** (0.5% of requests ≈ 3.6 h of full outage per 30 days).
- [ ] Write the PromQL for the availability SLI, and describe a fast-burn alert (e.g. budget burning 14× faster than allowed over 1 h).

## Exercise 7 · Design a monitoring strategy

- [ ] For each system, list what you'd collect for metrics, logs and traces, and your top 3 alerts:

| System | Key signals |
|---|---|
| Web/API | RED per route, saturation (in-flight, queue depth), dependency latency |
| Database | Connections vs max, query latency, slow queries, replication lag, locks, disk |
| Kubernetes cluster | Node CPU/memory pressure, pod restarts/OOMKilled, pending pods, API server latency, etcd health, cert expiry |
| Queue | Depth, age of oldest message, consumer lag, DLQ size |

## Tooling landscape

| Category | Open source | Managed / cloud |
|---|---|---|
| Metrics + alerting | Prometheus, Alertmanager, Thanos/Mimir (long-term), VictoriaMetrics, InfluxDB | CloudWatch, Azure Monitor, Datadog, Grafana Cloud |
| Logs | Loki, Elasticsearch/OpenSearch + Kibana; shippers Alloy, Fluent Bit, Fluentd, Logstash, Vector | CloudWatch Logs, Azure Log Analytics, Splunk |
| Traces | OpenTelemetry + Jaeger / Tempo / Zipkin | X-Ray, App Insights, Datadog APM, Honeycomb |
| Visualization | Grafana, Kibana | Vendor UIs |

## Cleanup

```bash
docker compose -f labs/day11-observability/compose.yaml down -v
```

## Check yourself

- [ ] I can explain monitoring vs observability, the three pillars, RED/USE and the golden signals.
- [ ] I can write rate, error-ratio and percentile PromQL from memory and explain cardinality.
- [ ] I can describe an alerting philosophy (symptoms, SLOs, routing, inhibition) and trace an incident from a dashboard to logs to a trace.
