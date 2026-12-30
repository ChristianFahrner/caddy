#!/usr/bin/env bash
# Checks that an image works as non-root in a locked-down container.
# Usage: test/smoke.sh IMAGE
set -euo pipefail

image=$1
name="caddy-smoke-$$"
trap 'docker rm -fv "$name" >/dev/null 2>&1 || true' EXIT

docker run -d --name "$name" \
	--read-only --cap-drop ALL --cap-add NET_BIND_SERVICE \
	--security-opt no-new-privileges \
	-v /data -v /config \
	"$image" >/dev/null

in_container() { docker exec "$name" "$@"; }

for _ in {1..20}; do
	in_container wget -qO /dev/null http://127.0.0.1:80/ 2>/dev/null && ok=1 && break
	sleep 0.5
done
if [[ -z "${ok:-}" ]]; then
	echo "FAIL: Caddy does not answer on port 80" >&2
	docker logs "$name" >&2
	exit 1
fi

[[ "$(in_container id -u)" == 1000 ]] || { echo "FAIL: not running as UID 1000" >&2; exit 1; }
in_container touch /data/caddy/.write-test /config/caddy/.write-test
modules=$(in_container caddy list-modules)
grep -qx dns.providers.cloudflare <<< "$modules" || { echo "FAIL: Cloudflare module missing" >&2; exit 1; }

echo "OK: $(in_container caddy version)"
