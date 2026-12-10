#!/bin/bash
# Check every config with the tool of its own image. Needs Docker. Run from the repo root.
# The same checks run in CI (.github/workflows/validate.yml) and in the Ansible "validate:" steps.
set -euo pipefail
cd "$(dirname "$0")/.."
run() { docker run --rm --network none -v "$PWD/stack:/s:ro" "$@"; }
img() { awk -v n="$1" '$1==n {print $1}' stack/images.lock; }
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
# amtool needs the url_file targets to exist: use dummy files.
mkdir -p "$tmp/am"; for f in ntfy-p1 ntfy-p2 ntfy-p3 watchdog; do echo "https://example.com/$f" > "$tmp/am/$f.url"; done

echo "== compose";      docker compose -f stack/compose.yaml config -q
echo "== prometheus";   run --entrypoint promtool "$(img quay.io/prometheus/prometheus:v3.16.0)" check config --syntax-only /s/prometheus/prometheus.yml
echo "== rules";        run --entrypoint promtool "$(img quay.io/prometheus/prometheus:v3.16.0)" check rules /s/prometheus/rules/alerts.yml
echo "== alertmanager"; run -v "$tmp/am:/etc/alertmanager-secrets:ro" --entrypoint amtool "$(img quay.io/prometheus/alertmanager:v0.35.1)" check-config /s/alertmanager/alertmanager.yml
echo "== blackbox";     run --entrypoint blackbox_exporter "$(img quay.io/prometheus/blackbox-exporter:v0.29.1)" --config.check --config.file=/s/blackbox/blackbox.yml
echo "== loki";         run "$(img grafana/loki:3.7.11)" -config.file=/s/loki/loki.yml -verify-config
echo "== alloy";        run "$(img grafana/alloy:v1.22.0)" fmt /s/alloy/config.alloy >/dev/null
echo "== dashboard";    python3 -m json.tool stack/grafana/dashboards/overview.json >/dev/null
echo "All checks passed."
