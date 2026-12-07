#!/usr/bin/env bash
# Builds a throwaway Git repo where someone "accidentally" committed credentials, then "removed" them.
# All values are FAKE. They're assembled from fragments so this file itself never trips secret scanners.
#   bash labs/day12-security-networking/secrets-scan/plant-secrets.sh /tmp/leaky-repo
set -euo pipefail
REPO=${1:-/tmp/leaky-repo}
rm -rf "$REPO" && mkdir -p "$REPO" && cd "$REPO"
git init -q
git config user.email dev@example.com && git config user.name "Hasty Dev"

echo "print('hello')" > app.py
git add . && git commit -qm "Initial app"

aws_id="AKIA""Z3MK7QW2RT5XLP4N"
aws_secret="q8Xv2""Lr9Tz4Wm7Kp1Nb6Hd3Fs0Gy5Cj8Ue2Ai9Ro4"
gh_token="ghp_""R7f3kQ9zXw2LmN8pV4tY6bH1cJ5dS0aE3uK7"
cat > settings.py <<EOF
DEBUG = True
AWS_ACCESS_KEY_ID = "${aws_id}"
AWS_SECRET_ACCESS_KEY = "${aws_secret}"
GITHUB_TOKEN = "${gh_token}"
EOF
git add . && git commit -qm "Add settings"

# The classic mistake: deleting the secret in a NEW commit. It's still in history.
cat > settings.py <<'EOF'
import os
DEBUG = False
AWS_ACCESS_KEY_ID = os.environ["AWS_ACCESS_KEY_ID"]
EOF
git add . && git commit -qm "Remove hardcoded secrets"

echo "Leaky repo ready at $REPO"
git log --oneline
