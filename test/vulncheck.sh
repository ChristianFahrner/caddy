#!/bin/sh
# Summarises a govulncheck JSON report. Fails if a vulnerability that the code
# can reach has a fixed version.
# Usage: test/vulncheck.sh REPORT
set -eu

called=$(jq -r 'select(.finding.trace[0].function != null) | .finding
	| "\(.osv) \(.trace[0].module) \(.trace[0].version) fixed in: \(if (.fixed_version // "") == "" then "none" else .fixed_version end)"' "$1" | sort -u)

if [ -z "$called" ]; then
	echo "No known vulnerabilities."
	exit 0
fi

echo "$called"
if echo "$called" | grep -qv 'fixed in: none$'; then
	echo "FAIL: update the modules above that have a fixed version." >&2
	exit 1
fi
echo "No fixed versions available yet."
