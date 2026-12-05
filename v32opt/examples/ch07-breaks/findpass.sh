#!/bin/sh
# findpass.sh: which pass of a level makes the difference? Turns each pass off in turn.
#
#   usage: sh findpass.sh NAME LEVEL         e.g. sh findpass.sh bounce -O2
#
# Run it in the project folder, after one ./Make.sh (it reads the pass list from v32opt -v on
# obj/NAME.asm). For each pass the level enables, it runs try.sh with 'LEVEL -fno-PASS' and prints
# the result: a pass whose -fno- makes the twin "same" again is the one to look at. Settings as in
# try.sh. The last ./Make.sh run is with the last pass off: run ./Make.sh again afterwards.
[ $# -eq 2 ] || { echo "usage: $0 NAME LEVEL" >&2; exit 2; }
name=$1 level=$2 here=$(dirname "$0")
passes=$(v32opt "obj/$name.asm" $level -v -o /dev/null 2>&1 |
         sed -n 's/^  - \([a-z0-9-]*\)$/\1/p' | awk '!seen[$0]++')      # -v lists them again if it starts over
found=
for p in $passes; do
    sh "$here/try.sh" "$name" "$level -fno-$p" && found="$found $p"
done
if [ -n "$found" ]; then
    echo "turning off any one of these makes the twin the same:$found"
    exit 0
fi
# no single pass: some passes can make the same change, so one alone being off is not enough.
# Try the families of passes that overlap (the groups of v32opt's USAGE.md), each off together.
echo "no single pass; the families of passes that can stand in for each other:"
for family in "promote-regs promote-leaf promote-loops" "loop-unroll loop-unroll-partial" \
              "loop-index loop-strength" "inline" "peephole-dead-regs peephole-copies"; do
    off= all=1
    for p in $family; do
        case " $(echo $passes) " in *" $p "*) off="$off -fno-$p" ;; *) all= ;; esac
    done
    [ -n "$all" ] && sh "$here/try.sh" "$name" "$level$off" && found=1
done
[ -n "$found" ] || echo "no family either: try a lower level, or findstep.sh"
