#!/bin/sh
# check.sh: do the numbers of chapter 16 still hold? Builds every variant, runs it in v32sim with
# the lab script of chapter 14, and compares the verdict, the cycles and the words.
#
#   usage: sh check.sh [-u]      -u prints the table as it is now; exit status 0: all as expected
cd "$(dirname "$0")" || exit 2
sh variants.sh || exit 2
lab=../ch14-partner/lab.sh
status=0
measure() {  # measure FILE [OPTIONS...]: "ok|WRONG cycles words"
    sh $lab "$@" 2>/dev/null | sed -n '1s/.*: \(results ok\|WRONG RESULTS\), \([0-9]*\) cycles, \([0-9]*\) words/\1 \2 \3/p' |
        sed 's/results ok/ok/; s/WRONG RESULTS/WRONG/'
}
while IFS='|' read -r cmd want; do
    [ -n "$cmd" ] || continue
    got=$(measure $cmd)
    if [ "$1" = -u ]; then echo "$cmd|$got"
    elif [ "$got" = "$want" ]; then echo "ok   $cmd: $got"
    else echo "FAIL $cmd: expected $want, got $got"; status=1; fi
done < expected.txt
exit $status
