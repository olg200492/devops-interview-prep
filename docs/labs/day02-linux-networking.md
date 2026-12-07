# Day 2 · Linux, OS & Networking

!!! abstract "Goal"
    Be fast and confident on the Linux command line, explain what the kernel is doing underneath, and debug network problems layer by layer.

**Time:** 4–5 hours · **Where:** the [toolbox container](../getting-started.md#the-toolbox) · **Files:** [`labs/day02-linux-networking/`](https://github.com/olg200492/devops-interview-prep/tree/main/labs/day02-linux-networking)

## Setup

```bash
docker compose -f labs/toolbox/compose.yaml run --rm toolbox   # from the repo root
bash /labs/day02-linux-networking/setup.sh                      # builds ~/lab02
cd ~/lab02
```

??? note "What `setup.sh` creates"
    ```bash
    --8<-- "labs/day02-linux-networking/setup.sh"
    ```

---

## Part A · Command-line mastery

### A1. Finding files — `find`, `locate`

- [ ] Find every `.conf` file under `~/lab02`.
- [ ] Find files bigger than 100 MB.
- [ ] Find backups older than 30 days and delete them **safely** (list first, then delete).
- [ ] Find which config file contains a secret.

```bash
find ~/lab02 -name "*.conf"
find ~/lab02 -type f -size +100M -exec ls -lh {} \;
find ~/lab02/backup -name "*.tar.gz" -mtime +30            # look first
find ~/lab02/backup -name "*.tar.gz" -mtime +30 -delete    # then delete
grep -rl "api_key" ~/lab02/app/conf
sudo updatedb 2>/dev/null; locate access.log || echo "locate needs plocate/mlocate + an index"
```

??? question "Interview: `find` vs `locate`?"
    `find` walks the filesystem live: slow but always current, and it can filter on size, time, permissions and run actions (`-exec`, `-delete`). `locate` queries a prebuilt database (`updatedb`, usually a nightly cron), so it is instant but can be stale and can only match names.

### A2. Text processing — `less`, `head`, `tail`, `grep`, `sed`, `awk`

Work on `app/logs/access.log` (format: `ip - - [time] "METHOD path HTTP/1.1" status bytes latency_ms`).

- [ ] Show the first 5 and last 5 lines.
- [ ] Count the 5xx responses.
- [ ] Top 3 client IPs by request count.
- [ ] Requests per status code, sorted.
- [ ] Average latency for `/api/orders`.
- [ ] Use `sed` to mask IP addresses, and to switch `log_level=debug` to `info` in all configs in place.
- [ ] Follow a log live with `tail -f` while appending to it from a second shell.

```bash
head -5 app/logs/access.log; tail -5 app/logs/access.log
grep -cE '" 5[0-9]{2} ' app/logs/access.log
awk '{print $1}' app/logs/access.log | sort | uniq -c | sort -rn | head -3
awk '{print $9}' app/logs/access.log | sort | uniq -c | sort -k2n
awk '$7=="/api/orders" {sum+=$11; n++} END {printf "avg %.1f ms over %d reqs\n", sum/n, n}' app/logs/access.log
sed -E 's/^[0-9.]+/x.x.x.x/' app/logs/access.log | head -3
sed -i 's/log_level=debug/log_level=info/' app/conf/*.conf && grep log_level app/conf/*
grep -B1 -A3 "Traceback" app/logs/app.log | head -20             # context around errors
less +G app/logs/app.log                                         # G=end, /=search, n=next, q=quit
```

??? question "Interview: how would you find the slowest endpoints in a 10 GB log?"
    Stream it, never load it: `awk '{s[$7]+=$11; c[$7]++} END {for (p in s) print s[p]/c[p], p}' access.log | sort -rn | head`. For `.gz` files use `zcat`/`zgrep`. For repeated analysis, ship the logs to a log platform (Day 11).

### A3. Permissions — `chmod`, `chown`, `sudo`, symbolic vs octal

- [ ] Try to run `app/bin/deploy.sh`; read the error.
- [ ] Fix it with symbolic mode, then show the same thing in octal.
- [ ] Create a group `deployers`, give it ownership of `app/`, and make new files inherit the group (setgid).
- [ ] Explain `rwxr-x---` as octal.

```bash
./app/bin/deploy.sh                       # Permission denied
ls -l app/bin/deploy.sh                   # -rw------- = 600
chmod u+x,g+rx app/bin/deploy.sh && ls -l app/bin/deploy.sh   # 750
chmod 750 app/bin/deploy.sh               # same thing in octal: r=4 w=2 x=1
sudo groupadd deployers && sudo useradd -m -G deployers alice
sudo chown -R devops:deployers app && sudo chmod g+s app && ls -ld app
sudo -u alice cat app/conf/prod.conf      # works? why / why not?
stat -c '%A %a %U:%G %n' app/conf/*
umask                                     # default mask for new files
```

??? question "Interview: what do setuid, setgid and the sticky bit do?"
    **setuid** (4xxx) on a binary runs it as the file owner (e.g. `passwd`). **setgid** (2xxx) on a binary runs it as the group; on a directory, new files inherit the directory's group. **Sticky** (1xxx) on a directory means only a file's owner can delete it (`/tmp` is `1777`).

### A4. Processes — `ps`, `top`, `htop`, `kill`, `nice`, `systemctl`

- [ ] Start the misbehaving processes: `bash /labs/day02-linux-networking/cpu-hog.sh`.
- [ ] Find the CPU hog, the memory hog, the I/O hog and the FD leaker using the tools below.
- [ ] Lower the CPU hog's priority with `renice`, then kill it with SIGTERM; kill the rest.

```bash
ps aux --sort=-%cpu | head -5
ps aux --sort=-%mem | head -5
top -o %CPU             # press 1 (per-CPU), M (sort by memory), k (kill), q
htop                    # F6 to sort, F9 to kill
pidstat -d 1 3          # per-process disk I/O
for p in $(pgrep -f lab-hog); do echo "$p $(ls /proc/$p/fd | wc -l) fds $(tr '\0' ' ' < /proc/$p/cmdline)"; done
sudo renice -n 19 -p $(pgrep -f lab-hog-cpu)
kill -TERM $(pgrep -f lab-hog-cpu)      # polite: 15. kill -9 only if it ignores TERM
pkill -f lab-hog
```

!!! info "`systemctl` in containers"
    The toolbox has no systemd (containers usually run one process). Practice `systemctl status|start|enable|journalctl -u` on a VM: `multipass launch` / a cloud free-tier VM, or the Day 7 nodes use `service`. Know: `systemctl status nginx`, `systemctl enable --now nginx`, `journalctl -u nginx -f --since "10 min ago"`, `systemctl daemon-reload` after editing a unit file.

??? question "Interview: SIGTERM vs SIGKILL vs SIGHUP?"
    **SIGTERM (15)** asks the process to exit; it can clean up (Kubernetes sends it on pod shutdown, then waits `terminationGracePeriodSeconds`). **SIGKILL (9)** is handled by the kernel; the process can't catch it, so there's no cleanup. **SIGHUP (1)** traditionally means "reload config" for daemons (nginx, sshd).

### A5. Archives & disk — `tar`, `gzip`, `df`, `du`

- [ ] Archive `app/` into `backup/app.tar.gz`, list its contents, extract it into `/tmp/restore`.
- [ ] Find which directory uses the most space.
- [ ] Delete a file that is still held open and see why `df` doesn't drop (classic interview question).

```bash
tar -czvf backup/app.tar.gz app/ && tar -tzf backup/app.tar.gz | head
mkdir -p /tmp/restore && tar -xzf backup/app.tar.gz -C /tmp/restore
gzip -k app/logs/access.log && ls -lh app/logs && gunzip -c app/logs/access.log.gz | wc -l
df -h /; du -sh ~/lab02/* | sort -h; du -ah ~/lab02 | sort -rh | head -5
# "deleted but still open" file:
python3 -c 'import time; f=open("/tmp/held.bin","wb"); f.write(b"0"*200_000_000); f.flush(); time.sleep(600)' &
sleep 2; rm /tmp/held.bin; df -h /tmp
sudo lsof +L1 | grep held          # file is "(deleted)" but its space is still used
kill %1; df -h /tmp                 # space is freed only now
```

### A6. The performance checklist (60-second triage)

Run these in order on a "slow" box (start `cpu-hog.sh` again). They're from Brendan Gregg's *Linux Performance Analysis in 60 seconds*, and interviewers ask about them a lot.

- [ ] Run each command and write one sentence about what it tells you.

| Command | What to look for |
|---|---|
| `uptime` | Load averages, 1/5/15 min. Rising or falling? Compare to `nproc` |
| `dmesg -T \| tail` | OOM kills, disk/network errors (needs privileges in containers) |
| `vmstat 1 5` | `r` (run queue) > CPUs = saturated; `si/so` swapping; `wa` I/O wait |
| `mpstat -P ALL 1 3` | One hot CPU = single-threaded bottleneck |
| `pidstat 1 3` | Which process is using CPU |
| `iostat -xz 1 3` | `%util` near 100, high `await` = disk saturated |
| `free -m` | `available` is what matters, not `free` |
| `sar -n DEV 1 3` | Network throughput per interface |
| `sar -n TCP,ETCP 1 3` | `active/s` (outbound) `passive/s` (inbound), `retrans/s` |
| `top` | Confirm it all |

??? question "Interview: what does load average 8.0 mean?"
    Load average is the exponentially damped average of tasks that are **runnable or in uninterruptible sleep (D state, usually disk I/O)** over 1, 5 and 15 minutes. 8.0 on 8 CPUs is fully busy. On 2 CPUs it means work is queuing. High load with low CPU use usually means processes blocked on I/O or NFS.

---

## Part B · Operating system concepts

### B1. Filesystem Hierarchy & `/proc`

- [ ] Explain what lives in `/etc`, `/var`, `/usr`, `/opt`, `/tmp`, `/home`, `/dev`, `/proc`, `/sys`.
- [ ] Read kernel and process information straight from `/proc`.

```bash
ls /; cat /proc/cpuinfo | grep "model name" | head -1; nproc
cat /proc/meminfo | head -5; cat /proc/loadavg; cat /proc/uptime
echo $$; ls -l /proc/$$/; cat /proc/$$/status | grep -E "State|VmRSS|Threads"
cat /proc/$$/environ | tr '\0' '\n' | head; readlink /proc/$$/exe; readlink /proc/$$/cwd
cat /proc/sys/net/ipv4/ip_forward; cat /proc/sys/fs/file-max
```

### B2. Kernel space vs user space: system calls

- [ ] Use `strace` to watch user space ask the kernel for things.

```bash
strace -c ls /etc > /dev/null             # summary of syscalls ls makes
strace -e trace=openat,read,write cat /etc/hostname
strace -f -e trace=network curl -s -o /dev/null http://example.com
```

!!! tip "How to explain it"
    User-space programs can't touch hardware or other processes' memory. They make **system calls** (`open`, `read`, `write`, `clone`, `mmap`, `socket`), which switch the CPU into kernel mode. The **shell** is just a user-space program that parses your commands and calls `fork()` + `execve()`.

### B3. Interrupts

```bash
cat /proc/interrupts | head -15     # hardware IRQs per CPU (timer, NIC queues, disk)
cat /proc/softirqs | head           # deferred work: NET_RX, TIMER, SCHED...
vmstat 1 3                          # "in" = interrupts/s, "cs" = context switches/s
```

??? question "Interview: how does Linux handle an interrupt?"
    A device raises an IRQ. The CPU stops what it's doing and jumps to the kernel's handler (the **top half**), which acknowledges it quickly. The heavy lifting is deferred to **softirqs/tasklets/workqueues** (the **bottom half**, e.g. `NET_RX` processing packets). High softirq CPU (`si` in `top`) points at network packet load. IRQ affinity (`/proc/irq/*/smp_affinity`) spreads NIC queues across CPUs.

### B4. Redirection, pipes and file descriptors 0/1/2

- [ ] Predict, then verify, where output goes in each line.

```bash
ls /etc /nope                       # stdout + stderr on terminal
ls /etc /nope > out.txt             # stderr still on terminal
ls /etc /nope 2> err.txt            # stdout on terminal
ls /etc /nope > all.txt 2>&1        # both to file (order matters!)
ls /etc /nope 2>&1 > all.txt        # stderr -> terminal. Why?
echo "line" >> out.txt; wc -l < out.txt
ls -l /proc/self/fd                 # 0,1,2 → your terminal
exec 3> /tmp/fd3.txt; echo "via fd 3" >&3; exec 3>&-; cat /tmp/fd3.txt
ulimit -n                           # max open files per process
```

### B5. Inodes, hard links and soft links

```bash
cd /tmp && echo hello > original
ln original hard; ln -s original soft
ls -li original hard soft           # hard shares the inode number; soft has its own
rm original; cat hard; cat soft     # hard still works, soft is dangling
df -i /                             # inode usage: you can run out with space left!
stat hard
```

??? question "Interview: the disk shows 40% used but writes fail with 'No space left on device'. Why?"
    You've run out of **inodes** (millions of tiny files, e.g. session files or a mail queue). Check with `df -i`. Another cause: a deleted file still held open (part A5), or reserved blocks for root.

### B6. Environment variables

```bash
MY_VAR=hello; bash -c 'echo "child sees: $MY_VAR"'           # empty
export MY_VAR=hello; bash -c 'echo "child sees: $MY_VAR"'    # hello
FOO=temp env | grep FOO                                       # only for that command
echo 'export EDITOR=vim' >> ~/.bashrc && source ~/.bashrc
env | sort | head; echo $PATH | tr ':' '\n'
```

### B7. Processes vs threads, virtual memory

```bash
python3 -c 'import threading,time,os; [threading.Thread(target=time.sleep,args=(60,)).start() for _ in range(5)]; print(os.getpid()); time.sleep(60)' &
sleep 1; ps -T -p $!                  # one PID, many thread IDs (SPID)
grep Threads /proc/$!/status
ps -o pid,vsz,rss,cmd -p $!           # VSZ (virtual) is much bigger than RSS (resident)
cat /proc/$!/maps | head              # the process's virtual address space
kill $!
```

??? question "Interview: VSZ vs RSS? What happens on OOM?"
    **VSZ** is all the virtual memory the process has mapped (including untouched allocations and shared libs). **RSS** is what's actually in physical RAM. Linux overcommits, so when real memory runs out the **OOM killer** picks a victim by `oom_score` and SIGKILLs it (`dmesg` shows "Out of memory: Killed process"). In containers the cgroup memory limit triggers this (Kubernetes reports `OOMKilled`, exit code 137 = 128+9).

### B8. Boot process & init systems (whiteboard)

- [ ] Draw this from memory and explain each arrow.

```mermaid
flowchart LR
  A[Power on] --> B[BIOS / UEFI<br/>POST, find boot device]
  B --> C[Bootloader<br/>GRUB2]
  C --> D[Kernel + initramfs<br/>drivers, mount root fs]
  D --> E[init = PID 1<br/>systemd]
  E --> F[Targets / units<br/>network, sshd, nginx]
  F --> G[Login / getty]
```

| | SysVinit | systemd |
|---|---|---|
| Startup | Sequential shell scripts in `/etc/init.d`, runlevels 0–6 | Parallel, dependency graph of **units**, **targets** |
| Commands | `service nginx start`, `chkconfig` | `systemctl start/enable`, `journalctl` |
| Extras | — | Socket activation, cgroups per service, restart policies, timers |

---

## Part C · Networking fundamentals

### C1. OSI / TCP-IP: see the layers in one request

- [ ] Run each command and say which layer it works at.

```bash
ip link                               # L2: interfaces, MAC addresses
ip addr                               # L3: IP addresses
ip route                              # L3: default gateway
cat /etc/resolv.conf                  # L7: DNS resolver config
nc -zv example.com 443                # L4: TCP port reachable?
curl -v https://example.com -o /dev/null   # L4 connect, TLS (L6), HTTP (L7)
```

| OSI | TCP/IP | Examples | Debug with |
|---|---|---|---|
| 7 Application | Application | HTTP, DNS, SSH | `curl`, `dig` |
| 6 Presentation | ″ | TLS, encoding | `openssl s_client` |
| 5 Session | ″ | | |
| 4 Transport | Transport | TCP, UDP, ports | `ss`, `nc`, `tcpdump` |
| 3 Network | Internet | IP, ICMP, routing | `ping`, `traceroute`, `ip route` |
| 2 Data link | Link | Ethernet, ARP, MAC | `ip link`, `ip neigh` |
| 1 Physical | ″ | cables, Wi-Fi | link lights 🙂 |

### C2. TCP 3-way handshake & TCP vs UDP: capture it

- [ ] Capture a TCP handshake and point out SYN, SYN-ACK, ACK and the FIN teardown.
- [ ] Capture a DNS query over UDP and note: no handshake.

```bash
sudo tcpdump -i any -nn 'tcp port 80' -c 10 &
sleep 1; curl -s -o /dev/null http://example.com; wait
# Flags [S]  → SYN        Flags [S.] → SYN-ACK      Flags [.]  → ACK
# Flags [P.] → data       Flags [F.] → FIN (teardown)
sudo tcpdump -i any -nn 'udp port 53' -c 2 & sleep 1; dig +short example.com; wait
ss -tan | head; ss -tulpn             # TCP states; listening sockets
```

??? question "Interview: TCP vs UDP — when would you choose UDP?"
    TCP is connection-oriented, ordered, reliable (retransmits), with flow and congestion control. That suits HTTP/1–2, SSH and databases. UDP is connectionless with no delivery guarantee and lower latency, used for DNS, streaming, gaming and VoIP. QUIC/HTTP3 builds reliability on top of UDP to avoid TCP head-of-line blocking.

### C3. IP addressing, subnets & CIDR

- [ ] Answer, then verify with `ipcalc`: how many usable hosts in `10.0.0.0/22`? What's the broadcast address? Is `10.0.3.200` inside it?
- [ ] Split `10.0.0.0/16` into four equal subnets.

```bash
ipcalc 10.0.0.0/22
python3 -c 'import ipaddress as i; n=i.ip_network("10.0.0.0/22"); print(n.num_addresses-2, n.broadcast_address, i.ip_address("10.0.3.200") in n)'
python3 -c 'import ipaddress as i; print(list(i.ip_network("10.0.0.0/16").subnets(new_prefix=18)))'
```

!!! tip "Memorize"
    Private ranges: `10.0.0.0/8`, `172.16.0.0/12`, `192.168.0.0/16`. Each smaller prefix doubles the size: /24 = 256, /23 = 512, /22 = 1024. AWS reserves 5 IPs per subnet.

### C4. DNS: resolution, record types

- [ ] Look up each record type for a real domain.
- [ ] Trace the full iterative resolution from the root.

```bash
dig example.com A +short; dig example.com AAAA +short
dig www.github.com CNAME +short; dig gmail.com MX +short
dig google.com TXT +short | head -3; dig example.com NS +short
dig +trace example.com                # root → .com TLD → authoritative
dig @1.1.1.1 example.com              # ask a specific resolver
nslookup example.com; getent hosts example.com   # getent honours /etc/hosts
```

??? question "Interview: walk me through what happens when you type a URL"
    1. Browser/OS cache, then `/etc/hosts`, then the **recursive resolver** (ISP/8.8.8.8). It asks **iteratively**: root → TLD → authoritative, and caches by TTL.
    2. TCP 3-way handshake to the IP on port 443.
    3. TLS handshake: ClientHello, ServerHello + certificate, verify the chain against trusted CAs, key exchange (ECDHE), then symmetric encryption.
    4. HTTP request; it may hit a CDN, load balancer or reverse proxy, then the app and DB.
    5. The response renders and the browser fetches further assets.

### C5. HTTP/HTTPS, status codes, TLS

```bash
curl -i https://httpbin.org/get                                  # headers + body
curl -s -o /dev/null -w "%{http_code}\n" https://httpbin.org/status/503
curl -X POST -H 'Content-Type: application/json' -d '{"a":1}' https://httpbin.org/post
curl -sIL http://github.com | grep -iE "^HTTP|^location"         # follow redirects
curl -w "dns:%{time_namelookup} connect:%{time_connect} tls:%{time_appconnect} ttfb:%{time_starttransfer} total:%{time_total}\n" -o /dev/null -s https://example.com
openssl s_client -connect example.com:443 -servername example.com </dev/null 2>/dev/null | openssl x509 -noout -subject -issuer -dates
```

| Class | Meaning | Ones to know |
|---|---|---|
| 2xx | Success | 200 OK, 201 Created, 204 No Content |
| 3xx | Redirect | 301 Permanent, 302/307 Temporary, 304 Not Modified |
| 4xx | Client error | 400, 401 Unauthenticated, 403 Forbidden, 404, 429 Rate limited |
| 5xx | Server error | 500, 502 Bad Gateway (upstream broke), 503 Unavailable, 504 Gateway Timeout |

### C6. Ports, routing & default gateway

- [ ] Start a server, find it with `ss`/`lsof`, connect to it.
- [ ] Read the routing table and find the default gateway.

```bash
python3 -m http.server 8000 >/dev/null 2>&1 &
ss -tlnp | grep 8000; sudo lsof -i :8000
curl -s localhost:8000 | head -3; kill %1
ip route; ip route get 8.8.8.8          # which interface + gateway would be used
traceroute -n 8.8.8.8 2>/dev/null | head -5   # each hop is a router
grep -wE "22|53|80|443|3306|5432|6379|6443" /etc/services
```

---

## Done? Check yourself

- [ ] I can explain each `/proc` file I used and the 60-second checklist without notes.
- [ ] I can draw OSI vs TCP/IP and place 10 protocols in it.
- [ ] I can explain DNS resolution, the TCP handshake and the TLS handshake out loud in under 2 minutes each.

**Cleanup:** `pkill -f lab-hog; rm -rf ~/lab02` (or just exit; the toolbox container is removed on exit).
