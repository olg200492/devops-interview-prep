"""shop-api: a demo service that emits all three pillars of observability.

  METRICS → /metrics (Prometheus): RED = Rate, Errors, Duration per route
  LOGS    → stdout as JSON, one line per request, with trace_id for correlation
  TRACES  → OTLP to Jaeger: a span per request + child spans for "db" and "payment"

Chaos knobs, for alerting exercises:
  curl -X POST 'localhost:8000/chaos?error_rate=0.3&latency=0.8'
  curl -X POST 'localhost:8000/chaos?error_rate=0.02&latency=0'     # back to normal
"""
import json
import logging
import os
import random
import sys
import time
from datetime import datetime, timezone

from flask import Flask, Response, g, jsonify, request
from opentelemetry import trace
from opentelemetry.exporter.otlp.proto.http.trace_exporter import OTLPSpanExporter
from opentelemetry.instrumentation.flask import FlaskInstrumentor
from opentelemetry.sdk.resources import Resource
from opentelemetry.sdk.trace import TracerProvider
from opentelemetry.sdk.trace.export import BatchSpanProcessor
from prometheus_client import CONTENT_TYPE_LATEST, Counter, Gauge, Histogram, generate_latest

# ---------- tracing (endpoint comes from OTEL_EXPORTER_OTLP_ENDPOINT)
provider = TracerProvider(resource=Resource.create({"service.name": "shop-api", "deployment.environment": "lab"}))
provider.add_span_processor(BatchSpanProcessor(OTLPSpanExporter()))
trace.set_tracer_provider(provider)
tracer = trace.get_tracer("shop-api")

app = Flask(__name__)
FlaskInstrumentor().instrument_app(app)

# ---------- metrics: keep label cardinality LOW (route template, not raw path/user id!)
REQUESTS = Counter("http_requests_total", "HTTP requests", ["method", "route", "status"])
LATENCY = Histogram("http_request_duration_seconds", "Request latency", ["route"],
                    buckets=(0.01, 0.025, 0.05, 0.1, 0.25, 0.5, 1, 2.5, 5))
IN_FLIGHT = Gauge("http_requests_in_flight", "Requests being served right now")
ORDERS = Counter("shop_orders_total", "Business metric: orders placed", ["result"])

CHAOS = {"error_rate": float(os.getenv("ERROR_RATE", "0.02")), "latency": 0.0}


# ---------- structured logging
class JsonFormatter(logging.Formatter):
    def format(self, record):
        ctx = trace.get_current_span().get_span_context()
        doc = {
            "ts": datetime.now(timezone.utc).isoformat(timespec="milliseconds"),
            "level": record.levelname,
            "service": "shop-api",
            "msg": record.getMessage(),
            "trace_id": format(ctx.trace_id, "032x") if ctx.is_valid else None,
        }
        doc.update(getattr(record, "fields", {}))
        return json.dumps(doc)


handler = logging.StreamHandler(sys.stdout)
handler.setFormatter(JsonFormatter())
log = logging.getLogger("shop-api")
log.addHandler(handler)
log.setLevel(logging.INFO)
logging.getLogger("werkzeug").setLevel(logging.ERROR)   # silence the default access log


@app.before_request
def start_timer():
    g.start = time.perf_counter()
    IN_FLIGHT.inc()


@app.after_request
def record(response):
    IN_FLIGHT.dec()
    route = request.url_rule.rule if request.url_rule else "unmatched"
    elapsed = time.perf_counter() - g.start
    if route != "/metrics":
        REQUESTS.labels(request.method, route, str(response.status_code)).inc()
        LATENCY.labels(route).observe(elapsed)
        level = logging.ERROR if response.status_code >= 500 else logging.INFO
        log.log(level, "request", extra={"fields": {
            "method": request.method, "route": route, "status": response.status_code,
            "duration_ms": round(elapsed * 1000, 1), "client": request.remote_addr}})
    return response


@app.get("/")
def index():
    return jsonify(service="shop-api", endpoints=["/api/orders", "/api/catalog", "/metrics", "/chaos"])


@app.get("/api/catalog")
def catalog():
    time.sleep(random.uniform(0.005, 0.03) + CHAOS["latency"] / 4)
    return jsonify(items=["keyboard", "mouse", "monitor"])


@app.get("/api/orders")
def orders():
    with tracer.start_as_current_span("db.query") as span:
        span.set_attribute("db.system", "postgresql")
        span.set_attribute("db.statement", "SELECT * FROM orders WHERE user_id = $1")
        time.sleep(random.uniform(0.01, 0.08) + CHAOS["latency"])
    with tracer.start_as_current_span("payment.charge") as span:
        time.sleep(random.uniform(0.02, 0.06))
        if random.random() < CHAOS["error_rate"]:
            span.set_status(trace.Status(trace.StatusCode.ERROR, "card processor timeout"))
            ORDERS.labels("failed").inc()
            log.error("payment failed", extra={"fields": {"error": "card processor timeout"}})
            return jsonify(error="payment failed"), 502
    ORDERS.labels("ok").inc()
    return jsonify(order_id=random.randint(1000, 9999), status="created")


@app.post("/chaos")
def chaos():
    CHAOS["error_rate"] = float(request.args.get("error_rate", CHAOS["error_rate"]))
    CHAOS["latency"] = float(request.args.get("latency", CHAOS["latency"]))
    log.warning("chaos updated", extra={"fields": CHAOS})
    return jsonify(CHAOS)


@app.get("/metrics")
def metrics():
    return Response(generate_latest(), mimetype=CONTENT_TYPE_LATEST)


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=8000, threaded=True)
