#!/bin/sh
# Chapter 13: compare two builds of a game frame by frame, with the same input.
#   compare.sh BEFORE.v32 AFTER.v32 [FRAMES] [INPUT]
# Writes before.csv and after.csv here (or in $OUT), prints what changed, and exits 1 when
# the mean CPU cycles rose by more than $LIMIT percent (default 2).
set -e
here=$(cd "$(dirname "$0")" && pwd)
before=$1; after=$2
frames=${3:-1200}
input=${4:-START@30,A@60-1190}
out=${OUT:-.}
limit=${LIMIT:-2}
V32SIM=${V32SIM:-v32sim}
# the helper scripts that come with v32sim (chapter 2 says where they are installed)
tools=${V32SIM_TOOLS:-$(for d in "$HOME/.local/lib/v32sim/tools" /usr/local/Vircon32/v32tools/tools/v32sim \
                         /usr/local/Vircon32/v32tools/v32sim/tools; do [ -f "$d/v32sim-statdiff.py" ] && echo "$d" && break; done)}
[ -n "$tools" ] || { echo "compare.sh: v32sim-statdiff.py not found; set V32SIM_TOOLS" >&2; exit 2; }
[ -n "$before" ] && [ -n "$after" ] || { echo "usage: compare.sh BEFORE.v32 AFTER.v32 [FRAMES] [INPUT]" >&2; exit 2; }
for which in before after; do
    eval cart=\$$which
    "$V32SIM" -r -q --fast --max-frames="$frames" --input="$input" \
        --frame-stats="$out/$which.csv" --frame-stats-top=0 "$cart" </dev/null 2>/dev/null
done
python3 "$tools/v32sim-statdiff.py" "$out/before.csv" "$out/after.csv" \
    --columns cycles,gpu_pixels,draws --fail-over "$limit" --fail-columns cycles
