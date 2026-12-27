#!/bin/sh
# bisect.sh: find the first of v32opt's changes that breaks a program of the differential harness.
#
#   usage: sh bisect.sh PROGRAM.c [LEVEL]          LEVEL: -O1 (default), -O2, ...
#
# Run it from v32opt's testing/differential folder (it calls run.py there). Run run.py on the
# program first: bisect.sh reads the unoptimized assembly run.py left in $WORK, and uses the
# same V32OPT, V32CC, V32AS, V32SIM, WORK and STRICT. Leaves $WORK/good.asm (one change fewer)
# and $WORK/bad.asm (with the failing change), both with -d comments.
prog=${1:?usage: sh bisect.sh PROGRAM.c [LEVEL]}
level=${2:--O1}
WORK=${WORK:-work}
base="$WORK/$(basename "$prog" .c).base.asm"
[ -f "$base" ] || { echo "bisect.sh: no $base (run run.py on the program first)" >&2; exit 2; }
opt=${V32OPT:-../../bin/v32opt}
lo=0
hi=$("$opt" "$base" $level -v -o /dev/null | sed -n 's/^Trigger count: \([0-9]*\) .*/\1/p')
echo "$level makes $hi changes"
while [ $((hi - lo)) -gt 1 ]; do
    mid=$(( (lo + hi) / 2 ))
    if python3 -B run.py --flags "$level --trigger-max=$mid" "$prog" >/dev/null 2>&1; then
        lo=$mid; echo "  $mid: ok"
    else
        hi=$mid; echo "  $mid: FAIL"
    fi
done
echo "first failing change: number $hi"
"$opt" "$base" $level --trigger-max=$((hi - 1)) -d -o "$WORK/good.asm" >/dev/null
"$opt" "$base" $level --trigger-max=$hi -d -o "$WORK/bad.asm" >/dev/null
