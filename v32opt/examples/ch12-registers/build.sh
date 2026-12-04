#!/bin/sh
# build.sh: compile regs.c one way, optimize it one way, and pack a cartridge.
#
#   usage: sh build.sh COMPILER [V32OPT OPTIONS...]
#   COMPILER: stock   (compile)            e.g.  sh build.sh stock -O2
#             v32cc   (v32cc -S)                 sh build.sh v32cc -O2 -fno-promote-loops
#             v32cc1  (v32cc -S -O1: hints)      sh build.sh v32cc1        (no options: no v32opt)
#
# Writes obj/regs-COMPILER.asm (the compiler's output), obj/regs-TAG.asm (v32opt's), and
# bin/regs-TAG.v32, where TAG is COMPILER followed by the options without spaces
# (bin/regs-stock-O2.v32), or TAG if it is set: TAG=v32cc-nopromote sh build.sh v32cc -O2 -fno-...
# Assembles with v32as, which reads the output of both compilers.
[ $# -ge 1 ] || { echo "usage: $0 COMPILER [V32OPT OPTIONS...]" >&2; exit 2; }
cc=$1; shift
mkdir -p obj bin || exit 1
case $cc in
    stock)  compile regs.c -o obj/regs-stock.asm ;;
    v32cc)  v32cc -S regs.c -o obj/regs-v32cc.asm ;;
    v32cc1) v32cc -S -O1 regs.c -o obj/regs-v32cc1.asm ;;
    *) echo "$0: COMPILER is stock, v32cc or v32cc1" >&2; exit 2 ;;
esac || exit 1
tag=${TAG:-$cc$(echo "$*" | tr -d ' ')}
if [ $# -gt 0 ]; then
    v32opt "obj/regs-$cc.asm" "$@" -o "obj/regs-$tag.asm" || exit 1
fi
v32as "obj/regs-$tag.asm" -o "obj/regs-$tag.vbin" || exit 1
cat > "obj/regs-$tag.xml" <<END
<?xml version="1.0" encoding="UTF-8" standalone="no" ?>
<rom-definition version="1.0">
    <rom type="cartridge" title="regs" version="1.0" />
    <binary path="regs-$tag.vbin" />
    <textures>
    </textures>
    <sounds>
    </sounds>
</rom-definition>
END
packrom "obj/regs-$tag.xml" -o "bin/regs-$tag.v32" >/dev/null || exit 1
echo "bin/regs-$tag.v32"
