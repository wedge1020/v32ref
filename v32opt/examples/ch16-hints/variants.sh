#!/bin/sh
# variants.sh: chapter 16. Each variant is one of the programs here with one or two hint lines
# added. They are written to var/, so that the difference between two files is the hint itself.
#
#   usage: sh variants.sh      then, for instance:  sh ../ch14-partner/lab.sh var/sum-hinted.asm -O2
cd "$(dirname "$0")" || exit 2
mkdir -p var || exit 2

# above LABEL LINE IN OUT: OUT is IN with LINE put above the line that starts with LABEL
above() { awk -v l="$1" -v h="$2" 'index($0, l) == 1 { print h } { print }' "$3" > "$4"; }
# header IN OUT: OUT is IN with the calling convention hint as its first line
header() { { echo ';@hints 1 abi=caller-save'; cat "$1"; } > "$2"; }

header sum.asm var/sum-hinted.asm
above __function_weigh: ';@fn __function_weigh clobbers=R0-R1' var/sum-hinted.asm var/sum-tight.asm
above __function_weigh: ';@fn __function_weigh clobbers=R0-R3' var/sum-hinted.asm var/sum-clobbers.asm
# the lie: weigh now also writes R5, and the list still says R0-R3
awk '/^__function_weigh:/ { w = 1 }
     w && $0 == "  mov SP, BP" { print "  mov R5, 0                     ; scratch: R5 is not in the list" }
     { print }' var/sum-clobbers.asm > var/sum-lie.asm

above __function_main: ';@fn __function_main escapes=-1' escapes.asm var/escapes-listed.asm
above __function_main: ';@fn __function_main escapes=-2..-1' escapes.asm var/escapes-wide.asm
above __function_main: ';@fn __function_main escapes=none' escapes.asm var/escapes-none.asm

for a in inline noinline alwaysinline; do
    above __function_mix: ";@fn __function_mix $a" requests.asm var/mix-$a.asm
done
for a in full:unroll=full eight:unroll=8 nounroll:nounroll; do
    above .forty_start: ";@loop ${a#*:}" requests.asm var/forty-${a%%:*}.asm
done

awk '/^  call __function_note / { print "  ;@cold {"; print; print "  ;@cold }"; next } { print }' cold.asm > var/cold-hinted.asm
sed 's/^;@fn __function_note noinline$/;@fn __function_note noinline clobbers=R1/' cold.asm > var/cold-clobbers.asm
