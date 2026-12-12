#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(CDPATH= cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

for command in go curl; do
	if ! command -v "$command" >/dev/null 2>&1; then
		echo "required command not found: $command" >&2
		exit 1
	fi
done

PORT="${PORT:-7331}"
DATASTAR_SDK_TEST_VERSION="${DATASTAR_SDK_TEST_VERSION:-latest}"
PHARO_VERSION="${PHARO_VERSION:-140}"
WORKDIR="$REPO_ROOT/.pharo-sdk-test"
URL="http://127.0.0.1:$PORT"
SERVER_LOG="$WORKDIR/server.log"
SERVER_PID=""

cleanup() {
	local status=$?
	trap - EXIT
	if [ -n "$SERVER_PID" ] && kill -0 "$SERVER_PID" 2>/dev/null; then
		kill "$SERVER_PID" 2>/dev/null || true
		wait "$SERVER_PID" 2>/dev/null || true
	fi
	if [ "$status" -ne 0 ] && [ -f "$SERVER_LOG" ]; then
		echo "Pharo conformance server log:" >&2
		cat "$SERVER_LOG" >&2
	fi
	rm -rf "$WORKDIR"
	exit "$status"
}
trap cleanup EXIT

rm -rf "$WORKDIR"
mkdir -p "$WORKDIR"

(
	CDPATH= cd "$WORKDIR"
	curl -fsSL "https://get.pharo.org/64/${PHARO_VERSION}+vm" | bash >/dev/null
)

"$WORKDIR/pharo" "$WORKDIR/Pharo.image" eval --no-quit "
Metacello new
	baseline: 'Datastar';
	repository: 'tonel://$REPO_ROOT/src';
	load: #('all').
(Smalltalk globals at: #DatastarZincSdkTestServer) startOn: $PORT.
Transcript show: 'Datastar conformance server ready on port $PORT'; cr.
" >"$SERVER_LOG" 2>&1 &
SERVER_PID=$!

ready=0
for _ in $(seq 60); do
	if ! kill -0 "$SERVER_PID" 2>/dev/null; then
		echo "Pharo conformance server exited before becoming ready" >&2
		exit 1
	fi
	if curl --silent --fail --output /dev/null --max-time 1 "$URL/test"; then
		ready=1
		break
	fi
	sleep 1
done

if [ "$ready" -ne 1 ]; then
	echo "Timed out waiting for Pharo conformance server on $URL" >&2
	exit 1
fi

go run "github.com/starfederation/datastar/sdk/tests/cmd/datastar-sdk-tests@${DATASTAR_SDK_TEST_VERSION}" \
	-v -server "$URL"
