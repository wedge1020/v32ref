#!/bin/sh
# build.sh NAME... -- builds each NAME.c of this folder into bin/NAME.v32 (the chapter's convention)
mkdir -p obj bin
for n in "$@"; do
    v32cc $n.c -o obj/$n.asm --rom-xml obj/$n.xml && ./Make.sh > obj/$n.log 2>&1 || { echo "$n: FAILED"; tail -20 obj/$n.log; }
done
