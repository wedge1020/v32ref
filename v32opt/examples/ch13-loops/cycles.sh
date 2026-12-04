#!/bin/sh
# cycles.sh: what each of loops.c's four functions costs, in cycles per call, and the program's size.
#
#   usage: sh cycles.sh CART.v32...
#
# main runs nothing, brighten, clear16, sum64 and sum_n on five frames in turn. For each cartridge the
# script runs frames 1-1500 in v32sim, takes the mean cycles of each of the five kinds of frame (from
# frame 261, after the BIOS logo), and prints what each function adds to the idle frame, then the
# size of the program (the .vbin beside it in obj/, in bytes).
# Set V32BIOS to a StandardBios.v32 if your v32sim needs one (-B).
bios=${V32BIOS:+-B $V32BIOS}
csv=${TMPDIR:-/tmp}/cycles.$$.csv
printf "%-30s %9s %8s %7s %6s %7s\n" cartridge brighten clear16 sum64 sum_n bytes
for cart in "$@"; do
    v32sim $bios -q -r -x --fast --seed=1 --fixed-clock --max-frames=1501 --frame-stats="$csv" \
        "$cart" </dev/null >/dev/null 2>&1
    vbin=obj/$(basename "$cart" .v32).vbin
    awk -F, -v cart="$cart" -v size="$(wc -c < "$vbin")" '
        NR > 1 && $1 > 260 && $1 <= 1500 { k = $1 % 5; sum[k] += $2; n[k]++ }
        END {
            for( k = 0; k < 5; k++ ) m[k] = sum[k] / n[k]
            idle = 0; for( k = 1; k < 5; k++ ) if( m[k] < m[idle] ) idle = k     # the frame with no call
            printf "%-30s %9.0f %8.0f %7.0f %6.0f %7d\n", cart,
                   m[(idle + 1) % 5] - m[idle], m[(idle + 2) % 5] - m[idle],
                   m[(idle + 3) % 5] - m[idle], m[(idle + 4) % 5] - m[idle], size
        }' "$csv"
done
rm -f "$csv"
