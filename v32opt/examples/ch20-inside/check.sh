#!/bin/sh
# check.sh: does the hunt of chapter 20 still go the same way? Runs hunt.sh and looks for what
# the chapter says: the harness catches the bug, only peephole-reduce's removal makes it go
# away, the bisection ends at one change, and that change is the "imul R1, 3".
#
#   usage: V32OPT_SRC=/path/to/v32opt sh check.sh
cd "$(dirname "$0")" || exit 2
log=$(mktemp) || exit 2
trap 'rm -f "$log"' EXIT
sh hunt.sh >"$log" 2>&1 || { cat "$log"; exit 2; }
status=0
want() {
    if grep -q -- "$1" "$log"; then echo "ok   $2"; else echo "FAIL $2"; status=1; fi
}
want '^FAIL  g2.c  *-O1 .*RAM differs'            "the harness catches the bug"
want '^FAIL  g2.c  *-O1 -fno-peephole-algebra'    "without algebra: still wrong"
want '^ok    g2.c  *-O1 -fno-peephole-reduce'     "without reduce: right"
want '^FAIL  g2.c  *-O1 -fno-peephole-movs'       "without movs: still wrong"
want '^first failing change: number 13$'          "the bisection: change 13"
want '^> ; \[DEBUG peephole-reduce\] imul R1, 3$' "the change: imul R1, 3 removed"
[ "$status" = 0 ] || cat "$log"
exit "$status"
