#!/bin/sh
# cycles.sh: what each of regs.c's three functions costs, in cycles per call.
#
#   usage: sh cycles.sh CART.v32...
#
# regs.c runs nothing, sum, sum_twice and escapes on four frames in turn. For each cartridge the
# script runs frames 1-1200 in v32sim, takes the mean cycles of each of the four kinds of frame
# (from frame 261, after the BIOS logo), and prints what each function adds to an idle frame.
# Set V32BIOS to a StandardBios.v32 if your v32sim needs one (-B).
bios=${V32BIOS:+-B $V32BIOS}
csv=${TMPDIR:-/tmp}/cycles.$$.csv
printf "%-34s %8s %8s %10s %8s\n" cartridge idle sum sum_twice escapes
for cart in "$@"; do
    v32sim $bios -q -r -x --fast --seed=1 --fixed-clock --max-frames=1201 --frame-stats="$csv" \
        "$cart" </dev/null >/dev/null 2>&1
    awk -F, -v cart="$cart" '
        NR > 1 && $1 > 260 && $1 <= 1200 { k = $1 % 4; sum[k] += $2; n[k]++ }
        END {
            for( k = 0; k < 4; k++ ) m[k] = sum[k] / n[k]
            idle = 0; for( k = 1; k < 4; k++ ) if( m[k] < m[idle] ) idle = k     # the frame with no call
            printf "%-34s %8.0f %8.0f %10.0f %8.0f\n", cart, m[idle],
                   m[(idle + 1) % 4] - m[idle], m[(idle + 2) % 4] - m[idle], m[(idle + 3) % 4] - m[idle]
        }' "$csv"
done
rm -f "$csv"
