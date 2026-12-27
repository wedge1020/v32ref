#!/bin/sh
# check.sh: are the labs of chapter 15 still right? Runs each lab as shipped (it must not yet pass,
# except where there is nothing to repair) and each answer (it must pass), and compares the change
# list of lab 2 and the numbers of lab 4 with the ones in ANSWERS.md.
#
#   usage: sh check.sh          exit status 0: all as expected
cd "$(dirname "$0")" || exit 2
lab=../ch14-partner/lab.sh
status=0
must() {    # must pass|fail FILE [OPTIONS...]
    want=$1; shift
    out=$(sh $lab "$@" 2>&1); got=$?
    case $want,$got in
        pass,0|fail,1) echo "ok   $want: $*" ;;
        *) echo "FAIL (expected to $want, exit status $got): $*"; echo "$out"; status=1 ;;
    esac
}
must fail lab1-which.asm
must pass answers/lab1-which.asm
must fail lab3-walls.asm -O1
must pass answers/lab3-walls.asm -O1
must fail lab5-shortcut.asm
must pass answers/lab5-shortcut.asm
must fail lab6-beat.asm
must pass answers/lab6-beat.asm
must fail lab7-unbeatable.asm
must pass answers/lab7-unbeatable.asm

# lab 2: the order of the changes
got=$(sh ../ch14-partner/steps.sh -q lab2-order.asm -O1 | sed -n 's/^change [0-9]*: //p' | sed 's/^peephole-//' | tr '\n' ' ')
want="forwarding immediates reduce algebra immediate-prop copies copies jumps "
if [ "$got" = "$want" ]; then echo "ok   lab 2: the order"
else echo "FAIL lab 2: the order is now: $got"; status=1; fi

# lab 4: cycles as written, -O1, -O2, -O3
got=
for o in "" -O1 -O2 -O3; do
    got="$got$(sh $lab lab4-count.asm $o | sed -n 's/.* \([0-9]*\) cycles.*/\1/p') "
done
if [ "$got" = "673 622 420 265 " ]; then echo "ok   lab 4: the cycles"
else echo "FAIL lab 4: the cycles are now: $got"; status=1; fi
exit $status
