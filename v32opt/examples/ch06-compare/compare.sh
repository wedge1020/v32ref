#!/bin/sh
# compare.sh: run two cartridges with the same input and clock, and say where they first differ.
#
#   usage: compare.sh A.v32 B.v32 FRAMES [INPUT]
#
# A and B are usually bin/NAME.v32 and bin/NAMEOpt.v32. FRAMES is how many frames to run, from
# power-on; INPUT is v32sim's --input script (frames counted from the cartridge's first).
#
# Two comparisons:
#  1. frame by frame: draws, GPU pixels and sounds started in every frame. Equal means that both
#     cartridges did the same thing at the same moments.
#  2. pass by pass: the same counters for each frame the program finished (ended with WAIT), with
#     the work of a frame that ran out of cycles (end = b) added to the frame that finishes it.
#     Equal while (1) differs means the same frames, only shown at different times: one cartridge
#     ran out of cycles where the other did not.
# Set V32BIOS to a StandardBios.v32 if your v32sim needs one (-B).
[ $# -ge 3 ] || { echo "usage: $0 A.v32 B.v32 FRAMES [INPUT]" >&2; exit 2; }
a=$1 b=$2 frames=$3 input=${4:-}
bios=${V32BIOS:+-B $V32BIOS}
tmp=${TMPDIR:-/tmp}/compare.$$
mkdir -p "$tmp" || exit 2

for c in a b; do
    eval cart=\$$c
    v32sim $bios -q -r --fast --seed=1 --fixed-clock --max-frames="$frames" \
        ${input:+--input="$input"} --frame-stats="$tmp/$c.csv" "$cart" </dev/null >/dev/null 2>&1
    awk -F, 'NR == 1 { for( i = 1; i <= NF; i++ ) c[$i] = i; next }
             { print $1, $c["draws"], $c["gpu_pixels"], $c["spu_assigns"], $c["end"] }' "$tmp/$c.csv" > "$tmp/$c.frames"
    awk '{ d += $2; p += $3; s += $4 }
         $5 == "w" { n++; print n, d, p, s, $1; d = p = s = 0 }' "$tmp/$c.frames" > "$tmp/$c.passes"
    echo "$c: $cart: $(wc -l < "$tmp/$c.frames") frames, $(grep -c ' b$' "$tmp/$c.frames") out of cycles"
done

first=$(paste -d' ' "$tmp/a.frames" "$tmp/b.frames" | awk '$2 != $7 || $3 != $8 || $4 != $9 { print $1; exit }')
if [ -z "$first" ]; then
    echo "frame by frame: the same in all $frames frames"
else
    echo "frame by frame: first difference at frame $first"
    pfirst=$(paste -d' ' "$tmp/a.passes" "$tmp/b.passes" |
             awk 'NF == 10 && ($2 != $7 || $3 != $8 || $4 != $9) { print $1, $5, $10; exit }')
    if [ -z "$pfirst" ]; then
        echo "pass by pass:   the same (up to the shorter of the two): the same frames, shown at different times"
    else
        set -- $pfirst
        echo "pass by pass:   first difference at finished frame $1 (frame $2 of A, frame $3 of B): look there"
    fi
fi
rm -rf "$tmp"
