#!/bin/sh
# hunt.sh: the miscompile of chapter 20, from nothing. Copies the v32opt sources into var/src,
# plants a bug in the copy, builds it, makes a random program, shows that the harness catches
# the bug, and narrows it down to one change.
#
#   usage: V32OPT_SRC=/path/to/v32opt sh hunt.sh
#
# Needs a C compiler and make, Python 3, v32cc, v32as and v32sim (V32CC, V32AS, V32SIM).
# Nothing outside var/ is written.
cd "$(dirname "$0")" || exit 2
src=${V32OPT_SRC:?set V32OPT_SRC to the v32opt project folder}
here=$PWD
rm -rf var && mkdir -p var/src var/p || exit 2
cp -r "$src/Makefile" "$src/src" "$src/inc" "$src/testing" var/src/ || exit 2

# the planted bug: strength reduction removes a multiplication by 1 -- and now one by 3
sed 's/} else if (imm == 1) {/} else if (imm == 1 || imm == 3) {/' "$src/src/peephole/reduce.c" > var/src/src/peephole/reduce.c
grep -q 'imm == 3' var/src/src/peephole/reduce.c || { echo "hunt.sh: reduce.c has changed; the bug cannot be planted" >&2; exit 2; }
make -C var/src >var/build.log 2>&1 || { tail var/build.log; exit 2; }

export V32OPT="$here/var/src/bin/v32opt" WORK="$here/var/work" STRICT=1
cd var/src/testing/differential || exit 2
python3 -B gen.py 2 "$here/var/p/g2.c" || exit 2
echo "== the harness"
python3 -B run.py --flags "-O1" --flags "-O3" "$here/var/p/g2.c"
echo "== one pass off at a time"
for p in algebra reduce movs; do
    python3 -B run.py --flags "-O1 -fno-peephole-$p" "$here/var/p/g2.c" | grep '^ok.*-fno-\|^FAIL.*-fno-'
done
echo "== one change at a time"
sh "$here/bisect.sh" "$here/var/p/g2.c" -O1
diff "$WORK/good.asm" "$WORK/bad.asm" | grep -B1 -A3 '^[0-9]*c[0-9]*$'
