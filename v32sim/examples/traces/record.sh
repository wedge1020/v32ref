#!/bin/sh
# record.sh: record the GPU and SPU traces of 400 frames of Pong (v32sim chapter 16).
# The game is the v32as series' Pong, built in its own folder first (./Make.sh there).
cd -- "$(dirname -- "$0")" || exit 1
PONG=${PONG:-../../../v32as/examples/pong/bin/pong.v32}
mkdir -p out
${V32SIM:-v32sim} -r -q --fast --max-frames=400 --input='START@10' \
    --gpu-trace=out/pong.gtr --spu-trace=out/pong.str "$PONG" </dev/null
