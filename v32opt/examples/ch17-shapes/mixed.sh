#!/bin/sh
# mixed.sh: the C and assembly cartridge of the v32as series (chapter 16, examples/ch16-advanced/mixed),
# built three ways: as compiled, with the C object optimized, and with both objects optimized.
# Prints the cycles of a frame and whether the picture of frame 300 is the same.
#
#   usage: sh mixed.sh              needs v32cc, v32opt, v32as, v32asld, packrom, v32sim;
#                                   V32BIOS=/path/to/bios.v32 if v32sim does not find one
cd "$(dirname "$0")" || exit 2
from=../../../v32as/examples/ch16-advanced/mixed
mkdir -p var/mixed/obj var/mixed/bin || exit 2
cp "$from/mixed.c" "$from/bars.asm" var/mixed/ || exit 2
cd var/mixed || exit 2
bios=${V32BIOS:+-B $V32BIOS}

v32cc -g --no-build-scripts --asm-objects --rom-xml obj/mixed.xml -o obj/mixed.asm mixed.c || exit 2
v32opt obj/mixed.asm -O3 -o obj/mixedO.asm >/dev/null || exit 2
v32opt bars.asm      -O3 -o obj/barsO.asm  >/dev/null || exit 2
for f in obj/mixed obj/mixedO obj/barsO; do v32as -C $f.asm -o $f.v32ob >/dev/null || exit 2; done
v32as -C bars.asm -o obj/bars.v32ob >/dev/null || exit 2

build() {   # build NAME C-OBJECT ASM-OBJECT
    v32asld -o obj/$1.vbin obj/$2.v32ob obj/$3.v32ob >/dev/null || exit 2
    sed "s/mixed\.vbin/$1.vbin/" obj/mixed.xml > obj/rom-$1.xml
    packrom obj/rom-$1.xml -o bin/$1.v32 >/dev/null || exit 2
    cycles=$(v32sim $bios -q -r -x --fast --seed=1 --fixed-clock --max-frames=400 --frame-stats=obj/$1.csv \
        --frame-stats-skip=260 --frame-stats-top=0 bin/$1.v32 </dev/null 2>&1 |
        awk '/cpu\.cycles/ { printf "%d", $3; exit }')
    v32sim $bios -q -r -x --seed=1 --fixed-clock --max-frames=300 --screenshot-at=300 \
        --screenshot-file=obj/$1.png bin/$1.v32 </dev/null >/dev/null 2>&1 || exit 2
}
status=0
report() {  # report NAME LABEL
    if cmp -s obj/plain.png obj/$1.png; then screen="same picture"; else screen="DIFFERENT PICTURE"; status=1; fi
    echo "$2: $cycles cycles a frame, $screen"
}
build plain mixed bars;   report plain "as compiled"
build copt  mixedO bars;  report copt  "C object optimized"
build both  mixedO barsO; report both  "both objects optimized"
exit $status
