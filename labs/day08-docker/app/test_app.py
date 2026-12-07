"""Unit tests for the visit counter. Run: pytest -q labs/day08-docker/app"""
from app import app

client = app.test_client()


def test_health():
    r = client.get("/health")
    assert r.status_code == 200
    assert r.get_json() == {"status": "ok"}


def test_index_degrades_without_redis():
    # No Redis in unit tests: the app must still answer, just without a count.
    r = client.get("/")
    assert r.status_code == 200
    body = r.get_json()
    assert body["message"] == "Hello from Docker!"
    assert "visits" in body
