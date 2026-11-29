# Makefile: a hand-written build of the project, the alternative to the generated Make.sh.
#
#   make          builds bin/game.v32
#   make opt      also builds the optimized twin, bin/gameOpt.v32 (needs v32opt)
#   make clean    removes obj/ and bin/
#
# Each source but main.c is compiled to its own object; main.c is compiled in
# the link command, which also writes the ROM definition. The hints (title,
# version, textures, sounds) are gathered from main.c and from the objects.

V32CC ?= v32cc
V32AS ?= v32as
NAME  := game

MAIN  := src/main.c
OTHER := $(filter-out $(MAIN),$(wildcard src/*.c))
OBJ   := $(OTHER:src/%.c=obj/%.v32o)

all: bin/$(NAME).v32
opt: bin/$(NAME)Opt.v32

# the cartridge: the program, its definition and the converted resources
bin/%.v32: obj/%.xml obj/%.vbin obj/ship.vtex obj/beep.vsnd
	@mkdir -p bin
	packrom $< -o $@

# link: compile main.c, add the objects, write obj/game.asm and obj/game.xml
obj/$(NAME).asm: $(MAIN) $(OBJ)
	$(V32CC) -MMD $(MAIN) $(OBJ) -o $@ --rom-xml obj/$(NAME).xml --no-build-scripts

# the link writes the definitions too (the plain one and the optimized twin's);
# this tells make so
obj/$(NAME).xml obj/$(NAME)Opt.xml: obj/$(NAME).asm ;

# compile every other source to an object, with a dependency file
obj/%.v32o: src/%.c
	@mkdir -p obj
	$(V32CC) -c -MMD $< -o $@

# assemble
obj/%.vbin: obj/%.asm
	$(V32AS) $<

# the optimizer reads the assembly and writes an optimized one
obj/$(NAME)Opt.asm: obj/$(NAME).asm
	v32opt -O3 $< -o $@

# resources: PNG to texture, WAV to sound
obj/%.vtex: assets/%.png
	png2vircon $< -o $@

obj/%.vsnd: assets/%.wav
	wav2vircon $< -o $@

clean:
	rm -rf obj bin

# dependency files written by -MMD: they make a changed header rebuild what includes it
-include $(OBJ:.v32o=.d) obj/$(NAME).d

# keep the intermediate files (the .vbin, .vtex, .vsnd) that make would delete
.SECONDARY:

.PHONY: all opt clean
