# Makefile: the two Lua cartridges of chapter 16, built with debug information.
#
#   make          bin/hud.v32 and bin/hud_arena.v32
#   make clean
#
# v32lua -g writes the ;@src and ;@var lines, and v32as -g turns them into the debug
# files v32sim reads (the stock `assemble` keeps fewer of them; chapter 7).

V32LUA ?= v32lua
V32AS  ?= v32as
# the v32lua library folder, beside the compiler, unless V32LUA_INCLUDE says otherwise
export V32LUA_INCLUDE ?= $(abspath $(dir $(realpath $(shell command -v $(V32LUA))))../lib)

PROGS = hud hud_arena

all: $(PROGS:%=bin/%.v32)

bin/%.v32: obj/%.xml obj/%.vbin
	@mkdir -p bin
	packrom $< -o $@

obj/%.asm obj/%.xml: %.lua
	@mkdir -p obj
	$(V32LUA) -g --no-build-scripts -o obj/$*.asm $<

obj/%.vbin: obj/%.asm
	$(V32AS) -g $< -o $@

.PRECIOUS: obj/%.asm obj/%.xml obj/%.vbin

clean:
	rm -rf obj bin
