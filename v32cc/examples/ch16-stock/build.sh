#!/bin/sh
# The project's own build, written for the stock tools. Do not change it.
set -e
mkdir -p obj bin
compile game.c -o obj/game.asm
assemble obj/game.asm -o obj/game.vbin
packrom game.xml -o bin/game.v32
