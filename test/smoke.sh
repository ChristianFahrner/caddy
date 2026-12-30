#!/usr/bin/env bash
# Checks that an image works as non-root in a locked-down container.
# Usage: test/smoke.sh IMAGE
# SMOKE_CF_API_TOKEN overrides the dummy token used to check the Cloudflare
# configuration. It only has to look valid and is not sent anywhere.
set -euo pipefail

image=$1
token=${SMOKE_CF_API_TOKEN-abcdefghijklmnopqrstuvwxyz0123456789ABCD}
name="caddy-smoke-$$"
trap 'docker rm -fv "$name" >/dev/null 2>&1 || true' EXIT

fail() {
	echo "FAIL: $*" >&2
	exit 1
}
in_container() { docker exec "$name" "$@"; }

docker run -d --name "$name" \
	--read-only --cap-drop ALL --cap-add NET_BIND_SERVICE \
	--security-opt no-new-privileges \
	-v /data -v /config \
	"$image" >/dev/null

for _ in {1..20}; do
	in_container wget -qO /dev/null http://127.0.0.1:80/ 2>/dev/null && ok=1 && break
	sleep 0.5
done
if [[ -z "${ok:-}" ]]; then
	docker logs "$name" >&2
	fail "Caddy does not answer on port 80."
fi

[[ "$(in_container id -u)" == 1000 ]] || fail "Not running as UID 1000."
in_container touch /data/caddy/.write-test /config/caddy/.write-test \
	|| fail "Cannot write to /data/caddy or /config/caddy."

version=$(in_container caddy version)
version=${version%% *}
base_version=$(in_container printenv CADDY_VERSION) || fail "The base image does not set CADDY_VERSION."
[[ "$version" == "$base_version" ]] \
	|| fail "Caddy binary is $version but the base image is $base_version. The official images may be mid-release; retry later."

modules=$(in_container caddy list-modules)
grep -qx dns.providers.cloudflare <<< "$modules" || fail "Cloudflare module missing."

# Read from stdin, so file permissions on the host do not matter.
if ! output=$(docker exec -i -e CF_API_TOKEN="$token" "$name" \
	caddy validate --adapter caddyfile --config - 2>&1 <<'CADDYFILE'
example.com {
	tls {
		dns cloudflare {env.CF_API_TOKEN}
	}
}
CADDYFILE
); then
	echo "$output" >&2
	fail "Cloudflare config rejected. Check whether the module changed its token format."
fi

echo "OK: Caddy $version"
