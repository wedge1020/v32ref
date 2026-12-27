#!/bin/sh
# extra.sh: how many cycles does work.c's calculation take? Runs cartridges and compares the
# slowest frame (the one with the calculation) with the frame before it.
#
#   usage: sh extra.sh CART.v32...
#
# Set V32BIOS to a StandardBios.v32 if your v32sim needs one (-B).
bios=${V32BIOS:+-B $V32BIOS}
csv=${TMPDIR:-/tmp}/extra.$$.csv
for cart in "$@"; do
    v32sim $bios -q -r -x --fast --seed=1 --fixed-clock --max-frames=400 --frame-stats="$csv" \
        "$cart" </dev/null >/dev/null 2>&1
    awk -F, -v cart="$cart" 'NR > 1 && $1 > 260 { c[$1] = $2; if( $2 > max ) { max = $2; f = $1 } }
        END { printf "%-20s frame %d: %d cycles, frame %d: %d cycles, extra %d\n",
                     cart, f, max, f - 1, c[f - 1], max - c[f - 1] }' "$csv"
done
rm -f "$csv"
