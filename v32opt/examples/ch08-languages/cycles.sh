#!/bin/sh
# cycles.sh: run cartridges for 1200 frames in v32sim and print the cycles per frame.
#
#   usage: sh cycles.sh CART.v32...
#
# For each cartridge: the mean and the largest number of cycles per frame (frames 261-1200, after
# the BIOS logo; in work.c the largest is a frame with the calculation), and a signature of what
# the run drew (frame, draws, GPU pixels, sounds started), as in chapter 5's levels.sh: the same
# signature, the same frames. Set V32BIOS to a StandardBios.v32 if your v32sim needs one (-B).
bios=${V32BIOS:+-B $V32BIOS}
csv=${TMPDIR:-/tmp}/cycles.$$.csv
for cart in "$@"; do
    v32sim $bios -q -r -x --fast --seed=1 --fixed-clock --max-frames=1201 --frame-stats="$csv" \
        "$cart" </dev/null >/dev/null 2>&1
    sig=$(awk -F, 'NR == 1 { for( i = 1; i <= NF; i++ ) c[$i] = i; next }
                   $1 <= 1200 { print $1, $c["draws"], $c["gpu_pixels"], $c["spu_assigns"] }' "$csv" \
          | cksum | cut -d' ' -f1)
    awk -F, -v cart="$cart" -v sig="$sig" 'NR > 1 && $1 > 260 && $1 <= 1200 { n++; sum += $2; if( $2 > max ) max = $2 }
        END { printf "%-22s mean %6.0f   max %6d   sig %s\n", cart, sum / n, max, sig }' "$csv"
done
rm -f "$csv"
