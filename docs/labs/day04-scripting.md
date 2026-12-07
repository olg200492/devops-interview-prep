# Day 4 · Scripting for Automation (Python & Bash)

!!! abstract "Goal"
    Write automation scripts that are readable, handle errors, return correct exit codes and are idempotent: the four things interviewers look for in live coding.

**Time:** 4 hours · **Where:** toolbox · **Files:** [`labs/day04-scripting/`](https://github.com/olg200492/devops-interview-prep/tree/main/labs/day04-scripting)

```bash
docker compose -f labs/toolbox/compose.yaml run --rm toolbox
bash /labs/day02-linux-networking/setup.sh     # sample logs we'll parse
cd /labs/day04-scripting
```

!!! tip "How to use this lab"
    Each exercise gives you a **challenge** first. Write your own version in `~/work` (or in a Git repo, see Day 3) **before** opening the reference solution. In an interview you'll write these from a blank editor.

---

## Language basics: warm-up (15 min)

- [ ] Without looking anything up, write in **both** Python and Bash: a loop over a list, a function with a default argument, a conditional, reading a file line by line, and catching an error.

=== "Python"
    ```python
    import sys
    def greet(name="world"):
        return f"hello {name}"
    for svc in ["api", "db", "cache"]:
        if svc != "db":
            print(greet(svc))
    try:
        with open("/etc/hostname") as fh:
            for line in fh:
                print(line.strip())
    except FileNotFoundError as e:
        print(f"error: {e}", file=sys.stderr); sys.exit(1)
    ```
=== "Bash"
    ```bash
    #!/usr/bin/env bash
    set -euo pipefail
    greet() { echo "hello ${1:-world}"; }
    for svc in api db cache; do
      if [[ $svc != db ]]; then greet "$svc"; fi
    done
    while IFS= read -r line; do echo "$line"; done < /etc/hostname
    cat /nope 2>/dev/null || { echo "error: missing file" >&2; exit 1; }
    ```

---

## Exercise 1 · File I/O + parsing: log report

**Challenge:** Read `~/lab02/app/logs/access.log` and output JSON with total requests, 5xx error rate, top 5 IPs, counts per status code and average latency per path. Skip malformed lines. Exit `1` if the 5xx rate is above 5%, so cron or CI can alert on it.

- [ ] Write it.
- [ ] Write unit tests for it, including the malformed-line and empty-file edge cases.
- [ ] Run the reference: `python3 log_report.py ~/lab02/app/logs/access.log --out /tmp/report.json; echo "exit=$?"`
- [ ] Run the tests: `python3 -m unittest -v test_log_report.py`

??? success "Reference solution: `log_report.py`"
    ```python
    --8<-- "labs/day04-scripting/log_report.py"
    ```

??? success "Tests: `test_log_report.py`"
    ```python
    --8<-- "labs/day04-scripting/test_log_report.py"
    ```

---

## Exercise 2 · API interaction + YAML: health checker

**Challenge:** Read a list of URLs from `endpoints.yaml`, check each one with a timeout and retries, and print one JSON line per result. Exit non-zero if any check fails. Do it in Python (`requests`, `PyYAML`) **and** in Bash (`curl`, `yq`, `jq`).

- [ ] Python version, with exponential backoff on connection errors.
- [ ] Bash version, with `set -euo pipefail` and a `trap` on errors.
- [ ] Run both: `./health_check.py; echo $?` and `./health_check.sh; echo $?`. The two failing endpoints are deliberate.
- [ ] Run `shellcheck health_check.sh` and fix anything it reports in your version.

=== "endpoints.yaml"
    ```yaml
    --8<-- "labs/day04-scripting/endpoints.yaml"
    ```

??? success "Reference: `health_check.py`"
    ```python
    --8<-- "labs/day04-scripting/health_check.py"
    ```

??? success "Reference: `health_check.sh`"
    ```bash
    --8<-- "labs/day04-scripting/health_check.sh"
    ```

??? question "Interview: what does `set -euo pipefail` do, and what are its gotchas?"
    `-e` exits on any failing command. `-u` makes unset variables an error. `-o pipefail` makes a pipe fail if *any* stage fails, not just the last one. Gotchas: `-e` is ignored inside `if` conditions and `&&`/`||` lists, and `cmd || true` is the idiom for "failure is OK". `grep` returns 1 on *no match*, which surprises people under `-e`.

---

## Exercise 3 · JSON with `jq`: GitHub API

**Challenge:** Using only `curl` and `jq`, list the 10 most-starred non-fork repos for a GitHub org, with stars, language and last push date, as a table.

- [ ] Write it. Try `kubernetes`, `hashicorp`, `prometheus`.
- [ ] Extra: print only repos pushed in the last 30 days (`jq` has `now`, `fromdateiso8601`).

??? success "Reference: `gh_repos.sh`"
    ```bash
    --8<-- "labs/day04-scripting/gh_repos.sh"
    ```

```bash
# jq drills
echo '{"pods":[{"name":"a","ready":true},{"name":"b","ready":false}]}' | jq '.pods[] | select(.ready|not) | .name'
curl -s https://api.github.com/repos/kubernetes/kubernetes | jq '{name, stars: .stargazers_count, license: .license.spdx_id}'
```

---

## Exercise 4 · OS interaction: `subprocess` + system facts

**Challenge:** Print a JSON report with hostname, kernel, CPU count, load average, memory (from `/proc/meminfo`), root disk usage, listening TCP ports (from `ss`) and the top 3 CPU processes (from `ps`). Calling commands **must not** use `shell=True`.

- [ ] Write it.
- [ ] Explain why `subprocess.run(f"ls {user_input}", shell=True)` is dangerous.

??? success "Reference: `sysinfo.py`"
    ```python
    --8<-- "labs/day04-scripting/sysinfo.py"
    ```

??? question "Answer: why avoid `shell=True`?"
    It passes the string to `/bin/sh`, so input like `; rm -rf ~` is executed. That's **command injection**. Pass a list (`["ls", path]`) so arguments go straight to `execve` without shell parsing.

---

## Exercise 5 · Idempotency: `ensure_line`

**Challenge:** Write a function that makes sure a config line exists. Replace it if a regex matches, append it otherwise. Running it twice changes nothing the second time. Report `changed` or `ok`. Write the file atomically.

- [ ] Write it.
- [ ] Prove idempotency: run it three times and see `changed`, then `ok`, then `ok`.

```bash
printf 'PermitRootLogin yes\nPort 22\n' > /tmp/sshd_config
./ensure_line.py /tmp/sshd_config "PermitRootLogin no" --regex '^#?PermitRootLogin'
./ensure_line.py /tmp/sshd_config "PermitRootLogin no" --regex '^#?PermitRootLogin'
cat /tmp/sshd_config
```

??? success "Reference: `ensure_line.py`"
    ```python
    --8<-- "labs/day04-scripting/ensure_line.py"
    ```

!!! info "Why idempotency matters"
    Automation gets re-run by cron, CI retries and humans. An idempotent script can run safely any number of times, and the result is the same as one run. Bash patterns: `mkdir -p`, `ln -sf`, `grep -q line file || echo line >> file`, `useradd ... || true` (better: check first with `id user`).

---

## Exercise 6 · Pipes inside scripts: disk alert

**Challenge:** A cron-friendly script that warns about filesystems above N% full and shows the 5 biggest directories on each. Use `df`, `awk`, `du`, `sort` and `head` joined with pipes.

- [ ] Write it. Test with a low threshold: `./disk_alert.sh 1`.

??? success "Reference: `disk_alert.sh`"
    ```bash
    --8<-- "labs/day04-scripting/disk_alert.sh"
    ```

---

## Exercise 7 · Version it

- [ ] `git init ~/scripts`, copy your solutions in, add a `.gitignore` (`__pycache__/`, `*.json` reports), commit, and add a pre-commit check: `shellcheck *.sh && python3 -m unittest`.

```bash
cat > .git/hooks/pre-commit <<'EOF'
#!/usr/bin/env bash
shellcheck *.sh && python3 -m unittest -q
EOF
chmod +x .git/hooks/pre-commit
```

## Live-coding checklist

- [ ] Clarify inputs, outputs and edge cases **before** typing.
- [ ] Use functions and a `main()` with argument parsing.
- [ ] Handle errors and give a clear message on stderr with a meaningful exit code.
- [ ] Talk through complexity and what happens at 100× scale (streaming vs loading into memory).
- [ ] Mention how you'd test it and where it would run (cron, CI, Lambda, a K8s CronJob).
