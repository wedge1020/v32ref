# Makefile for a v32lua project laid out as
#
#   src/game.lua          the program (and any --#include files)
#   src/assets/*.png      textures
#   src/sounds/*.wav      sounds (44100 Hz, 16-bit, stereo)
#   obj/                  intermediate files (made by this Makefile)
#   bin/                  the finished cartridges
#
# By default it expects v32lua and the Vircon32 DevTools on the PATH;
# override any tool from the command line, for example
#   make V32LUA=../../../bin/v32lua

GAME     := game

V32LUA   ?= v32lua
ASSEMBLE ?= assemble
PACKROM  ?= packrom
PNG2V    ?= png2vircon
WAV2V    ?= wav2vircon
V32OPT   ?= v32opt
V32OPT_FLAGS ?= -O3

# Everything the cartridge is made of. These two lists must match the
# --#texture and --#sound hints in src/game.lua (the generated Make.sh
# works them out for itself; a Makefile has to be told).
TEXTURES := obj/ship.vtex
SOUNDS   := obj/beep.vsnd

SOURCES  := $(wildcard src/*.lua)

# The optimised build is made only when v32opt is installed, and not with
# NO_OPT set (make NO_OPT=1). V32OPT_FLAGS chooses the level, as in the
# generated Make.sh: make V32OPT_FLAGS=-Os
ifeq ($(NO_OPT),)
HAVE_OPT := $(shell command -v $(V32OPT) >/dev/null 2>&1 && echo yes)
endif

.PHONY: all opt clean

all: bin/$(GAME).v32
ifneq ($(HAVE_OPT),)
	-@$(MAKE) --no-print-directory opt
endif

opt: bin/$(GAME)Opt.v32

obj bin:
	mkdir -p $@

# One compile writes the assembly and both XML files: obj/game.xml and
# obj/gameOpt.xml. --no-build-scripts: this Makefile is the build.
obj/$(GAME).asm: $(SOURCES) | obj
	$(V32LUA) --no-build-scripts -o $@ src/$(GAME).lua

# The optimised assembly, from the optimizer. -L lua tells it the code
# came from v32lua.
obj/$(GAME)Opt.asm: obj/$(GAME).asm
	$(V32OPT) -L lua $(V32OPT_FLAGS) -o $@ $<

obj/%.vbin: obj/%.asm
	$(ASSEMBLE) $< -o $@

# The XML names ship.vtex and beep.vsnd with no folder, and packrom looks
# for them beside the XML: so they are made in obj/, not src/.
obj/%.vtex: src/assets/%.png | obj
	$(PNG2V) $< -o $@

obj/%.vsnd: src/sounds/%.wav | obj
	$(WAV2V) $< -o $@

bin/$(GAME).v32: obj/$(GAME).vbin $(TEXTURES) $(SOUNDS) | bin
	$(PACKROM) obj/$(GAME).xml -o $@

bin/$(GAME)Opt.v32: obj/$(GAME)Opt.vbin $(TEXTURES) $(SOUNDS) | bin
	$(PACKROM) obj/$(GAME)Opt.xml -o $@

clean:
	rm -f obj/* bin/*.v32
