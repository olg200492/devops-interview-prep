#!/usr/bin/env python3
"""Check HTTP endpoints from a YAML file, with timeouts and retries.

Usage: health_check.py [endpoints.yaml]
Exit code: 0 if all healthy, 1 if any unhealthy (so CI or cron can alert on it).
Skills: requests, YAML parsing, retries with backoff, structured (JSON) output.
"""
import json
import sys
import time

import requests
import yaml


def check(url, expect, timeout, retries):
    last_error = None
    for attempt in range(1, retries + 2):
        start = time.monotonic()
        try:
            resp = requests.get(url, timeout=timeout)
            ms = round((time.monotonic() - start) * 1000)
            return {"ok": resp.status_code == expect, "status": resp.status_code, "ms": ms, "attempts": attempt}
        except requests.RequestException as exc:
            last_error = type(exc).__name__
            time.sleep(0.5 * 2 ** (attempt - 1))   # exponential backoff: 0.5s, 1s, 2s...
    return {"ok": False, "status": None, "error": last_error, "attempts": retries + 1}


def main(path="endpoints.yaml"):
    with open(path, encoding="utf-8") as fh:
        cfg = yaml.safe_load(fh)                      # never yaml.load on untrusted input
    results = []
    for ep in cfg["endpoints"]:
        r = check(ep["url"], ep.get("expect_status", 200), cfg.get("timeout_seconds", 5), cfg.get("retries", 1))
        results.append({"name": ep["name"], **r})
        print(json.dumps(results[-1]))               # one JSON line per check: log-friendly
    unhealthy = [r["name"] for r in results if not r["ok"]]
    print(f"{len(results) - len(unhealthy)}/{len(results)} healthy" + (f"; failing: {', '.join(unhealthy)}" if unhealthy else ""), file=sys.stderr)
    return 1 if unhealthy else 0


if __name__ == "__main__":
    sys.exit(main(*sys.argv[1:]))
