#!/usr/bin/env python3
"""Gather system facts by calling OS commands and reading /proc; print JSON.

Skills: subprocess (safely: list args, no shell=True), parsing command output, shutil, os.
"""
import json
import os
import shutil
import socket
import subprocess


def run(cmd):
    """Run a command, return stdout; raise with stderr on failure."""
    res = subprocess.run(cmd, capture_output=True, text=True, timeout=10, check=False)
    if res.returncode != 0:
        raise RuntimeError(f"{' '.join(cmd)} failed: {res.stderr.strip()}")
    return res.stdout.strip()


def meminfo():
    info = {}
    with open("/proc/meminfo") as fh:
        for line in fh:
            key, value = line.split(":", 1)
            info[key] = int(value.split()[0]) // 1024   # kB -> MB
    return {"total_mb": info["MemTotal"], "available_mb": info["MemAvailable"]}


def top_processes(n=3):
    out = run(["ps", "-eo", "pid,comm,%cpu,%mem", "--sort=-%cpu", "--no-headers"])
    return [dict(zip(["pid", "cmd", "cpu", "mem"], line.split(None, 3))) for line in out.splitlines()[:n]]


def main():
    disk = shutil.disk_usage("/")
    facts = {
        "hostname": socket.gethostname(),
        "kernel": run(["uname", "-r"]),
        "cpus": os.cpu_count(),
        "load_avg": os.getloadavg(),
        "memory": meminfo(),
        "disk_root": {"total_gb": round(disk.total / 1e9, 1), "used_pct": round(disk.used / disk.total * 100, 1)},
        "listening_ports": sorted({int(l.split()[3].rsplit(":", 1)[1]) for l in run(["ss", "-tlnH"]).splitlines() if l}),
        "top_cpu": top_processes(),
    }
    print(json.dumps(facts, indent=2))


if __name__ == "__main__":
    main()
