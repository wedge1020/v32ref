#!/bin/sh
# check.sh: do the sessions of chapter 19 still print what the chapter shows? Builds score.c with
# v32cc -O1 -g (plain and optimized), checks the optimizer's output with --check-src and
# --check-vars, runs the debugger sessions on both cartridges and, when the stock compiler is
# there, builds it that way too; then compares everything with expected.txt.
#
#   usage: sh check.sh [-u]      -u prints what comes out now; exit status 0: all as expected
#
# Needs v32cc, v32opt, v32as, packrom and v32sim; for the stock part, compile, Python 3 and
# v32srcmark.py (on the PATH, or named by V32SRCMARK). V32BIOS=/path/to/bios.v32 if v32sim
# needs one.
cd "$(dirname "$0")" || exit 2
mkdir -p obj bin var || exit 2
v32cc -O1 -g score.c -o obj/score.asm --rom-xml obj/score.xml || exit 2
./Make.sh >var/make.log 2>&1 || { cat var/make.log; exit 2; }

run() {
    echo '$ v32opt obj/score.asm -O3 -o var/scoreOpt.asm --check-src --check-vars'
    v32opt obj/score.asm -O3 -o var/scoreOpt.asm --check-src --check-vars 2>&1
    echo "exit status $?"
    sed '0,/^;@src score.c:15$/s//;@src score.c:99/' obj/score.asm > var/wrong.asm
    echo '$ v32opt var/wrong.asm -O0 --check-src -o var/x.asm'
    v32opt var/wrong.asm -O0 --check-src -o var/x.asm > var/wrong.log 2>&1
    echo "exit status $?"
    sed -n '1,2p;$p' var/wrong.log
    for s in walk lines; do
        for c in score scoreOpt; do
            echo "== $c, sessions/$s.cmd"
            v32sim ${V32BIOS:+-B $V32BIOS} -q -L C "bin/$c.v32" < "sessions/$s.cmd" 2>&1
        done
    done
    if command -v compile >/dev/null 2>&1; then
        echo "== stock compiler"
        mark=${V32SRCMARK:-v32srcmark.py}
        compile score.c -o var/stock.asm -g >var/stock.log 2>&1 || { cat var/stock.log; return; }
        case $mark in /*) python3 "$mark" var/stock.asm ;; *) "$mark" var/stock.asm ;; esac
        v32opt var/stock.asm -O3 -o var/stockOpt.asm --check-src && v32as -g var/stockOpt.asm -o var/stockOpt.vbin >/dev/null &&
            sed 's/score/stockOpt/g' obj/score.xml > var/stockOpt.xml && packrom var/stockOpt.xml -o var/stockOpt.v32 >/dev/null &&
            printf 'break score.c:15\ncontinue\nlocals\nstep\nstep\nquit\n' |
            v32sim ${V32BIOS:+-B $V32BIOS} -q -L C var/stockOpt.v32 2>&1
    fi
}
if [ "$1" = -u ]; then run; exit; fi
run > var/out.txt
if diff expected.txt var/out.txt; then echo "ok   chapter 19"; else echo "FAIL chapter 19"; exit 1; fi
