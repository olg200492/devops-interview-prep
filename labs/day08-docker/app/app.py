"""Tiny visit counter: Flask + Redis. Used by Day 8 (Docker) and Day 10 (CI/CD)."""
import os
import socket

from flask import Flask, jsonify
from redis import Redis, RedisError

app = Flask(__name__)
redis = Redis(host=os.getenv("REDIS_HOST", "redis"), port=6379, socket_connect_timeout=1)
VERSION = os.getenv("APP_VERSION", "dev")


@app.get("/")
def index():
    try:
        visits = redis.incr("visits")
    except RedisError:
        visits = "unavailable (is redis running?)"
    return jsonify(message="Hello from Docker!", visits=visits, host=socket.gethostname(), version=VERSION)


@app.get("/health")
def health():
    return jsonify(status="ok")


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=8000)
