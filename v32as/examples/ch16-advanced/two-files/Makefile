# Makefile: a two-file project with a small archive, built with v32as -C and v32asld
# byproducts go to obj/, the cartridge to bin/ (v32as and v32asld create the folders)
V32AS    ?= v32as
V32ASLD  ?= v32asld

OBJS     := obj/main.v32ob
LIBOBJS  := obj/box.v32ob obj/number.v32ob obj/unused.v32ob

all: bin/game.v32

# every source becomes an object; -MD -MP also write obj/main.d etc: the files each one includes
obj/%.v32ob: %.asm
	$(V32AS) -C -MD -MP -o $@ $<

# the objects that other programs may want, bundled in an archive
obj/libgfx.a: $(LIBOBJS)
	$(V32ASLD) -A $@ $(LIBOBJS)

# link: the main program first, then the archive (only the members that are needed come in)
obj/game.vbin: $(OBJS) obj/libgfx.a
	$(V32ASLD) -g --entry _main -o $@ $(OBJS) obj/libgfx.a

# packrom wants a ROM definition; no v32as run writes one for a linked program, so write it here
obj/game.xml:
	mkdir -p obj
	printf '%s\n' '<?xml version="1.0" encoding="UTF-8" standalone="no" ?>' \
	  '<rom-definition version="1.0">' \
	  '    <rom type="cartridge" title="Ch16: two files" version="1.0" />' \
	  '    <binary path="game.vbin" />' \
	  '    <textures>' '    </textures>' '    <sounds>' '    </sounds>' \
	  '</rom-definition>' > $@

bin/game.v32: obj/game.xml obj/game.vbin
	mkdir -p bin
	packrom obj/game.xml -o $@

clean:
	rm -rf bin obj

-include $(wildcard obj/*.d)
