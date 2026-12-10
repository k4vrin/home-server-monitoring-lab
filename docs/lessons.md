# Lessons from real outages

## 1. Alertmanager did not start after a power cut

After a 2 h 18 min power cut, Docker did not start Alertmanager and blackbox, although both had `restart: unless-stopped`. For 4 h 15 min no Prometheus alert left the server.

Prometheus fired `TargetDown` for Alertmanager. But Prometheus sends alerts **through** Alertmanager. The only signal was the `Watchdog` check on healthchecks.io, outside the server.

**After every restart:** `docker ps -q --filter name=mon- | wc -l` must print 8.

## 2. A healthy container, a broken site

After a restart, an app's main page returned 503 for 37 hours. The container was healthy and its API worked.

The app trusted the "came over HTTPS" header only from one proxy IP. Docker gave the proxy a new IP at the restart. The app ignored the header and redirected to `http://`, which had no route.

The container health check did not see it. The blackbox probe did. **Fix:** trust the proxy subnet, and redirect HTTP to HTTPS.

## 3. "cAdvisor uses 500 MiB"

The dashboard showed the **working set**. In cgroup v2 that includes kernel cache charged to the container:

| | MiB |
| --- | --- |
| working set | 413 |
| program (`anon`) | 17 |
| kernel slab (`dentry`, `inode`) | 412 |

cAdvisor's per-container disk-usage scan reads every file, and the kernel charges the lookup cache to cAdvisor. With `--disable_metrics=disk,diskIO` the working set dropped to about 22 MiB.

Read `memory.stat` of the container cgroup to see the parts. Show RSS next to the working set in your dashboard.

## 4. Go programs need GOMEMLIMIT in a container

Go does not know the cgroup limit. Without `GOMEMLIMIT`, the garbage collector lets the heap grow to about twice the live data. Grafana hit its limit thousands of times. `GOMEMLIMIT=300MiB` fixed it.

## 5. Image names that disappear

A daily cleanup job ran `docker rmi` on every image name. Docker keeps the last name of an image in use, but removes extra names. With `pull_policy: never`, the next `compose up` failed. `pull-images.sh` now keeps one name per image.

## 6. A deploy over a broken link

The connection dropped during a deploy. When it came back, a dashboard file was written half. Check the SHA-256 on both sides before you install a file.

## 7. Detection is not enough

The alerts arrived on time, but SSH to the server was broken. The fix was late. Keep a second way into the server, and test it monthly. Before you change SSH or the firewall, keep one session open and test a new login from a second terminal.

## 8. Silence from a typo

A ping URL file was named `test_fail.url`, and the command used `test-fail`. The helper found no file and did nothing, without an error. Fire every check once on purpose.
