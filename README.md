# Home server monitoring lab

A free monitoring and alerting stack for one small server, deployed with Ansible.
It is built to work where many services are blocked (we run it in Iran), and it costs nothing.

- **Metrics and alerts:** Prometheus, node-exporter, cAdvisor, blackbox-exporter, Alertmanager
- **Logs:** Alloy and Loki
- **Dashboards:** Grafana
- **Alerts on the phone:** ntfy (iPhone and Android)
- **Dead man's switch:** healthchecks.io, outside the server
- **Deploy:** one idempotent Ansible playbook

This repo is a cleaned-up copy of a real setup. Names, hosts and secrets are examples.

![Architecture](docs/diagrams/architecture.png)

## The main idea: silence is not "OK"

A backup job that does not run cannot report "I failed". A server that is off cannot either.
So every layer turns silence into a signal:

| What can go silent | What notices it |
| --- | --- |
| A backup job fails, hangs or never starts | `hc-ping` sends `/start`, then success or `/fail`. healthchecks.io alerts if a ping is missing. |
| The whole server is off (power cut) | `server-alive.timer` pings every 5 min. |
| Prometheus or Alertmanager is down | The always-firing `Watchdog` alert pings healthchecks.io every minute. |
| A container is "healthy" but the site is broken | blackbox probes the public URL, like a user. |

![Watchdog](docs/diagrams/watchdog.png)

All senders (healthchecks.io, Alertmanager, and your deploy tool) send to **one ntfy topic**.

![Alert flow](docs/diagrams/alert-flow.png)

## Repository layout

```text
stack/                  everything that goes to /opt/monitoring on the server
  compose.yaml          8 containers, internal network, memory limits, pull_policy: never
  images.lock           every image pinned by digest
  prometheus/           scrape jobs and alert rules (p1 / p2 / p3 + Watchdog)
  alertmanager/         routes to ntfy by severity; Watchdog to healthchecks.io
  blackbox/ grafana/ loki/ alloy/
  secrets/              README only. Real secrets are written by hand on the server.
heartbeats/             hc-ping helper and systemd units (dead man's switch)
ansible/                the playbook that deploys stack/
scripts/                pull-images.sh, check-configs.sh
docs/                   diagrams and lessons learned
```

## Quick start

You need a Linux server with Docker and the Compose plugin, and Ansible on your laptop.

1. **Pull the images by digest** (on the server):

   ```bash
   sudo ./scripts/pull-images.sh stack/images.lock
   ```

   If Docker Hub is blocked for you, change the source column of the `grafana/*` rows to a Docker Hub mirror. Keep the digest: then the mirror must serve exactly the official bytes, or the pull fails.

2. **Write the secrets by hand** (on the server). See [stack/secrets/README.md](stack/secrets/README.md).

3. **Change the examples:** the probe URLs in `stack/prometheus/prometheus.yml`, and the container-name regex in the same file and in `stack/alloy/config.alloy`.

4. **Deploy** (on your laptop):

   ```bash
   cd ansible
   cp inventory/hosts.example.yml inventory/hosts.yml   # set your SSH alias
   ansible-galaxy collection install -r requirements.yml
   ansible-playbook playbooks/monitoring.yml --check --diff
   ansible-playbook playbooks/monitoring.yml
   ```

5. **Install the heartbeats.** See [heartbeats/README.md](heartbeats/README.md).

6. **Fire every alert once on purpose.** Stop Prometheus and wait for the Watchdog alert. Run the `hc-test-fail` unit. An alert that was never tested is not an alert.

Grafana listens on `127.0.0.1:3000` only. Put a reverse proxy with TLS in front of it, or use an SSH tunnel.

## How the playbook works

![Ansible flow](docs/diagrams/ansible-flow.png)

- **Lists, not tasks.** To add a component, add a line to `mon_dirs` or `mon_files`. The tasks never change.
- **Check before replace.** The `copy` task runs `promtool`, `amtool`, `blackbox_exporter --config.check`, `loki -verify-config` or `alloy fmt` on a temporary copy. If the check fails, the old file stays.
- **Reload only what changed.** Prometheus, Alertmanager and blackbox get `SIGHUP`. Grafana, Loki and Alloy restart. Only when one of their files changed.
- **Idempotent.** A second run with no change reports `changed=0`.
- **No secrets.** Ansible creates the secret folders with the right group. You write the values.

## Alert levels

| Severity | Meaning | ntfy priority |
| --- | --- | --- |
| `p1` | now: a target or site is down, disk almost full | 5 |
| `p2` | today: certificate expires soon, memory high, restart loop | 4 |
| `p3` | info | 3 |
| `none` | Watchdog only, goes to healthchecks.io | - |

A `p1` alert silences the `p2` and `p3` alerts of the same project.

## Checks

```bash
./scripts/check-configs.sh                                   # every config, with the tool of its own image
promtool test rules stack/prometheus/tests/alerts.test.yml   # unit tests for the alert rules
```

CI runs the same checks, an Ansible syntax check and shellcheck on every push.

## Lessons from real outages

See [docs/lessons.md](docs/lessons.md). The short version:

- Alertmanager did not start after a power cut. Its own "down" alert could not leave. Only the external Watchdog saw it.
- A container was healthy for 37 hours while the site returned 503. Only the URL probe saw it.
- cAdvisor showed ~500 MiB of memory. The program used 17 MiB. The rest was kernel cache.
- An alert arrived on time, but SSH was broken. Plan a second way into the server.

## License

MIT. See [LICENSE](LICENSE).
