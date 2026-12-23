#!/bin/bash
# UDP --skip-rx-copy (MSG_TRUNC): the receiver reads only the header of each
# datagram but must count its full length and its sequence number (ESnet PR
# #2075; before it, the receiver reported about 1 % of the bytes and no packet).
set -u
. "$(dirname "$0")/netns.sh"

fail=0
check() {  # check <description> <jq expression that must be true>
    if [ "$(jq -r "$2" "$JSON" 2>/dev/null)" != "true" ]; then
        echo "  FAIL: $1"
        fail=1
    else
        echo "  ok: $1"
    fi
}

ns_setup

for dir in "" "-R"; do
    run_server "$IPERF3V" || exit 1
    run_client "$IPERF3V" -u -b 2M -l 1200 -t 3 --skip-rx-copy $dir
    check "skip-rx-copy $dir: test succeeds" '(.error // "") == ""'
    check "skip-rx-copy $dir: receiver counts at least 90 % of the bytes sent" \
        '.end.sum_received.bytes >= 0.9 * .end.sum_sent.bytes'
    check "skip-rx-copy $dir: receiver counts the packets" \
        '.end.sum_received.packets >= 0.9 * .end.sum_sent.packets'
done

if [ "$fail" -ne 0 ]; then
    echo "skip-rx-copy: FAILED"
    exit 1
fi
echo "skip-rx-copy: ok"
