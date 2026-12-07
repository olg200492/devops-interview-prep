#!/usr/bin/env bash
# Starts a few misbehaving processes to find with ps/top/pidstat. Stop with: pkill -f lab-hog
set -euo pipefail
( exec -a lab-hog-cpu bash -c 'while :; do :; done' ) &
( exec -a lab-hog-mem python3 -c 'import time; x = bytearray(300*1024*1024); time.sleep(3600)' ) &
( exec -a lab-hog-io bash -c 'while :; do dd if=/dev/zero of=/tmp/io.bin bs=1M count=200 oflag=direct status=none; done' ) &
( exec -a lab-hog-fd python3 -c '
import time
fs = [open("/etc/hostname") for _ in range(500)]   # leaks 500 file descriptors
time.sleep(3600)' ) &
echo "Started hogs. Investigate, then clean up with: pkill -f lab-hog"
