"""Run: python3 -m unittest -v test_log_report.py"""
import unittest
from log_report import build_report, parse

SAMPLE = [
    '10.0.0.1 - - [07/Dec/2026:10:00:00 +0000] "GET / HTTP/1.1" 200 512 20',
    '10.0.0.1 - - [07/Dec/2026:10:00:01 +0000] "GET /api HTTP/1.1" 500 128 300',
    '10.0.0.2 - - [07/Dec/2026:10:00:02 +0000] "POST /api HTTP/1.1" 201 64 100',
    "garbage line that should be skipped",
]


class TestReport(unittest.TestCase):
    def setUp(self):
        self.report = build_report(parse(SAMPLE))

    def test_skips_malformed(self):
        self.assertEqual(self.report["total_requests"], 3)

    def test_error_rate(self):
        self.assertAlmostEqual(self.report["error_rate_5xx"], 0.3333, places=3)

    def test_top_ip(self):
        self.assertEqual(self.report["top_ips"][0], ("10.0.0.1", 2))

    def test_avg_latency(self):
        self.assertEqual(self.report["avg_latency_ms"]["/api"], 200.0)

    def test_empty(self):
        self.assertEqual(build_report([])["error_rate_5xx"], 0.0)


if __name__ == "__main__":
    unittest.main()
