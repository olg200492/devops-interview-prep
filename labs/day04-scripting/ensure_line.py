#!/usr/bin/env python3
"""Idempotently ensure a line exists in a file (like Ansible's lineinfile).

Usage: ensure_line.py FILE "LINE" [--regex PATTERN]
  - if PATTERN matches a line, that line is replaced with LINE
  - else LINE is appended
Running it twice gives the same result as running it once: that is idempotency.
Prints "changed" or "ok" (like Ansible) so callers know whether anything happened.
"""
import argparse
import os
import re
import tempfile


def ensure_line(path, line, regex=None):
    lines = open(path).read().splitlines() if os.path.exists(path) else []
    pattern = re.compile(regex) if regex else None
    new = []
    found = False
    for existing in lines:
        if not found and (existing == line or (pattern and pattern.search(existing))):
            new.append(line)
            found = True
        else:
            new.append(existing)
    if not found:
        new.append(line)
    if new == lines:
        return False
    # write atomically: temp file + rename, so a crash never leaves a half-written config
    fd, tmp = tempfile.mkstemp(dir=os.path.dirname(os.path.abspath(path)))
    with os.fdopen(fd, "w") as fh:
        fh.write("\n".join(new) + "\n")
    os.replace(tmp, path)
    return True


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("file"); ap.add_argument("line"); ap.add_argument("--regex")
    a = ap.parse_args()
    print("changed" if ensure_line(a.file, a.line, a.regex) else "ok")
