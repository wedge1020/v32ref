#!/bin/sh
# steps.sh: watch v32opt work one change at a time, with --trigger-max.
#
#   usage: sh steps.sh [-q] FILE.asm [V32OPT OPTIONS...]     e.g. sh steps.sh partner.asm -O1
#
# For N = 1, 2, 3, ... it prints what change N did: the difference between the output after N-1
# changes and after N, as v32opt -d writes it. "-" lines are the file before the change, "+" lines
# after it; the pass is named by the [DEBUG pass] comment (constant-folding and dce leave none:
# the script then says which passes -f can name to try). -q: print one line per change, the pass
# only, which is the list to predict.
quiet=
[ "$1" = -q ] && { quiet=1; shift; }
[ $# -ge 2 ] || { echo "usage: $0 [-q] FILE.asm V32OPT-OPTIONS..." >&2; exit 2; }
file=$1; shift
tmp=${TMPDIR:-/tmp}/steps.$$
trap 'rm -f "$tmp.a" "$tmp.b" "$tmp.in" "$tmp.out"' EXIT
total=$(v32opt "$file" "$@" -v -o /dev/null 2>&1 | sed -n 's/^Trigger count: \([0-9]*\) .*/\1/p')
if [ -z "$total" ]; then
    v32opt "$file" "$@" -o /dev/null || exit 2
    total=0
fi
echo "$file $*: $total change(s)"
v32opt "$file" "$@" -d --trigger-max=0 -o "$tmp.a" >/dev/null 2>&1 || exit 2
n=1
while [ "$n" -le "$total" ]; do
    v32opt "$file" "$@" -d --trigger-max=$n -o "$tmp.b" >/dev/null 2>&1 || exit 2
    # the [DEBUG] lines that are new in this output name the pass
    grep '^; \[DEBUG ' "$tmp.a" | sort > "$tmp.in"
    grep '^; \[DEBUG ' "$tmp.b" | sort > "$tmp.out"
    pass=$(comm -13 "$tmp.in" "$tmp.out" | grep -v 'DEBUG inline. Skipped' | sed 's/^; \[DEBUG \([a-z0-9-]*\)\].*/\1/' | sort -u | tr '\n' ' ')
    [ -n "$pass" ] || pass="(unmarked: dce or constant-folding) "
    if [ -n "$quiet" ]; then
        printf 'change %d: %s\n' "$n" "${pass% }"
    else
        printf '\n---- change %d of %d: %s\n' "$n" "$total" "${pass% }"
        grep -v '^; \[DEBUG ' "$tmp.a" > "$tmp.in"
        grep -v '^; \[DEBUG ' "$tmp.b" > "$tmp.out"
        diff -U1 "$tmp.in" "$tmp.out" | sed '1,2d'
    fi
    cp "$tmp.b" "$tmp.a"
    n=$((n + 1))
done
