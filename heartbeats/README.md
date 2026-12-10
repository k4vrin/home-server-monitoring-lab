# Heartbeats (dead man's switch)

A job that does not run cannot report "I failed". A server that is off cannot either.
So a service **outside** the server (healthchecks.io, free plan) waits for pings.
No ping in time, or a `/fail` ping, means an alert.

| File | Install to |
| --- | --- |
| `hc-ping` | `/usr/local/libexec/hc-ping` (root, 0755) |
| `systemd/example-backup.service.d/60-healthchecks.conf` | `/etc/systemd/system/<your-backup>.service.d/` |
| `systemd/server-alive.service`, `.timer` | `/etc/systemd/system/` |
| `/etc/healthchecks/<check>.url` | one line, root, 0600, never in git |

```bash
sudo install -m 0755 hc-ping /usr/local/libexec/hc-ping
sudo install -d -m 0700 /etc/healthchecks
sudo systemctl daemon-reload
sudo systemctl enable --now server-alive.timer
```

In healthchecks.io:

- One check per backup: a cron schedule in your time zone and a grace time.
- `server-alive`: period 5 min, grace 5 min.
- `watchdog` (Alertmanager): period 1 min, grace 5 min.
- Send all checks to the same ntfy topic as Alertmanager, so every alert arrives in one place.

Test a failure on purpose:

```bash
sudo systemd-run --unit=hc-test-fail \
  -p ExecStopPost="/usr/local/libexec/hc-ping test-fail exit" /bin/false
```
