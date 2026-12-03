# Makefile: the build of Catch and of libgame, the small game library it uses.
#
#   make          builds bin/catch.v32
#   make opt      also builds the optimized twin, bin/catchOpt.v32 (needs v32opt)
#   make lib      builds only the library, obj/libgame.v32a
#   make size     the size of the linked program against the library it came from
#   make clean    removes obj/ and bin/
#
# lib/*.c  -> obj/lib/*.v32o  -> obj/libgame.v32a      (the library, one object per source)
# src/*.c  -> obj/*.v32o                               (the game, one object per source)
# the objects + the archive -> obj/catch.asm (+ obj/catch.xml)   (the link)

V32CC ?= v32cc
V32AS ?= v32as
NAME  := catch

# options for every compile; -I lib lets the game say #include "libgame.h"
# DEFS is for the command line: make DEFS=-DSTAR_SPEED=5 (after changing it, make clean: make cannot see a changed option)
CFLAGS := $(strip -Wall -I lib $(DEFS))

LIBOBJ := $(patsubst lib/%.c,obj/lib/%.v32o,$(wildcard lib/*.c))
GAMEOBJ := $(patsubst src/%.c,obj/%.v32o,$(wildcard src/*.c))
LIB := obj/libgame.v32a

all: bin/$(NAME).v32
opt: bin/$(NAME)Opt.v32
lib: $(LIB)

# the cartridge: the program, its definition and the converted resources
bin/%.v32: obj/%.xml obj/%.vbin obj/sheet.vtex obj/catch.vsnd
	@mkdir -p bin
	packrom $< -o $@

# the link: the game's objects first, then the archive. The link writes the definitions too
obj/$(NAME).asm: $(GAMEOBJ) $(LIB)
	$(V32CC) -MMD -MF obj/$(NAME).link.d $(GAMEOBJ) $(LIB) -o $@ --rom-xml obj/$(NAME).xml --no-build-scripts

obj/$(NAME).xml obj/$(NAME)Opt.xml: obj/$(NAME).asm ;

# the archive: every object of the library, packed
$(LIB): $(LIBOBJ)
	$(V32CC) --archive -o $@ $(LIBOBJ)

# one object per source, with a dependency file (-MMD) beside it
obj/%.v32o: src/%.c
	@mkdir -p obj
	$(V32CC) $(CFLAGS) -c -MMD $< -o $@

obj/lib/%.v32o: lib/%.c
	@mkdir -p obj/lib
	$(V32CC) $(CFLAGS) -c -MMD $< -o $@

obj/%.vbin: obj/%.asm
	$(V32AS) $<

obj/$(NAME)Opt.asm: obj/$(NAME).asm
	v32opt -O3 $< -o $@

obj/%.vtex: assets/%.png
	png2vircon $< -o $@

obj/%.vsnd: assets/%.wav
	wav2vircon $< -o $@

# how much of the library the program kept: lines of assembly with every library function forced in
# (-k '*') against the real link
size: $(GAMEOBJ) $(LIB)
	$(V32CC) $(GAMEOBJ) $(LIB) -k '*' -o obj/all.asm --rom-xml obj/all.xml --no-build-scripts
	@wc -l obj/all.asm obj/$(NAME).asm

clean:
	rm -rf obj bin

# dependency files written by -MMD: a changed header rebuilds what includes it
-include $(LIBOBJ:.v32o=.d) $(GAMEOBJ:.v32o=.d) obj/$(NAME).link.d

# keep the intermediate files (.vbin, .vtex, .vsnd) that make would delete
.SECONDARY:

.DELETE_ON_ERROR:
.PHONY: all opt lib size clean
