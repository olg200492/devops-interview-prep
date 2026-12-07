#!/usr/bin/env bash
# Simulates a team: a shared "remote" (bare repo) and two developers, alice and bob.
#   bash /labs/day03-git-cloud/git-playground.sh  → creates ~/git-lab/{remote.git,alice,bob}
set -euo pipefail
ROOT=~/git-lab
rm -rf "$ROOT" && mkdir -p "$ROOT" && cd "$ROOT"

git init -q --bare remote.git
git clone -q remote.git alice
cd alice
git config user.name Alice && git config user.email alice@example.com
cat > app.py <<'PY'
def greet(name):
    return f"Hello, {name}!"

if __name__ == "__main__":
    print(greet("world"))
PY
printf '# Team app\n' > README.md
git add . && git commit -qm "Initial commit" && git push -q origin main
cd ..
git clone -q remote.git bob
git -C bob config user.name Bob && git -C bob config user.email bob@example.com
echo "Ready: $ROOT/{remote.git, alice, bob}"
