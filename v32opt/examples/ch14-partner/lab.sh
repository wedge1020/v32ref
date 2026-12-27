#!/bin/sh
# lab.sh: build a lab program, run it in v32sim, check its results, and count what it cost.
#
#   usage: sh lab.sh [-p] FILE.asm [V32OPT OPTIONS...]
#          sh lab.sh peaks.asm                 the file as written
#          sh lab.sh peaks.asm -O3             after v32opt -O3
#          sh lab.sh -p peaks.asm -O1          also: how often each line ran
#
# A lab program is a whole assembly file that stores its results in RAM from address 0x1000 and
# ends in hlt. Comment lines in it say what to check:
#   ; expect: 45 7 -1        the words at 0x1000, 0x1001, ... when the program halts
#   ; goal: cycles 80        at most 80 instructions executed
#   ; goal: words 30         at most 30 words of program (instructions and immediates)
#   ; goal: unchanged        v32opt -O3 finds nothing to change in this file
#
# "cycles" is the number of instructions the cartridge executed, from its first to the hlt (each
# word of a movs/sets/cmps counts as one, as on the console). The goals are checked on the build
# you ask for; "unchanged" is a question about FILE.asm itself.
#
# Writes obj/ and bin/. Exit status: 0 results (and goals) met, 1 not, 2 could not build or run.
# Set V32BIOS to a StandardBios.v32 if your v32sim needs one (-B).
lines=
[ "$1" = -p ] && { lines=1; shift; }
[ $# -ge 1 ] || { echo "usage: $0 [-p] FILE.asm [V32OPT OPTIONS...]" >&2; exit 2; }
file=$1; shift
[ -f "$file" ] || { echo "$0: no file $file" >&2; exit 2; }
name=$(basename "$file" .asm)
tag=$(echo "$*" | tr -d ' ')
label="as written"
[ -n "$tag" ] && label="$*"
mkdir -p obj bin || exit 2
src="obj/$name$tag.asm"
if [ -n "$tag" ]; then
    v32opt "$file" "$@" -o "$src" >/dev/null || exit 2
else
    cp "$file" "$src" || exit 2
fi
v32as -g "$src" -o "obj/$name$tag.vbin" >/dev/null || exit 2
cat > "obj/$name$tag.xml" <<END
<?xml version="1.0" encoding="UTF-8" standalone="no" ?>
<rom-definition version="1.0">
    <rom type="cartridge" title="$name" version="1.0" />
    <binary path="$name$tag.vbin" />
    <textures>
    </textures>
    <sounds>
    </sounds>
</rom-definition>
END
packrom "obj/$name$tag.xml" -o "bin/$name$tag.v32" >/dev/null || exit 2

want=$(sed -n 's/^; *expect: *//p' "$file" | head -1)
count=$(echo "$want" | wc -w | tr -d ' ')
prof="obj/$name$tag.prof"
dump=
[ "$count" -gt 0 ] && dump="--dump=$count@0x1000"
bios=${V32BIOS:+-B $V32BIOS}
got=$(v32sim $bios -q -r -x --fast --seed=1 --fixed-clock --max-frames=600 $dump \
      --profile-out="$prof" "bin/$name$tag.v32" </dev/null 2>"obj/$name$tag.log")
status=$?
case $status in
    0) ;;
    2) echo "$name, $label: did not reach hlt (an endless loop?)"; exit 1 ;;
    3) echo "$name, $label: stopped on a CPU error:"; cat "obj/$name$tag.log"; exit 1 ;;
    *) cat "obj/$name$tag.log" >&2; exit 2 ;;
esac
got=$(echo $got)                                # one line, one space between the words

# cartridge addresses start at 0x20000000; the rest of the profile is the BIOS
cycles=$(awk '/^0x2/ { n += $2 } END { print n + 0 }' "$prof")
words=$(( ($(wc -c < "obj/$name$tag.vbin") - 12) / 4 ))
fail=0
verdict="results ok"
if [ "$count" -eq 0 ]; then
    verdict="no expect line"
elif [ "$got" != "$(echo $want)" ]; then
    verdict="WRONG RESULTS"; fail=1
fi
printf '%s, %s: %s, %d cycles, %d words\n' "$name" "$label" "$verdict" "$cycles" "$words"
if [ "$verdict" = "WRONG RESULTS" ]; then
    echo "  expected: $(echo $want)"
    echo "  got:      $got"
fi

goal() {    # goal NAME LIMIT VALUE
    if [ "$3" -le "$2" ]; then echo "  goal: at most $2 $1: met ($3)"
    else echo "  goal: at most $2 $1: not met ($3)"; fail=1; fi
}
limit=$(sed -n 's/^; *goal: *cycles *\([0-9]*\).*/\1/p' "$file" | head -1)
[ -n "$limit" ] && goal cycles "$limit" "$cycles"
limit=$(sed -n 's/^; *goal: *words *\([0-9]*\).*/\1/p' "$file" | head -1)
[ -n "$limit" ] && goal words "$limit" "$words"
if grep -q '^; *goal: *unchanged' "$file"; then
    n=$(v32opt "$file" -O3 -v -o /dev/null 2>&1 | sed -n 's/^Trigger count: \([0-9]*\) .*/\1/p')
    if [ "${n:-0}" -eq 0 ]; then echo "  goal: -O3 changes nothing: met"
    else echo "  goal: -O3 changes nothing: not met ($n change(s))"; fail=1; fi
fi

if [ -n "$lines" ]; then
    echo "  times  line"
    # the .debug file maps addresses to lines of the file that was assembled; labels are shown too
    awk -F, '
        FILENAME == ARGV[1] { if( /^0x2/ ) { split( $0, p, " " ); times[p[1]] = p[2] }; next }
        FILENAME == ARGV[2] { at[$3 + 0] = $1; next }
        FNR in at           { printf "%7d  %s\n", times[at[FNR]] + 0, $0; next }
        /^[ \t]*[A-Za-z_.][A-Za-z0-9_.]*:/ { printf "         %s\n", $0 }
        ' "$prof" "obj/$name$tag.vbin.debug" "$src"
fi
exit $fail
