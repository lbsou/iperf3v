#!/bin/bash
# Feature: UDP interval reports of the receiver carry "out_of_order" (packets that
# arrived after a later one), per stream and in the sum, so that a long-running
# test (-t 0) reports reordering while it runs, not only in its end summary.
# netem jitter on the server egress reorders the reverse (-R) stream.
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

# 1. No reordering: the key is there, always 0.
run_server "$IPERF3V" || exit 1
run_client "$IPERF3V" -u -b 1M -l 200 -t 3 -R
check "no netem: every receiver interval sum has out_of_order" \
    '[.intervals[].sum | select(.sender == false) | has("out_of_order")] | length > 0 and all'
check "no netem: out_of_order is 0" \
    '[.intervals[].sum | select(.sender == false) | .out_of_order] | all(. == 0)'

netem_server delay 20ms 10ms

# 2. Reordered reverse stream: positive, integer, equal to the end summary.
run_server "$IPERF3V" || exit 1
run_client "$IPERF3V" -u -b 1M -l 200 -t 4 -R
check "reordered: interval out_of_order are integers" \
    '[.intervals[].sum.out_of_order] | all(type == "number" and . == floor)'
check "reordered: interval out_of_order add up to more than 0" \
    '([.intervals[].sum.out_of_order] | add) > 0'
check "reordered: interval streams carry out_of_order" \
    '[.intervals[].streams[] | has("out_of_order")] | all'
check "reordered: intervals add up to the end summary" \
    '([.intervals[].sum.out_of_order] | add) == ([.end.streams[].udp.out_of_order] | add)'

# 3. Two streams: the sum is the sum of the streams, interval by interval.
run_server "$IPERF3V" || exit 1
run_client "$IPERF3V" -u -b 1M -l 200 -t 3 -R -P 2
check "-P 2: sum.out_of_order == sum of streams[].out_of_order" \
    '[.intervals[] | (.sum | has("out_of_order")) and .sum.out_of_order == ([.streams[].out_of_order] | add)] | all'

# 4. Bidir: the reverse direction has its own out_of_order (the client receives it).
run_server "$IPERF3V" || exit 1
run_client "$IPERF3V" -u -b 1M -l 200 -t 3 --bidir
check "--bidir: sum_bidir_reverse carries out_of_order" \
    '[.intervals[].sum_bidir_reverse | has("out_of_order")] | all'
check "--bidir: the sending sum has no out_of_order" \
    '[.intervals[].sum | has("out_of_order")] | any | not'

if [ "$fail" -ne 0 ]; then
    echo "interval out_of_order: FAILED"
    exit 1
fi
echo "interval out_of_order: ok"
