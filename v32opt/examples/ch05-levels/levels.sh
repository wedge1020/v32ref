#!/bin/sh
# levels.sh: build a game's optimized twin at each level and measure every build in v32sim.
#
#   usage: levels.sh NAME INPUT LAST [LEVELS...]
#
# Run it in the game's folder, after the compiler has written Make.sh (v32as, v32cc or v32lua).
# NAME   the cartridge name: bin/NAME.v32 and bin/NAMEOpt.v32
# INPUT  v32sim's --input script, e.g. 'Start@20-21' (frames counted from the cartridge's first)
# LAST   the last power-on frame to measure; frames 1-260 (the BIOS logo) are always left out
# LEVELS the V32OPT_FLAGS to try (default: -O1 -O2 -O3 -Os)
#
# For each build it prints the program size (.vbin bytes), the mean and the largest number of
# cycles per frame, and a signature of what the run drew and played (frame, draws, GPU pixels,
# sound assignments): the same signature means the same frames, as far as v32sim can count them.
# Set V32BIOS to a StandardBios.v32 if your v32sim needs one (-B).
set -e
[ $# -ge 3 ] || { echo "usage: $0 NAME INPUT LAST [LEVELS...]" >&2; exit 2; }
name=$1 input=$2 last=$3
shift 3
[ $# -gt 0 ] || set -- -O1 -O2 -O3 -Os
bios=${V32BIOS:+-B $V32BIOS}
csv=${TMPDIR:-/tmp}/levels.$$.csv

run()    # cartridge label vbin
{
    v32sim $bios -q -r -x --fast --seed=1 --fixed-clock --max-frames=$((last + 1)) \
        --frame-stats="$csv" --input="$input" "$1" </dev/null >/dev/null 2>&1 || true   # with -x, the frame limit is exit status 2
    sig=$(awk -F, 'NR == 1 { for( i = 1; i <= NF; i++ ) c[$i] = i; next }
                   $1 <= '"$last"' { print $1, $c["draws"], $c["gpu_pixels"], $c["spu_assigns"] }' "$csv" \
          | cksum | cut -d' ' -f1)
    awk -F, -v label="$2" -v size="$(wc -c < "$3")" -v sig="$sig" -v last="$last" '
        NR > 1 && $1 > 260 && $1 <= last { n++; sum += $2; if( $2 > max ) max = $2 }
        END { printf "%-7s %8d bytes   mean %6.0f   max %6d   sig %s\n", label, size, sum / n, max, sig }' "$csv"
}

./Make.sh >/dev/null 2>&1 || { echo "$0: ./Make.sh failed" >&2; exit 1; }
run "bin/$name.v32" plain "obj/$name.vbin"
for level in "$@"; do
    V32OPT_FLAGS="$level" ./Make.sh >/dev/null 2>&1
    run "bin/${name}Opt.v32" "$level" "obj/${name}Opt.vbin"
done
rm -f "$csv"
