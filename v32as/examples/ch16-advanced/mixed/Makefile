# Makefile: C (v32cc) and hand-written assembly in one cartridge, linked with v32asld
all: bin/mixed.v32

# C -> assembly with global/extern lines, a debug map (-g), and the ROM definition from the #title lines.
# v32cc does not create folders: obj/ is made here.
obj/mixed.asm: mixed.c
	mkdir -p obj
	v32cc -g --no-build-scripts --asm-objects --rom-xml obj/mixed.xml -o $@ mixed.c

# both sides become objects; --map makes the C object's debug records name mixed.c lines
obj/mixed.v32ob: obj/mixed.asm
	v32as -C --map obj/mixed.asm.debug $< -o $@

obj/bars.v32ob: bars.asm
	v32as -C $< -o $@

obj/mixed.vbin: obj/mixed.v32ob obj/bars.v32ob
	v32asld -g -o $@ obj/mixed.v32ob obj/bars.v32ob

bin/mixed.v32: obj/mixed.vbin
	mkdir -p bin
	packrom obj/mixed.xml -o $@

clean:
	rm -rf bin obj
