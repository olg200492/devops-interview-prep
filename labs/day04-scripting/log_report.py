#!/usr/bin/env python3
"""Parse a web access log and write a JSON report.

Usage: log_report.py ACCESS_LOG [--out report.json] [--top 5]
Skills: file I/O, regex, collections, argparse, error handling, exit codes.
"""
import argparse
import json
import re
import sys
from collections import Counter, defaultdict

LINE = re.compile(
    r'(?P<ip>\S+) \S+ \S+ \[(?P<time>[^\]]+)\] "(?P<method>\S+) (?P<path>\S+) \S+" '
    r"(?P<status>\d{3}) (?P<bytes>\d+) (?P<latency>\d+)"
)


def parse(lines):
    """Yield dicts for valid lines; count and skip malformed ones."""
    for line in lines:
        m = LINE.match(line)
        if m:
            d = m.groupdict()
            d["status"], d["latency"] = int(d["status"]), int(d["latency"])
            yield d


def build_report(records, top=5):
    ips, statuses = Counter(), Counter()
    latency = defaultdict(list)
    total = 0
    for r in records:
        total += 1
        ips[r["ip"]] += 1
        statuses[r["status"]] += 1
        latency[r["path"]].append(r["latency"])
    errors = sum(c for s, c in statuses.items() if s >= 500)
    return {
        "total_requests": total,
        "error_rate_5xx": round(errors / total, 4) if total else 0.0,
        "top_ips": ips.most_common(top),
        "status_counts": dict(sorted(statuses.items())),
        "avg_latency_ms": {p: round(sum(v) / len(v), 1) for p, v in sorted(latency.items())},
    }


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("log")
    ap.add_argument("--out", default="-", help="file to write, or - for stdout")
    ap.add_argument("--top", type=int, default=5)
    args = ap.parse_args(argv)
    try:
        with open(args.log, encoding="utf-8", errors="replace") as fh:
            report = build_report(parse(fh), args.top)
    except FileNotFoundError:
        print(f"error: {args.log} not found", file=sys.stderr)
        return 2
    text = json.dumps(report, indent=2)
    if args.out == "-":
        print(text)
    else:
        with open(args.out, "w", encoding="utf-8") as fh:
            fh.write(text + "\n")
        print(f"wrote {args.out}", file=sys.stderr)
    return 1 if report["error_rate_5xx"] > 0.05 else 0   # non-zero = alert-worthy


if __name__ == "__main__":
    sys.exit(main())
