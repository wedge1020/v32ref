#!/bin/sh
# try.sh: rebuild the twin with some v32opt options and compare it with the plain cartridge.
#
#   usage: sh try.sh NAME 'V32OPT OPTIONS'        e.g. sh try.sh bounce '-O2 -fno-cse'
#
# Run it in the project folder (beside Make.sh). It runs ./Make.sh with V32OPT_FLAGS set to the
# options, then runs bin/NAME.v32 and bin/NAMEOpt.v32 in v32sim with the same input, seed and
# clock, takes screenshots at the frames in AT, and compares them. Exit status: 0 = the same,
# 1 = different, 2 = the twin was not built.
#
# Settings (environment): AT (frames to compare, default 100,200,300), FRAMES (how long to run,
# default 400), INPUT (v32sim's --input script), V32BIOS (a StandardBios.v32, if v32sim needs one).
[ $# -eq 2 ] || { echo "usage: $0 NAME 'V32OPT OPTIONS'" >&2; exit 2; }
name=$1 flags=$2
at=${AT:-100,200,300} frames=${FRAMES:-400}
bios=${V32BIOS:+-B $V32BIOS}
tmp=${TMPDIR:-/tmp}/try.$$
mkdir -p "$tmp" || exit 2

V32OPT_FLAGS="$flags" ./Make.sh > "$tmp/build.log" 2>&1
if [ ! -f "bin/${name}Opt.v32" ]; then
    echo "$flags: the twin was not built (see ./Make.sh's output)"; rm -rf "$tmp"; exit 2
fi
for c in "$name" "${name}Opt"; do
    v32sim $bios -q -r --fast --seed=1 --fixed-clock --max-frames="$frames" ${INPUT:+--input="$INPUT"} \
        --screenshot-at="$at" --screenshot-file="$tmp/$c-%d.png" "bin/$c.v32" </dev/null >/dev/null 2>&1
done
for f in $(echo "$at" | tr ',' ' '); do
    if ! cmp -s "$tmp/$name-$f.png" "$tmp/${name}Opt-$f.png"; then
        echo "$flags: DIFFERENT (first at frame $f)"; rm -rf "$tmp"; exit 1
    fi
done
echo "$flags: same"
rm -rf "$tmp"
exit 0
