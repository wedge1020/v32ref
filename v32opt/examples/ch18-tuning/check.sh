#!/bin/sh
# check.sh: do the numbers of chapter 18 still hold? Compiles job.c with v32cc -O1, profiles it,
# builds each variant, runs it in v32sim with the lab script of chapter 14, and compares the
# verdict, the cycles and the words with expected.txt.
#
#   usage: sh check.sh [-u]      -u prints the table as it is now; exit status 0: all as expected
#
# Needs v32cc, v32opt, v32as, packrom, v32sim, Python 3 and v32prof.py (on the PATH, where
# v32opt's install puts it, or named by V32PROF); V32BIOS=/path/to/bios.v32 if v32sim needs one.
cd "$(dirname "$0")" || exit 2
prof=${V32PROF:-v32prof.py}
mkdir -p var || exit 2
v32cc -O1 job.c -o var/raw.asm --no-build-scripts || exit 2
{ echo '; expect: 175163'; cat var/raw.asm; } > var/job.asm
v32cc job.c -o var/raw.asm --no-build-scripts || exit 2          # the same without the hints
{ echo '; expect: 175163'; cat var/raw.asm; } > var/plain.asm
cd var || exit 2
case $prof in
    /*) python3 "$prof" job.asm -o job.prof >/dev/null || exit 2 ;;
    *)  "$prof" job.asm -o job.prof >/dev/null || exit 2 ;;
esac
status=0
while IFS='|' read -r file opts want; do
    got=$(sh ../../ch14-partner/lab.sh $file.asm $opts 2>/dev/null |
        sed -n '1s/.*: \(results ok\|WRONG RESULTS\), \([0-9]*\) cycles, \([0-9]*\) words/\1 \2 \3/p' |
        sed 's/results ok/ok/; s/WRONG RESULTS/WRONG/')
    if [ "$1" = -u ]; then echo "$file|$opts|$got"
    elif [ "$got" = "$want" ]; then echo "ok   $file ${opts:-as written}: $got"
    else echo "FAIL $file ${opts:-as written}: expected $want, got $got"; status=1; fi
done < ../expected.txt
exit $status
