#!/bin/sh
# trace.sh: build gap, make its labels file and record a V32TRACE session (v32sim chapter 16).
# The player presses A at frame 100; the cartridge traps, and v32sim restarts it 60 frames later.
set -e
cd "$(dirname "$0")"
${V32AS:-v32as} -g --build-scripts=sh -o obj/gap.vbin gap.asm
NO_OPT=1 bash ./Make.sh >/dev/null
awk -F, '/^F,/{printf "%s %s\n",$3,$2}' obj/gap.vbin.sym > bin/gap.labels.txt
cp gap.v32trace.meta bin/
mkdir -p out
${V32SIM:-v32sim} -r -q --fast --max-frames=400 --input='A@100-102' --v32trace=out/gap bin/gap.v32 </dev/null || true
