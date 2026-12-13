#!/bin/sh
# build.sh: the cartridges of v32sim chapter 17 (run from anywhere).
#   bin/selftest.v32        the self-checking C cartridge, built by v32sim's tools/v32mkcart.sh (v32cc -g, v32as -g, packrom)
#   bin/wrong/selftest.v32  the same with -DWRONG_EXPECTATION: one check fails on purpose
#   bin/shift.v32           shift.asm, built the series' way (v32as -g, Make.sh)
# V32SIM_TOOLS names v32sim's tools folder when it is not one of the usual places.
set -e
cd -- "$(dirname -- "$0")"
for t in "$V32SIM_TOOLS" "$HOME/.local/lib/v32sim/tools" /usr/local/Vircon32/v32tools/v32sim/tools \
         /usr/local/Vircon32/v32tools/tools/v32sim; do
    [ -n "$t" ] && [ -f "$t/v32mkcart.sh" ] && { T=$t; break; }
done
[ -n "$T" ] || { echo "build.sh: v32sim's tools folder not found (set V32SIM_TOOLS)" >&2; exit 2; }
sh "$T/v32mkcart.sh" -o bin selftest.c
sh "$T/v32mkcart.sh" -o bin/wrong --cc-opt -DWRONG_EXPECTATION selftest.c
v32as -g --build-scripts=sh -o obj/shift.vbin shift.asm
NO_OPT=1 bash ./Make.sh >/dev/null
