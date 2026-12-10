# Secrets

Nothing in this folder is committed except this README and the `*.example` files.
On the server, create the real files by hand. Ansible creates only the folders.

| File on the server | Owner:group, mode | Content |
| --- | --- | --- |
| `secrets/alertmanager/ntfy-p1.url` | `root:65534`, `0640` | `https://ntfy.sh/<long-random-topic>?template=alertmanager&priority=5` |
| `secrets/alertmanager/ntfy-p2.url` | `root:65534`, `0640` | same topic, `priority=4` |
| `secrets/alertmanager/ntfy-p3.url` | `root:65534`, `0640` | same topic, `priority=3` |
| `secrets/alertmanager/watchdog.url` | `root:65534`, `0640` | `https://hc-ping.com/<uuid>` of a check with a 1 min period |
| `secrets/grafana/admin-password` | `root:472`, `0640` | a long random password |

- Alertmanager runs as `nobody` (65534). Grafana runs as UID/GID 472.
- `?template=alertmanager` is ntfy's built-in template for Alertmanager JSON.
- On ntfy.sh, anyone who knows a topic name can read it. Use a long random name.
