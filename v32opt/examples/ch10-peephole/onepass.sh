#!/bin/sh
# onepass.sh: run one v32opt pass (or a level) over an assembly file, and show what it changed.
#
#   usage: sh onepass.sh PASS [FILE.asm]       e.g.  sh onepass.sh peephole-pairs
#          sh onepass.sh -O1 [FILE.asm]                  (a whole level)
#
# FILE defaults to peephole.asm. PASS is a name from v32opt --help (peephole-pairs, ...); the
# pass runs alone, on top of -O0. The script prints v32opt's -t count, then each function of
# FILE that has a [DEBUG ...] line in v32opt's -d output, as -d wrote it: a removed instruction
# is a "; [DEBUG pass] old" line, and a line a pass wrote is indented by four spaces.
# A "function" is a label with a comment on its line, as in peephole.asm.
pass=${1:?usage: sh onepass.sh PASS [FILE.asm]}
file=${2:-peephole.asm}
case $pass in -*) opts=$pass ;; *) opts="-O0 -f$pass" ;; esac
out=${TMPDIR:-/tmp}/onepass.$$.asm
v32opt "$file" $opts -t -o /dev/null || exit 1
v32opt "$file" $opts -d -o "$out" || exit 1
awk '
    function flush() { if( hit ) printf "%s\n", buf; buf = ""; hit = 0 }
    /^[_A-Za-z][_A-Za-z0-9]*:[ \t]*;/ { flush(); keep = 1 }
    /^; ----/                           { flush(); keep = 0 }
    keep { buf = buf $0 "\n"; if( $0 ~ /\[DEBUG / ) hit = 1 }
    END { flush() }' "$out"
rm -f "$out"
