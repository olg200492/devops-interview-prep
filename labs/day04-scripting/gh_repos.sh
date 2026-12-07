#!/usr/bin/env bash
# Query the public GitHub API and shape the JSON with jq.
# Usage: ./gh_repos.sh <github-user-or-org>   e.g. ./gh_repos.sh kubernetes
set -euo pipefail
owner=${1:?usage: $0 <owner>}
curl -fsSL -H "Accept: application/vnd.github+json" \
  "https://api.github.com/users/${owner}/repos?per_page=100&sort=updated" |
  jq -r '
    map(select(.fork == false))
    | sort_by(-.stargazers_count)
    | .[:10][]
    | [.name, .stargazers_count, (.language // "-"), (.pushed_at[:10])]
    | @tsv' |
  column -t -N REPO,STARS,LANG,LAST_PUSH
