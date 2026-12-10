#!/bin/bash
# Pull every image in images.lock by digest, then give it its normal name.
# Usage (on the server):  sudo ./scripts/pull-images.sh stack/images.lock
# Safe to run again: an image that is already there with the right digest is skipped.
#
# Keep only ONE name per image. Some cleanup jobs run "docker rmi <name>" on every image:
# Docker keeps the last name of an image that a container uses, but removes extra names.
# With "pull_policy: never", a lost name means the next "compose up" fails.
set -euo pipefail
lock="${1:?path to images.lock}"
fail=0

while read -r final source digest; do
  [[ -z "$final" || "$final" == \#* ]] && continue
  echo "== $final"
  if docker image inspect "$final" --format '{{range .RepoDigests}}{{println .}}{{end}}' 2>/dev/null | grep -q "@$digest$"; then
    echo "   already present, digest OK"
    continue
  fi
  repo="${source%:*}"
  if ! docker pull "$repo@$digest"; then
    echo "   PULL FAILED: $repo@$digest"; fail=1; continue
  fi
  docker tag "$repo@$digest" "$final"
  # A mirror adds a second name (mirror/repo@digest). Remove it, so only the final name is
  # left. Skip this when source and final are the same repository: then the digest reference
  # IS the final image, and "docker rmi" would delete it.
  norm() { local r="${1#docker.io/}"; echo "${r#library/}"; }
  if [[ "$(norm "$repo")" != "$(norm "${final%:*}")" ]]; then
    docker rmi "$repo@$digest" >/dev/null 2>&1 || true
  fi
  echo "   tagged $final"
done < "$lock"
exit "$fail"
