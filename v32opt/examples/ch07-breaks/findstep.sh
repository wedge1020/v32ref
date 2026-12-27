#!/bin/sh
# findstep.sh: which single change of the optimizer makes the difference? Bisects --trigger-max.
#
#   usage: sh findstep.sh NAME 'V32OPT OPTIONS'      e.g. sh findstep.sh bounce -O2
#
# Run it in the project folder, after one ./Make.sh. v32opt --trigger-max=N stops after N changes
# (in program order, across all passes). With N = 0 the twin must be the same, with all of them
# different; the script finds the first N that is different, then shows that change: the lines
# between the outputs of N-1 and N, with -d's [DEBUG pass] comment. Settings as in try.sh.
[ $# -eq 2 ] || { echo "usage: $0 NAME 'V32OPT OPTIONS'" >&2; exit 2; }
name=$1 flags=$2 here=$(dirname "$0")
total=$(v32opt "obj/$name.asm" $flags -v -o /dev/null 2>&1 | sed -n 's/^Trigger count: \([0-9]*\) .*/\1/p')
[ -n "$total" ] || { echo "v32opt did not report a trigger count" >&2; exit 2; }
echo "$flags makes $total change(s)"
sh "$here/try.sh" "$name" "$flags --trigger-max=0" >/dev/null ||
    { echo "already different with no change at all: the difference is not the optimizer's"; exit 1; }
sh "$here/try.sh" "$name" "$flags --trigger-max=$total" >/dev/null &&
    { echo "the same with every change: nothing to find (check the options)"; exit 1; }
lo=0 hi=$total                  # lo is the same, hi is different
while [ $((hi - lo)) -gt 1 ]; do
    mid=$(( (lo + hi) / 2 ))
    if sh "$here/try.sh" "$name" "$flags --trigger-max=$mid"; then lo=$mid; else hi=$mid; fi
done
echo "change $hi of $total is the first that makes a difference:"
tmp=${TMPDIR:-/tmp}/findstep.$$
v32opt "obj/$name.asm" $flags -d --trigger-max=$lo -o "$tmp-a.asm" >/dev/null 2>&1
v32opt "obj/$name.asm" $flags -d --trigger-max=$hi -o "$tmp-b.asm" >/dev/null 2>&1
# -I: leave out the hint lines (a ';@fn' list the change widens, ';@src' markers)
line=$(diff -I '^;@' "$tmp-a.asm" "$tmp-b.asm" | sed -n '1s/^[0-9,]*[acd]\([0-9]*\).*/\1/p')
fn=$(awk -v n="$line" 'NR <= n && /^[A-Za-z_][A-Za-z0-9_]*:/ { f = $1 } END { print f }' "$tmp-b.asm")
echo "in ${fn%:}:"
diff -I '^;@' "$tmp-a.asm" "$tmp-b.asm" | grep -v ';@'
rm -f "$tmp-a.asm" "$tmp-b.asm"
echo "(the twin in bin/ was built with --trigger-max: run ./Make.sh again)"
